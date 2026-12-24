# Proposal: running Claude Code on the OpenCode Go allowance (same-model runtime comparison)

Status: **proposal for owner decision; nothing is configured, installed, called or spent.** Part of the existing runtime portability and independent performance evaluation (gnovoab/ai-task-board#216), not a new programme. Evidence labels: Doc (official documentation read), Inferred (reasoned from documentation, unverified), Unavailable.

## Purpose

Isolate runtime performance from model performance: run Claude Code and OpenCode on the **same Go model** (candidate: DeepSeek V4.1 Flash, the model OpenCode already uses at Level 1) and compare delivery. Native Claude Pro stays a separate operating profile.

## What the documentation says

| Topic | Finding | Label |
| --- | --- | --- |
| Support | OpenCode lists Claude Code as a supported harness for Go. Anthropic states it does not support routing Claude Code to non-Claude models through any gateway, so support rests with OpenCode | Doc |
| Official setup | `npx @opencode/console setup claude-code` signs in through the browser and syncs the workspace's models, policies, MCP servers, skills and instructions into the harness, and updates itself; `--keep-provider` keeps Claude's own sign-in and models | Doc |
| Manual setup | Go base URL `https://opencode.ai/inference/go`; the Anthropic Messages path is `/anthropic/v1/messages`, so the Claude Code base URL is likely `.../go/anthropic`; credential is a Console API key; a personal key is quickest | Doc and Inferred (exact base URL) |
| Sessions and caching | Go recognises Claude Code's native session header; no wrapper needed; Go requires a stable session id for routing and prompt caching | Doc |
| Allowance | Go Plus lists 40 USD per month; one allowance shared by all paid Go models and, by implication, by every harness on the subscription; 5-hour limit is 20% and weekly limit 50% of the monthly allowance (weekly reset Monday 00:00 UTC) | Doc |
| Overage | A **Use balance** toggle on the Go subscription page lets Go fall back to the pay-as-you-go balance instead of blocking; otherwise requests block, and free models stay available | Doc |
| Model list | Not on the page; held in the Console and subject to change | Unavailable here |
| Tool and context compatibility | Not documented for Go. Claude Code documents gateway failure modes: adaptive-thinking 400s (`CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING=1`), experimental-beta field rejections (`CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS=1`), smaller gateway context windows (`CLAUDE_CODE_AUTO_COMPACT_WINDOW`), and model discovery (`CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY=1`) | Doc |

## Safety findings that shape the design

1. **Credential leak hazard.** Setting only `ANTHROPIC_BASE_URL` leaves the saved claude.ai login as the active credential, so the Pro login would be sent to the third-party endpoint. The base URL must never be set without the Go credential variable in the same process.
2. **The official installer is rejected** for this evaluation: it rewrites harness configuration (models, policies, MCP servers, skills, instructions), self-updates, and would overwrite the existing canonical agents, hooks and settings. The manual route is per-process environment only.
3. **Pay-as-you-go exposure.** Fallback to a paid balance is controlled in the Console, not in Claude Code. It must be verified off by the owner before any run.
4. **Assurance and hooks are unaffected**: the Bash guard, deny rules, sandbox, activation interlock, reviewers and merge rules are client-side and stay in force. The model provider changes, so data from the repository goes to OpenCode's inference service and its upstream provider, as it already does for OpenCode sessions.

## Proposed reversible configuration (not implemented)

- A separate profile `opencode-go-via-claude-code` in `adapters/claude/operating-profiles.json`, status UNVERIFIED, paid fallback false, **not selectable** until its verification checklist passes (the profile script already refuses non-active profiles).
- A launcher mode that sets, for that one process only: `ANTHROPIC_BASE_URL` (Go, Anthropic path), `ANTHROPIC_AUTH_TOKEN` read at launch from the owner's chosen store, `ANTHROPIC_DEFAULT_SONNET_MODEL`, `ANTHROPIC_DEFAULT_OPUS_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL` and `CLAUDE_CODE_SUBAGENT_MODEL` set to the same Go model id so specialists do not silently fall back to a Claude model, `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`, and the compatibility flags above only if a documented error requires them. The launcher refuses to start if the credential is absent, so the base URL can never be used alone.
- Nothing is written to `~/.claude`, `~/.config/opencode`, or any shared settings file; no plugin, proxy or service is added; the Pro login remains untouched.
- **Undo:** remove the launcher mode and profile entry, delete the stored key, revoke the Console key.

## Verification checklist (after the owner actions below)

1. `/status` shows the Go base URL and a credential source that is the Go variable, not a claude.ai login.
2. One-token request through the gateway succeeds with the intended model id; the key is never printed.
3. Specialist routing: a subagent run reports the Go model, not a Claude model.
4. Tool use: Read, Grep, Bash (through the guard), and one edit round trip work; failures are recorded with the exact error.
5. Caching and context: cache-read tokens appear on repeat turns; behaviour near the context limit is recorded.
6. Quota attribution: usage appears under the dedicated key in the Console and moves the shared allowance by an observed amount.
7. The same bounded task set is run on OpenCode and Claude Code with the same model; metrics follow `docs/metrics.md` (Verified, Proxy, Unavailable).

## Continuation when native Claude capacity is exhausted

Possible only as a **manual, owner-initiated** switch to a new session under the Go profile, resumed from the durable checkpoint. It is not automatic: Claude Code cannot change provider inside a running session, resuming a native-Claude transcript on another model is unverified, and automatic fallback to any paid route is prohibited. Whether the Go allowance suffices is unknown until the observed attribution in step 6 and depends on how much OpenCode already consumes from the same pool.

## Owner actions required

1. In the Console, confirm **Use balance is off** on the Go subscription page (no pay-as-you-go fallback), and confirm the plan is Go Plus.
2. Create a **separate Console API key** named for Claude Code evaluation runs (for attribution and independent revocation); do not reuse the OpenCode key; never paste it in chat.
3. Choose where the launcher reads it from: your own shell export before launching (nothing stored), or a macOS Keychain item you create with `security add-generic-password` (prompted value). Same-user processes can read a Keychain item; this is the same limit recorded for GitHub authentication.
4. Provide the Go model id for DeepSeek V4.1 Flash as the Console lists it (or approve gateway model discovery), plus any other eligible Go models you want assessed.
5. Approve implementation of the launcher mode and profile entry as a reviewed pull request.

Until then no key is requested or used, and the active profile remains `claude-pro-eval`.
