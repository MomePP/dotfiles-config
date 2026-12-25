#!/usr/bin/env bash
# PreToolUse/Bash hook: the shell denylist for every command-running tool.
#
# permissions.deny matches command prefixes, so wrapped forms (bash -c 'sudo …')
# slip past it, and OMP has no permissions.deny at all. This script is the one
# place commands are refused, for Claude (PreToolUse) and OMP (the shell-guard
# extension) alike. Keep it in step with permissions.deny, which leaves curl to
# this script: a prefix rule cannot tell a read from a write.
#
# stdin: PreToolUse JSON. stdout: deny verdict, or nothing when the command is fine.
# Exits 2, which blocks in Claude too, when it could not check the command.

set -uo pipefail

# base64: jq on Windows writes LF as CRLF, and stripping CRs would also drop the command's own.
cmd=$(jq -j '.tool_input.command // "" | @base64' | base64 -d) || exit 2
[ -n "$cmd" ] || exit 0

deny() {
  jq -n --arg reason "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $reason
    }
  }' || exit 2
  exit 0
}

# sudo, ssh, scp and wget are refused, and curl may only read. Each is judged as
# a parsed command, so a word inside a quoted argument (rg "sudo|wget") is not a
# command, while bash -c, eval, env -S, $(…), <(…), >(…), backticks, xargs and
# find -exec are followed.
read -r -d '' rules <<'PERL'
use strict;
use warnings;

my %SHELL = map { $_ => 1 } qw(sh bash zsh dash ksh fish);
# Programs that run code from stdin unless an inline-program flag or a script file is given.
my %INLINE = (
  (map { $_ => qr/^-[a-z]*c[a-z]*$/ } keys %SHELL),
  (map { $_ => qr/^-[bBdEhiIOPqRsSuvVx]*[cm]/ } qw(python python2 python3)),
  node => qr/^(-e|-p|--eval|--print)$/,
  perl => qr/^-[A-Za-z]*[eE]$/,
  ruby => qr/^-[A-Za-z]*e$/,
  php  => qr/^-r$/,
);
# Their options that take an argument, so the argument is not read as a script file.
my %OPTARG = (
  (map { $_ => qr/^([-+][a-z]*[oO]|--rcfile|--init-file)$/ } keys %SHELL),
  (map { $_ => qr/^-[WXQ]$/ } qw(python python2 python3)),
  node => qr/^(-r|--require|--import|--loader)$/,
);
my %PREFIX = map { $_ => 1 } qw(nohup builtin then do else if elif while until ! {);
# Wrappers before the command word, with the options that take an argument (qr/(?!)/: none do).
my %WRAPPER = (
  env        => qr/^(-[iv0]*[uCPS]|--unset|--chdir|--split-string)$/,
  nice       => qr/^-n$/,
  timeout    => qr/^-[sk]$/,
  watch      => qr/^-n$/,
  xargs      => qr/^-[IinPLsdEa]$/,
  exec       => qr/^-a$/,
  time       => qr/(?!)/,
  setsid     => qr/(?!)/,
  caffeinate => qr/^-[tw]$/,
  stdbuf     => qr/^-[ioe]$/,
  ionice     => qr/^-[cnp]$/,
  sshpass    => qr/^-[pfdP]$/,
  parallel   => qr/^(-[jSIP]|--jobs|--sshlogin|--colsep)$/,
);
my $ARG_SHORT = 'AbcCDeEHmoPQrtuUwxXyYz';
my $EXEC = 'Blocked: curl output must not run as code (| sh, | python3 -, bash <(curl …), eval "$(curl …)"). Download it and show the user instead.';

# Reads the delimiter word after "<<" at $i: (delimiter, strip_tabs, quoted, index after the word).
sub heredoc_delim {
  my ($s, $i) = @_;
  my $tabs = $i < length $s && substr($s, $i, 1) eq '-' ? 1 : 0;
  $i += $tabs;
  $i++ while $i < length $s && substr($s, $i, 1) =~ /^[ \t]$/;
  my ($delim, $quoted) = ('', 0);
  while ($i < length $s) {
    my $c = substr $s, $i, 1;
    if ($c eq "'" || $c eq '"') {
      my $j = index $s, $c, $i + 1; $j = length $s if $j < 0;
      $delim .= substr $s, $i + 1, $j - $i - 1; $quoted = 1; $i = $j + 1;
    } elsif ($c eq '\\') {
      $delim .= substr $s, $i + 1, 1; $quoted = 1; $i += 2;
    } elsif ($c =~ /[\s;&|<>()]/) {
      last;
    } else {
      $delim .= $c; $i++;
    }
  }
  return ($delim, $tabs, $quoted, $i);
}

# Reads a heredoc body from $i, the line after the operator: (body, index after the delimiter line),
# or () when no line ends it (arithmetic `1 << 2`, or a cut-off command), so its lines stay commands.
sub heredoc_body {
  my ($s, $i, $delim, $tabs) = @_;
  my $body = '';
  while ($i < length $s) {
    my $j = index $s, "\n", $i; $j = length $s if $j < 0;
    my $line = substr $s, $i, $j - $i;
    $i = $j + 1;
    $line =~ s/^\t+// if $tabs;
    return ($body, $i) if $line eq $delim;
    $body .= "$line\n";
  }
  return ();
}

# Returns the content of a balanced $( … ) / <( … ) starting after the "(", and the index after ")".
sub balanced {
  my ($s, $i) = @_;
  my ($depth, $start, @pending) = (1, $i);
  while ($i < length $s) {
    my $c = substr $s, $i, 1;
    if ($c eq "'") { my $j = index $s, "'", $i + 1; $i = $j < 0 ? length $s : $j + 1; next }
    if ($c eq '"') {
      $i++;
      $i += substr($s, $i, 1) eq '\\' ? 2 : 1 while $i < length $s && substr($s, $i, 1) ne '"';
      $i++;
      next;
    }
    if ($c eq '\\') { $i += 2; next }
    if (substr($s, $i, 2) eq '<<' && substr($s, $i, 3) ne '<<<') {
      my ($delim, $tabs, undef, $j) = heredoc_delim($s, $i + 2);
      push @pending, [$delim, $tabs];
      $i = $j;
      next;
    }
    if ($c eq "\n" && @pending) {
      $i++;
      for my $h (@pending) { my (undef, $n) = heredoc_body($s, $i, @$h); $i = $n if defined $n }
      @pending = ();
      next;
    }
    $depth++ if $c eq '(';
    if ($c eq ')' && --$depth == 0) { return (substr($s, $start, $i - $start), $i + 1) }
    $i++;
  }
  return (substr($s, $start), length $s);
}

# Command substitutions bash expands inside an unquoted heredoc body.
sub expansions {
  my ($body) = @_;
  my @found;
  while ($body =~ /(?<!\\)(?:\\\\)*\K(?:\$\(|`)/g) {
    my $at = pos $body;
    if (substr($body, $at - 1, 1) eq '`') {
      my $j = index $body, '`', $at; $j = length $body if $j < 0;
      push @found, substr $body, $at, $j - $at; pos($body) = $j + 1 > length $body ? length $body : $j + 1;
    } else {
      my ($in, $n) = balanced($body, $at); push @found, $in; pos($body) = $n;
    }
  }
  return @found;
}

# Splits a script into simple commands: { words => [...], subs => [[word_index, kind, script]], pipe => bool }.
# A heredoc body is data: kind 'heredoc' carries it for a shell that reads it as its script.
sub parse {
  my ($s) = @_;
  my (@cmds, @words, @subs, @pending, $word, $in_word);
  my $flush_word = sub { if ($in_word) { push @words, $word; ($word, $in_word) = ('', 0) } };
  my $flush_cmd = sub {
    my ($pipe) = @_;
    $flush_word->();
    push @cmds, { words => [@words], subs => [@subs], pipe => $pipe } if @words || @subs;
    @words = (); @subs = ();
  };
  my $sub = sub { my ($kind, $script) = @_; push @subs, [scalar @words, $kind, $script] };
  ($word, $in_word) = ('', 0);
  my $i = 0;
  while ($i < length $s) {
    my $c  = substr $s, $i, 1;
    my $c2 = substr $s, $i, 2;
    if ($c eq "'") {
      my $j = index $s, "'", $i + 1; $j = length $s if $j < 0;
      $word .= substr $s, $i + 1, $j - $i - 1; $in_word = 1; $i = $j + 1;
    } elsif ($c eq '"') {
      $in_word = 1; $i++;
      while ($i < length $s && substr($s, $i, 1) ne '"') {
        my $d = substr $s, $i, 1;
        if (substr($s, $i, 2) eq "\\\n") { $i += 2 }
        elsif ($d eq '\\') { $word .= substr $s, $i + 1, 1; $i += 2 }
        elsif (substr($s, $i, 2) eq '$(') { my ($in, $n) = balanced($s, $i + 2); $sub->('cmdsub', $in); $word .= '$()'; $i = $n }
        elsif ($d eq '`') { my $j = index $s, '`', $i + 1; $j = length $s if $j < 0; $sub->('cmdsub', substr $s, $i + 1, $j - $i - 1); $i = $j + 1 }
        else { $word .= $d; $i++ }
      }
      $i++;
    } elsif ($c2 eq "\\\n") {
      $i += 2;
    } elsif ($c eq '\\') {
      $word .= substr $s, $i + 1, 1; $in_word = 1; $i += 2;
    } elsif ($c2 eq "\$'") {
      my $j = $i + 2;
      while ($j < length $s && substr($s, $j, 1) ne "'") { $j += substr($s, $j, 1) eq '\\' ? 2 : 1 }
      $word .= substr $s, $i + 2, $j - $i - 2; $in_word = 1; $i = $j + 1;
    } elsif (substr($s, $i, 3) eq '<<<') {
      $word .= '<<<'; $in_word = 1; $i += 3;
    } elsif ($c2 eq '<<') {
      $flush_word->();
      my ($delim, $tabs, $quoted, $j) = heredoc_delim($s, $i + 2);
      my $ref = [scalar @words, 'heredoc', '', []];
      push @subs, $ref;
      push @pending, { delim => $delim, tabs => $tabs, quoted => $quoted, ref => $ref };
      $i = $j;
    } elsif ($c eq "\n") {
      $flush_cmd->(0); $i++;
      for my $h (@pending) {
        my ($body, $n) = heredoc_body($s, $i, $h->{delim}, $h->{tabs});
        next unless defined $n;
        $i = $n;
        $h->{ref}[2] = $body;
        $h->{ref}[3] = [expansions($body)] unless $h->{quoted};
      }
      @pending = ();
    } elsif ($c2 eq '$(' || (($c2 eq '<(' || $c2 eq '>(') && !$in_word)) {
      my ($in, $n) = balanced($s, $i + 2);
      $sub->({ '$(' => 'cmdsub', '<(' => 'procsub', '>(' => 'outsub' }->{$c2}, $in); $word .= '$()'; $in_word = 1; $i = $n;
    } elsif ($c eq '`') {
      my $j = index $s, '`', $i + 1; $j = length $s if $j < 0;
      $sub->('cmdsub', substr $s, $i + 1, $j - $i - 1); $word .= '$()'; $in_word = 1; $i = $j + 1;
    } elsif ($c eq '#' && !$in_word) {
      my $j = index $s, "\n", $i; $i = $j < 0 ? length $s : $j;
    } elsif ($c eq ' ' || $c eq "\t") {
      $flush_word->(); $i++;
    } elsif ($c2 eq '||' || $c2 eq '&&') {
      $flush_cmd->(0); $i += 2;
    } elsif ($c eq '|') {
      $flush_cmd->(1); $i += substr($s, $i + 1, 1) eq '&' ? 2 : 1;
    } elsif ($c eq '&' && ($word =~ /[<>]$/ || substr($s, $i + 1, 1) eq '>')) {
      $word .= $c; $in_word = 1; $i++;
    } elsif ($c eq ';' || $c eq '&' || $c eq '(' || $c eq ')') {
      $flush_cmd->(0); $i++;
    } else {
      $word .= $c; $in_word = 1; $i++;
    }
  }
  $flush_cmd->(0);
  return @cmds;
}

# Index of the command word after assignments and wrappers (env, nice, timeout, watch, xargs, …).
sub command_start {
  my ($w) = @_;
  my $k = 0;
  while ($k < @$w) {
    my $x = $w->[$k];
    if ($x =~ /^[A-Za-z_][A-Za-z0-9_]*=/ || $PREFIX{$x}) { $k++; next }
    if ($x eq 'function') { $k += 2; next }
    if ($x eq 'command') {
      $k++;
      $k++ while ($w->[$k] // '') eq '-p';
      last if ($w->[$k] // '') =~ /^-[vV]$/;
      next;
    }
    last unless $WRAPPER{$x};
    $k++;
    while ($k < @$w && ($w->[$k] =~ /^-/ || ($x eq 'env' && $w->[$k] =~ /^[A-Za-z_][A-Za-z0-9_]*=/))) {
      $k += $w->[$k] =~ $WRAPPER{$x} ? 2 : 1;
    }
    $k++ if $x eq 'timeout';
  }
  return $k;
}

# Where a shell or interpreter takes its program from: ('inline'), ('stdin'), ('file', index into @args),
# or ('none') for any other program.
sub program_source {
  my ($name, @args) = @_;
  my $inline = $INLINE{$name} or return ('none');
  for (my $i = 0; $i < @args; $i++) {
    my $x = $args[$i];
    return ('inline') if $x =~ $inline;
    return ('stdin') if $x eq '-' || $x eq '--' || ($SHELL{$name} && $x =~ /^-[a-z]*s[a-z]*$/);
    if ($x =~ /^\d*(<<<|<|>>?|&>>?|[<>]&|<>)$/) { $i++; next }
    next if $x =~ /^\d*(<|>|&>)/;
    return ('file', $i) unless $x =~ /^[-+]/;
    $i++ if $OPTARG{$name} && $x =~ $OPTARG{$name};
  }
  return ('stdin');
}

sub runs_stdin { my ($how) = program_source(@_); return $how eq 'stdin' }

# The program a command's words name, if it reads its stdin as code.
sub stdin_runner {
  my ($w) = @_;
  my @nw = @$w[command_start($w) .. $#$w];
  my $name = name_of($nw[0]);
  return runs_stdin($name, @nw[1 .. $#nw]) ? $name : undef;
}

# The first program that runs command $n's output as code: a later pipe stage, or a >(…) on this
# or a later stage (tee >(sh)), that reads its stdin as its program. undef when none does.
sub stdin_runner_after {
  my ($cmds, $n) = @_;
  for (my $j = $n; $j <= $#$cmds; $j++) {
    if ($j > $n) { my $runner = stdin_runner($cmds->[$j]{words}); return $runner if $runner }
    for my $sub (grep { $_->[1] eq 'outsub' } @{ $cmds->[$j]{subs} }) {
      my ($first) = parse($sub->[2]);
      my $runner = $first && stdin_runner($first->{words});
      return $runner if $runner;
    }
    last unless $cmds->[$j]{pipe};
  }
  return undef;
}

# A command word without its directory, and an interpreter without its version (python3.12, perl5.34).
sub name_of {
  my ($x) = @_;
  $x //= '';
  $x =~ s{.*/}{};
  $x =~ s/^(python[23]?|perl|ruby|php|node)[\d.]+$/$1/;
  return $x;
}

sub quote { my ($x) = @_; $x =~ s/'/'\\''/g; return "'$x'" }

# Why a curl invocation does not only read, or undef.
sub curl_writes {
  my @a = @_;
  for (my $i = 0; $i < @a; $i++) {
    my $x = $a[$i];
    last if $x eq '--';
    return 1 if $x =~ /^--(data|data-[a-z]+|json|form|form-string|upload-file|config)(=|$)/;
    if ($x =~ /^--request(?:=(.*))?$/) {
      my $m = defined $1 ? $1 : $a[++$i] // '';
      return 1 unless $m =~ /^(GET|HEAD)$/i;
      next;
    }
    next unless $x =~ /^-([^-].*)$/;
    my $cluster = $1;
    for my $p (0 .. length($cluster) - 1) {
      my $c = substr $cluster, $p, 1;
      return 1 if $c =~ /[dFTK]/;
      next if index($ARG_SHORT, $c) < 0;
      my $rest = substr $cluster, $p + 1;
      my $arg = length $rest ? $rest : $a[++$i] // '';
      return 1 if $c eq 'X' && $arg !~ /^(GET|HEAD)$/i;
      last;
    }
  }
  return 0;
}

sub has_curl { return scalar grep { name_of($_->{words}[command_start($_->{words})]) eq 'curl' } parse($_[0]) }

sub show { my $t = join ' ', @_; return length $t > 80 ? substr($t, 0, 77) . '…' : $t }

sub check {
  my ($s, $depth) = @_;
  return undef if $depth > 8;
  my @cmds = parse($s);
  for my $n (0 .. $#cmds) {
    my $cmd = $cmds[$n];
    my @w = @{ $cmd->{words} };
    my $k = command_start(\@w);
    my @rest = @w[$k .. $#w];
    my $name = name_of($rest[0]);

    for my $i (grep { $w[$_] =~ /^(?:-[iv0]*S|--split-string)/ && grep { name_of($_) eq 'env' } @w[0 .. $_ - 1] } 0 .. $k - 1) {
      my ($split) = $w[$i] =~ /^(?:-[iv0]*S|--split-string)=?(.*)$/s;
      $split = $w[$i + 1] // '' unless length $split;
      my $r = check(join(' ', $split, map { quote($_) } @rest), $depth + 1);
      return $r if $r;
    }

    for my $sub (@{ $cmd->{subs} }) {
      if ($sub->[1] eq 'heredoc') {
        for my $expansion (@{ $sub->[3] }) { my $r = check($expansion, $depth + 1); return $r if $r }
        my $runner = $SHELL{$name} && runs_stdin($name, @rest[1 .. $#rest]) ? $name : stdin_runner_after(\@cmds, $n);
        next unless $runner && $SHELL{$runner};
      }
      my $r = check($sub->[2], $depth + 1);
      return $r if $r;
      if ($sub->[1] eq 'procsub' && has_curl($sub->[2])) {
        my ($how, $at) = program_source($name, @rest[1 .. $#rest]);
        my $script = ($name eq 'source' || $name eq '.') ? $k + 1 : $how eq 'file' ? $k + 1 + $at : -1;
        $script = $sub->[0] if $how eq 'stdin' && ($w[$sub->[0] - 1] // '') =~ /^0?<$/;
        return $EXEC if $sub->[0] == $script;
      }
      return $EXEC if $sub->[1] eq 'cmdsub' && ($name eq 'eval' || $SHELL{$name}) && has_curl($sub->[2]);
    }

    for my $e (0 .. $#rest) {
      next unless $rest[$e] =~ /^-(exec|execdir|ok|okdir)$/;
      my @inner = @rest[$e + 1 .. $#rest];
      my $r = check(join(' ', map { quote($_) } grep { $_ ne ';' && $_ ne '+' } @inner), $depth + 1);
      return $r if $r;
    }

    if ($SHELL{$name}) {
      my ($how) = program_source($name, @rest[1 .. $#rest]);
      for my $j (grep { $how eq 'stdin' && $rest[$_] =~ /^<<</ } 1 .. $#rest) {
        my $r = check($rest[$j] eq '<<<' ? $rest[$j + 1] // '' : substr($rest[$j], 3), $depth + 1);
        return $r if $r;
      }
      for my $j (1 .. $#rest) {
        next unless $rest[$j] =~ $INLINE{$name};
        my $r = check($rest[$j + 1] // '', $depth + 1);
        return $r if $r;
        last;
      }
    }
    if ($name eq 'eval') { my $r = check(join(' ', @rest[1 .. $#rest]), $depth + 1); return $r if $r }

    return 'Blocked: sudo is not allowed for agents. Ask the user to run it.' if $name eq 'sudo';
    return 'Blocked: ssh/scp is not allowed for agents. Ask the user to run it.' if $name eq 'ssh' || $name eq 'scp';
    return 'Blocked: wget is not allowed for agents. Use curl to read a URL.' if $name eq 'wget';
    next unless $name eq 'curl';
    return 'Blocked: curl may only read: no -d/--data/--json, -F, -T, -K, and -X only GET or HEAD. Ask the user to send data. In: ' . show(@rest)
      if curl_writes(@rest[1 .. $#rest]);
    return $EXEC if stdin_runner_after(\@cmds, $n);
  }
  return undef;
}

my $s = do { local $/; <STDIN> } // '';
my $r = check($s, 0);
print $r if defined $r;
PERL
reason=$(printf '%s' "$cmd" | perl -e "$rules") || exit 2
[ -n "$reason" ] && deny "$reason"

exit 0
