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

    m = copy.deepcopy(template); m["permissions"]["deny"].append("Edit(/agents/**)")
    check("template relative deny", run("--template", write("rel-deny.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(template); m["permissions"]["deny"].append("Read(/.env)")
    check("template extra deny", run("--template", write("extra-deny.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(template); m["extra"] = {}
    check("template extra block", run("--template", write("extra-block.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(template); m["permissions"]["deny"].append("Edit(/__FRAMEWORK_ROOT__/.git/config)")
    check("template placeholder extra", run("--template", write("placeholder.json", m), FRAMEWORK_ROOT), False, bad)

    # Installed mode: preserve unrelated existing user settings and add the rendered overlay.
    rendered = json.loads(json.dumps(template).replace("__FRAMEWORK_ROOT__", FRAMEWORK_ROOT))
    installed = {
        "model": "sonnet",
        "permissions": {"allow": ["Bash(echo hi)"], "deny": ["Read(~/.ssh/**)"] + rendered["permissions"]["deny"]},
        "sandbox": {"enabled": True, "filesystem": {"denyRead": ["~/.ssh"], "denyWrite": ["~/.config/casino-dispatch"] + rendered["sandbox"]["filesystem"]["denyWrite"]}},
        "hooks": {"SessionStart": [{"hooks": [{"type": "command", "command": "true"}]}]},
    }
    check("installed baseline", run("--installed", write("installed.json", installed), FRAMEWORK_ROOT), True, bad)
    m = copy.deepcopy(installed); m["permissions"]["deny"].remove(rendered["permissions"]["deny"][0])
    check("installed missing deny", run("--installed", write("installed-missing-deny.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(installed); m["sandbox"]["filesystem"]["denyWrite"].remove(rendered["sandbox"]["filesystem"]["denyWrite"][0])
    check("installed missing denyWrite", run("--installed", write("installed-missing-dw.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(installed); m["permissions"]["deny"].append("Edit(/agents/**)")
    check("installed relative deny", run("--installed", write("installed-rel-deny.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(installed); m["permissions"]["deny"].append("Edit(/__FRAMEWORK_ROOT__/agents/**)")
    check("installed placeholder deny", run("--installed", write("installed-placeholder.json", m), FRAMEWORK_ROOT), False, bad)
    m = copy.deepcopy(installed); m["sandbox"]["filesystem"]["denyWrite"].append(".claude")
    check("installed relative denyWrite", run("--installed", write("installed-rel-dw.json", m), FRAMEWORK_ROOT), False, bad)
    check("unsafe root", run("--installed", write("installed-root.json", installed), "/Users/example/"), False, bad)

for b in bad:
    print("  - " + b, file=sys.stderr)
print("claude-machine-settings: %d checks, %d failures" % (2 + len(deny) + len(dw) + 11, len(bad)))
sys.exit(1 if bad else 0)
