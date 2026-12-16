#!/usr/bin/env python3
"""Checks claude-settings-sync's drift report: python3 bin/claude-settings-sync.test.py"""

import importlib.util
import sys
from importlib.machinery import SourceFileLoader
from pathlib import Path

sys.dont_write_bytecode = True
loader = SourceFileLoader("sync", str(Path(__file__).with_name("claude-settings-sync")))
sync = importlib.util.module_from_spec(importlib.util.spec_from_loader("sync", loader))
loader.exec_module(sync)


def report(live, repo):
    return list(sync.drift_details(live, repo, "root"))


# One entry gone from a long scalar list names that entry under its sub-key.
assert report({"deny": ["a", "b", "c"], "allow": ["x"]}, {"deny": ["a", "c"], "allow": ["x"]}) == [
    ("root.deny", 'only in live: "b"'),
]

# A command changed inside a hook group points at that hook, not the whole event.
live = {"PreToolUse": [{"matcher": "Bash", "hooks": [{"command": "new.sh"}]}]}
repo = {"PreToolUse": [{"matcher": "Bash", "hooks": [{"command": "old.sh"}]}]}
assert report(live, repo) == [
    ("root.PreToolUse[0].hooks[0].command", 'live: "new.sh"'),
    ("root.PreToolUse[0].hooks[0].command", 'repo: "old.sh"'),
]

# A key missing on one side, and a reorder with nothing added or removed.
assert report({"a": 1}, {}) == [("root.a", "live: 1"), ("root.a", "repo: <absent>")]
assert report(["a", "b"], ["b", "a"]) == [("root", "same entries, different order or duplicates")]

print("claude-settings-sync: drift report checks pass")
