#!/usr/bin/env python3
"""Behavioural tests for .claude/hooks/bash-guard.py. Usage: test-bash-guard.py <guard> <cases>.

Checks every fixture verdict through decide() AND through main() (the JSON contract), proves that an
allowed rewrite is shell-inert by running it with the program replaced by printf in a throwaway
directory, and fails closed on malformed input.
"""
import importlib.util, json, os, subprocess, sys, tempfile
guard, cases = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location("g", guard); g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
bad, seen = [], {"allow": 0, "deny": 0, "passthru": 0}

def run_main(payload):
    r = subprocess.run([sys.executable, "-B", "-I", guard], input=payload, capture_output=True, text=True, timeout=20)
    return r.returncode, r.stdout

def inert(rewritten):
    """The rewritten command must execute as exactly its validated argv: no substitution, composition or redirection."""
    first = g.shlex.split(rewritten)
    with tempfile.TemporaryDirectory() as d:
        shell_cmd = "printf '<%s>' " + rewritten.split(" ", 1)[1] if first[0] in ("gh", "claude") else "printf '<%s>' " + rewritten.split(first[1], 1)[0].count("x") * "" + g.shlex.join(first[1:])
        r = subprocess.run(["/bin/sh", "-c", shell_cmd], cwd=d, capture_output=True, text=True, timeout=10)
        expected = "".join("<%s>" % t for t in (first[1:] if first[0] in ("gh", "claude") else first[1:]))
        if r.stdout != expected or os.listdir(d) or r.returncode != 0:
            return False
    return True

for line in open(cases):
    if line.startswith("#") or not line.strip(): continue
    want, agent, cmd = line.rstrip("\n").split("|", 2)
    cmd = cmd.replace("\\n", "\n").replace("\\r", "\r").replace("\\0", "\0"); seen[want] += 1
    payload = {"tool_name": "Bash", "tool_input": {"command": cmd}}
    if agent: payload["agent_type"] = agent
    v = g.decide(payload); got = "passthru" if v is None else v[0]
    if got != want: bad.append("%r %r: want %s got %s %s" % (agent, cmd, want, got, v)); continue
    rc, out = run_main(json.dumps(payload))
    if rc != 0: bad.append("main() exited %d for %r" % (rc, cmd)); continue
    res = json.loads(out)["hookSpecificOutput"] if out.strip() else None
    if want == "passthru" and res is not None: bad.append("passthru printed output for %r" % cmd)
    if want == "deny" and (res is None or res["permissionDecision"] != "deny"): bad.append("main() did not deny %r" % cmd)
    if want == "allow":
        if cmd.strip() != g.shlex.join(g.shlex.split(cmd)): bad.append("allowed raw command is not canonical: %r" % cmd)
        if not inert(cmd): bad.append("raw allowed command is not shell-inert: %r" % cmd)
        new = res.get("updatedInput", {}).get("command", "")
        if not new or any(ord(c) < 32 for c in new): bad.append("bad rewrite for %r: %r" % (cmd, new)); continue
        if new.startswith("git ") and not new.startswith("git -c core.fsmonitor=false -c core.hooksPath=/dev/null -c core.pager=cat "): bad.append("git not hardened: " + new)
        if new.startswith("git ") and g.shlex.split(new)[7] in ("diff", "show", "log") and ("--no-textconv" not in new or "--no-ext-diff" not in new): bad.append("textconv/ext-diff not disabled: " + new)
        if g.shlex.split(new)[0] not in ("gh", "git", "claude"): bad.append("rewrite starts with another program: " + new)
        if new.startswith("gh ") or new.startswith("claude "):
            if not inert(new): bad.append("rewritten command is not shell-inert: " + new)
# hostile free text is allowed only in canonical shlex.join form, and both raw and rewrite are inert
hostile_text = 'x; touch PWNED $(touch PWNED2) `touch PWNED3` > PWNED4'
canonical = g.shlex.join(["gh", "issue", "comment", "1", "-R", "gnovoab/ai-task-board", "--body", hostile_text])
v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": canonical}})
if not v or v[0] != "allow" or not inert(v[1]) or not inert(canonical): bad.append("canonical hostile free text must be allowed, quoted and inert")
noncanonical = 'gh issue comment 1 -R gnovoab/ai-task-board --body "' + hostile_text + '"'
v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": noncanonical}})
if not v or v[0] != "deny": bad.append("non-canonical raw command with shell syntax must be denied")
# --body-file rejects symlinks and symlinked paths; a real file in the allowed temp root is allowed
if os.path.isdir("/tmp"):
    with tempfile.TemporaryDirectory(prefix="claude-guardtest-", dir="/tmp") as d:
        real = os.path.join(d, "body.md")
        with open(real, "w") as fh: fh.write("ok")
        link = os.path.join(d, "link.md"); os.symlink("/etc/hosts", link)
        linkdir = os.path.join(d, "dir"); os.symlink("/etc", linkdir)
        for p, want in ((real, "allow"), (link, "deny"), (os.path.join(linkdir, "hosts"), "deny")):
            cmd = "gh issue comment 1 -R gnovoab/ai-task-board --body-file " + p
            v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": cmd}})
            got = "allow" if v and v[0] == "allow" else "deny"
            if got != want: bad.append("--body-file %s: want %s got %s %s" % (p, want, got, v))
if min(seen.values()) == 0 or sum(seen.values()) < 100: bad.append("fixture too small or lacks a category: %r" % seen)
for raw in ("not json", "[]", json.dumps({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": None}),
            json.dumps({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": 7}}),
            json.dumps({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": "x" * 20000}})):
    rc, out = run_main(raw)
    if '"deny"' not in out: bad.append("main() must fail closed on malformed input: %r" % raw[:40])
rc, out = run_main("{}")
if out.strip(): bad.append("main() must pass through a payload with no tool")
for b in bad: print("  - " + b, file=sys.stderr)
print("bash-guard: %d allow, %d deny, %d passthru cases, %d failures" % (seen["allow"], seen["deny"], seen["passthru"], len(bad)))
sys.exit(1 if bad else 0)
