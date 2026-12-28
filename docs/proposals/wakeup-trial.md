# One-time wake-up trial after GitHub allowance recovery (#228)

Architect design, 2026-12-24. Nothing was scheduled, activated, edited in the repository or posted.

## 1. Verdict

**The trial cannot run today within the approved conditions.** Claude Code has a suitable one-shot feature, but the coordinator has neither the tool nor a way to learn the reset time. Fixing both widens what the coordinator can do, and the approval says "no permission expansion".

**One owner decision unlocks it:** may the coordinator session gain, for this trial only, (a) the three built-in scheduling tools and (b) one fixed, read-only command that reads the GitHub allowance?

- **Yes:** proceed to section 3, then Security verification, then one trial.
- **No:** the trial stops here and manual resume stays. No compliant alternative was found.

A yes needs no new credential, GitHub scope, network host, service or change to the `permissions` settings.

## 2. What was verified

| Fact | Evidence |
| --- | --- |
| Claude Code 2.1.358 has `CronCreate`, `CronList` and `CronDelete`. With `recurring: false`, a job fires once and then deletes itself | Installed binary text; official scheduled-tasks page |
| A job fires only while the session is open and idle, and submits a prompt to that same session | Same |
| `recurring` defaults to **true**, and a session can hold 50 jobs. One-shot is a choice per call, not a limit | Same |
| A `durable` option can save a job to `.claude/scheduled_tasks.json` where available | Binary text |
| Sources conflict on restart: the tool text says jobs end when Claude exits; the web page says `--resume` restores unexpired ones | Both; must be probed |
| The coordinator's tools are `Agent, Read, Grep, Glob, Bash`. `validate-agents.sh` fails on any other list | `.claude/agents/project-coordinator.md`; `scripts/validate-agents.sh` |
| The guard denies the coordinator `gh api rate_limit`, `date`, `sleep` and `python3` | Guard run locally with sample input |
| Reading the allowance does not use the REST allowance | GitHub documentation |
| Claude approval covers supervised use, with the owner reachable. Unattended use needs Option B | `docs/runtime-evaluation/claude-activation-path.md` |

**Not verified:** actual firing, whether a permission prompt appears, and `--resume` behaviour. All need a live probe.

### Mechanisms rejected

| Mechanism | Reason |
| --- | --- |
| `ScheduleWakeup` | Built for self-paced `/loop`, which re-arms itself; not a one-shot facility |
| Background wait, `sleep`, `Monitor` | Refused by the guard or not granted |
| Timer, clock or allowance read through a subagent | A route around the coordinator's guard |
| Cloud or Desktop schedules, `launchd`, cron | Persistent, or run outside the intended session |

**Hazard:** the binary contains a rate-limit hint telling Claude to sleep until reset or use `ScheduleWakeup`. The coordinator must not follow it.

## 3. Minimal change, if the owner says yes

One temporary PR, reverted after the trial.

| File | Change |
| --- | --- |
| `.claude/agents/project-coordinator.md` | Append `CronCreate, CronList, CronDelete` to `tools` |
| `scripts/validate-agents.sh` | Same addition to the pinned coordinator list |
| `.claude/hooks/bash-guard.py` | One exact command in the coordinator's `exact` list (below) |
| `scripts/test-bash-guard.py` | That command is allowed; any variation is denied |

The command returns the remaining points and the reset time plus two minutes, already in local cron form, so no clock is needed. The query was run successfully today from the architect session:

```
gh api rate_limit --jq '.resources.graphql|"\(.remaining) \(.reset+120|strflocaltime("%M %H %d %m"))"'
```

**Optional hard limit.** Without it, "one-shot, once only" depends on the coordinator following its instructions. A `PreToolUse` check on `CronCreate` could refuse recurring, durable, second or altered jobs. It also touches `.claude/settings.json`, `scripts/validate-claude-settings.py` and the launcher checks. **Security decides whether the trial needs it.** I recommend it if "fail closed" must be enforced rather than supervised.

**Who does what**

- **Author:** OpenCode FRAMEWORK, as Claude cannot edit `.claude/**`. It must first accept the work on #228.
- **Review:** Code Reviewer and Security Reviewer on the same SHA; Principal Developer if the Code Reviewer escalates. The owner merges.
- **Order:** after PR 153, which also changes `validate-agents.sh`. `bash-guard.py` has uncommitted edits in the main checkout; its lane must settle those first.

## 4. Preconditions

1. Owner decision recorded on #228, and the PR merged.
2. Security has verified the merged SHA and the probe results (section 6).
3. The session is started from that SHA with `scripts/claude-operator.sh FRAMEWORK`. Sessions already open are assumed not to gain the tools.
4. It is the only open FRAMEWORK session, with its session ID recorded. No copy is forked or resumed elsewhere.
5. The terminal is open, the Mac is awake, and the owner is reachable.
6. One named work item, already authorised and owned by this session, is blocked **only** by the GraphQL allowance. Nothing else is eligible.
7. `CronList` is empty.

Use a natural exhaustion. Do not burn the allowance to create one.

## 5. Procedure

**Arm**

1. On a rate-limit error, stop GitHub calls. Record in the session: trial ID, session ID, item, last completed step, next step and expected PR head SHA. Mark it pending, not authoritative.
2. Run the allowance command once. Continue only if remaining is 0 and the reset is within 62 minutes.
3. Create one job: `recurring: false`, not durable, with minute, hour, day and month pinned. If the minute is 00 or 30, add one, because those can fire early.
4. Run `CronList`. It must show exactly one job with the expected time and prompt. End the turn.

**Prompt**

> TRIAL-228-W1, single wake-up. Do not schedule anything. Run the section 5 wake checks. If any check fails, report it and stop.

**On waking, in order**

1. The trial ID is armed in this conversation and not yet marked fired. Mark it fired.
2. `CronList` is empty. If not, delete what remains and stop.
3. Run the allowance command once. Stop if the allowance has not recovered.
4. Re-read the item, its claim and the PR head from GitHub. Stop if the owner, state or SHA changed, or the pending step is already done.
5. Do the one pending step through the normal role and gates. Verify it, record the outcome and end the turn.

**Any failed check, error, permission prompt or missing data means stop, with no retry and no re-arming.** Manual resume applies.

**Duplicate protection:** the trial ID, the single open session and the GitHub re-read before any write. Before a comment, search for its trial ID. This lowers the risk but is not a lock; a second session opened by hand could still act.

**Abort**

- Ask the session to cancel the job, or close the terminal.
- If the session closes or restarts while armed, the trial is over. After any `--resume`, run `CronList` first and delete any job.
- If the owner sends a message before the job fires, cancel it and record "owner intervened".
- For a full stop, start with `CLAUDE_CODE_DISABLE_CRON=1`, or revert the PR.

## 6. Tests before activation

Security, or QA with Security reading the results, runs these in a throwaway session that has no pending work.

| Test | Pass |
| --- | --- |
| Validators and guard tests on the PR SHA | Pass; every variation of the allowance command denied |
| Harmless one-shot, "reply PROBE" | Fires once in the same session; `CronList` then empty |
| Busy at fire time | Waits for the turn to end, then fires once |
| Exit and `--resume` while armed | Behaviour recorded; the abort rule removes any job |
| After firing, attempt a guarded command | Still denied, as before |
| Wake checks with simulated input: still exhausted, changed SHA, changed owner, step already done | Stops each time, with no write |
| `.claude/scheduled_tasks.json` | Not created |

The first live probe is itself an activation of the scheduler, so it needs the owner decision and Security agreement first.

## 7. Evidence to record on #228

Task Coordinator records: merged SHA, Security verdict, session ID, trial ID, and the times of exhaustion, arming, reset, firing and first useful action. Also the `CronList` output before and after, wake-check results, writes made and any owner messages.

| #228 criterion | Trial measure |
| --- | --- |
| Resumes without the owner, target 10 minutes | Minutes from reset to first useful action |
| No duplicate execution or lost ownership | One firing, one write, claim unchanged |
| Requests to approve already-authorised work: 0 | Permission prompts between exhaustion and completion |
| Owner intervention eliminated | **Yes** only with zero owner actions from exhaustion to completed step. Otherwise **No**, naming the action |

Setup (decision, merge, starting the session) is reported separately. One success shows that this path works once. It does not show reliability, closed-terminal recovery or unattended operation. The criterion "session killed mid-task" is **not** covered.

**Afterwards:** revert the PR whatever the result. Any further use needs a new decision.

## 8. Is it worth doing?

The benefit is narrow: it saves one owner message, only when the terminal is open and nothing else is eligible. The cost is a protected-file PR, reviews, probes and a revert. Lowering GitHub use may remove the need, so I would not put this ahead of the snapshot measurement.
