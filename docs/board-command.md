# Board Command

`scripts/board.py` prints one screen that answers three questions: what can be merged now, what is waiting on the owner, and where each stream stands. It reads open pull requests, board items and CI on `main`, and changes nothing.

This is an owner-run tool: the owner runs it in their own terminal with their own `gh` login. Agents do not run it. Agent board reads still go through `delivery-lead`, as [the human handbook](human/README.md) states.

## How to run

```sh
python3 scripts/board.py                    # 80-column text report
python3 scripts/board.py --stream uat       # one stream, longer lists
python3 scripts/board.py --json             # the same data as JSON (see below)
python3 scripts/board.py --no-color         # plain text
```

Requirements: Python 3 (standard library only) and the GitHub CLI `gh`, already logged in as the owner. The script uses that existing login. It has no token option, never asks `gh` for a token, never reads `gh` configuration files, and writes only to standard output and standard error.

Streams for `--stream`: `uat`, `casino`, `football`, `slots`, `framework`, `medium`, `cv`, `unassigned`.

With `--json`, counted owner rows are under the top-level key `waiting` and parked owner backlog is under the separate top-level key `parked` (with `parked_complete`, false when a board read was partial); parked rows are never in `waiting`.

Exit codes: `0` all sources read in full; `1` PARTIAL (a source failed, was rate-limited, or may be truncated); `2` usage error.

## BOARD window (foreground refresh)

The installed `BOARD` iTerm2 profile in `adapters/claude/iterm2/gnovoa-profiles.template.json` sets `Prevent Opening in a Tab` so it opens in its own window, and runs the durable installed wrapper `~/.local/share/gnovoa/board/board-tab.sh` with `~/.local/share/gnovoa/board/board.py` beside it. `scripts/terminal-setup.sh apply` renders the profile and installs or refreshes both runtime files from the reviewed-blob-checked checkout; after a merged change to `scripts/board.py` or `scripts/board-tab.sh`, run `scripts/terminal-setup.sh apply` again to refresh the installed copy. `scripts/terminal-setup.sh apply --dry-run` reports whether the profile and runtime are current, including a non-executable installed wrapper. `scripts/terminal-setup.sh revert` restores or removes the runtime files together with the previous profile from the backup. The installed wrapper runs `python3 -B -I ~/.local/share/gnovoa/board/board.py`; it does not depend on the repository checkout or worktree paths.

`apply` remains template-authoritative: it replaces the live `0-gnovoa-workstations.json` with the rendered template. If the live file contains out-of-band profiles not represented in the template (for example local CASINO/SLOTS/FOOTBALL profiles), back up and reconcile them first; do not run `apply` verbatim against that live file. `apply`, `backup` and `revert` require the board runtime path components (`~/.local`, `~/.local/share`, `~/.local/share/gnovoa` and `~/.local/share/gnovoa/board`) to be real directories, not symlinks; a symlinked `~/.local` or other runtime path component is refused with a clear error.

`scripts/board-tab.sh` is a small foreground wrapper: it clears the screen and runs `python3 -B -I board.py` beside itself immediately, then once every 900 seconds (15 minutes) while the window stays open. Ctrl-C or closing the window exits it. It starts no background process, daemon, scheduler or timer, keeps no state or cache, and makes no AI/model call; GitHub remains authoritative and the existing read-only `gh` shapes are the only reads. Each frame shows the same view below, including `PARTIAL`, `STALE`, failed-source reasons and `?`/`Unavailable` values. A non-zero exit from one frame (for example `PARTIAL`) does not stop the refresh; the next frame reports fresh status. The 15-minute interval keeps GitHub reads modest; a frame on screen can be up to about 15 minutes old (re-run `python3 scripts/board.py` for a current view), and the wrapper never writes to GitHub. `./scripts/board-tab.sh` can also be run directly from a checkout.

## What the screen shows

```text
MERGE NOW: 1 | WAITING ON YOU: 2 (+1 parked)
CI main: playbook green, casino green
SOURCES: 6/6 ok (gh: board, PRs, CI) | read 2026-12-22T10:15:00Z
================================================================================
MERGE NOW
  [MERGE] playbook #130 +reviewed docs: example change
WAITING ON YOU
  [DECIDE] #323 Example item the owner must act on
  [OWN]    #324 Example item the owner is doing
  [PARKED] #153 Example parked owner backlog (not counted)
STREAMS
  UAT               todo 19, doing 5, blocked 0 | open PRs 1
    casino #114 needs update | changes requested | fix(uat): example
  ...
CI ON MAIN
  playbook  green   root @ 69788d8 2026-12-21T22:09:41Z
```

- **Top line:** the MERGE NOW count, the WAITING ON YOU count (counted rows only) followed by the parked count, for example `WAITING ON YOU: 2 (+1 parked)`, and the latest CI result on `main` per repository. The parked part is left out when there are no parked items and the board read is complete. When the line would be wider than 80 columns, the CI result moves to its own line directly below, as in the example.
- **SOURCES:** how many reads succeeded, the reason for each failed read, and when the data was read (UTC).
- **MERGE NOW:** open pull requests that meet every rule below.
- **WAITING ON YOU:** board items owned by the owner (status Todo, Blocked or In Progress), and pull requests that request the owner's review. Parked owner backlog is listed under it as `[PARKED]` and is not counted.
- **STREAMS:** per stream, open board item counts (Todo, In Progress, Blocked; Done is not counted), compact rows for In Progress and Blocked board items (status, repository#number, title, owner, with Blocked first) when the board read is complete, and its open pull requests, each with repository, state and review marker. If the board read is partial, `board ?` is shown and active rows are omitted rather than shown as complete.
- **CI ON MAIN:** the latest run of each workflow on `main`, taken from the 20 most recent runs on `main` per repository. A workflow that has not run within those 20 runs is not listed. A cancelled run counts as a failure and shows `red`.

Long lists end with `+N more`; use `--stream` or `--json` to see all of them.

WAITING ON YOU shows board items and pull requests only. The script does not see owner steps that live elsewhere, for example a GitHub environment approval for `uat-release` or the SLOTS checkpoint. To appear in WAITING ON YOU, such a step must be filed through `delivery-lead` as a board item with Owner `human` and status Todo or Blocked.

## Markers

| Marker | Meaning |
| --- | --- |
| `[MERGE]` | Candidate to merge: not a draft, merge state clean, every check finished and green, and `+reviewed` (a Code Reviewer approval comment on the exact head SHA). `+reviewed` does not check the required Security approval. `+reviewed` is a Proxy, not proof of review: any agent posting as the owner's login can produce an approval line. `[MERGE]` does not check the Principal Developer Tier-2 sign-off or any advisory Security Reviewer verdict. The owner still reads the approval comment, and any other required sign-off, before merging. The owner merges; the script never does. |
| `[DECIDE]` | Board item whose Owner field is `human`, status Todo or Blocked, and not parked: the owner needs to decide or start it. A Blocked item is always `[DECIDE]`, even with the `parked` label. Other statuses are not listed. |
| `[PARKED]` | Board item whose Owner field is `human`, not Done, and marked parked: the issue has the label `parked`, or its status is `Backlog` or `Parked`. It is shown under WAITING ON YOU but not counted there. The board has no such label or status by default; `delivery-lead` adds the `parked` label when the owner parks an item. Without that signal an owner item stays `[DECIDE]`: the script does not guess from priority, title or age. Status Blocked outranks the label (the item stays a counted `[DECIDE]`, because something is stopped); In Progress does not (an item the owner parked while doing it stays `[PARKED]`). Labels are read only when the board returns them as a list. When a board read is partial, the parked count is a lower bound (`n+?`, or `?`) and a line `[PARKED] (may be incomplete: board read partial)` follows the parked rows. |
| `[OWN]` | Board item whose Owner field is `human`, status In Progress, and not parked: the owner is doing it. |
| `[REVIEW]` | Open, non-draft pull request that requests the owner's review. This rarely appears: reviews here are posted as comments, and GitHub review requests to the owner are uncommon. |
| `+reviewed` | The newest Code Reviewer verdict by the owner's login is a line exactly `Code Reviewer: APPROVED @ <40 lowercase hex>` and that SHA equals the pull request head. |
| `approval on older SHA` | The newest verdict approves a different SHA. It does not count as reviewed. |
| `approval not in exact form` | An approval line exists, but not in the exact form above (for example bold or with trailing text). It does not count as reviewed. |
| `changes requested` | The newest Code Reviewer verdict requests changes. A later Request Changes cancels an earlier approval. The match is not anchored to the start of a line, so a `Code Reviewer: Request Changes` anywhere in a line, even inside a quote of an older comment, also cancels the approval. This fails safe: at worst a pull request is left out of MERGE NOW until a new approval is posted. |
| `needs update` | Changes were requested, or a check is failing. |
| `?` | Unknown. Unknown is never shown as blank or as 0. A pull request number that is not an integer is shown as `?`, and that pull request is never in MERGE NOW. |
| `n+?` | At least `n`; part of the data could not be read. |
| `PARTIAL` | First line, when any source failed, was rate-limited or may be truncated. A board read with no total count is treated as possibly truncated when it returns 1000 items (the read limit). The exit code is then non-zero. |
| `STALE` | First line, when any source was read more than 15 minutes before the report was printed. This is a guard for slow runs only; a normal run reads everything within seconds, so STALE is not expected in practice. |

A draft pull request is never in MERGE NOW. A merge state the server has not computed yet (`unknown`) is shown as `?` and is never in MERGE NOW.

## Streams

Each board item goes to the first stream that matches:

1. Title starts with `UAT` (or `[UAT`): UAT.
2. The board Project field: `online-casino` is Casino other, `football` is Football, `slots` is Slots, `task-board-web` is Framework, `cv` and `career-workstation` are CV. Any other Project value (for example `tennis`) goes to Unassigned stream at this step. Labels are not used for this step.
3. Label `medium-article`: Medium.
4. Items on the workspace board: Framework.
5. Anything else: Unassigned stream.

Board items are identified by repository and issue number; draft items with no issue number are skipped. A pull request goes under the stream of the board item it links (the item's linked pull requests, or the first board issue reference in the pull request body). A pull request with no linked item goes to its repository's default stream: Framework for `ai-engineering-playbook`, Unassigned stream for `online-casino`. A linked item's stream always wins over the default. CV shows 0 until board items with Project value `cv` or `career-workstation` exist.

A parked item with status Todo or Blocked still counts in its stream's totals: stream counts describe the board, not the owner's load.

## Read-only and safety

- Every `gh` call goes through one function that accepts only three fixed read-only command shapes, exactly the ones the script uses: `pr list --json`, `run list --json` and `project item-list --format json`. Anything else, including `pr view`, `gh api`, `-X`, `--method`, `-f`, `-F`, `--input`, headers and GraphQL, is refused before a process starts. A test fails if a shape is added that the script does not use. Commands run without a shell, with `GH_DEBUG` set to `0` and the legacy `DEBUG` variable removed, so `gh` prints no debug output.
- Read-only is enforced by the script, not by the token's scopes.
- Every value from GitHub is cleaned before printing: control, escape and bidirectional characters are removed, fields are cut to about 120 characters, and token-shaped strings (GitHub token prefixes, `Bearer <x>`, and `Authorization: <x>` headers) are replaced with `[redacted]`.
- There is no write action, auto-merge, watch loop or background process.
- Top-level and list-element shape checks cover wrong-shape/null replies, non-dict PR, CI and board list elements, and malformed `totalCount`. Nested malformed values inside otherwise object-shaped items (for example a non-object `statusCheckRollup` entry, `reviewRequests` entry or board item `content`) are not normalised here and can still fail; that nested-shape limitation is tracked as a follow-up.
- Tests: `python3 scripts/test-board.py` (no network). They check write refusal, that the allowlist holds exactly the shapes the script uses, that `GH_DEBUG` is `0` and `DEBUG` is absent for `gh`, a source scan for mutation and shell primitives, approval parsing and exact-head binding, MERGE NOW rules, stream mapping, active/blocked board item rows, `[PARKED]` items (Blocked outranks the label, the parked count, the partial-read note, labels read as a list only), integer pull request numbers, sanitising, partial failure, wrong-shape/null/non-dict replies and malformed `totalCount` marking sources not ok with `unexpected shape` and `?`, rate-limit reporting and layout width. `scripts/test-terminal-setup.sh` covers the rendered `BOARD` profile, durable runtime install/staging/backup/revert/dry-run, reviewed-blob checks and symlink/path refusals; `bash -n scripts/board-tab.sh` checks the wrapper.

## Evidence labels

Labels follow [metrics.md](metrics.md).

| Output | Label | Limit |
| --- | --- | --- |
| Check results, merge state, CI on `main` | Verified | For the head SHA and time of the read only. |
| `+reviewed` | Proxy | Shows only that an exact-form approval comment for the head SHA exists from the owner's login. Any agent posting as that login can produce it; the script reads the comment, not the review. |
| Board counts per stream | Verified snapshot of the board at read time | A state snapshot, not a throughput or productivity measure. |
| Active board item rows (In Progress, Blocked) | Verified snapshot of board title, status and owner fields at read time | Shown only when the board read is complete; omitted when partial (`Unavailable`). |
| Any `?`, `n+?` or PARTIAL value | Unavailable | Shown as unknown, never estimated. |
