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


bad = []
checks = 0


def check(label, result, want_ok, must=None):
    global checks
    checks += 1
    ok = result.returncode == 0
    if ok != want_ok:
        bad.append("%s: want %s got rc=%d stderr=%r" % (label, "accept" if want_ok else "reject", result.returncode, result.stderr[:300]))
    elif must and must not in result.stderr:
        bad.append("%s: missing diagnostic %r (stderr=%r)" % (label, must, result.stderr[:300]))


check("template baseline", run("--template", TEMPLATE, FRAMEWORK_ROOT), True)

template = json.load(open(TEMPLATE))
deny = template["permissions"]["deny"]
dw = template["sandbox"]["filesystem"]["denyWrite"]
dr = template["sandbox"]["filesystem"]["denyRead"]

with tempfile.TemporaryDirectory(prefix="claude-machine-settings-test-") as d:
    def write(name, obj):
        path = os.path.join(d, name)
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(obj, fh)
        return path

    for i in range(len(deny)):
        m = copy.deepcopy(template); del m["permissions"]["deny"][i]
        check("template missing deny %d" % i, run("--template", write("m-deny-%d.json" % i, m), FRAMEWORK_ROOT), False, bad)
    for i in range(len(dw)):
        m = copy.deepcopy(template); del m["sandbox"]["filesystem"]["denyWrite"][i]
        check("template missing denyWrite %d" % i, run("--template", write("m-dw-%d.json" % i, m), FRAMEWORK_ROOT), False, bad)
    for i in range(len(dr)):
        m = copy.deepcopy(template); del m["sandbox"]["filesystem"]["denyRead"][i]
        check("template missing denyRead %d" % i, run("--template", write("m-dr-%d.json" % i, m), FRAMEWORK_ROOT), False, bad)

    for label, mutate, reason in (
        ("template relative deny", lambda m: m["permissions"]["deny"].append("Edit(/AGENTS.md)"), "exactly the required"),
        ("template extra deny", lambda m: m["permissions"]["deny"].append("Read(~/.example)"), "exactly the required"),
        ("template extra block", lambda m: m.__setitem__("extra", {}), "only permissions and sandbox"),
        ("template placeholder extra", lambda m: m["permissions"]["deny"].append("Edit(/__FRAMEWORK_ROOT__/AGENTS.md)"), "exactly the required"),
        ("template bypass enabled", lambda m: m["permissions"].__setitem__("disableBypassPermissionsMode", "enable"), "disable"),
        ("template unsandboxed retry", lambda m: m["sandbox"].__setitem__("allowUnsandboxedCommands", True), "allowUnsandboxedCommands"),
        ("template sandbox fails open", lambda m: m["sandbox"].__setitem__("failIfUnavailable", False), "failIfUnavailable"),
        ("template permissive network", lambda m: m["sandbox"].__setitem__("network", {"allowedDomains": ["github.com"], "allowLocalBinding": True}), "permissive settings"),
        ("template permissive weaker isolation", lambda m: m["sandbox"].__setitem__("enableWeakerNetworkIsolation", True), "permissive settings"),
        ("template permissive auto allow", lambda m: m["sandbox"].__setitem__("autoAllowBashIfSandboxed", True), "permissive settings"),
        ("template filesystem allowWrite", lambda m: m["sandbox"]["filesystem"].__setitem__("allowWrite", ["/"]), "denyWrite and denyRead"),
        ("template loses settings protection", lambda m: m["permissions"]["deny"].remove("Edit(~/.claude/settings.json)"), "template missing"),
    ):
        m = copy.deepcopy(template); mutate(m)
        check(label, run("--template", write(label.replace(" ", "-") + ".json", m), FRAMEWORK_ROOT), False, must=reason)

    rendered = json.loads(json.dumps(template).replace("__FRAMEWORK_ROOT__", FRAMEWORK_ROOT))
    installed = {
        "model": "sonnet",
        "permissions": {
            "allow": ["Bash(gh pr view:*)"],
            "defaultMode": "acceptEdits",
            "disableBypassPermissionsMode": rendered["permissions"]["disableBypassPermissionsMode"],
            "deny": ["Read(~/.ssh/**)"] + rendered["permissions"]["deny"],
        },
        "sandbox": copy.deepcopy(rendered["sandbox"]),
        "hooks": {"SessionStart": [{"hooks": [{"type": "command", "command": "true"}]}]},
    }
    check("installed baseline", run("--installed", write("installed.json", installed), FRAMEWORK_ROOT), True)

    negatives = {
        "installed missing deny": lambda m: m["permissions"]["deny"].remove(rendered["permissions"]["deny"][0]),
        "installed missing denyWrite": lambda m: m["sandbox"]["filesystem"]["denyWrite"].remove(rendered["sandbox"]["filesystem"]["denyWrite"][0]),
        "installed missing denyRead": lambda m: m["sandbox"]["filesystem"]["denyRead"].remove(rendered["sandbox"]["filesystem"]["denyRead"][0]),
        "installed relative edit AGENTS": lambda m: m["permissions"]["deny"].append("Edit(/AGENTS.md)"),
        "installed placeholder deny": lambda m: m["permissions"]["deny"].append("Edit(/__FRAMEWORK_ROOT__/agents/**)"),
        "installed relative denyWrite": lambda m: m["sandbox"]["filesystem"]["denyWrite"].append(".claude"),
        "installed unsandboxed retry": lambda m: m["sandbox"].__setitem__("allowUnsandboxedCommands", True),
        "installed bypass enabled": lambda m: m["permissions"].__setitem__("disableBypassPermissionsMode", "enable"),
        "installed allowWrite": lambda m: m["sandbox"]["filesystem"].__setitem__("allowWrite", ["/"]),
        "installed loses settings protect": lambda m: m["permissions"]["deny"].remove("Edit(~/.claude/settings.json)"),
        "installed excludedCommands": lambda m: m["sandbox"].__setitem__("excludedCommands", ["Bash(echo hi)"]),
        "installed nested excludedCommands": lambda m: m["permissions"].__setitem__("excludedCommands", []),
        "installed unknown sandbox key": lambda m: m["sandbox"].__setitem__("mysterySwitch", True),
        "installed permissive network key": lambda m: m["sandbox"].__setitem__("network", {"allowedDomains": ["example.org"]}),
        "installed permissive auto allow key": lambda m: m["sandbox"].__setitem__("autoAllowBashIfSandboxed", True),
        "installed disabled hooks all": lambda m: m.__setitem__("disableAllHooks", True),
        "installed disabled hook entry": lambda m: m["hooks"]["SessionStart"][0]["hooks"][0].__setitem__("disabled", True),
        "installed broad bash allow star": lambda m: m["permissions"]["allow"].append("Bash(*)"),
        "installed broad bash allow wildcard": lambda m: m["permissions"]["allow"].append("Bash(git *)"),
        "installed broad bash allow bare": lambda m: m["permissions"]["allow"].append("Bash"),
        "installed unreviewed defaultMode": lambda m: m["permissions"].__setitem__("defaultMode", "bypassPermissions"),
        "installed unreviewed plan defaultMode": lambda m: m["permissions"].__setitem__("defaultMode", "plan"),
        "installed additionalDirectories": lambda m: m["permissions"].__setitem__("additionalDirectories", ["/tmp"]),
        "installed top-level additionalDirectories": lambda m: m.__setitem__("additionalDirectories", ["/tmp"]),
    }
    for label, mutate in negatives.items():
        m = copy.deepcopy(installed); mutate(m)
        reason = None
        if "excludedCommands" in label:
            reason = "excludedCommands"
        elif "unknown sandbox" in label or "permissive" in label:
            reason = "sandbox keys"
        elif "disabled hook" in label:
            reason = "disabled hooks"
        elif "broad bash" in label:
            reason = "broad Bash allow"
        elif "defaultMode" in label:
            reason = "defaultMode"
        elif "additionalDirectories" in label:
            reason = "additionalDirectories"
        check(label, run("--installed", write(label.replace(" ", "-") + ".json", m), FRAMEWORK_ROOT), False, must=reason)

    check("unsafe root", run("--installed", write("installed-root.json", installed), "/Users/example/"), False)

for b in bad:
    print("  - " + b, file=sys.stderr)
print("claude-machine-settings: %d checks, %d failures" % (checks, len(bad)))
sys.exit(1 if bad else 0)
