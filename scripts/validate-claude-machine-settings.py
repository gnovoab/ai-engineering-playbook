#!/usr/bin/env python3
"""Validate the machine-wide Claude settings overlay for the running framework folder.

Usage:
  validate-claude-machine-settings.py --template <adapters/claude/machine-settings.json> <framework-root>
  validate-claude-machine-settings.py --installed <machine-settings.json> <framework-root>

The template is merged into ~/.claude/settings.json during owner-run activation. It carries
credential, command and agent denies, fail-closed sandbox and bypass switches, absolute Edit
denies + sandbox denyWrite on the one running folder's control files, and protection of
~/.claude/settings.json itself. A copy outside the running folder stays editable. Project settings
in a copy can still override switches; only managed settings are binding.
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
    "Agent(general-purpose)",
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
EXPECTED_NETWORK = {
    "allowedDomains": ["github.com", "api.github.com", "registry.npmjs.org", "services.gradle.org"],
    "allowLocalBinding": True,
}
SANDBOX_SWITCHES = {
    "enabled": True,
    "failIfUnavailable": True,
    "allowUnsandboxedCommands": False,
    "enableWeakerNetworkIsolation": True,
    "autoAllowBashIfSandboxed": True,
}
TEMPLATE_TOP_KEYS = {"permissions", "sandbox"}
TEMPLATE_PERMISSION_KEYS = {"disableBypassPermissionsMode", "deny"}
TEMPLATE_SANDBOX_KEYS = {"enabled", "failIfUnavailable", "allowUnsandboxedCommands",
                         "enableWeakerNetworkIsolation", "autoAllowBashIfSandboxed", "network", "filesystem"}
TEMPLATE_FILESYSTEM_KEYS = {"denyWrite", "denyRead"}
TEMPLATE_NETWORK_KEYS = {"allowedDomains", "allowLocalBinding"}


def absolute_control_denies(root):
    prefix = root.lstrip("/")
    deny = ["Edit(//%s/%s/**)" % (prefix, d) for d in PROTECTED_DIRS]
    deny += ["Edit(//%s/%s)" % (prefix, f) for f in PROTECTED_FILES]
    deny_write = [root + "/" + name for name in CONTROL_NAMES]
    return deny, deny_write


def required(root):
    edit_abs, write_abs = absolute_control_denies(root)
    return list(STATIC_DENY) + edit_abs, list(STATIC_DENY_WRITE) + write_abs, list(STATIC_DENY_READ)


def relative_control_deny(entry):
    """True for a single-slash/placeholder control path that anchors outside the running folder."""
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


def check_switches(doc, bad, exact_template):
    perms = doc.get("permissions")
    if not isinstance(perms, dict):
        bad.append("permissions must be an object")
        perms = {}
    if exact_template and set(perms) != TEMPLATE_PERMISSION_KEYS:
        bad.append("template permissions must contain only disableBypassPermissionsMode and deny")
    if perms.get("disableBypassPermissionsMode") != "disable":
        bad.append("permissions.disableBypassPermissionsMode must be disable")
    sandbox = doc.get("sandbox")
    if not isinstance(sandbox, dict):
        bad.append("sandbox must be an object")
        sandbox = {}
    if exact_template and set(sandbox) != TEMPLATE_SANDBOX_KEYS:
        bad.append("template sandbox must contain exactly the reviewed switch/network/filesystem keys")
    for key, value in SANDBOX_SWITCHES.items():
        if sandbox.get(key) != value or type(sandbox.get(key)) is not type(value):
            bad.append("sandbox.%s must be %r" % (key, value))
    net = sandbox.get("network")
    if not isinstance(net, dict) or net != EXPECTED_NETWORK or type(net.get("allowLocalBinding")) is not bool:
        bad.append("sandbox.network must equal the exact four-host allowlist plus allowLocalBinding: true")
    if exact_template and isinstance(net, dict) and set(net) != TEMPLATE_NETWORK_KEYS:
        bad.append("template sandbox.network must contain only allowedDomains and allowLocalBinding")
    fs = sandbox.get("filesystem")
    if not isinstance(fs, dict):
        bad.append("sandbox.filesystem must be an object")
        fs = {}
    if exact_template and set(fs) != TEMPLATE_FILESYSTEM_KEYS:
        bad.append("template sandbox.filesystem must contain only denyWrite and denyRead")
    for key in ("denyWrite", "denyRead"):
        if not isinstance(fs.get(key), list) or any(not isinstance(x, str) for x in fs.get(key, [])):
            bad.append("sandbox.filesystem.%s must be an array of strings" % key)
    for key in ("allowWrite", "allowRead"):
        if key in fs:
            bad.append("sandbox.filesystem.%s must not be present" % key)
    return perms, sandbox, fs


args = sys.argv[1:]
if len(args) != 3 or args[0] not in ("--template", "--installed"):
    print(__doc__, file=sys.stderr)
    sys.exit(2)
mode, path, root = args
if not SAFE_ROOT.fullmatch(root) or root.endswith("/"):
    print("unsafe framework root: expected an absolute path without a trailing slash", file=sys.stderr)
    sys.exit(1)

doc = load_json(path)
req_deny, req_dw, req_dr = required(root)
bad = []

if mode == "--template":
    if not isinstance(doc, dict) or set(doc) != TEMPLATE_TOP_KEYS:
        bad.append("machine-settings template must contain only permissions and sandbox")
        doc = doc if isinstance(doc, dict) else {}
    perms, sandbox, fs = check_switches(doc, bad, True)
    raw = json.dumps(doc)
    if "__FRAMEWORK_ROOT__" not in raw:
        bad.append("machine-settings template lost the __FRAMEWORK_ROOT__ placeholder")
    rendered = json.loads(raw.replace("__FRAMEWORK_ROOT__", root))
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
    if sorted(got_deny) != sorted(req_deny):
        bad.append("template permissions.deny must contain exactly the required controls (%d)" % len(req_deny))
    if sorted(got_dw) != sorted(req_dw):
        bad.append("template sandbox.filesystem.denyWrite must contain exactly the required paths (%d)" % len(req_dw))
    if sorted(got_dr) != sorted(req_dr):
        bad.append("template sandbox.filesystem.denyRead must contain exactly the required paths (%d)" % len(req_dr))
else:
    if not isinstance(doc, dict):
        bad.append("installed machine settings must be a JSON object")
        doc = {}
    perms, sandbox, fs = check_switches(doc, bad, False)
    deny = perms.get("deny", []) if isinstance(perms.get("deny"), list) else []
    if not isinstance(perms.get("deny"), list) or any(not isinstance(x, str) for x in deny):
        bad.append("installed permissions.deny must be an array of strings")
        deny = []
    dw = fs.get("denyWrite", []) if isinstance(fs.get("denyWrite"), list) else []
    dr = fs.get("denyRead", []) if isinstance(fs.get("denyRead"), list) else []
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
        if entry in CONTROL_NAMES or entry.startswith("__FRAMEWORK_ROOT__/"):
            bad.append("installed machine settings retain a relative/placeholder control denyWrite: " + entry)

for b in bad:
    print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
