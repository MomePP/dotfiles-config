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

set -uo pipefail

cmd=$(jq -r '.tool_input.command // ""' 2>/dev/null) || exit 0
[ -n "$cmd" ] || exit 0

deny() {
  jq -n --arg reason "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $reason
    }
  }'
  exit 0
}

# A command word starts the string or follows a separator, a subshell, or a
# quote (bash -c 'sudo …'), so wrapped forms are caught too.
boundary='(^|[[:space:];&|(`"'\'']|\$\()'
end='([[:space:];&|)`"'\'']|$)'

matches() { printf '%s' "$cmd" | grep -qE "${boundary}$1"; }

matches "sudo${end}" && deny "Blocked: sudo is not allowed for agents. Ask the user to run it."
matches "(ssh|scp)${end}" && deny "Blocked: ssh/scp is not allowed for agents. Ask the user to run it."

# curl may read, wget not at all. Both are judged as parsed commands, so a word
# inside a quoted argument (rg "curl|wget") is not a command, while bash -c,
# eval, $(…), <(…), backticks, xargs and find -exec are followed.
read -r -d '' rules <<'PERL'
use strict;
use warnings;

my %SHELL  = map { $_ => 1 } qw(sh bash zsh dash ksh fish);
my %PREFIX = map { $_ => 1 } qw(sudo command exec nohup time nice builtin then do else if elif while until ! { watch);
my $ARG_SHORT = 'AbcCDeEHKmoPQrtTuUwxXyYzdF';

# Returns the content of a balanced $( … ) / <( … ) starting after the "(", and the index after ")".
sub balanced {
  my ($s, $i) = @_;
  my ($depth, $start) = (1, $i);
  while ($i < length $s) {
    my $c = substr $s, $i, 1;
    if ($c eq "'") { my $j = index $s, "'", $i + 1; $i = $j < 0 ? length $s : $j + 1; next }
    if ($c eq '\\') { $i += 2; next }
    $depth++ if $c eq '(';
    if ($c eq ')' && --$depth == 0) { return (substr($s, $start, $i - $start), $i + 1) }
    $i++;
  }
  return (substr($s, $start), length $s);
}

# Splits a script into simple commands: { words => [...], subs => [[word_index, kind, script]], pipe => bool }.
sub parse {
  my ($s) = @_;
  my (@cmds, @words, @subs, $word, $in_word);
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
        if ($d eq '\\') { $word .= substr $s, $i + 1, 1; $i += 2 }
        elsif (substr($s, $i, 2) eq '$(') { my ($in, $n) = balanced($s, $i + 2); $sub->('cmdsub', $in); $word .= '$()'; $i = $n }
        elsif ($d eq '`') { my $j = index $s, '`', $i + 1; $j = length $s if $j < 0; $sub->('cmdsub', substr $s, $i + 1, $j - $i - 1); $i = $j + 1 }
        else { $word .= $d; $i++ }
      }
      $i++;
    } elsif ($c eq '\\') {
      $word .= substr $s, $i + 1, 1; $in_word = 1; $i += 2;
    } elsif ($c2 eq '$(' || (($c2 eq '<(' || $c2 eq '>(') && !$in_word)) {
      my ($in, $n) = balanced($s, $i + 2);
      $sub->($c2 eq '$(' ? 'cmdsub' : 'procsub', $in); $word .= '$()'; $in_word = 1; $i = $n;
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
    } elsif ($c eq ';' || $c eq '&' || $c eq "\n" || $c eq '(' || $c eq ')') {
      $flush_cmd->(0); $i++;
    } else {
      $word .= $c; $in_word = 1; $i++;
    }
  }
  $flush_cmd->(0);
  return @cmds;
}

# Index of the command word after assignments and wrappers (sudo, env, timeout, xargs, …).
sub command_start {
  my ($w) = @_;
  my $k = 0;
  while ($k < @$w) {
    my $x = $w->[$k];
    if ($x =~ /^[A-Za-z_][A-Za-z0-9_]*=/ || $PREFIX{$x}) { $k++; next }
    if ($x eq 'env') { $k++; $k++ while $k < @$w && ($w->[$k] =~ /^-/ || $w->[$k] =~ /^[A-Za-z_][A-Za-z0-9_]*=/); next }
    if ($x eq 'timeout') { $k++; $k++ while $k < @$w && $w->[$k] =~ /^-/; $k++; next }
    if ($x eq 'xargs') {
      $k++;
      while ($k < @$w && $w->[$k] =~ /^-/) { $k += $w->[$k] =~ /^-[IinPLsdEa]$/ ? 2 : 1 }
      next;
    }
    last;
  }
  return $k;
}

sub name_of { my ($x) = @_; $x //= ''; $x =~ s{.*/}{}; return $x }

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

    for my $sub (@{ $cmd->{subs} }) {
      my $r = check($sub->[2], $depth + 1);
      return $r if $r;
      return 'Blocked: curl output must not run in a shell. Download it and show the user instead.'
        if $sub->[1] eq 'procsub' && ($SHELL{$name} || $name eq 'source' || $name eq '.') && has_curl($sub->[2]);
      return 'Blocked: curl output must not run in a shell. Download it and show the user instead.'
        if $sub->[1] eq 'cmdsub' && ($name eq 'eval' || $SHELL{$name}) && has_curl($sub->[2]);
    }

    for my $e (0 .. $#rest) {
      next unless $rest[$e] =~ /^-(exec|execdir|ok|okdir)$/;
      my @inner = @rest[$e + 1 .. $#rest];
      my $r = check(join(' ', map { "'$_'" } grep { $_ ne ';' && $_ ne '+' } @inner), $depth + 1);
      return $r if $r;
    }

    if ($SHELL{$name}) {
      for my $j (1 .. $#rest) {
        next unless $rest[$j] =~ /^-[a-z]*c[a-z]*$/;
        my $r = check($rest[$j + 1] // '', $depth + 1);
        return $r if $r;
        last;
      }
    }
    if ($name eq 'eval') { my $r = check(join(' ', @rest[1 .. $#rest]), $depth + 1); return $r if $r }

    return 'Blocked: wget is not allowed for agents. Use curl to read a URL.' if $name eq 'wget';
    next unless $name eq 'curl';
    return 'Blocked: curl may only read: no -d/--data/--json, -F, -T, -K, and -X only GET or HEAD. Ask the user to send data. In: ' . show(@rest)
      if curl_writes(@rest[1 .. $#rest]);
    if ($cmd->{pipe} && $n < $#cmds) {
      my $next = $cmds[$n + 1]{words};
      my @nw = @$next[command_start($next) .. $#$next];
      return 'Blocked: curl output must not run in a shell. Download it and show the user instead.'
        if $SHELL{ name_of($nw[0]) } && !grep { /^-[a-z]*c[a-z]*$/ } @nw[1 .. $#nw];
    }
  }
  return undef;
}

my $r = check($ENV{CMD}, 0);
print $r if defined $r;
PERL
reason=$(CMD="$cmd" perl -e "$rules")
[ -n "$reason" ] && deny "$reason"

exit 0
