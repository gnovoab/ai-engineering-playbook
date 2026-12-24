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
_log_dir = tempfile.TemporaryDirectory(prefix="claude-bash-guard-log-")
_default_log = os.path.join(_log_dir.name, "fixture-would-deny.jsonl")
os.environ["CLAUDE_BASH_GUARD_DENY_LOG"] = _default_log  # keep fixture runs out of the local log

def run_main(payload, log_path=None):
    env = dict(os.environ)
    if log_path is not None:
        env["CLAUDE_BASH_GUARD_DENY_LOG"] = log_path
    r = subprocess.run([sys.executable, "-B", "-I", guard], input=payload, capture_output=True, text=True, timeout=20, env=env)
    return r.returncode, r.stdout

def inert(rewritten):
    """The rewritten command must execute as exactly its validated argv: no substitution, composition or redirection.

    The program word is replaced by printf and the remaining raw command text (for gh, git and claude
    alike) is handed to /bin/sh unquoted, so any shell syntax in the rewrite would run or alter output.
    """
    first = g.shlex.split(rewritten)
    if not first or " " not in rewritten:
        return False
    rest = rewritten.split(" ", 1)[1]
    with tempfile.TemporaryDirectory() as d:
        r = subprocess.run(["/bin/sh", "-c", "printf '<%s>' " + rest], cwd=d, capture_output=True, text=True, timeout=10)
        expected = "".join("<%s>" % t for t in first[1:])
        if r.stdout != expected or os.listdir(d) or r.returncode != 0:
            return False
    return True

for line in open(cases, encoding="utf-8"):
    if line.startswith("#") or not line.strip(): continue
    want, agent, rest = line.rstrip("\n").split("|", 2)
    extra = {}
    if rest.startswith("@"):
        opt, sep, rest = rest.partition("|")
        if not sep: bad.append("fixture option prefix has no command: %r" % line.rstrip()); continue
        try:
            extra = json.loads(opt[1:])
        except ValueError as exc:
            bad.append("invalid fixture options %r: %s" % (opt, exc)); continue
        if not isinstance(extra, dict) or "command" in extra:
            bad.append("fixture options must be a JSON object without command: %r" % opt); continue
    cmd = rest
    cmd = cmd.replace("\\n", "\n").replace("\\r", "\r").replace("\\0", "\0"); seen[want] += 1
    tool_input = dict(extra); tool_input["command"] = cmd
    payload = {"tool_name": "Bash", "tool_input": tool_input}
    if agent: payload["agent_type"] = agent
    v = g.decide(payload); got = "passthru" if v is None else v[0]
    if got != want: bad.append("%r %r: want %s got %s %s" % (agent, cmd, want, got, v)); continue
    rc, out = run_main(json.dumps(payload))
    if rc != 0: bad.append("main() exited %d for %r" % (rc, cmd)); continue
    res = json.loads(out)["hookSpecificOutput"] if out.strip() else None
    if want == "passthru" and res is not None: bad.append("passthru printed output for %r" % cmd)
    if want == "deny" and (res is None or res["permissionDecision"] != "deny" or "updatedInput" in res): bad.append("main() did not deny (or leaked updatedInput) for %r" % cmd)
    if want == "allow":
        if res is None or res.get("permissionDecision") != "allow" or res.get("hookEventName") != "PreToolUse": bad.append("main() did not allow with the expected hook contract for %r" % cmd); continue
        if cmd.strip(" ") != g.shlex.join(g.shlex.split(cmd)): bad.append("allowed raw command is not canonical: %r" % cmd)
        if not inert(cmd): bad.append("raw allowed command is not shell-inert: %r" % cmd)
        upd = res.get("updatedInput", {})
        new = upd.get("command", "")
        if not new or any(ord(c) < 32 for c in new): bad.append("bad rewrite for %r: %r" % (cmd, new)); continue
        if not inert(new): bad.append("rewritten command is not shell-inert: " + new)
        if new.startswith("git ") and not new.startswith("git -c core.fsmonitor=false -c core.hooksPath=/dev/null -c core.pager=cat "): bad.append("git not hardened: " + new)
        if new.startswith("git ") and g.shlex.split(new)[7] in ("diff", "show", "log") and ("--no-textconv" not in new or "--no-ext-diff" not in new): bad.append("textconv/ext-diff not disabled: " + new)
        if g.shlex.split(new)[0] not in ("gh", "git", "claude"): bad.append("rewrite starts with another program: " + new)
        is_event_listen = g.shlex.split(new)[:3] == ["gh", "event", "listen"]
        want_keys = {"command", "run_in_background"} if is_event_listen else {"command"}
        if set(upd) != want_keys: bad.append("updatedInput keys for %r must be exactly %r, got %r" % (cmd, sorted(want_keys), sorted(upd)))
        if is_event_listen and upd.get("run_in_background") is not True: bad.append("event listen updatedInput must carry run_in_background true: %r" % upd)
        if not is_event_listen and "run_in_background" in upd: bad.append("run_in_background must not be forwarded for non-event-listen command: %r" % cmd)
# hostile free text is allowed only in canonical shlex.join form, and both raw and rewrite are inert
hostile_text = 'x; touch PWNED $(touch PWNED2) `touch PWNED3` > PWNED4'
canonical = g.shlex.join(["gh", "issue", "comment", "1", "-R", "gnovoab/ai-task-board", "--body", hostile_text])
v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": canonical}})
if not v or v[0] != "allow" or not inert(v[1]) or not inert(canonical): bad.append("canonical hostile free text must be allowed, quoted and inert")
noncanonical = 'gh issue comment 1 -R gnovoab/ai-task-board --body "' + hostile_text + '"'
v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": noncanonical}})
if not v or v[0] != "deny": bad.append("non-canonical raw command with shell syntax must be denied")
# canonical equality strips only ASCII spaces; Unicode whitespace is not silently stripped
if g.decide({"tool_name": "Bash", "agent_type": "project-coordinator", "tool_input": {"command": "git status\u00a0"}})[0] != "deny":
    bad.append("unicode whitespace at command edge must be denied")
# --body-file requires an existing regular non-symlink file in the allowed temp root; symlinks, symlinked
# directories and missing paths are denied (the /tmp requirement fails the test, it is not skipped)
if not os.path.isdir("/tmp"):
    bad.append("/tmp is required for --body-file tests")
else:
    with tempfile.TemporaryDirectory(prefix="claude-guardtest-", dir="/tmp") as d:
        real = os.path.join(d, "body.md")
        with open(real, "w") as fh: fh.write("ok")
        link = os.path.join(d, "link.md"); os.symlink("/etc/hosts", link)
        linkdir = os.path.join(d, "dir"); os.symlink("/etc", linkdir)
        missing = os.path.join(d, "missing.md")
        for p, want in ((real, "allow"), (link, "deny"), (os.path.join(linkdir, "hosts"), "deny"),
                        (missing, "deny"), (d, "deny")):
            cmd = "gh issue comment 1 -R gnovoab/ai-task-board --body-file " + p
            v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": cmd}})
            got = "allow" if v and v[0] == "allow" else "deny"
            if got != want: bad.append("--body-file %s: want %s got %s %s" % (p, want, got, v))
# /private/tmp path form (macOS real temp root) is accepted when it exists
if os.path.isdir("/private/tmp"):
    with tempfile.TemporaryDirectory(prefix="claude-guardtest-", dir="/private/tmp") as d:
        real = os.path.join(d, "body.md")
        with open(real, "w") as fh: fh.write("ok")
        cmd = "gh issue comment 1 -R gnovoab/ai-task-board --body-file " + real
        v = g.decide({"tool_name": "Bash", "agent_type": "task-coordinator", "tool_input": {"command": cmd}})
        if not v or v[0] != "allow": bad.append("--body-file /private/tmp path should be allowed: %s" % (v,))
# --- PR A log-only would-be-deny checks (proposal section B; no behaviour change) ----------
def log_probe(payload, log_path):
    if os.path.exists(log_path): os.remove(log_path)
    rc, out = run_main(json.dumps(payload), log_path)
    entries = []
    if os.path.exists(log_path):
        with open(log_path, encoding="utf-8") as fh:
            for line in fh:
                if line.strip(): entries.append(json.loads(line))
    return rc, out, entries

with tempfile.TemporaryDirectory(prefix="claude-bash-guard-logcase-") as d:
    probe_log = os.path.join(d, "would-deny.jsonl")
    # New B1 settings deny patterns: an unlisted/builder role stays passthrough today, logged once.
    b1_cases = [
        ("git push origin +HEAD:main", "b1_git_push_plus_head_main"),
        ("git push origin HEAD:main", "b1_git_push_head_main"),
        ("git push origin refs/heads/main", "b1_git_push_refs_heads_main"),
        ("git push --force-with-lease origin feature/x", "b1_git_push_force_with_lease"),
        ("git push --mirror origin", "b1_git_push_mirror"),
        ("git push --delete origin feature/x", "b1_git_push_delete"),
        ("gh api -X DELETE repos/gnovoab/x", "b1_gh_api_x_delete"),
        ("gh api --method DELETE repos/gnovoab/x", "b1_gh_api_method_delete"),
        ("gh api --method=PUT repos/gnovoab/x", "b1_gh_api_method_eq_put"),
        ("gh api --method=DELETE repos/gnovoab/x", "b1_gh_api_method_eq_delete"),
        ("gh api -XPUT repos/gnovoab/x", "b1_gh_api_xput"),
        ("gh api -XDELETE repos/gnovoab/x", "b1_gh_api_xdelete"),
        ("git -C . push origin feature/x", "b1_git_c_push"),
        ("gh -R gnovoab/x pr merge 5", "b1_gh_r_pr_merge"),
        ("gh api -X PATCH repos/gnovoab/x", "b1_gh_api_x_patch"),
        ("gh api --method PATCH repos/gnovoab/x", "b1_gh_api_method_patch"),
    ]
    for cmd, rule in b1_cases:
        payload = {"tool_name": "Bash", "agent_type": "devops-cicd", "tool_input": {"command": cmd}}
        if g.decide(payload) is not None: bad.append("log-only changed current decide for %r" % cmd)
        rc, out, entries = log_probe(payload, probe_log)
        if rc != 0 or out != "": bad.append("log-only changed passthrough output/exit for %r: rc=%r out=%r" % (cmd, rc, out))
        if len(entries) != 1: bad.append("expected one would-deny entry for %r, got %r" % (cmd, entries)); continue
        e = entries[0]
        if e.get("event") != "would_deny" or e.get("mode") != "log_only" or e.get("agent_type") != "devops-cicd" or e.get("rule") != rule:
            bad.append("wrong would-deny entry for %r: %r" % (cmd, e))
        if not isinstance(e.get("command_summary"), str) or not e["command_summary"]:
            bad.append("missing command summary for %r: %r" % (cmd, e))

    # Role coverage / allowlist proposals (B2): builder, reviewer, design and unknown roles.
    role_cases = [
        ("backend-developer", "gh pr merge 5", "b2_builder_denied_gh_pr_merge"),
        ("backend-developer", "gh api -X POST repos/gnovoab/x/issues", "b2_builder_denied_gh_api_write"),
        ("backend-developer", "gh auth token", "b2_builder_denied_gh_auth_token"),
        ("backend-developer", "git push origin main", "b2_builder_denied_git_push"),
        ("devops-cicd", "gh pr create -R gnovoab/x --title x", None),
        ("architect", "ls", "b2_design_role_bash_denied"),
        ("architect", "git status", None),
        ("architect", "gh pr view 1", None),
        ("code-reviewer", "gh pr view 1", "b2_reviewer_no_bash"),
        ("product-qa", "npm run check", "b2_reviewer_no_bash"),
        ("unknown-role-xyz", "ls", "b2_unlisted_role_default_deny"),
    ]
    for role, cmd, rule in role_cases:
        payload = {"tool_name": "Bash", "agent_type": role, "tool_input": {"command": cmd}}
        if g.decide(payload) is not None: bad.append("log-only changed current decide for %s %r" % (role, cmd))
        rc, out, entries = log_probe(payload, probe_log)
        if rc != 0 or out != "": bad.append("log-only changed passthrough output/exit for %s %r" % (role, cmd))
        if rule is None:
            if entries: bad.append("unexpected would-deny for allowed %s %r: %r" % (role, cmd, entries))
        elif len(entries) != 1 or entries[0].get("rule") != rule or entries[0].get("agent_type") != role:
            bad.append("wrong would-deny for %s %r: want %s got %r" % (role, cmd, rule, entries))

    # Builder allow cases: passthrough today and no would-deny logged under the proposed allowlist.
    builder_ok = [
        "./gradlew check", "npm run check", "docker ps", "git status --short",
        "git diff --stat", "git log --oneline -n 5", "git show HEAD:README.md",
        "git add file.txt", "git commit -m x", "git switch -c feature/x",
        "git push origin feature/x", "git push origin HEAD:feature/x",
        "gh pr create --title x", "gh pr view 1", "gh pr checks 1", "gh pr diff 1",
        "gh run view 1", "gh run list",
        "gh api repos/gnovoab/ai-engineering-playbook/git/refs/tags/v1.0.0",
    ]
    for cmd in builder_ok:
        payload = {"tool_name": "Bash", "agent_type": "backend-developer", "tool_input": {"command": cmd}}
        if g.decide(payload) is not None: bad.append("builder allow case changed decide for %r" % cmd)
        rc, out, entries = log_probe(payload, probe_log)
        if rc != 0 or out != "" or entries:
            bad.append("builder allow %r logged would-deny or changed output: rc=%r out=%r entries=%r" % (cmd, rc, out, entries))

    # Missing agent_type stays unguarded/passthrough; only the global B1 pattern simulation matches.
    for cmd, want_rule in (("git status", None), ("gh pr merge 5", None), ("git push origin HEAD:main", "b1_git_push_head_main")):
        payload = {"tool_name": "Bash", "tool_input": {"command": cmd}}
        if g.decide(payload) is not None: bad.append("missing agent_type changed decide for %r" % cmd)
        rc, out, entries = log_probe(payload, probe_log)
        if rc != 0 or out != "": bad.append("missing agent_type changed output/exit for %r" % cmd)
        if want_rule is None:
            if entries: bad.append("missing agent_type should not log B2 would-deny for %r: %r" % (cmd, entries))
        elif len(entries) != 1 or entries[0].get("rule") != want_rule or entries[0].get("agent_type") is not None:
            bad.append("missing agent_type B1 log wrong for %r: %r" % (cmd, entries))

    # A logging failure must never alter a decision or output (deny, allow, passthrough, would-deny).
    blocker = os.path.join(d, "not-a-dir")
    with open(blocker, "w", encoding="utf-8") as fh: fh.write("x")
    failing_log = os.path.join(blocker, "deny.jsonl")
    unchanged_cases = [
        ("deny", {"tool_name": "Bash", "agent_type": "project-coordinator", "tool_input": {"command": "git push origin main"}}),
        ("allow", {"tool_name": "Bash", "agent_type": "project-coordinator", "tool_input": {"command": "git status -s"}}),
        ("passthru", {"tool_name": "Bash", "agent_type": "backend-developer", "tool_input": {"command": "git push origin HEAD:main"}}),
        ("passthru", {"tool_name": "Bash", "tool_input": {"command": "git status"}}),
    ]
    for label, payload in unchanged_cases:
        rc1, out1 = run_main(json.dumps(payload), probe_log)
        rc2, out2 = run_main(json.dumps(payload), failing_log)
        if (rc1, out1) != (rc2, out2):
            bad.append("logging failure changed %s decision/output: %r/%r vs %r/%r" % (label, rc1, out1, rc2, out2))
        if label == "deny" and '"deny"' not in out2: bad.append("deny lost with failing log")
        if label == "allow" and '"allow"' not in out1: bad.append("allow lost in log-only mode")
        if label == "passthru" and out1 != "": bad.append("passthrough printed output in log-only mode")

    # Secret redaction: flag values, secret tokens and KEY=value assignments are never logged.
    # Fixture values are built at runtime so the committed source has no secret-like literal.
    redaction_values = [
        "".join(["gh", "p_", "demo", "fixture", "payload"]),
        "".join(["demo", "fixture", "payload", "value"]),
        "".join(["s", "k-", "demo", "fixture", "payload"]),
        "".join(["demo", "url", "fixture", "value"]),
    ]
    redaction_cmds = [
        g.shlex.join(["gh", "pr", "comment", "88", "-R", "gnovoab/x", "--body", redaction_values[0]]),
        g.shlex.join(["".join(["TOK", "EN="]) + redaction_values[1], "gh", "pr", "view", "1"]),
        g.shlex.join(["gh", "pr", "view", "1", "--body", redaction_values[2]]),
        g.shlex.join(["gh", "pr", "view", "https://user:" + redaction_values[3] + "@github.com/x"]),
    ]
    for cmd in redaction_cmds:
        payload = {"tool_name": "Bash", "agent_type": "code-reviewer", "tool_input": {"command": cmd}}
        rc, out, entries = log_probe(payload, probe_log)
        raw = ""
        if os.path.exists(probe_log):
            with open(probe_log, encoding="utf-8") as fh: raw = fh.read()
        for s in redaction_values:
            if s in raw: bad.append("secret leaked into would-deny log: %r" % s)
        if len(entries) != 1 or "<redacted>" not in entries[0].get("command_summary", ""):
            bad.append("secret command summary was not redacted: %r" % entries)

    # Documented default local log path is under .claude/logs and overridable for tests.
    saved = os.environ.pop("CLAUDE_BASH_GUARD_DENY_LOG", None)
    try:
        default_log = g._log_path()
        if not default_log.endswith(os.path.join(".claude", "logs", "bash-guard-would-deny.log")):
            bad.append("unexpected default would-deny log path: %r" % default_log)
    finally:
        if saved is not None: os.environ["CLAUDE_BASH_GUARD_DENY_LOG"] = saved

# --- 2026-12-24 narrow project-coordinator `gh event listen` allow -----------------------
event_types = [
    "com.github.pull_request.review.submitted.v1",
    "com.github.pull_request.comment.created.v1",
    "com.github.pull_request.state.changed.v1",
    "com.github.pull_request.head.changed.v1",
    "com.github.pull_request.merge_conflict.v1",
    "com.github.pull_request.check_suite.status.changed.v1",
]
listen_repos = ("gnovoab/ai-engineering-playbook", "gnovoab/online-casino")
if g.EVENT_LISTEN_EVENTS != frozenset(event_types): bad.append("EVENT_LISTEN_EVENTS drifted from the approved list")
if g.EVENT_LISTEN_REPOS != listen_repos: bad.append("EVENT_LISTEN_REPOS drifted from the approved repos")
if g.POLICY["project-coordinator"].get("event_listen") is not True: bad.append("project-coordinator must carry the event_listen policy")
for other in ("task-coordinator", "platform-operator"):
    if g.POLICY[other].get("event_listen"): bad.append("event_listen policy must not extend to " + other)
_MISSING = object()
def listen_cmd(repo="gnovoab/ai-engineering-playbook", pr="123", event=event_types[0], timeout="30m", extra=()):
    return g.shlex.join(["gh", "event", "listen", "--resource", "https://github.com/" + repo + "/pull/" + pr,
                         "--event", event, "--timeout", timeout] + list(extra))
def listen_payload(cmd, role="project-coordinator", run_in_background=True, **extra):
    tool_input = {"command": cmd}
    if run_in_background is not _MISSING:
        tool_input["run_in_background"] = run_in_background
    tool_input.update(extra)
    return {"tool_name": "Bash", "agent_type": role, "tool_input": tool_input}
def listen_verdict(cmd, role="project-coordinator", **kw):
    return g.decide(listen_payload(cmd, role, **kw))
def listen_main(cmd, role="project-coordinator", **kw):
    rc, out = run_main(json.dumps(listen_payload(cmd, role, **kw)))
    if rc != 0: bad.append("main() exited %d for event listen %r" % (rc, cmd)); return None
    if not out.strip(): bad.append("main() printed nothing for event listen %r (rc=%d, kw=%r)" % (cmd, rc, kw)); return None
    try:
        res = json.loads(out).get("hookSpecificOutput")
    except ValueError:
        bad.append("main() printed invalid JSON for event listen %r: %r" % (cmd, out)); return None
    if not isinstance(res, dict): bad.append("main() omitted hookSpecificOutput for event listen %r" % cmd); return None
    return res
for repo in listen_repos:
    for event in event_types:
        cmd = listen_cmd(repo=repo, event=event)
        v = listen_verdict(cmd)
        if not v or v[0] != "allow" or v[1] != cmd: bad.append("event listen should allow each approved event/repo: %r -> %r" % (cmd, v))
        for role in ("task-coordinator", "platform-operator"):
            v = listen_verdict(cmd, role)
            if not v or v[0] != "deny": bad.append("event listen must stay denied for %s: %r" % (role, v))
for t in ("1s", "30m", "120m", "2h", "7200s", "60"):
    cmd = listen_cmd(timeout=t)
    v = listen_verdict(cmd)
    if not v or v[0] != "allow": bad.append("event listen timeout %s should be allowed: %r" % (t, v))
for t in ("0", "0s", "0m", "7201s", "121m", "3h", "-1m", "2h1s", "1h30m", "abc", "1.5h", "99999h"):
    v = listen_verdict(listen_cmd(timeout=t))
    if not v or v[0] != "deny": bad.append("event listen timeout %s should be denied: %r" % (t, v))
for event in ("com.github.issue.comment.created.v1", "com.github.pull_request.review.submitted.v1.evil",
              "com.github.pull_request.review.dismissed.v1", "", "com.github.pull_request.review.submitted.v1,"):
    v = listen_verdict(listen_cmd(event=event))
    if not v or v[0] != "deny": bad.append("event listen event %r should be denied: %r" % (event, v))
for repo, pr in (("gnovoab/ai-task-board", "1"), ("evil/ai-engineering-playbook", "1"),
                 ("gnovoab/ai-engineering-playbook", "0"), ("gnovoab/ai-engineering-playbook", "abc")):
    v = listen_verdict(listen_cmd(repo=repo, pr=pr))
    if not v or v[0] != "deny": bad.append("event listen resource %s#%s should be denied: %r" % (repo, pr, v))

# run_in_background must be literal boolean true and only command + run_in_background is emitted.
valid_cmd = listen_cmd()
for value in (_MISSING, False, "true", "1", 1, 0, None, "", [], {}, 1.0):
    payload = listen_payload(valid_cmd, run_in_background=value)
    v = g.decide(payload)
    if not v or v[0] != "deny": bad.append("event listen run_in_background=%r must be denied by decide: %r" % (value, v))
    res = listen_main(valid_cmd, run_in_background=value)
    if res is None or res.get("permissionDecision") != "deny" or "updatedInput" in res:
        bad.append("event listen run_in_background=%r must be denied by main without updatedInput: %r" % (value, res))
res = listen_main(valid_cmd, run_in_background=True)
if res is None or res.get("permissionDecision") != "allow" or res.get("hookEventName") != "PreToolUse":
    bad.append("event listen run_in_background true must be allowed by main: %r" % (res,))
else:
    upd = res.get("updatedInput")
    if not isinstance(upd, dict) or set(upd) != {"command", "run_in_background"}: bad.append("event listen updatedInput must have only command and run_in_background: %r" % (upd,))
    if upd.get("command") != valid_cmd or upd.get("run_in_background") is not True: bad.append("event listen updatedInput values wrong: %r" % (upd,))
    if not inert(valid_cmd) or not inert(upd["command"]): bad.append("event listen command/rewrite must be shell-inert: %r" % (upd,))
res = listen_main(valid_cmd, run_in_background=True, description="do not echo", timeout=999, extra_field={"x": 1})
if res is None or res.get("permissionDecision") != "allow": bad.append("event listen true with extra tool_input fields must be allowed: %r" % (res,))
elif res.get("updatedInput") != {"command": valid_cmd, "run_in_background": True}:
    bad.append("event listen must not echo extra tool_input fields: %r" % (res.get("updatedInput"),))
for role in ("task-coordinator", "platform-operator"):
    res = listen_main(valid_cmd, role=role, run_in_background=True)
    if res is None or res.get("permissionDecision") != "deny" or "updatedInput" in res:
        bad.append("event listen with run_in_background true must stay denied for %s: %r" % (role, res))
for bad_cmd in (valid_cmd + "; id", valid_cmd + " && id", valid_cmd + " | cat", valid_cmd + " > /tmp/x",
                valid_cmd.replace("--timeout 30m", "--timeout '30m'"), listen_cmd(extra=("--follow",)),
                listen_cmd(event="com.github.issue.comment.created.v1")):
    res = listen_main(bad_cmd, run_in_background=True)
    if res is None or res.get("permissionDecision") != "deny" or "updatedInput" in res:
        bad.append("run_in_background true must not bypass event listen parsing/shell-inert rejection for %r: %r" % (bad_cmd, res))
# Other commands/roles keep prior behavior and never gain run_in_background forwarding.
other_cmd = "gh pr view 88 -R gnovoab/ai-engineering-playbook"
res = listen_main(other_cmd, run_in_background=True)
if res is None or res.get("permissionDecision") != "allow" or res.get("updatedInput") != {"command": other_cmd}:
    bad.append("non-event command must keep command-only updatedInput even with run_in_background true: %r" % (res,))
git_cmd = "git status -s"
res = listen_main(git_cmd, run_in_background=True)
if res is None or res.get("permissionDecision") != "allow" or set(res.get("updatedInput", {})) != {"command"}:
    bad.append("git command must keep command-only updatedInput even with run_in_background true: %r" % (res,))
res = listen_main("gh issue view 216 -R gnovoab/ai-task-board", role="task-coordinator", run_in_background=True)
if res is None or res.get("permissionDecision") != "allow" or set(res.get("updatedInput", {})) != {"command"}:
    bad.append("task-coordinator command behavior changed with run_in_background: %r" % (res,))

if not g.GIT_BRANCH_RO_FLAGS <= g.GIT_FLAGS: bad.append("GIT_BRANCH_RO_FLAGS must be a subset of GIT_FLAGS (no dead flags)")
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
