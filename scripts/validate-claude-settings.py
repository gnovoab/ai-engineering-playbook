#!/usr/bin/env python3
"""Policy check for .claude/settings.json (run by validate-agents.sh). Usage: template generated root."""
import json, sys
tmpl = json.load(open(sys.argv[1])); gen = json.load(open(sys.argv[2])); root = sys.argv[3]
if sys.argv[1] == sys.argv[2]: gen = json.loads(json.dumps(tmpl).replace("__FRAMEWORK_ROOT__", root))  # mutation self-test: derive the generated form in-process
p = tmpl.get("permissions", {}); deny = p.get("deny", []); sb = tmpl.get("sandbox", {}); fs = sb.get("filesystem", {}); bad = []
if set(tmpl) != {"model", "env", "hooks", "permissions", "sandbox"}: bad.append("unexpected top-level keys (a new block needs Security Reviewer approval and a validator change)")
hk = tmpl.get("hooks", {}); ent = (hk.get("PreToolUse") or [{}])[0]; hh = (ent.get("hooks") or [{}])[0]
if set(hk) != {"PreToolUse"} or len(hk.get("PreToolUse", [])) != 1 or len(ent.get("hooks", [])) != 1 or ent.get("matcher") != "Bash": bad.append("hooks must be exactly one PreToolUse entry matching Bash")
if not isinstance(hk.get("PreToolUse"), list) or set(ent) != {"matcher", "hooks"}: bad.append("PreToolUse entry may only hold matcher and hooks")
if hh.get("onFailure") != "block": bad.append("the Bash guard hook must set onFailure block (the default is fail-open)")
R = "__FRAMEWORK_ROOT__"
EXPECTED_HOOK_CMD = ("r='__FRAMEWORK_ROOT__'; case \"$r\" in /*) exec python3 -B -I '__FRAMEWORK_ROOT__/.claude/hooks/bash-guard.py';; "
                      "*) exec python3 -B -I \"${CLAUDE_PROJECT_DIR:?}/.claude/hooks/bash-guard.py\";; esac")
if hh.get("type") != "command" or set(hh) != {"type", "command", "timeout", "onFailure"} or hh.get("command") != EXPECTED_HOOK_CMD:
    bad.append("the hook must be the expected python3 -B -I bash-guard.py invocation (absolute generated root, CLAUDE_PROJECT_DIR fallback, never a relative __FRAMEWORK_ROOT__ path) with only type, command, timeout, onFailure")
if not isinstance(hh.get("timeout"), int) or isinstance(hh.get("timeout"), bool) or not (1 <= hh.get("timeout") <= 30):
    bad.append("the hook timeout must be a bounded positive integer (1-30 seconds)")
EXPECTED_ALLOW = [
    "Bash(gh pr view:*)", "Bash(gh pr list:*)", "Bash(gh pr diff:*)", "Bash(gh pr checks:*)",
    "Bash(gh issue view:*)", "Bash(gh issue list:*)", "Bash(gh run view:*)", "Bash(gh repo view:*)",
]
if set(p) != {"disableBypassPermissionsMode", "deny", "defaultMode", "allow"}: bad.append("permissions may only hold disableBypassPermissionsMode, deny, defaultMode and the reviewed narrow allow rules")
if not isinstance(p.get("deny"), list) or any(not isinstance(x, str) for x in p.get("deny", [])): bad.append("permissions.deny must be an array of strings")
if not isinstance(p.get("allow"), list) or any(not isinstance(x, str) for x in p.get("allow", [])): bad.append("permissions.allow must be an array of strings")
if p.get("defaultMode") != "acceptEdits": bad.append("permissions.defaultMode must be acceptEdits")
if p.get("allow") != EXPECTED_ALLOW: bad.append("permissions.allow must be exactly the reviewed narrow read-only GitHub query rules (no blanket or additional allow rules)")
if tmpl.get("model") != "sonnet": bad.append("model must be sonnet")
if tmpl.get("env") != {"CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH": "1"}: bad.append("env must only cap spawn depth at 1")
if p.get("disableBypassPermissionsMode") != "disable": bad.append("bypass permissions mode must be disabled")
need = ["Agent(general-purpose)", "Agent(Explore)", "Agent(Plan)", "Bash(gh pr merge:*)", "Bash(git push --force:*)", "Bash(git push -f:*)",
        "Bash(git push origin main:*)", "Bash(git push origin +main:*)", "Bash(gh api -X PUT:*)", "Bash(gh api --method PUT:*)"]
for target in (".claude/**", "AGENTS.md", "agents/**"):  # relative (direct root launch) AND absolute (launcher) anchoring
    need += ["Edit(/%s)" % target, "Edit(/%s/%s)" % (R, target)]
for cred in ("~/.ssh/**", "~/.aws/**", "~/.claude.json", "~/.netrc", "~/.git-credentials", "~/.gnupg/**", "~/.docker/config.json",
             "~/.kube/**", "~/.config/gcloud/**", "~/.azure/**", "~/.npmrc", "~/.pypirc", "~/.local/share/opencode/**",
             "**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    need.append("Read(%s)" % cred)
bad += ["missing deny " + n for n in need if n not in deny]
bad += ["Read(~/.config/gh/**) deny breaks gh inside the sandbox (observed); keep it out" for d in deny if "config/gh" in d]
bad += ["Write() rules are not effective; use Edit(): " + d for d in deny if d.startswith("Write(")]
bad += ["single-slash path is anchored at the settings file directory, not the framework root: " + d for d in deny
        if d.startswith("Edit(/") and not d.startswith("Edit(/%s/" % R) and d not in ("Edit(/.claude/**)", "Edit(/AGENTS.md)", "Edit(/agents/**)")]
if not sb.get("enabled"): bad.append("sandbox must be enabled")
if set(sb) != {"enabled", "failIfUnavailable", "allowUnsandboxedCommands", "enableWeakerNetworkIsolation", "network", "filesystem", "autoAllowBashIfSandboxed"}: bad.append("unexpected sandbox keys")
if sb.get("failIfUnavailable") is not True: bad.append("sandbox must fail closed when unavailable (failIfUnavailable: true)")
if sb.get("allowUnsandboxedCommands") is not False: bad.append("unsandboxed retry must be disabled (allowUnsandboxedCommands: false); the default lets a denied write succeed")
if sb.get("enableWeakerNetworkIsolation") is not True: bad.append("macOS TLS needs enableWeakerNetworkIsolation or gh fails inside the sandbox (observed)")
if sb.get("autoAllowBashIfSandboxed") is not True: bad.append("sandbox.autoAllowBashIfSandboxed must be true for routine sandboxed approval without Auto mode")
if sb.get("network") != {"allowedDomains": ["github.com", "api.github.com"]}: bad.append("sandbox network must allow only GitHub hosts")
if set(fs) != {"denyWrite", "denyRead"}: bad.append("sandbox.filesystem may only hold denyWrite and denyRead")
if not isinstance(fs.get("denyWrite"), list) or any(not isinstance(x, str) for x in fs.get("denyWrite", [])): bad.append("filesystem.denyWrite must be an array of strings")
if not isinstance(fs.get("denyRead"), list) or any(not isinstance(x, str) for x in fs.get("denyRead", [])): bad.append("filesystem.denyRead must be an array of strings")
for w in (".claude", "AGENTS.md", "agents", R + "/.claude", R + "/AGENTS.md", R + "/agents"):
    if w not in fs.get("denyWrite", []): bad.append("sandbox denyWrite missing " + w)
for r in ("~/.ssh", "~/.aws", "~/.claude.json", "~/.netrc", "~/.git-credentials", "~/.gnupg", "~/.docker/config.json", "~/.kube", "~/.config/gcloud", "~/.azure", "~/.npmrc", "~/.pypirc", "~/.local/share/opencode", "**/.env", "**/.env.local", "**/*.pem", "**/*.key", "**/credentials.json"):
    if r not in fs.get("denyRead", []): bad.append("sandbox denyRead missing " + r)
if "~/.config/gh" in fs.get("denyRead", []): bad.append("sandbox denyRead must not hide ~/.config/gh (gh would stop working for coordinators)")
text = json.dumps(gen)
if R in text: bad.append("generated settings still contain the placeholder")
rendered = json.loads(json.dumps(tmpl).replace(R, root))
if gen != rendered: bad.append("generated settings differ structurally from expected template rendering")
for must in ("Edit(//%s/.claude/**)" % root.lstrip("/"), "Edit(//%s/AGENTS.md)" % root.lstrip("/"), "Edit(//%s/agents/**)" % root.lstrip("/")):
    if must not in gen["permissions"]["deny"]: bad.append("generated settings missing absolute-anchored " + must)
g_ent = (gen.get("hooks", {}).get("PreToolUse") or [{}])[0]; g_hh = (g_ent.get("hooks") or [{}])[0]
g_cmd = g_hh.get("command", "")
if g_cmd != EXPECTED_HOOK_CMD.replace(R, root): bad.append("generated hook command is not the expected python invocation")
if (root + "/.claude/hooks/bash-guard.py") not in g_cmd: bad.append("generated hook command does not contain the absolute framework hook path")
if g_hh.get("onFailure") != "block": bad.append("generated Bash guard hook must keep onFailure block")
if gen.get("permissions", {}).get("defaultMode") != "acceptEdits" or gen.get("permissions", {}).get("allow") != EXPECTED_ALLOW: bad.append("generated permissions lost defaultMode/allow narrow rules")
if gen.get("sandbox", {}).get("autoAllowBashIfSandboxed") is not True: bad.append("generated sandbox lost autoAllowBashIfSandboxed")
for b in bad: print("  - " + b, file=sys.stderr)
sys.exit(1 if bad else 0)
