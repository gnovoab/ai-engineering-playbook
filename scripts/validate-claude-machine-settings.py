#!/usr/bin/env python3
"""Validate the machine-wide Claude settings overlay for the running framework folder.

Usage:
  validate-claude-machine-settings.py --template <adapters/claude/machine-settings.json> <framework-root>
  validate-claude-machine-settings.py --installed <machine-settings.json> <framework-root>

The template is merged into ~/.claude/settings.json during owner-run activation.  It anchors
Edit denies and sandbox denyWrite on the one running folder by absolute path; a copy outside
that folder stays editable.  This validator asserts the protected control files (including
.git/hooks and .git/config) and rejects relative control-path rules.
"""
import json
import re
import sys


class DuplicateKeyError(ValueError):
    """A JSON object had a repeated key."""


def reject_dups(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise DuplicateKeyError(key)
        obj[key] = value
    return obj


def load_json(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return json.load(handle, object_pairs_hook=reject_dups)
    except DuplicateKeyError as exc:
        print("duplicate JSON key: %s in %s" % (exc, path), file=sys.stderr)
        sys.exit(1)
    except (json.JSONDecodeError, UnicodeDecodeError, OSError):
        print("invalid JSON in %s" % path, file=sys.stderr)
        sys.exit(1)


SAFE_ROOT = re.compile(r"^/[A-Za-z0-9_./+@: -]+$")
PROTECTED_DIRS = (".claude", ".opencode", "scripts", "adapters", "agents", ".git/hooks")
PROTECTED_FILES = ("AGENTS.md", "opencode.json", ".git/config")
CONTROL_NAMES = (".claude", ".opencode", "scripts", "adapters", "agents", ".git/hooks",
                 "AGENTS.md", "opencode.json", ".git/config")


def required(root):
    prefix = root.lstrip("/")
    deny = []
    for d in PROTECTED_DIRS:
        deny.append("Edit(//%s/%s/**)" % (prefix, d))
    for f in PROTECTED_FILES:
        deny.append("Edit(//%s/%s)" % (prefix, f))
    deny_write = [root + "/" + name for name in CONTROL_NAMES]
    return deny, deny_write


def relative_control_deny(entry):
    """True for a single-slash/placeholder control path that would anchor outside the running folder."""
    if not isinstance(entry, str):
        return False
    if "__FRAMEWORK_ROOT__" in entry:
        return True
    if entry.startswith("Edit(//"):
        return False
    if entry.startswith("Edit(/"):
        tail = entry[len("Edit(/"):]
        return any(tail.startswith(name + "/") or tail == name or tail.startswith(name + ")**")
                   for name in CONTROL_NAMES)
    return False


args = sys.argv[1:]
if len(args) != 3 or args[0] not in ("--template", "--installed"):
    print(__doc__, file=sys.stderr)
    sys.exit(2)
mode, path, root = args
if not SAFE_ROOT.fullmatch(root) or root.endswith("/"):
    print("unsafe framework root: expected an absolute path without a trailing slash", file=sys.stderr)
    sys.exit(1)

doc = load_json(path)
req_deny, req_deny_write = required(root)
bad = []

if mode == "--template":
    if set(doc) != {"permissions", "sandbox"}:
        bad.append("machine-settings template must contain only permissions and sandbox")
    perms = doc.get("permissions")
    if not isinstance(perms, dict) or set(perms) != {"deny"}:
        bad.append("machine-settings template permissions must contain only deny")
        perms = {}
    if not isinstance(perms.get("deny"), list) or any(not isinstance(x, str) for x in perms.get("deny", [])):
        bad.append("machine-settings template permissions.deny must be an array of strings")
        perms = {"deny": []}
    sandbox = doc.get("sandbox")
    if not isinstance(sandbox, dict) or set(sandbox) != {"filesystem"}:
        bad.append("machine-settings template sandbox must contain only filesystem")
        sandbox = {}
    fs = sandbox.get("filesystem")
    if not isinstance(fs, dict) or set(fs) != {"denyWrite"}:
        bad.append("machine-settings template sandbox.filesystem must contain only denyWrite")
        fs = {}
    if not isinstance(fs.get("denyWrite"), list) or any(not isinstance(x, str) for x in fs.get("denyWrite", [])):
        bad.append("machine-settings template sandbox.filesystem.denyWrite must be an array of strings")
        fs = {"denyWrite": []}
    raw = json.dumps(doc)
    if "__FRAMEWORK_ROOT__" not in raw:
        bad.append("machine-settings template lost the __FRAMEWORK_ROOT__ placeholder")
    rendered = json.loads(raw.replace("__FRAMEWORK_ROOT__", root))
    got_deny = rendered.get("permissions", {}).get("deny", [])
    got_deny_write = rendered.get("sandbox", {}).get("filesystem", {}).get("denyWrite", [])
    for entry in req_deny:
        if entry not in got_deny:
            bad.append("template missing absolute Edit deny: " + entry)
    for entry in req_deny_write:
        if entry not in got_deny_write:
            bad.append("template missing absolute sandbox denyWrite: " + entry)
    if sorted(got_deny) != sorted(req_deny):
        bad.append("template permissions.deny must contain exactly the %d protected control-file Edit denies" % len(req_deny))
    if sorted(got_deny_write) != sorted(req_deny_write):
        bad.append("template sandbox.filesystem.denyWrite must contain exactly the %d protected control-file paths" % len(req_deny_write))
else:
    if not isinstance(doc, dict):
        bad.append("installed machine settings must be a JSON object")
        doc = {}
    deny = doc.get("permissions", {}).get("deny", []) if isinstance(doc.get("permissions"), dict) else []
    if not isinstance(deny, list) or any(not isinstance(x, str) for x in deny):
        bad.append("installed permissions.deny must be an array of strings")
        deny = []
    dw = doc.get("sandbox", {}).get("filesystem", {}).get("denyWrite", []) if isinstance(doc.get("sandbox"), dict) and isinstance(doc.get("sandbox").get("filesystem"), dict) else []
    if not isinstance(dw, list) or any(not isinstance(x, str) for x in dw):
        bad.append("installed sandbox.filesystem.denyWrite must be an array of strings")
        dw = []
    for entry in req_deny:
        if entry not in deny:
            bad.append("installed machine settings missing absolute Edit deny: " + entry)
    for entry in req_deny_write:
        if entry not in dw:
            bad.append("installed machine settings missing absolute sandbox denyWrite: " + entry)
    for entry in deny:
        if relative_control_deny(entry):
            bad.append("installed machine settings retain a relative/placeholder control deny: " + entry)
    for entry in dw:
        if any(entry == name or entry == "__FRAMEWORK_ROOT__/" + name for name in CONTROL_NAMES):
            bad.append("installed machine settings retain a relative/placeholder control denyWrite: " + entry)

for b in bad:
    print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
