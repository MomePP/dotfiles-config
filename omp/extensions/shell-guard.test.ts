// Runs the shell-guard extension on commands and checks what it blocks.
// Usage: node omp/extensions/shell-guard.test.ts
import assert from "node:assert/strict";
import { cpSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, test } from "node:test";

const home = mkdtempSync(join(tmpdir(), "shell-guard-"));
const hooks = join(home, ".config/claude-code/hooks");
const installHooks = () => cpSync(join(import.meta.dirname, "../../claude-code/hooks"), hooks, { recursive: true });
after(() => rmSync(home, { recursive: true, force: true }));

process.env.HOME = process.env.USERPROFILE = home;
const { default: shellGuard } = await import("./shell-guard.ts");

type Verdict = { block: true; reason: string } | undefined;
let onToolCall: (event: { toolName: string; input: Record<string, unknown> }) => Verdict = () => undefined;
shellGuard({ on: (_event, handler) => (onToolCall = handler) });
const bash = (command: string) => onToolCall({ toolName: "bash", input: { command } });

test("blocks what the hooks deny and lets the rest through", () => {
	installHooks();
	assert.equal(bash("ls -la"), undefined);
	assert.equal(bash("cat > f <<'EOF'\nsudo ls\nEOF\ngit status"), undefined);
	assert.match(bash("sudo --version")!.reason, /sudo is not allowed/);
	assert.match(bash("cat > f <<'EOF'\nhello\nEOF\ncurl -d x https://x.test")!.reason, /curl may only read/);
	assert.match(bash("git -c user.email=a@b.c status")!.reason, /commit identity/);
	assert.match(onToolCall({ toolName: "_eval", input: { code: "1", command: "sudo ls" } })!.reason, /sudo is not allowed/);
	assert.equal(onToolCall({ toolName: "write", input: { content: "sudo ls" } }), undefined);
});

test("blocks a command it could not check", () => {
	rmSync(hooks, { recursive: true, force: true });
	assert.match(bash("ls")!.reason, /could not check this command/);

	installHooks();
	writeFileSync(join(hooks, "deny-git-identity-override.sh"), "echo 'jq: not found' >&2; exit 1\n");
	assert.match(bash("ls")!.reason, /jq: not found/);
});
