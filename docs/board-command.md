# Board Command

`scripts/board.py` prints one screen that answers three questions: what can be merged now, what is waiting on the owner, and where each stream stands. It reads open pull requests, board items and CI on `main`, and changes nothing.

## How to run

```sh
python3 scripts/board.py                    # 80-column text report
python3 scripts/board.py --stream uat       # one stream, longer lists
python3 scripts/board.py --json             # the same data as JSON
python3 scripts/board.py --no-color         # plain text
```

Requirements: Python 3 (standard library only) and the GitHub CLI `gh`, already logged in as the owner. The script uses that existing login. It has no token option, never asks `gh` for a token, never reads `gh` configuration files, and writes only to standard output and standard error.

Streams for `--stream`: `uat`, `casino`, `football`, `slots`, `framework`, `medium`, `cv`, `unassigned`.

Exit codes: `0` all sources read in full; `1` PARTIAL (a source failed, was rate-limited, or may be truncated); `2` usage error.

## What the screen shows

```text
MERGE NOW: 1 | WAITING ON YOU: 2 | CI main: playbook green, casino green
SOURCES: 6/6 ok (gh: board, PRs, CI) | read 2026-12-22T10:15:00Z
================================================================================
MERGE NOW
  [MERGE] playbook #130 +reviewed docs: example change
WAITING ON YOU
  [DECIDE] #153 Example item owned by the owner
STREAMS
  UAT               todo 19, doing 5, blocked 0 | open PRs 1
    casino #114 needs update | changes requested | fix(uat): example
  ...
CI ON MAIN
  playbook  green   root @ 69788d8 2026-12-21T22:09:41Z
```

- **Top line:** the MERGE NOW count, the WAITING ON YOU count, and the latest CI result on `main` per repository.
- **SOURCES:** how many reads succeeded, the reason for each failed read, and when the data was read (UTC).
- **MERGE NOW:** open pull requests that meet every rule below.
- **WAITING ON YOU:** board items owned by the owner, and pull requests that request the owner's review.
- **STREAMS:** per stream, open board item counts (Todo, In Progress, Blocked; Done is not counted) and its open pull requests, each with repository, state and review marker.
- **CI ON MAIN:** the latest run of each workflow on `main`.

Long lists end with `+N more`; use `--stream` or `--json` to see all of them.

## Markers

| Marker | Meaning |
| --- | --- |
| `[MERGE]` | Ready to merge: not a draft, merge state clean, every check finished and green, and a Code Reviewer approval on the exact head SHA. The owner merges; the script never does. |
| `[DECIDE]` | Board item whose Owner field is `human`, status Todo or Blocked: the owner needs to decide or start it. |
| `[OWN]` | Board item whose Owner field is `human`, status In Progress: the owner is doing it. |
| `[REVIEW]` | Open, non-draft pull request that requests the owner's review. |
| `+reviewed` | The newest Code Reviewer verdict by the owner's login is a line exactly `Code Reviewer: APPROVED @ <40 lowercase hex>` and that SHA equals the pull request head. |
| `approval on older SHA` | The newest verdict approves a different SHA. It does not count as reviewed. |
| `approval not in exact form` | An approval line exists, but not in the exact form above (for example bold or with trailing text). It does not count as reviewed. |
| `changes requested` | The newest Code Reviewer verdict requests changes. A later Request Changes cancels an earlier approval. |
| `needs update` | Changes were requested, or a check is failing. |
| `?` | Unknown. Unknown is never shown as blank or as 0. |
| `n+?` | At least `n`; part of the data could not be read. |
| `PARTIAL` | First line, when any source failed, was rate-limited or may be truncated. The exit code is then non-zero. |
| `STALE` | First line, when any source was read more than 15 minutes before the report was printed. |

A draft pull request is never in MERGE NOW. A merge state the server has not computed yet (`unknown`) is shown as `?` and is never in MERGE NOW.

## Streams

Each board item goes to the first stream that matches:

1. Title starts with `UAT` (or `[UAT`): UAT.
2. The board Project field: `online-casino` is Casino other, `football` is Football, `slots` is Slots, `task-board-web` is Framework. Any other Project value (for example `tennis`) goes to Unassigned stream at this step. Labels are not used for this step.
3. Label `medium-article`: Medium.
4. Items on the workspace board: Framework.
5. Anything else: Unassigned stream.

A pull request goes under the stream of the board item it links (the item's linked pull requests, or the first board issue reference in the pull request body). A pull request with no linked item goes under Unassigned stream. CV has no board source yet, so it shows zero until a Project value `cv` exists.

## Read-only and safety

- Every `gh` call goes through one function that accepts only fixed read-only command shapes (`pr list`, `pr view --json`, `pr checks --json`, `run list --json`, `project item-list --format json`, and a GET-only `gh api repos/<owner>/<repo>/...`). Anything else, including `-X`, `--method`, `-f`, `-F`, `--input`, headers and GraphQL, is refused before a process starts. Commands run without a shell.
- Read-only is enforced by the script, not by the token's scopes.
- Every value from GitHub is cleaned before printing: control, escape and bidirectional characters are removed, fields are cut to about 120 characters, and token-shaped strings are replaced with `[redacted]`.
- There is no write action, auto-merge, watch loop or background process.
- Tests: `python3 scripts/test-board.py` (no network). They check write refusal, a source scan for mutation and shell primitives, approval parsing and exact-head binding, MERGE NOW rules, stream mapping, sanitising, partial failure, rate-limit reporting and layout width.

## Evidence labels

Labels follow [metrics.md](metrics.md).

| Output | Label | Limit |
| --- | --- | --- |
| Check results, merge state, CI on `main` | Verified | For the head SHA and time of the read only. |
| `+reviewed` | Verified that an exact-form approval comment for the head SHA exists from the owner's login | Proxy for the review itself: the script reads the comment, not the review. |
| Board counts per stream | Verified snapshot of the board at read time | A state snapshot, not a throughput or productivity measure. |
| Any `?`, `n+?` or PARTIAL value | Unavailable | Shown as unknown, never estimated. |
