#!/usr/bin/env python3
"""Policy check for .claude/settings.json (run by validate-agents.sh). Usage: template generated root."""
import copy
import json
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
        print(f"duplicate JSON key: {exc} in {path}", file=sys.stderr)
        sys.exit(1)
    except (json.JSONDecodeError, UnicodeDecodeError, OSError):
        print(f"invalid JSON in {path}", file=sys.stderr)
        sys.exit(1)


tmpl = load_json(sys.argv[1])
gen = load_json(sys.argv[2])
root = sys.argv[3]
if sys.argv[1] == sys.argv[2]:
    gen = json.loads(json.dumps(tmpl).replace("__FRAMEWORK_ROOT__", root))

p = tmpl.get("permissions", {})
deny = p.get("deny", [])
sb = tmpl.get("sandbox", {})
fs = sb.get("filesystem", {})
bad = []
R = "__FRAMEWORK_ROOT__"
MAIN_GIT_PROTECTED = (
    ".git/config",
    ".git/config.worktree",
    ".git/info/attributes",
    ".git/info/exclude",
    ".git/worktrees/*/config.worktree",
    ".git/index",
    ".git/HEAD",
    ".git/packed-refs",
    ".git/refs/remotes/origin/main",
    ".git/refs/heads/main",
)


def state_cmd(state):
    return (
        "r='__FRAMEWORK_ROOT__'; case \"$r\" in /*) python3 -B -I "
        "'__FRAMEWORK_ROOT__/.claude/hooks/terminal-state.py' " + state +
        " >/dev/null 2>&1;; *) python3 -B -I "
        "\"${CLAUDE_PROJECT_DIR:-/nonexistent}/.claude/hooks/terminal-state.py\" " + state +
        " >/dev/null 2>&1;; esac; exit 0"
    )


EXPECTED_STATUSLINE_CMD = (
    "r='__FRAMEWORK_ROOT__'; case \"$r\" in /*) exec /bin/bash --norc --noprofile "
    "'__FRAMEWORK_ROOT__/.claude/hooks/claude-statusline.sh';; *) exec /bin/bash --norc --noprofile "
    "\"${CLAUDE_PROJECT_DIR:?}/.claude/hooks/claude-statusline.sh\";; esac"
)
EXPECTED_STATUSLINE = {"type": "command", "command": EXPECTED_STATUSLINE_CMD, "refreshInterval": 60}


def worktree_cmd(action):
    # Raw placeholder settings take the no-op branch: create returns no path (fails
    # closed), while another generated hook path can still supply the created path.
    return (
        "r='__FRAMEWORK_ROOT__'; case \"$r\" in /*) exec python3 -B -I "
        "'__FRAMEWORK_ROOT__/.claude/hooks/claude-worktree-hook.py' " + action + " '__FRAMEWORK_ROOT__';; *) exit 0;; esac"
    )


EXPECTED_WORKTREE_HOOKS = {
    "WorktreeCreate": {"hooks": [{"type": "command", "command": worktree_cmd("create"), "timeout": 30, "onFailure": "block"}]},
    "WorktreeRemove": {"hooks": [{"type": "command", "command": worktree_cmd("remove"), "timeout": 30, "onFailure": "block"}]},
}
EXPECTED_STATE_HOOKS = {
    "UserPromptSubmit": {
        "hooks": [{"type": "command", "command": state_cmd("working"), "timeout": 1}]
    },
    "Stop": {
        "hooks": [{"type": "command", "command": state_cmd("done"), "timeout": 1}]
    },
    "PreToolUse_1": {
        "matcher": ".*",
        "hooks": [{"type": "command", "command": state_cmd("working"), "timeout": 1}],
    },
}

if set(tmpl) != {"model", "env", "hooks", "statusLine", "permissions", "sandbox"}:
    bad.append("unexpected top-level keys (a new block needs Security Reviewer approval and a validator change)")

if tmpl.get("statusLine") != EXPECTED_STATUSLINE:
    bad.append("statusLine must equal the exact reviewed object (type, command, refreshInterval 60, nothing else)")

hk = tmpl.get("hooks", {})
if not isinstance(hk, dict):
    bad.append("hooks must be an object")
    hk = {}
if set(hk) != {"PreToolUse", "UserPromptSubmit", "Stop", "WorktreeCreate", "WorktreeRemove"}:
    bad.append("hooks must contain exactly PreToolUse, UserPromptSubmit, Stop, WorktreeCreate and WorktreeRemove; Notification stays only in the operator overlay")
if "Notification" in hk:
    bad.append("Notification must not be in the base settings")
pre = hk.get("PreToolUse")
if not isinstance(pre, list) or len(pre) != 2:
    bad.append("PreToolUse must have exactly two entries (Bash guard first, state hook second)")
    pre = pre if isinstance(pre, list) else []
if len(pre) >= 1:
    ent = pre[0]
    if not isinstance(ent, dict) or set(ent) != {"matcher", "hooks"} or ent.get("matcher") != "Bash":
        bad.append("PreToolUse[0] must be exactly the Bash guard entry with matcher Bash")
    hh_list = ent.get("hooks") if isinstance(ent, dict) else None
    if not isinstance(hh_list, list) or len(hh_list) != 1:
        bad.append("PreToolUse[0] hooks must have exactly one element")
        hh = {}
    else:
        hh = hh_list[0]
    EXPECTED_HOOK_CMD = ("r='__FRAMEWORK_ROOT__'; case \"$r\" in /*) exec python3 -B -I '__FRAMEWORK_ROOT__/.claude/hooks/bash-guard.py';; "
                         "*) exec python3 -B -I \"${CLAUDE_PROJECT_DIR:?}/.claude/hooks/bash-guard.py\";; esac")
    if not isinstance(hh, dict) or hh.get("type") != "command" or set(hh) != {"type", "command", "timeout", "onFailure"} or hh.get("command") != EXPECTED_HOOK_CMD:
        bad.append("the hook must be the expected python3 -B -I bash-guard.py invocation (absolute generated root, CLAUDE_PROJECT_DIR fallback, never a relative __FRAMEWORK_ROOT__ path) with only type, command, timeout, onFailure")
    if not isinstance(hh.get("timeout"), int) or isinstance(hh.get("timeout"), bool) or not (1 <= hh.get("timeout", 0) <= 30):
        bad.append("the hook timeout must be a bounded positive integer (1-30 seconds)")
    if hh.get("onFailure") != "block":
        bad.append("the Bash guard hook must set onFailure block (the default is fail-open)")

if len(pre) >= 2:
    ent = pre[1]
    exp = EXPECTED_STATE_HOOKS["PreToolUse_1"]
    if not isinstance(ent, dict) or set(ent) != {"matcher", "hooks"} or ent.get("matcher") != exp["matcher"]:
        bad.append("PreToolUse[1] must be the state hook entry with matcher .*")
    hlist = ent.get("hooks") if isinstance(ent, dict) else None
    if not isinstance(hlist, list) or len(hlist) != 1:
        bad.append("PreToolUse[1] hooks must have exactly one element")
    elif hlist[0] != exp["hooks"][0]:
        bad.append("PreToolUse[1] state hook must equal the exact silent working wrapper with type, command and timeout 1-5")

for key in ("UserPromptSubmit", "Stop"):
    exp_ent = EXPECTED_STATE_HOOKS[key]
    val = hk.get(key)
    if not isinstance(val, list) or len(val) != 1:
        bad.append(f"{key} must have exactly one hook entry")
    elif val[0] != exp_ent:
        bad.append(f"{key} hook must equal the exact silent wrapper entry (no matcher, no onFailure, timeout 1-5)")
    if isinstance(val, list):
        for ent in val:
            if isinstance(ent, dict) and "hooks" in ent:
                hl = ent.get("hooks")
                if isinstance(hl, list) and len(hl) != 1:
                    bad.append(f"{key} hooks must have exactly one element")

for key, exp_ent in EXPECTED_WORKTREE_HOOKS.items():
    val = hk.get(key)
    if not isinstance(val, list) or len(val) != 1:
        bad.append(f"{key} must have exactly one hook entry")
    elif val[0] != exp_ent:
        bad.append(f"{key} hook must equal the exact reviewed worktree hook entry (command, timeout 30, onFailure block)")

# Protection audit: every settings hook command must execute a script under
# protected .claude/hooks/ (covered by .claude/** Edit and sandbox denies).
def hook_commands(node):
    if isinstance(node, dict):
        if isinstance(node.get("command"), str):
            yield node["command"]
        for value in node.values():
            yield from hook_commands(value)
    elif isinstance(node, list):
        for value in node:
            yield from hook_commands(value)

for command in list(hook_commands(hk)) + list(hook_commands(tmpl.get("statusLine"))):
    if "/.claude/hooks/" not in command or "/scripts/" in command:
        bad.append("every settings hook command must execute a script under protected .claude/hooks/")
        break

EXPECTED_ALLOW = [
    "Bash(gh pr view:*)", "Bash(gh pr list:*)", "Bash(gh pr diff:*)", "Bash(gh pr checks:*)",
    "Bash(gh issue view:*)", "Bash(gh issue list:*)", "Bash(gh run view:*)", "Bash(gh repo view:*)",
]
COLIMA_DENY = [
    "Edit(~/.colima/**)", "Edit(~/.docker-agent/**)", "Read(~/.colima/_lima/_config/**)",
    "Edit(~/.colima-agents-setup/**)", "Edit(~/.colima-agents-empty/**)", "Edit(~/agents-setup/**)",
]
COLIMA_DENYWRITE = ["~/.colima", "~/.docker-agent", "~/.colima-agents-setup", "~/.colima-agents-empty", "~/agents-setup"]
COLIMA_DENYREAD = ["~/.colima/_lima/_config"]


def colima_selected(entries):
    return [e for e in entries if isinstance(e, str) and any(tag in e.lower() for tag in ("colima", "docker-agent", "agents-setup"))]
if set(p) != {"disableBypassPermissionsMode", "deny", "defaultMode", "allow"}:
    bad.append("permissions may only hold disableBypassPermissionsMode, deny, defaultMode and the reviewed narrow allow rules")
if not isinstance(p.get("deny"), list) or any(not isinstance(x, str) for x in p.get("deny", [])):
    bad.append("permissions.deny must be an array of strings")
if not isinstance(p.get("allow"), list) or any(not isinstance(x, str) for x in p.get("allow", [])):
    bad.append("permissions.allow must be an array of strings")
if p.get("defaultMode") != "acceptEdits":
    bad.append("permissions.defaultMode must be acceptEdits")
if p.get("allow") != EXPECTED_ALLOW:
    bad.append("permissions.allow must be exactly the reviewed narrow read-only GitHub query rules (no blanket or additional allow rules)")
if tmpl.get("model") != "sonnet":
    bad.append("model must be sonnet")
if tmpl.get("env") != {"CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH": "1"}:
    bad.append("env must only cap spawn depth at 1")
if p.get("disableBypassPermissionsMode") != "disable":
    bad.append("bypass permissions mode must be disabled")
need = ["Agent(general-purpose)", "Agent(Explore)", "Agent(Plan)", "Bash(gh pr merge:*)", "Bash(git push --force:*)", "Bash(git push -f:*)",
        "Bash(git push origin main:*)", "Bash(git push origin +main:*)", "Bash(gh api -X PUT:*)", "Bash(gh api --method PUT:*)"]
for target in (".claude/**", "AGENTS.md", "agents/**"):
    need += ["Edit(/%s)" % target, "Edit(/%s/%s)" % (R, target)]
    need.append("Edit(/%s-worktrees/*/%s)" % (R, target))
for path in MAIN_GIT_PROTECTED:
    need += ["Edit(/%s)" % path, "Edit(/%s/%s)" % (R, path)]
for cred in ("~/.ssh/**", "~/.aws/**", "~/.claude.json", "~/.netrc", "~/.git-credentials", "~/.gnupg/**", "~/.docker/config.json",
             "~/.kube/**", "~/.config/gcloud/**", "~/.azure/**", "~/.npmrc", "~/.pypirc", "~/.local/share/opencode/**",
             "**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    need.append("Read(%s)" % cred)
for suffix in (".env", ".env.local", "*.pem", "*.key", "credentials.json"):
    need.append("Read(/__FRAMEWORK_ROOT__/**/%s)" % suffix)
for cred in ("**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    need.append("Read(/%s-worktrees/*/%s)" % (R, cred))
bad += ["missing deny " + n for n in need if n not in deny]
bad += ["Read(~/.config/gh/**) deny breaks gh inside the sandbox (observed); keep it out" for d in deny if "config/gh" in d]
bad += ["Write() rules are not effective; use Edit(): " + d for d in deny if d.startswith("Write(")]
bad += ["single-slash path is anchored at the settings file directory, not the framework root: " + d for d in deny
        if d.startswith("Edit(/") and not (d.startswith("Edit(/%s/" % R) or d.startswith("Edit(/%s-worktrees/" % R))
        and d not in (("Edit(/.claude/**)", "Edit(/AGENTS.md)", "Edit(/agents/**)")
                      + tuple("Edit(/%s)" % path for path in MAIN_GIT_PROTECTED))]
if not sb.get("enabled"):
    bad.append("sandbox must be enabled")
if set(sb) != {"enabled", "failIfUnavailable", "allowUnsandboxedCommands", "enableWeakerNetworkIsolation", "network", "filesystem", "autoAllowBashIfSandboxed"}:
    bad.append("unexpected sandbox keys")
if sb.get("failIfUnavailable") is not True:
    bad.append("sandbox must fail closed when unavailable (failIfUnavailable: true)")
if sb.get("allowUnsandboxedCommands") is not False:
    bad.append("unsandboxed retry must be disabled (allowUnsandboxedCommands: false); the default lets a denied write succeed")
if sb.get("enableWeakerNetworkIsolation") is not True:
    bad.append("macOS TLS needs enableWeakerNetworkIsolation or gh fails inside the sandbox (observed)")
if sb.get("autoAllowBashIfSandboxed") is not True:
    bad.append("sandbox.autoAllowBashIfSandboxed must be true for routine sandboxed approval without Auto mode")
net = sb.get("network")
if (not isinstance(net, dict)
        or net != {"allowedDomains": ["github.com", "api.github.com", "registry.npmjs.org", "services.gradle.org"], "allowLocalBinding": True}
        or type(net.get("allowLocalBinding")) is not bool):
    bad.append("sandbox network must be exactly the four proven hosts plus allowLocalBinding: true")
if set(fs) != {"denyWrite", "denyRead"}:
    bad.append("sandbox.filesystem may only hold denyWrite and denyRead")
if not isinstance(fs.get("denyWrite"), list) or any(not isinstance(x, str) for x in fs.get("denyWrite", [])):
    bad.append("filesystem.denyWrite must be an array of strings")
if not isinstance(fs.get("denyRead"), list) or any(not isinstance(x, str) for x in fs.get("denyRead", [])):
    bad.append("filesystem.denyRead must be an array of strings")
for entry in COLIMA_DENY:
    if entry not in deny:
        bad.append("missing Colima/docker-agent permissions.deny entry: " + entry)
for entry in COLIMA_DENYWRITE:
    if entry not in fs.get("denyWrite", []):
        bad.append("missing Colima/docker-agent sandbox.filesystem.denyWrite entry: " + entry)
for entry in COLIMA_DENYREAD:
    if entry not in fs.get("denyRead", []):
        bad.append("missing Colima/docker-agent sandbox.filesystem.denyRead entry: " + entry)
if sorted(colima_selected(deny)) != sorted(COLIMA_DENY):
    bad.append("permissions.deny Colima/docker-agent entries must be exactly the six reviewed entries, each once")
if sorted(colima_selected(fs.get("denyWrite", []))) != sorted(COLIMA_DENYWRITE):
    bad.append("sandbox.filesystem.denyWrite Colima/docker-agent entries must be exactly the five reviewed paths, each once")
if sorted(colima_selected(fs.get("denyRead", []))) != sorted(COLIMA_DENYREAD):
    bad.append("sandbox.filesystem.denyRead Colima/docker-agent entry must be exactly ~/.colima/_lima/_config")
for w in (".claude", "AGENTS.md", "agents", R + "/.claude", R + "/.claude/**", R + "/AGENTS.md", R + "/agents", R + "/agents/**",
          R + "-worktrees/*/.claude", R + "-worktrees/*/.claude/**", R + "-worktrees/*/AGENTS.md",
          R + "-worktrees/*/agents", R + "-worktrees/*/agents/**"):
    if w not in fs.get("denyWrite", []):
        bad.append("sandbox denyWrite missing " + w)
for path in MAIN_GIT_PROTECTED:
    for w in (path, R + "/" + path):
        if w not in fs.get("denyWrite", []):
            bad.append("sandbox denyWrite missing " + w)
for r in ("~/.ssh", "~/.aws", "~/.claude.json", "~/.netrc", "~/.git-credentials", "~/.gnupg", "~/.docker/config.json", "~/.kube", "~/.config/gcloud", "~/.azure", "~/.npmrc", "~/.pypirc", "~/.local/share/opencode", "**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    if r not in fs.get("denyRead", []):
        bad.append("sandbox denyRead missing " + r)
for r in ("**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    w = R + "-worktrees/*/" + r
    if w not in fs.get("denyRead", []):
        bad.append("sandbox denyRead missing " + w)
for suffix in (".env", ".env.local", "*.pem", "*.key", "credentials.json"):
    w = R + "/**/" + suffix
    if w not in fs.get("denyRead", []):
        bad.append("sandbox denyRead missing " + w)
if "~/.config/gh" in fs.get("denyRead", []):
    bad.append("sandbox denyRead must not hide ~/.config/gh (gh would stop working for coordinators)")

text = json.dumps(gen)
if R in text:
    bad.append("generated settings still contain the placeholder")
rendered = json.loads(json.dumps(tmpl).replace(R, root))
if gen != rendered:
    bad.append("generated settings differ structurally from expected template rendering")
for must in ("Edit(//%s/.claude/**)" % root.lstrip("/"), "Edit(//%s/AGENTS.md)" % root.lstrip("/"), "Edit(//%s/agents/**)" % root.lstrip("/")):
    if must not in gen["permissions"]["deny"]:
        bad.append("generated settings missing absolute-anchored " + must)
for target in (".claude/**", "AGENTS.md", "agents/**"):
    must = "Edit(//%s-worktrees/*/%s)" % (root.lstrip("/"), target)
    if must not in gen["permissions"]["deny"]:
        bad.append("generated settings missing worktree deny " + must)
for cred in ("**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    must = "Read(//%s-worktrees/*/%s)" % (root.lstrip("/"), cred)
    if must not in gen["permissions"]["deny"]:
        bad.append("generated settings missing worktree secret read deny " + must)
for suffix in (".env", ".env.local", "*.pem", "*.key", "credentials.json"):
    must = "Read(//%s/**/%s)" % (root.lstrip("/"), suffix)
    if must not in gen["permissions"]["deny"]:
        bad.append("generated settings missing anchored main-checkout secret read deny " + must)
for must in (root + "-worktrees/*/.claude", root + "-worktrees/*/.claude/**", root + "-worktrees/*/AGENTS.md",
             root + "-worktrees/*/agents", root + "-worktrees/*/agents/**",
             root + "/.claude/**", root + "/agents/**"):
    if must not in gen["sandbox"]["filesystem"]["denyWrite"]:
        bad.append("generated settings missing sandbox denyWrite " + must)
for path in MAIN_GIT_PROTECTED:
    for must in ("Edit(/%s)" % path, "Edit(//%s/%s)" % (root.lstrip("/"), path)):
        if must not in gen["permissions"]["deny"]:
            bad.append("generated settings missing main-git metadata deny " + must)
    for must in (path, root + "/" + path):
        if must not in gen["sandbox"]["filesystem"]["denyWrite"]:
            bad.append("generated settings missing main-git metadata sandbox denyWrite " + must)
for cred in ("**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    must = root + "-worktrees/*/" + cred
    if must not in gen["sandbox"]["filesystem"]["denyRead"]:
        bad.append("generated settings missing worktree sandbox denyRead " + must)
for suffix in (".env", ".env.local", "*.pem", "*.key", "credentials.json"):
    must = root + "/**/" + suffix
    if must not in gen["sandbox"]["filesystem"]["denyRead"]:
        bad.append("generated settings missing anchored main-checkout sandbox denyRead " + must)
g_hooks = gen.get("hooks", {})
g_pre = g_hooks.get("PreToolUse") if isinstance(g_hooks, dict) else []
if not isinstance(g_pre, list) or len(g_pre) != 2:
    bad.append("generated PreToolUse must have exactly two entries")
else:
    g_ent = g_pre[0] if isinstance(g_pre[0], dict) else {}
    g_hh_list = g_ent.get("hooks") if isinstance(g_ent.get("hooks"), list) else [{}]
    g_hh = g_hh_list[0] if g_hh_list else {}
    g_cmd = g_hh.get("command", "") if isinstance(g_hh, dict) else ""
    if g_cmd != EXPECTED_HOOK_CMD.replace(R, root):
        bad.append("generated hook command is not the expected python invocation")
    if (root + "/.claude/hooks/bash-guard.py") not in g_cmd:
        bad.append("generated hook command does not contain the absolute framework hook path")
    if g_hh.get("onFailure") != "block":
        bad.append("generated Bash guard hook must keep onFailure block")
    if g_pre[1] != json.loads(json.dumps(EXPECTED_STATE_HOOKS["PreToolUse_1"]).replace(R, root)):
        bad.append("generated PreToolUse[1] state hook is not the exact expected object")
g_sl = gen.get("statusLine")
if g_sl != json.loads(json.dumps(EXPECTED_STATUSLINE).replace(R, root)):
    bad.append("generated statusLine is not the exact expected object")
if isinstance(g_sl, dict) and (root + "/.claude/hooks/claude-statusline.sh") not in g_sl.get("command", ""):
    bad.append("generated statusLine does not point at the protected claude-statusline.sh path")
for key in ("UserPromptSubmit", "Stop"):
    exp_ent = json.loads(json.dumps(EXPECTED_STATE_HOOKS[key]).replace(R, root))
    if g_hooks.get(key) != [exp_ent]:
        bad.append(f"generated {key} hook is not the exact expected object")
for key in ("WorktreeCreate", "WorktreeRemove"):
    exp_wrapper = json.loads(json.dumps(EXPECTED_WORKTREE_HOOKS[key]).replace(R, root))
    actual = g_hooks.get(key)
    if actual != [exp_wrapper]:
        bad.append(f"generated {key} hook is not the exact expected object")
    g_cmd = ""
    if isinstance(actual, list) and actual and isinstance(actual[0], dict):
        g_list = actual[0].get("hooks")
        if isinstance(g_list, list) and g_list and isinstance(g_list[0], dict):
            candidate = g_list[0].get("command")
            if isinstance(candidate, str):
                g_cmd = candidate
    if (root + "/.claude/hooks/claude-worktree-hook.py") not in g_cmd:
        bad.append(f"generated {key} hook command does not point at the absolute protected worktree helper path")
if gen.get("permissions", {}).get("defaultMode") != "acceptEdits" or gen.get("permissions", {}).get("allow") != EXPECTED_ALLOW:
    bad.append("generated permissions lost defaultMode/allow narrow rules")
if gen.get("sandbox", {}).get("autoAllowBashIfSandboxed") is not True:
    bad.append("generated sandbox lost autoAllowBashIfSandboxed")
for b in bad:
    print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
