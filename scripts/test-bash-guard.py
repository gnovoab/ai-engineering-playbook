#!/usr/bin/env python3
"""Behavioural tests for .claude/hooks/bash-guard.py. Usage: test-bash-guard.py <guard> <cases>.

Checks every fixture verdict through decide() AND through main() (the JSON contract), proves that an
allowed rewrite is shell-inert by running it with the program replaced by printf in a throwaway
directory, and fails closed on malformed input.
"""
import contextlib, hashlib, importlib.util, io, json, os, subprocess, sys, tempfile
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
    if want == "deny" and (res is None or res["permissionDecision"] != "deny" or "updatedInput" in res): bad.append("main() did not deny (or leaked updatedInput) for %r" % cmd)
    if want == "allow":
        if res is None or res.get("permissionDecision") != "allow" or res.get("hookEventName") != "PreToolUse": bad.append("main() did not allow with the expected hook contract for %r" % cmd); continue
        if cmd.strip(" ") != g.shlex.join(g.shlex.split(cmd)): bad.append("allowed raw command is not canonical: %r" % cmd)
        if not inert(cmd): bad.append("raw allowed command is not shell-inert: %r" % cmd)
        new = res.get("updatedInput", {}).get("command", "")
        if not new or any(ord(c) < 32 for c in new): bad.append("bad rewrite for %r: %r" % (cmd, new)); continue
        if not inert(new): bad.append("rewritten command is not shell-inert: " + new)
        if new.startswith("git ") and not new.startswith("git -c core.fsmonitor=false -c core.hooksPath=/dev/null -c core.pager=cat "): bad.append("git not hardened: " + new)
        if new.startswith("git ") and g.shlex.split(new)[7] in ("diff", "show", "log") and ("--no-textconv" not in new or "--no-ext-diff" not in new): bad.append("textconv/ext-diff not disabled: " + new)
        if g.shlex.split(new)[0] not in ("gh", "git", "claude"): bad.append("rewrite starts with another program: " + new)
# hostile free text is allowed only in canonical shlex.join form, and both raw and rewrite are inert
hostile_text = 'x; touch PWNED $(touch PWNED2) `touch PWNED3` > PWNED4'
canonical = g.shlex.join(["gh", "pr", "list", "-R", "gnovoab/ai-engineering-playbook", "--search", hostile_text])
v = g.decide({"tool_name": "Bash", "agent_type": "platform-operator", "tool_input": {"command": canonical}})
if not v or v[0] != "allow" or not inert(v[1]) or not inert(canonical): bad.append("canonical hostile free text must be allowed, quoted and inert")
noncanonical = 'gh pr list -R gnovoab/ai-engineering-playbook --search "' + hostile_text + '"'
v = g.decide({"tool_name": "Bash", "agent_type": "platform-operator", "tool_input": {"command": noncanonical}})
if not v or v[0] != "deny": bad.append("non-canonical raw command with shell syntax must be denied")
# Safeguarded delivery-lead must refuse all Bash commands, including formerly allowed coordinator forms.
for cmd in ("git status", "gh pr view 1", "gh issue comment 1 -R gnovoab/ai-task-board --body x", "gh pr comment 1 -R gnovoab/ai-engineering-playbook --body x"):
    v = g.decide({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": cmd}})
    if not v or v[0] != "deny": bad.append("delivery-lead Bash refusal failed (allowed): %r -> %r" % (cmd, v))
# canonical equality strips only ASCII spaces; Unicode whitespace is not silently stripped
if g.decide({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": "git status\u00a0"}})[0] != "deny":
    bad.append("unicode whitespace at command edge must be denied")
# --body-file path validation helper requires an existing regular non-symlink file in the allowed temp root;
# symlinks, symlinked directories and missing paths are denied. (No current safeguarded role has write tools.)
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
            got = "allow" if g._value_ok("path", p) else "deny"
            if got != want: bad.append("--body-file %s: want %s got %s" % (p, want, got))
        for p in (real, link, os.path.join(linkdir, "hosts"), missing, d):
            cmd = "gh issue comment 1 -R gnovoab/ai-task-board --body-file " + p
            v = g.decide({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": cmd}})
            if not v or v[0] != "deny": bad.append("delivery-lead --body-file must be denied: %s %r" % (p, v))
# /private/tmp path form (macOS real temp root) is accepted when it exists
if os.path.isdir("/private/tmp"):
    with tempfile.TemporaryDirectory(prefix="claude-guardtest-", dir="/private/tmp") as d:
        real = os.path.join(d, "body.md")
        with open(real, "w") as fh: fh.write("ok")
        if not g._value_ok("path", real): bad.append("--body-file /private/tmp path should be allowed")
        cmd = "gh issue comment 1 -R gnovoab/ai-task-board --body-file " + real
        v = g.decide({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": cmd}})
        if not v or v[0] != "deny": bad.append("--body-file command must stay denied for delivery-lead: %s" % (v,))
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
        ("deny", {"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": "git push origin main"}}),
        ("allow", {"tool_name": "Bash", "agent_type": "platform-operator", "tool_input": {"command": "git status -s"}}),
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

# --- Dispatch gate (ai-task-board#276) ---------------------------------------------------------
# The gate runs before the role check. These tests only ever touch fake files in a temporary
# directory: every module constant that names a real path is patched before the first call.
shipped_callers = g.DISPATCH_CALLERS
if shipped_callers != frozenset():
    bad.append("dispatch capability must be disabled: DISPATCH_CALLERS must be empty, got %r" % sorted(shipped_callers))

# Tracked settings must deny the helper directory to the file tools and to the sandbox.
_dispatch_home = "~/.config/" + g.DISPATCH_MARKERS[1]
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".claude", "settings.json"), encoding="utf-8") as fh:
    _settings = json.load(fh)
for _keys, _want in ((("permissions", "deny"), "Read(%s/**)" % _dispatch_home),
                     (("permissions", "deny"), "Edit(%s/**)" % _dispatch_home),
                     (("sandbox", "filesystem", "denyRead"), _dispatch_home),
                     (("sandbox", "filesystem", "denyWrite"), _dispatch_home)):
    _node = _settings
    for _key in _keys: _node = _node.get(_key, {})
    if _want not in _node: bad.append(".claude/settings.json %s lacks %r" % (".".join(_keys), _want))

def main_in_process(payload):
    """g.main() with the patched constants (a subprocess would load the unpatched module)."""
    saved, out = sys.stdin, io.StringIO()
    sys.stdin = io.StringIO(json.dumps(payload))
    try:
        with contextlib.redirect_stdout(out): g.main()
    finally:
        sys.stdin = saved
    return json.loads(out.getvalue())["hookSpecificOutput"] if out.getvalue().strip() else None

def gate(label, role, command, want):
    payload = {"tool_name": "Bash", "tool_input": {"command": command}}
    if role is not None: payload["agent_type"] = role
    v = g.decide(payload)
    got = "passthru" if v is None else v[0]
    res = main_in_process(payload)
    got_main = "passthru" if res is None else res.get("permissionDecision")
    if got != want or got_main != want:
        bad.append("dispatch %s (%r): want %s, decide %s, main %s %r" % (label, role, want, got, got_main, v))
    elif want == "deny" and "updatedInput" in res:
        bad.append("dispatch %s: deny leaked updatedInput" % label)
    elif want == "allow" and (res.get("updatedInput", {}).get("command") != command or v[1] != command or not inert(command)):
        bad.append("dispatch %s: allowed rewrite must be the inert canonical command: %r" % (label, v))

_patched = ("DISPATCH_CALLERS", "DISPATCH_DIR", "DISPATCH_HELPER", "DISPATCH_PIN")
_saved = {n: getattr(g, n) for n in _patched}
with tempfile.TemporaryDirectory(prefix="claude-guardtest-dispatch-") as d:
    try:
        root = os.path.join(os.path.realpath(d), g.DISPATCH_MARKERS[1])
        os.makedirs(os.path.join(root, "bin"))
        helper = os.path.join(root, "bin", g.DISPATCH_MARKERS[0])
        pin = os.path.join(root, "helper.sha256")
        body = b"#!/bin/sh\nexit 0\n"
        good_pin = hashlib.sha256(body).hexdigest() + "\n"

        def put(path, data, mode):
            if os.path.lexists(path): os.remove(path)
            with open(path, "wb") as fh: fh.write(data)
            os.chmod(path, mode)

        def reset():
            put(helper, body, 0o500)
            put(pin, good_pin.encode(), 0o400)

        g.DISPATCH_DIR, g.DISPATCH_HELPER, g.DISPATCH_PIN = root, helper, pin
        reset()
        digest = "sha256:" + "a" * 64
        url = "base_url=https://casino-uat-frontend.onrender.com"
        smoke = [helper, "uat-smoke.yml", "main", url, "dry_run=true"]
        journeys = [helper, "uat-journeys.yml", "main", url, "dry_run=false", "backend_digest=" + digest,
                    "frontend_digest=" + digest, "digest_provenance=run 1"]
        ok = g.shlex.join(smoke)
        caller = "devops-cicd"

        # As shipped (callers not patched): the intended caller is refused when the set is empty.
        if not shipped_callers: gate("disabled capability", caller, ok, "deny")

        g.DISPATCH_CALLERS = frozenset({caller})
        gate("valid smoke", caller, ok, "allow")
        gate("valid smoke with probe", caller, g.shlex.join(smoke + ["run_ip_probe=false"]), "allow")
        gate("valid journeys", caller, g.shlex.join(journeys), "allow")

        mentions = (ok, "cat " + helper, "ls " + root, "cat " + pin)
        for role in (None, "", "delivery-lead", "delivery-lead", "platform-operator",
                     "backend-developer", "security-reviewer", "unknown-role-xyz"):
            for command in mentions:
                gate("other role " + command[:12], role, command, "deny")
        # A command that does not mention the helper or its directory is unaffected.
        gate("unrelated, no agent_type", None, "ls", "passthru")
        gate("unrelated, caller", caller, "ls", "passthru")

        for label, command in (
                ("semicolon", ok + "; ls"), ("and", ok + " && ls"), ("pipe", ok + " | cat"),
                ("redirect", ok + " > out"), ("substitution", ok + " $(ls)"), ("env prefix", "X=1 " + ok),
                ("interpreter", "bash " + ok), ("quoted program", "'%s' %s" % (helper, g.shlex.join(smoke[1:]))),
                ("double space", ok.replace(" main ", "  main ")), ("newline", ok + "\nls"),
                ("unterminated quote", ok + " '"), ("too long", ok + " " + "a" * g.MAX_COMMAND),
                ("read helper", "cat " + helper), ("list directory", "ls " + root),
                ("non-canonical path", g.shlex.join([root + "/bin/../bin/" + g.DISPATCH_MARKERS[0]] + smoke[1:]))):
            gate(label, caller, command, "deny")

        for label, argv in (
                ("no arguments", smoke[:1]), ("no inputs", smoke[:3]),
                ("wrong workflow", [helper, "deploy.yml"] + smoke[2:]),
                ("wrong ref", smoke[:2] + ["feature/x"] + smoke[3:]),
                ("unknown input", smoke + ["force_rotate=true"]),
                ("input of other workflow", smoke + ["backend_digest=" + digest]),
                ("input without =", smoke + ["run_ip_probe"]),
                ("bad url", smoke[:3] + ["base_url=https://example.com", "dry_run=true"]),
                ("bad boolean", smoke[:4] + ["dry_run=yes"]),
                ("bad digest", journeys[:5] + ["backend_digest=latest"] + journeys[6:]),
                ("duplicate input", smoke + ["dry_run=false"])):
            gate(label, caller, g.shlex.join(argv), "deny")
        for argv, first_required in ((smoke, 3), (journeys, 3)):
            for i in range(first_required, len(argv)):
                gate("missing " + argv[i].split("=")[0], caller, g.shlex.join(argv[:i] + argv[i + 1:]), "deny")

        def broken(label, mutate):
            reset()
            mutate()
            gate(label, caller, ok, "deny")
            reset()

        def symlink_to_copy(path, data):
            target = os.path.join(d, "target-" + os.path.basename(path))
            put(target, data, 0o400)
            os.remove(path)
            os.symlink(target, path)

        def as_directory(path):
            os.remove(path)
            os.mkdir(path, 0o500)

        broken("symlink helper", lambda: symlink_to_copy(helper, body))
        broken("symlink pin", lambda: symlink_to_copy(pin, good_pin.encode()))
        broken("writable helper", lambda: os.chmod(helper, 0o700))
        broken("group-writable helper", lambda: os.chmod(helper, 0o520))
        broken("writable pin", lambda: os.chmod(pin, 0o600))
        broken("missing helper", lambda: os.remove(helper))
        broken("missing pin", lambda: os.remove(pin))
        broken("pin mismatch", lambda: put(pin, b"0" * 64 + b"\n", 0o400))
        broken("malformed pin", lambda: put(pin, b"not-a-digest\n", 0o400))
        broken("non-ascii pin", lambda: put(pin, b"\xff\n", 0o400))
        broken("changed helper", lambda: put(helper, body + b"# changed\n", 0o500))
        as_directory(helper)
        gate("helper is a directory", caller, ok, "deny")
        os.rmdir(helper)
        reset()
        real_getuid = os.getuid
        os.getuid = lambda: real_getuid() + 1
        try:
            gate("wrong owner", caller, ok, "deny")
        finally:
            os.getuid = real_getuid
        gate("valid again after negatives", caller, ok, "allow")

        # H1 refusal coverage: glob/character-class, variable-expanded (including split-variable),
        # symlink and wrapper-script forms are refused for every role and for no agent_type.
        refusal_roles = (None, "", caller, "delivery-lead", "delivery-lead",
                         "platform-operator", "backend-developer", "security-reviewer", "unknown-role-xyz")
        parent = os.path.dirname(root)
        glob_cmd = g.shlex.join([os.path.join(parent, "casino-dispat?", "bin", "uat-dispatch.s?"),
                                 "uat-smoke.yml", "main", url, "dry_run=true"])
        class_cmd = g.shlex.join([os.path.join(parent, "casino-dispat[h]", "bin", "uat-dispatch.s[h]"),
                                  "uat-smoke.yml", "main", url, "dry_run=true"])
        var_cmd = 'H=%s; "$H/bin/uat-dispatch.sh" uat-smoke.yml main %s dry_run=true' % (root, url)
        with tempfile.TemporaryDirectory(prefix="claude-guardtest-neutral-") as neutral:
            split_cmd = ('p=%s; a=casino-; b=dispatch; c=uat-; d=dispatch.sh; '
                         '"$p/${a}${b}/bin/${c}${d}" uat-smoke.yml main %s dry_run=true' % (neutral, url))
        link = os.path.join(d, "run-helper-link")
        if os.path.lexists(link): os.remove(link)
        os.symlink(helper, link)
        symlink_cmd = g.shlex.join([link, "uat-smoke.yml", "main", url, "dry_run=true"])
        dir_link = os.path.join(d, "helper-dir-link")
        if os.path.lexists(dir_link): os.remove(dir_link)
        os.symlink(root, dir_link)
        dir_link_cmd = g.shlex.join(["ls", dir_link])
        wrapper = os.path.join(d, "wrapper-run.sh")
        with open(wrapper, "w", encoding="utf-8") as fh:
            fh.write("#!/bin/sh\nexec '%s' uat-smoke.yml main %s dry_run=true\n" % (helper, url))
        os.chmod(wrapper, 0o700)
        wrapper_cmd = g.shlex.join([wrapper])
        wrapper_interp_cmd = g.shlex.join(["/bin/sh", wrapper])
        compound_cmd = g.shlex.join(["cd", d]) + " && ./" + os.path.basename(wrapper)
        semicolon_cmd = "true; " + g.shlex.join(["/bin/sh", wrapper])
        env_cmd = g.shlex.join(["env", "-u", "X", "/bin/sh", wrapper])
        env_direct_cmd = g.shlex.join(["env", "-u", "X", wrapper])
        env_chdir_cmd = g.shlex.join(["env", "-C", "/tmp", "/bin/sh", wrapper])
        env_path_cmd = g.shlex.join(["env", "-P", "/tmp", "/bin/sh", wrapper])
        timeout_cmd = g.shlex.join(["timeout", "10", "/bin/sh", wrapper])
        xargs_cmd = g.shlex.join(["xargs", "-n", "1", "/bin/sh", wrapper])
        find_exec_cmd = "find . -exec " + g.shlex.join(["/bin/sh", wrapper]) + " \\;"
        bash_c_cmd = g.shlex.join(["bash", "-c", wrapper])
        bash_c_compound_cmd = g.shlex.join([
            "bash", "-c", g.shlex.join(["cd", d]) + " && ./" + os.path.basename(wrapper)])
        env_split_cmd = g.shlex.join(["env", "-S", "/bin/sh " + g.shlex.join([wrapper])])
        exec_a_cmd = g.shlex.join(["exec", "-a", "job", "/bin/sh", wrapper])
        parse_fail_cmd = "cat " + g.shlex.join([link]) + " # it's"
        refusal_cases = (
            ("glob", glob_cmd), ("glob character-class", class_cmd),
            ("variable", var_cmd), ("variable split construction", split_cmd),
            ("symlink to helper", symlink_cmd), ("symlink to directory", dir_link_cmd),
            ("wrapper script", wrapper_cmd), ("wrapper via interpreter", wrapper_interp_cmd),
            ("compound cd wrapper", compound_cmd), ("semicolon shell wrapper", semicolon_cmd),
            ("env -u shell wrapper", env_cmd), ("env -u direct wrapper", env_direct_cmd),
            ("env -C shell wrapper", env_chdir_cmd), ("env -P shell wrapper", env_path_cmd),
            ("env split-string wrapper", env_split_cmd), ("exec -a wrapper", exec_a_cmd),
            ("timeout wrapper", timeout_cmd), ("xargs wrapper", xargs_cmd),
            ("find -exec wrapper", find_exec_cmd),
            ("bash -c wrapper", bash_c_cmd), ("bash -c compound wrapper", bash_c_compound_cmd),
            ("shlex parse failure symlink", parse_fail_cmd),
        )
        for role in refusal_roles:
            for label, command in refusal_cases:
                gate("refusal " + label, role, command, "deny")

        # False-positive regression coverage (Security Reviewer Medium on PR #162):
        # - ordinary commands under projects/online-casino with $/backtick are not helper-related
        # - non-executed marker-file arguments to git/cat/grep are not read as wrapper scripts
        # - running the guard behavioural test itself is passthrough
        with tempfile.TemporaryDirectory(prefix="claude-guardtest-neutral-") as neutral:
            marker = os.path.join(neutral, "notes.txt")
            with open(marker, "w", encoding="utf-8") as fh:
                fh.write("casino-dispatch uat-dispatch.sh\n")
            os.chmod(marker, 0o600)
            false_positive_cmds = (
                ("gradle check under casino project with status",
                 "cd projects/online-casino && ./gradlew check; echo $?"),
                ("glob under casino project", "ls projects/online-casino/*.md"),
                ("git add glob under casino project", "git add projects/online-casino/src/*.ts"),
                ("find path under casino project", "find . -path '*/online-casino/*'"),
                ("commit message mentioning casino", 'git commit -m "casino: login/wallet fix [#12]"'),
                ("gradle dispatch test with status",
                 "cd projects/online-casino && ./gradlew test --tests DispatchTest; echo $?"),
                ("backtick with casino word", "echo `pwd` projects/online-casino"),
                ("dollar with dispatch word only", "echo dispatch $?"),
                ("single-quoted dollar with casino dispatch", "echo 'casino dispatch $HOME'"),
                ("special parameter with casino dispatch", 'echo "casino dispatch $?"'),
                ("all special parameters with casino dispatch",
                 "cd projects/online-casino && echo $? $# $$ $! $- $@ $* $0 $9 DispatchTest"),
                ("display identifiers are not helper stems", "echo uat-display casino-display"),
                ("git add non-executed marker file", g.shlex.join(["git", "add", marker])),
                ("cat non-executed marker file", g.shlex.join(["cat", marker])),
                ("grep non-executed marker file", g.shlex.join(["grep", "marker", marker])),
                ("run guard test via python3",
                 "python3 scripts/test-bash-guard.py .claude/hooks/bash-guard.py scripts/fixtures/claude-guard/bash-cases.txt"),
                ("run guard test directly",
                 "./scripts/test-bash-guard.py .claude/hooks/bash-guard.py scripts/fixtures/claude-guard/bash-cases.txt"),
            )
            for role in (None, caller, "backend-developer"):
                for label, command in false_positive_cmds:
                    gate("false-positive passthrough " + label, role, command, "passthru")
            for role in refusal_roles:
                for label, command in false_positive_cmds:
                    verdict = g._dispatch_gate(role, command)
                    if verdict is not None:
                        bad.append("dispatch gate false positive for %s (%r): %r" % (label, role, verdict))

        # Low 2: $HOME/${HOME} expansion and >64 glob matches under ~/.config count as helper touches.
        with tempfile.TemporaryDirectory(prefix="claude-guardtest-home-") as fake_home:
            fake_root = os.path.join(fake_home, ".config", g.DISPATCH_MARKERS[1])
            os.makedirs(os.path.join(fake_root, "bin"))
            fake_helper = os.path.join(fake_root, "bin", g.DISPATCH_MARKERS[0])
            with open(fake_helper, "wb") as fh:
                fh.write(b"#!/bin/sh\n")
            many = os.path.join(fake_home, ".config", "many")
            os.makedirs(many)
            for idx in range(70):
                with open(os.path.join(many, "f%02d" % idx), "w", encoding="utf-8") as fh:
                    fh.write("x")
            saved_home = g._HOME
            saved_consts = (g.DISPATCH_DIR, g.DISPATCH_HELPER, g.DISPATCH_PIN)
            try:
                g._HOME = fake_home
                g.DISPATCH_DIR, g.DISPATCH_HELPER = fake_root, fake_helper
                g.DISPATCH_CALLERS = shipped_callers
                for label, command in (
                        ("$HOME glob helper", "$HOME/.config/casino-*/bin/u*"),
                        ("${HOME} glob helper", "${HOME}/.config/casino-*/bin/u*"),
                        ("more than 64 config glob matches", "$HOME/.config/many/*")):
                    for role in (None, caller):
                        gate("home " + label, role, command, "deny")
            finally:
                g._HOME = saved_home
                g.DISPATCH_DIR, g.DISPATCH_HELPER, g.DISPATCH_PIN = saved_consts
                g.DISPATCH_CALLERS = frozenset({caller})

        g.DISPATCH_CALLERS = shipped_callers
        try:
            for role in refusal_roles:
                gate("disabled canonical ok", role, ok, "deny")
                for label, command in refusal_cases:
                    gate("disabled refusal " + label, role, command, "deny")
        finally:
            g.DISPATCH_CALLERS = frozenset({caller})
    finally:
        for _name, _value in _saved.items(): setattr(g, _name, _value)

if not g.GIT_BRANCH_RO_FLAGS <= g.GIT_FLAGS: bad.append("GIT_BRANCH_RO_FLAGS must be a subset of GIT_FLAGS (no dead flags)")
if min(seen.values()) == 0 or sum(seen.values()) < 100: bad.append("fixture too small or lacks a category: %r" % seen)
for raw in ("not json", "[]", json.dumps({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": None}),
            json.dumps({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": 7}}),
            json.dumps({"tool_name": "Bash", "agent_type": "delivery-lead", "tool_input": {"command": "x" * 20000}})):
    rc, out = run_main(raw)
    if '"deny"' not in out: bad.append("main() must fail closed on malformed input: %r" % raw[:40])
rc, out = run_main("{}")
if out.strip(): bad.append("main() must pass through a payload with no tool")
for b in bad: print("  - " + b, file=sys.stderr)
print("bash-guard: %d allow, %d deny, %d passthru cases, %d failures" % (seen["allow"], seen["deny"], seen["passthru"], len(bad)))
sys.exit(1 if bad else 0)
