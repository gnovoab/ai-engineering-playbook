#!/usr/bin/env python3
"""Validate the machine-wide Claude settings overlay for the running framework folder.

Usage:
  validate-claude-machine-settings.py --template <adapters/claude/machine-settings.json> <framework-root>
  validate-claude-machine-settings.py --installed <machine-settings.json> <framework-root>

The template is merged into ~/.claude/settings.json during owner-run activation. It carries
credential, command and agent denies, fail-closed sandbox and bypass switches, absolute Edit
denies + sandbox denyWrite on the one running folder's control files, and protection of
~/.claude/settings.json itself. The overlay applies to every Claude session on the machine.
Copies outside the running folder stay editable. Project settings in a copy can still override
switches; only managed settings are binding.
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

STATIC_DENY = (
    "Agent(general-purpose)", "Agent(Explore)", "Agent(Plan)",
    "Bash(gh pr merge:*)", "Bash(git push --force:*)", "Bash(git push -f:*)",
    "Bash(git push origin main:*)", "Bash(git push origin +main:*)",
    "Bash(gh api -X PUT:*)", "Bash(gh api --method PUT:*)",
    "Read(~/.ssh/**)", "Read(~/.aws/**)", "Read(~/.claude.json)", "Read(~/.netrc)",
    "Read(~/.git-credentials)", "Read(~/.gnupg/**)", "Read(~/.docker/config.json)",
    "Read(~/.kube/**)", "Read(~/.config/gcloud/**)", "Read(~/.azure/**)",
    "Read(~/.npmrc)", "Read(~/.pypirc)", "Read(~/.local/share/opencode/**)",
    "Read(~/.config/casino-dispatch/**)", "Edit(~/.config/casino-dispatch/**)",
    "Read(**/.env)", "Read(**/.env.local)", "Read(**/*.pem)", "Read(**/*.key)",
    "Read(**/credentials.json)",
    "Edit(~/.colima/**)", "Edit(~/.docker-agent/**)", "Read(~/.colima/_lima/_config/**)",
    "Edit(~/.colima-agents-setup/**)", "Edit(~/.colima-agents-empty/**)", "Edit(~/agents-setup/**)",
    "Edit(~/.local/share/gnovoa/board/**)", "Edit(~/.local/state/gnovoa/terminal-backup/**)",
    "Edit(~/Library/Application Support/iTerm2/DynamicProfiles/**)",
    "Edit(~/.claude/settings.json)",
)
STATIC_DENY_WRITE = (
    "~/.config/casino-dispatch", "~/.colima", "~/.docker-agent", "~/.colima-agents-setup",
    "~/.colima-agents-empty", "~/agents-setup", "~/.local/share/gnovoa/board",
    "~/.local/state/gnovoa/terminal-backup", "~/Library/Application Support/iTerm2/DynamicProfiles",
    "~/.claude/settings.json",
)
STATIC_DENY_READ = (
    "~/.config/casino-dispatch", "~/.colima/_lima/_config", "~/.ssh", "~/.aws", "~/.claude.json",
    "~/.netrc", "~/.git-credentials", "~/.gnupg", "~/.docker/config.json", "~/.kube",
    "~/.config/gcloud", "~/.azure", "~/.npmrc", "~/.pypirc", "~/.local/share/opencode",
    "**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json",
)
SANDBOX_SWITCHES = {
    "enabled": True,
    "failIfUnavailable": True,
    "allowUnsandboxedCommands": False,
}
TEMPLATE_TOP_KEYS = {"permissions", "sandbox"}
TEMPLATE_PERMISSION_KEYS = {"disableBypassPermissionsMode", "deny"}
TEMPLATE_SANDBOX_KEYS = {"enabled", "failIfUnavailable", "allowUnsandboxedCommands", "filesystem"}
TEMPLATE_FILESYSTEM_KEYS = {"denyWrite", "denyRead"}
APPROVED_BASH_ALLOW_RE = re.compile(
    r"^Bash\(gh (?:pr (?:view|list|diff|checks)|issue (?:view|list)|run view|repo view):\*\)$"
)


def absolute_control_denies(root):
    prefix = root.lstrip("/")
    deny = ["Edit(//%s/%s/**)" % (prefix, d) for d in PROTECTED_DIRS]
    deny += ["Edit(//%s/%s)" % (prefix, f) for f in PROTECTED_FILES]
    deny_write = [root + "/" + name for name in CONTROL_NAMES]
    return deny, deny_write


def required(root):
    edit_abs, write_abs = absolute_control_denies(root)
    return list(STATIC_DENY) + edit_abs, list(STATIC_DENY_WRITE) + write_abs, list(STATIC_DENY_READ)


def find_key(value, key, path="$"):
    if isinstance(value, dict):
        for name, item in value.items():
            if name == key:
                yield path + "." + name
            yield from find_key(item, key, path + "." + name)
    elif isinstance(value, list):
        for index, item in enumerate(value):
            yield from find_key(item, key, "%s[%d]" % (path, index))


def relative_control_deny(entry):
    """True for a single-slash control path that anchors outside the running folder."""
    if not isinstance(entry, str):
        return False
    if "__FRAMEWORK_ROOT__" in entry:
        return True
    match = re.fullmatch(r"Edit\(/(?!/)(.*)\)", entry)
    if not match:
        return False
    inner = match.group(1)
    for name in CONTROL_NAMES:
        if inner == name or inner.startswith(name + "/"):
            return True
    return False


def broad_bash_allow(entry):
    if not isinstance(entry, str):
        return True
    if APPROVED_BASH_ALLOW_RE.fullmatch(entry):
        return False
    if entry == "Bash" or not entry.startswith("Bash(") or not entry.endswith(")"):
        return True
    inner = entry[5:-1]
    return not inner or any(ch in inner for ch in "*?[]") or inner.endswith(":*")


def disabled_hooks(doc):
    hooks = doc.get("hooks")
    if "disableAllHooks" in doc and doc["disableAllHooks"] is not False:
        return "disableAllHooks is set"
    if "disableHooks" in doc and doc["disableHooks"] is not False:
        return "disableHooks is set"
    if "hooks" in doc and hooks is not None and not isinstance(hooks, dict):
        return "hooks must be an object when present"
    if isinstance(hooks, dict):
        if any(key in ("disabled", "disable") and value is True for key, value in hooks.items()):
            return "hooks are marked disabled"
        if hooks.get("enabled") is False:
            return "hooks are disabled"
        for event, entries in hooks.items():
            if isinstance(entries, list):
                for entry in entries:
                    if isinstance(entry, dict):
                        if entry.get("disabled") is True or entry.get("disable") is True or entry.get("enabled") is False:
                            return "hook %s is disabled" % event
                        for hook in entry.get("hooks", []) if isinstance(entry.get("hooks"), list) else []:
                            if isinstance(hook, dict) and (
                                hook.get("disabled") is True or hook.get("disable") is True or hook.get("enabled") is False
                            ):
                                return "hook %s is disabled" % event
    return None


def check_template(doc, root, bad):
    if not isinstance(doc, dict) or set(doc) != TEMPLATE_TOP_KEYS:
        bad.append("machine-settings template must contain only permissions and sandbox")
        return
    perms = doc.get("permissions")
    if not isinstance(perms, dict) or set(perms) != TEMPLATE_PERMISSION_KEYS:
        bad.append("template permissions must contain only disableBypassPermissionsMode and deny")
        perms = perms if isinstance(perms, dict) else {}
    sandbox = doc.get("sandbox")
    if not isinstance(sandbox, dict) or set(sandbox) != TEMPLATE_SANDBOX_KEYS:
        bad.append("template sandbox must contain only enabled, failIfUnavailable, allowUnsandboxedCommands and filesystem (no permissive settings)")
        sandbox = sandbox if isinstance(sandbox, dict) else {}
    if perms.get("disableBypassPermissionsMode") != "disable":
        bad.append("permissions.disableBypassPermissionsMode must be disable")
    deny = perms.get("deny")
    if not isinstance(deny, list) or any(not isinstance(x, str) for x in deny):
        bad.append("permissions.deny must be an array of strings")
        deny = []
    for key, value in SANDBOX_SWITCHES.items():
        if sandbox.get(key) != value or type(sandbox.get(key)) is not type(value):
            bad.append("sandbox.%s must be %r" % (key, value))
    fs = sandbox.get("filesystem")
    if not isinstance(fs, dict) or set(fs) != TEMPLATE_FILESYSTEM_KEYS:
        bad.append("template sandbox.filesystem must contain only denyWrite and denyRead")
        fs = fs if isinstance(fs, dict) else {}
    for key in ("denyWrite", "denyRead"):
        if not isinstance(fs.get(key), list) or any(not isinstance(x, str) for x in fs.get(key, [])):
            bad.append("sandbox.filesystem.%s must be an array of strings" % key)
    if isinstance(fs.get("denyWrite"), list) and len(set(fs["denyWrite"])) != len(fs["denyWrite"]):
        bad.append("sandbox.filesystem.denyWrite must not contain duplicate entries")
    if isinstance(fs.get("denyRead"), list) and len(set(fs["denyRead"])) != len(fs["denyRead"]):
        bad.append("sandbox.filesystem.denyRead must not contain duplicate entries")
    raw = json.dumps(doc)
    if "__FRAMEWORK_ROOT__" not in raw:
        bad.append("machine-settings template lost the __FRAMEWORK_ROOT__ placeholder")
    rendered = json.loads(raw.replace("__FRAMEWORK_ROOT__", root))
    req_deny, req_dw, req_dr = required(root)
    got_deny = rendered.get("permissions", {}).get("deny", [])
    got_dw = rendered.get("sandbox", {}).get("filesystem", {}).get("denyWrite", [])
    got_dr = rendered.get("sandbox", {}).get("filesystem", {}).get("denyRead", [])
    for entry in req_deny:
        if entry not in got_deny:
            bad.append("template missing required deny: " + entry)
    for entry in req_dw:
        if entry not in got_dw:
            bad.append("template missing required sandbox denyWrite: " + entry)
    for entry in req_dr:
        if entry not in got_dr:
            bad.append("template missing required sandbox denyRead: " + entry)
    if len(got_deny) != len(req_deny) or sorted(got_deny) != sorted(req_deny):
        bad.append("template permissions.deny must contain exactly the required controls (%d)" % len(req_deny))
    if len(got_dw) != len(req_dw) or sorted(got_dw) != sorted(req_dw):
        bad.append("template sandbox.filesystem.denyWrite must contain exactly the required paths (%d)" % len(req_dw))
    if len(got_dr) != len(req_dr) or sorted(got_dr) != sorted(req_dr):
        bad.append("template sandbox.filesystem.denyRead must contain exactly the required paths (%d)" % len(req_dr))


def check_installed(doc, root, bad):
    if not isinstance(doc, dict):
        bad.append("installed machine settings must be a JSON object")
        return
    for key in ("excludedCommands",):
        for where in find_key(doc, key):
            bad.append("%s must not be present at %s" % (key, where))
    for where in find_key(doc, "additionalDirectories"):
        bad.append("additionalDirectories must not be present at %s" % where)
    hook_problem = disabled_hooks(doc)
    if hook_problem:
        bad.append("disabled hooks are not allowed: " + hook_problem)
    perms = doc.get("permissions")
    if not isinstance(perms, dict):
        bad.append("installed permissions must be an object")
        perms = {}
    if "defaultMode" in perms and perms["defaultMode"] != "acceptEdits":
        bad.append("unreviewed defaultMode is not allowed: %r" % (perms["defaultMode"],))
    if perms.get("disableBypassPermissionsMode") != "disable":
        bad.append("permissions.disableBypassPermissionsMode must be disable")
    deny = perms.get("deny")
    if not isinstance(deny, list) or any(not isinstance(x, str) for x in deny):
        bad.append("installed permissions.deny must be an array of strings")
        deny = []
    allow = perms.get("allow", [])
    if not isinstance(allow, list) or any(not isinstance(x, str) for x in allow):
        bad.append("installed permissions.allow must be an array of strings")
        allow = []
    for entry in allow:
        if broad_bash_allow(entry):
            bad.append("broad Bash allow is not allowed: " + entry)
    sandbox = doc.get("sandbox")
    if not isinstance(sandbox, dict):
        bad.append("installed sandbox must be an object")
        sandbox = {}
    else:
        allowed_sandbox = TEMPLATE_SANDBOX_KEYS
        if set(sandbox) != allowed_sandbox:
            extra = sorted(set(sandbox) - allowed_sandbox)
            missing = sorted(allowed_sandbox - set(sandbox))
            bad.append("installed sandbox keys must be exactly the reviewed deny/fail-closed keys (unknown/unexpected: %s; missing: %s)" % (extra, missing))
        for key, value in SANDBOX_SWITCHES.items():
            if sandbox.get(key) != value or type(sandbox.get(key)) is not type(value):
                bad.append("sandbox.%s must be %r" % (key, value))
    fs = sandbox.get("filesystem")
    if not isinstance(fs, dict):
        bad.append("installed sandbox.filesystem must be an object")
        fs = {}
    else:
        if set(fs) != TEMPLATE_FILESYSTEM_KEYS:
            bad.append("installed sandbox.filesystem keys must be exactly denyWrite and denyRead")
        for key in ("denyWrite", "denyRead"):
            if not isinstance(fs.get(key), list) or any(not isinstance(x, str) for x in fs.get(key, [])):
                bad.append("installed sandbox.filesystem.%s must be an array of strings" % key)
    dw = fs.get("denyWrite", []) if isinstance(fs.get("denyWrite"), list) else []
    dr = fs.get("denyRead", []) if isinstance(fs.get("denyRead"), list) else []
    req_deny, req_dw, req_dr = required(root)
    for entry in req_deny:
        if entry not in deny:
            bad.append("installed machine settings missing required deny: " + entry)
    for entry in req_dw:
        if entry not in dw:
            bad.append("installed machine settings missing required sandbox denyWrite: " + entry)
    for entry in req_dr:
        if entry not in dr:
            bad.append("installed machine settings missing required sandbox denyRead: " + entry)
    for entry in deny:
        if relative_control_deny(entry):
            bad.append("installed machine settings retain a relative/placeholder control deny: " + entry)
    for entry in dw:
        if entry in CONTROL_NAMES or entry.startswith("__FRAMEWORK_ROOT__/") or not (entry.startswith("~/") or entry.startswith("/")):
            bad.append("installed machine settings retain a relative/placeholder control denyWrite: " + entry)


args = sys.argv[1:]
if len(args) != 3 or args[0] not in ("--template", "--installed"):
    print(__doc__, file=sys.stderr)
    sys.exit(2)
mode, path, root = args
if not SAFE_ROOT.fullmatch(root) or root.endswith("/"):
    print("unsafe framework root: expected an absolute path without a trailing slash", file=sys.stderr)
    sys.exit(1)

doc = load_json(path)
bad = []
if mode == "--template":
    check_template(doc, root, bad)
else:
    check_installed(doc, root, bad)

for b in bad:
    print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
