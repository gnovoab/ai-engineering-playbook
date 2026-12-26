#!/usr/bin/env python3
"""Offline positive/negative tests for the machine-wide Claude settings overlay validator."""
import copy
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VALIDATOR = os.path.join(ROOT, "scripts", "validate-claude-machine-settings.py")
TEMPLATE = os.path.join(ROOT, "adapters", "claude", "machine-settings.json")
FRAMEWORK_ROOT = "/Users/example/ai-engineering-playbook"


def run(mode, path, root):
    return subprocess.run([sys.executable, "-B", "-I", VALIDATOR, mode, path, root],
                          capture_output=True, text=True, timeout=30)


def check(label, result, want_ok, bad, must=None):
    ok = result.returncode == 0
    if ok != want_ok:
        bad.append("%s: want %s got rc=%d stderr=%r" % (label, "accept" if want_ok else "reject", result.returncode, result.stderr[:200]))
    elif must and must not in result.stderr:
        bad.append("%s: missing diagnostic %r (stderr=%r)" % (label, must, result.stderr[:200]))


bad = []
r = run("--template", TEMPLATE, FRAMEWORK_ROOT)
check("template baseline", r, True, bad)

template = json.load(open(TEMPLATE))
deny = template["permissions"]["deny"]
dw = template["sandbox"]["filesystem"]["denyWrite"]
dr = template["sandbox"]["filesystem"]["denyRead"]
checks = 1

with tempfile.TemporaryDirectory(prefix="claude-machine-settings-test-") as d:
    def write(name, obj):
        path = os.path.join(d, name)
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(obj, fh)
        return path

    for i in range(len(deny)):
        m = copy.deepcopy(template); del m["permissions"]["deny"][i]
        check("template missing deny %d" % i, run("--template", write("m-deny-%d.json" % i, m), FRAMEWORK_ROOT), False, bad)
        checks += 1
    for i in range(len(dw)):
        m = copy.deepcopy(template); del m["sandbox"]["filesystem"]["denyWrite"][i]
        check("template missing denyWrite %d" % i, run("--template", write("m-dw-%d.json" % i, m), FRAMEWORK_ROOT), False, bad)
        checks += 1
    for i in range(len(dr)):
        m = copy.deepcopy(template); del m["sandbox"]["filesystem"]["denyRead"][i]
        check("template missing denyRead %d" % i, run("--template", write("m-dr-%d.json" % i, m), FRAMEWORK_ROOT), False, bad)
        checks += 1

    for label, mutate in (
        ("template relative deny", lambda m: m["permissions"]["deny"].append("Edit(/AGENTS.md)")),
        ("template extra deny", lambda m: m["permissions"]["deny"].append("Read(~/.example)")),
        ("template extra block", lambda m: m.__setitem__("extra", {})),
        ("template placeholder extra", lambda m: m["permissions"]["deny"].append("Edit(/__FRAMEWORK_ROOT__/AGENTS.md)")),
        ("template bypass enabled", lambda m: m["permissions"].__setitem__("disableBypassPermissionsMode", "enable")),
        ("template unsandboxed retry", lambda m: m["sandbox"].__setitem__("allowUnsandboxedCommands", True)),
        ("template sandbox fails open", lambda m: m["sandbox"].__setitem__("failIfUnavailable", False)),
        ("template network extra host", lambda m: m["sandbox"]["network"]["allowedDomains"].append("example.org")),
        ("template filesystem allowWrite", lambda m: m["sandbox"]["filesystem"].__setitem__("allowWrite", ["/"])),
        ("template loses settings protection", lambda m: m["permissions"]["deny"].remove("Edit(~/.claude/settings.json)")),
    ):
        m = copy.deepcopy(template); mutate(m)
        check(label, run("--template", write(label.replace(" ", "-") + ".json", m), FRAMEWORK_ROOT), False, bad)
        checks += 1

    rendered = json.loads(json.dumps(template).replace("__FRAMEWORK_ROOT__", FRAMEWORK_ROOT))
    installed = {
        "model": "sonnet",
        "permissions": {"allow": ["Bash(echo hi)"], "disableBypassPermissionsMode": rendered["permissions"]["disableBypassPermissionsMode"], "deny": ["Read(~/.ssh/**)"] + rendered["permissions"]["deny"]},
        "sandbox": copy.deepcopy(rendered["sandbox"]),
        "hooks": {"SessionStart": [{"hooks": [{"type": "command", "command": "true"}]}]},
    }
    check("installed baseline", run("--installed", write("installed.json", installed), FRAMEWORK_ROOT), True, bad)
    checks += 1
    m = copy.deepcopy(installed); m["permissions"]["deny"].remove(rendered["permissions"]["deny"][0])
    check("installed missing deny", run("--installed", write("installed-missing-deny.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["sandbox"]["filesystem"]["denyWrite"].remove(rendered["sandbox"]["filesystem"]["denyWrite"][0])
    check("installed missing denyWrite", run("--installed", write("installed-missing-dw.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["sandbox"]["filesystem"]["denyRead"].remove(rendered["sandbox"]["filesystem"]["denyRead"][0])
    check("installed missing denyRead", run("--installed", write("installed-missing-dr.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["permissions"]["deny"].append("Edit(/AGENTS.md)")
    check("installed relative edit AGENTS", run("--installed", write("installed-rel-edit.json", m), FRAMEWORK_ROOT), False, bad, "relative/placeholder")
    checks += 1
    m = copy.deepcopy(installed); m["permissions"]["deny"].append("Edit(/__FRAMEWORK_ROOT__/agents/**)")
    check("installed placeholder deny", run("--installed", write("installed-placeholder.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["sandbox"]["filesystem"]["denyWrite"].append(".claude")
    check("installed relative denyWrite", run("--installed", write("installed-rel-dw.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["sandbox"]["allowUnsandboxedCommands"] = True
    check("installed unsandboxed retry", run("--installed", write("installed-unsandboxed.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["permissions"]["disableBypassPermissionsMode"] = "enable"
    check("installed bypass enabled", run("--installed", write("installed-bypass.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["sandbox"]["filesystem"]["allowWrite"] = ["/"]
    check("installed allowWrite", run("--installed", write("installed-allowwrite.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["sandbox"]["network"]["allowLocalBinding"] = False
    check("installed local binding off", run("--installed", write("installed-local.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    m = copy.deepcopy(installed); m["permissions"]["deny"].remove("Edit(~/.claude/settings.json)")
    check("installed loses settings protect", run("--installed", write("installed-no-settings-protect.json", m), FRAMEWORK_ROOT), False, bad)
    checks += 1
    check("unsafe root", run("--installed", write("installed-root.json", installed), "/Users/example/"), False, bad)
    checks += 1

for b in bad:
    print("  - " + b, file=sys.stderr)
print("claude-machine-settings: %d checks, %d failures" % (checks, len(bad)))
sys.exit(1 if bad else 0)
