// Blocks denied shell commands, the OMP counterpart of the Claude Code
// PreToolUse hooks. The matching rules live in those hooks' scripts, so both
// agents share one definition: this feeds each script the command and blocks on
// the first deny verdict or failed check.
//
// Only tools that run commands are checked. edit/write are skipped, because a
// file that merely mentions `git config user.email` is not a command.
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const HOOKS = join(homedir(), ".config/claude-code/hooks");
const SCRIPTS = [join(HOOKS, "deny-git-identity-override.sh"), join(HOOKS, "deny-shell-commands.sh")];
const COMMAND_TOOLS = new Set(["bash", "eval"]);

// Windows cannot start a .sh file, and the bash.exe on its PATH may be WSL's.
const GIT_BASH = [
	join(process.env.SCOOP ?? join(homedir(), "scoop"), "apps/git/current/bin/bash.exe"),
	join(process.env.ProgramFiles ?? "C:/Program Files", "Git/bin/bash.exe"),
];
const BASH = process.platform === "win32" ? GIT_BASH.find((path) => existsSync(path)) : "bash";

type ToolCallEvent = { toolName?: string; input?: Record<string, unknown> };

interface OmpExtensionApi {
	on(event: "tool_call", handler: (event: ToolCallEvent) => { block: true; reason: string } | undefined): void;
}

function denyReason(script: string, text: string): string | undefined {
	if (!BASH) return `shell-guard needs Git for Windows; no bash.exe at ${GIT_BASH.join(" or ")}.`;
	const run = spawnSync(BASH, [script], {
		input: JSON.stringify({ tool_input: { command: text } }),
		encoding: "utf8",
		timeout: 10_000,
		windowsHide: true,
	});
	if (run.error || run.status !== 0) {
		return `shell-guard could not check this command: ${script}: ${run.error?.message ?? run.stderr.trim()}`;
	}
	if (!run.stdout.trim()) return undefined;
	const verdict = JSON.parse(run.stdout).hookSpecificOutput;
	return verdict?.permissionDecision === "deny" ? verdict.permissionDecisionReason : undefined;
}

export default function (pi: OmpExtensionApi) {
	pi.on("tool_call", (event) => {
		if (!COMMAND_TOOLS.has(String(event?.toolName ?? "").replace(/^_/, ""))) return undefined;
		// eval carries code rather than `command`, so check every string field.
		const text = Object.values(event.input ?? {})
			.filter((v): v is string => typeof v === "string")
			.join("\n");
		if (!text) return undefined;

		for (const script of SCRIPTS) {
			const reason = denyReason(script, text);
			if (reason) return { block: true, reason };
		}
		return undefined;
	});
}
