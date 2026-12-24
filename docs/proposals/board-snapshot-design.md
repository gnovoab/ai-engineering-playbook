# Shared BOARD snapshot

Design proposal, 2026-12-24. Nothing built or posted; no GitHub calls made. Read against `board.py` at `a457517` and the dashboard prototype. Extends sections 3 and 4 of `supervision-228.md` (A3 to A5).

## 1. Recommendation

1. **Increment 1: pinned narrow queries.** Replace the board and PR reads in `board.py` with fixed, read-only GraphQL queries. This gives most of the saving and needs no cache.
2. **Increment 2: one shared snapshot file.** BOARD, the dashboard and coordinators read the same file. Whichever reader finds it too old refreshes it, one at a time. No background process.

| | GraphQL points per refresh | Per hour |
| --- | --- | --- |
| Today, BOARD tab alone | 404 to 1,604+ (board reads only) | 4,848 to 19,248+ |
| Increment 1, BOARD tab alone | about 16 | about 192 |
| Increment 2, all readers together | about 16 | about 96 |

All figures are estimates from GitHub's published cost rule as recalled. Increment 1 measures the real cost, because each query also asks for its own cost.

**Approval needed before increment 2.** ADR-0009 (line 19) says a local read model or cache needs "a measured trigger and separate explicit human-owner approval", and its BOARD addendum says the tab "stores no local state or cache". The owner has named shared BOARD snapshot implementation as a priority. The coordinator should confirm that this counts as the approval, attach the increment 1 measurement as the trigger, and record both in an ADR-0009 addendum. Increment 1 adds no cache, but it does add a new GitHub read shape, so the addendum should cover that too.

## 2. Structure

```mermaid
flowchart LR
  T[BOARD tab] --> B[board.py]
  C[Coordinator status read] --> B
  D[dashboard.py] --> B
  B -->|load, lock, save| S[board_snapshot.py]
  S --> F[(snapshot.json)]
  B -->|only if due and lock held| G[run: allowlisted gh]
  G --> H[GitHub, authoritative]
```

| Part | Owns | Must not |
| --- | --- | --- |
| `board.py` | Allowlist, the only `gh` launcher, reply conversion, `build()`, rendering | Open files |
| `board_snapshot.py` (new, beside it) | Path checks, validation, lock, atomic write, refresh decision | Start processes, use the network, know about `gh` |
| `dashboard.py` | Page only | Keep its own reply cache or replace `board.run` |

The separate module keeps the existing test that forbids `open(` in `board.py`. The wrapper uses `python3 -I`, which removes the script folder from the import path (checked locally: a plain sibling import fails), so load the module by file path, as `dashboard.py` already does. `terminal-setup.sh` must install, check, back up and revert the third file.

**Interface**

```python
# board.py
SOURCES            # name -> (exact argv, kind); the six names used today
fetch(name)        # -> {"data", "complete", "allowance"}; raises SourceError
collect(now=None, mode="auto")   # "auto" | "cached" | "refresh"

# board_snapshot.py
load(path, now, validators)      # -> snapshot or empty; never raises on bad content
get(path, now, fetch, names, mode)   # -> snapshot, after a refresh if due
```

## 3. Queries

### Boards: one constant per board

```graphql
query BoardItems($endCursor: String) {
  rateLimit { cost remaining resetAt }
  user(login: "gnovoab") { projectV2(number: 3) {
    items(first: 100, after: $endCursor) {
      totalCount
      pageInfo { hasNextPage endCursor }
      nodes {
        id
        status:   fieldValueByName(name: "Status")   { ...S }
        owner:    fieldValueByName(name: "Owner")    { ...S }
        priority: fieldValueByName(name: "Priority") { ...S }
        project:  fieldValueByName(name: "Project")  { ...S }
        linked:   fieldValueByName(name: "Linked pull requests") {
          ... on ProjectV2ItemFieldPullRequestValue {
            pullRequests(first: 10) { totalCount nodes { url } } } }
        content {
          __typename
          ... on Issue { number title url repository { nameWithOwner }
                         labels(first: 20) { totalCount nodes { name } } }
          ... on PullRequest { number title url repository { nameWithOwner }
                               labels(first: 20) { totalCount nodes { name } } }
          ... on DraftIssue { title } } } } } } }
fragment S on ProjectV2ItemFieldValue {
  ... on ProjectV2ItemFieldSingleSelectValue { name }
  ... on ProjectV2ItemFieldTextValue { text } }
```

Command: `gh api graphql --paginate --slurp -f query=<constant>`.

Cost per page: 1 (items) + 100 (labels) + 100 (linked PRs) = 201 requests, about **2 points**. Board #4 has 2 pages and board #3 at least 2, so about **8 points** for both.

Keep Done items: the dashboard's objectives and the PR-to-stream links use them.

### Pull requests: one constant per repository

Open PRs, `first: 100`, with only: `number title url isDraft headRefOid mergeStateStatus reviewDecision body`, `reviewRequests(first: 10)`, `comments(last: 100) { totalCount nodes { author{login} body createdAt } }`, and the last commit's `statusCheckRollup.contexts(first: 100)` with status, conclusion and state. Also `rateLimit` and `totalCount`; no pagination.

Cost: 1 + 4 x 100 = 401 requests, about **4 points** per repository, 8 for both.

This replaces `gh pr list`. The installed `gh` contains a comment query that asks for `reactionGroups{content,users{totalCount}}`. If the PR list uses it and GitHub counts it per comment, each list could cost 100 points or more. That is unconfirmed.

### CI

Keep `gh run list`. It is assumed to use REST, so 0 GraphQL points.

### Allowlist

- The four query commands are complete constant argument lists inside the allowlist block. A command passes only if it equals one of them exactly. Nothing is interpolated at run time, and the page cursor is handled by `gh` itself.
- Remove the `project item-list` and `pr list` shapes. Every other `graphql`, `-f`, `-F` or `api` use is still refused.
- Replace the test `PINNED_GRAPHQL is None` with: exactly four constants; each a single `query` operation containing no `mutation` or `subscription`; any one-character change is refused.

### Conversion and completeness

Convert each reply to the JSON shape that `build()` and the dashboard's `rows_from()` already consume, so stream, parked, verdict and merge rules do not change. A source is **complete** only if:

- unique item ids equal `totalCount`, and the last page has no next page; a board edited mid-read can fail this and is simply read again later
- no nested list was cut short (labels, linked PRs, checks)
- a PR with more than 100 comments keeps today's result, `approval ?`

## 4. File

Folder `~/.local/state/gnovoa/board/` (mode 700; the parent is already used by `status-cache.sh`), containing `snapshot.json` (mode 600) and `snapshot.lock` (mode 600, never deleted). The path is fixed: no environment override; tests pass a path argument.

```json
{
  "schema": 1,
  "shape": "<sha256 of the query constants and converter version>",
  "allowance": {"remaining": 4312, "reset_at": 1798128000, "observed_at": 1798125000, "last_cost": 16},
  "blocked_until": null,
  "sources": {
    "board engineering": {
      "read_at": 1798125000,
      "data": {"items": [], "totalCount": 0},
      "attempt": {"at": 1798125600, "result": "rate-limited"}
    }
  }
}
```

- `read_at` is when the read **started**, so age is never understated. `attempt` records the latest try, successful or not.
- `data` holds only complete replies. A failed or incomplete reply updates `attempt` and never replaces good data.
- **Store less.** For PRs, keep only comment lines containing `Code Reviewer:` with author and time, and only board references from the body. For more than 100 comments store `null`, which already means unknown. Remove token-shaped strings from everything saved.
- One copy, overwritten; no history. `docs/metrics.md` says local snapshots are deleted after use, so its wording needs this exception. `terminal-setup.sh revert` deletes the folder.

**Write:** temporary file in the same folder, mode 600, flush and sync, then atomic replace. Refuse symlinks and any path inside a repository.

**Load, untrusted:** open without following links; require a regular file, this user's, mode 600, at most 8 MB. Check schema, `shape`, source names and every field used, including nested ones. Reject non-finite numbers and any `read_at` more than 60 s ahead. Ignore a `blocked_until` more than 65 minutes ahead, so a bad file cannot stop refreshes. A bad source is dropped, not repaired. Text is still cleaned or escaped when shown.

**Limit of this protection:** any process running as the owner can write a valid-looking file. That is similar to today, when any agent can post as the owner's login. The snapshot is therefore never evidence for a merge, claim or verdict.

## 5. Refresh policy

| Setting | Value | Reason |
| --- | --- | --- |
| Refresh when older than | 540 s | The tab redraws every 300 s, so it refreshes on every second frame |
| Shown as STALE after | 900 s | Existing `STALE_SECONDS` |
| Retry after an ordinary failure | 120 s | Several readers must not hammer a failing source |
| Low-allowance reserve | 500 points | Provisional; set after measuring |

If increment 1 measures more than 50 points per refresh, revisit these values before increment 2 ships.

**Reader steps**

1. Load. If no source is due, or GitHub is in a blocked period, show the snapshot.
2. Otherwise try the lock without waiting (`fcntl.flock`).
3. **Lock obtained:** load again, since another reader may just have finished. Fetch only the due sources, save after each one, then release.
4. **Lock busy, data available:** show it at once with its age and "refresh in progress".
5. **Lock busy, no data:** wait up to 90 s, then show `?`. Never fetch without the lock.

The operating system releases the lock if the holder dies. Checked locally with a killed process whose child was still running. There is no lock age to guess and nothing to clean up.

**Modes:** default as above; `--cached` never contacts GitHub; `--refresh` treats sources older than 60 s as due. No mode overrides a rate-limit block.

**Rate limits**

- On `rate-limited`, stop the remaining GraphQL reads in that pass and set `blocked_until` to the stored `reset_at` plus 60 s if that is still ahead; otherwise to 15 minutes from now. The CI reads continue unless they are limited too. A secondary-limit message stops all sources for 15 minutes.
- If the last observed `remaining` is below the reserve and its reset is still ahead, skip GraphQL reads. This is safe because `remaining` can only fall until the reset.
- No retry loop, no wake-up, no change of login or route.

## 6. What readers show

| State of a source | BOARD and `--json` | Dashboard | Exit |
| --- | --- | --- | --- |
| Complete, up to 900 s old | Normal, with age | Normal, with age | 0 |
| Complete, older | Data shown under `STALE`, with age and reason | Existing "earlier read" label | 1 |
| Latest try failed, data up to 900 s old | Data shown, with `PARTIAL` and the reason | Same | 1 |
| Never read, or dropped | `?` | "Not known" | 1 |

Example: `STALE - board read 42 min ago (rate-limited, next try 16:06 UTC)`.

- **MERGE NOW shows `?` if that repository's PR data is over 900 s old.** Old merge advice is worse than none. The board counts can still be shown.
- `--json` adds `read_at`, `age_seconds` and `attempt` per source. Existing keys stay.

**Coordinators** may use the snapshot for orientation: what is active, blocked, pending or waiting. They must read GitHub directly, for the single item, before any claim, board change, verdict, merge-readiness statement or completion. Prefer the text view with `--stream`; `--json` ignores the stream filter and prints everything.

Two rules currently prevent this use: `docs/board-command.md` says agents do not run `board.py`, and the Claude coordinator command policy in `bash-guard.py` denies it. Changing them is a separate, Security-reviewed change per runtime (increment 4). Allow exact commands only. Until then, coordinators keep today's route.

## 7. Failure modes

| Failure | Result |
| --- | --- |
| GitHub slow or down | 60 s limit per call, last copy with age, next try after 120 s |
| Allowance exhausted | Last copy with age and next try time; never zero or blank |
| One source fails | The others refresh; views are marked `PARTIAL` |
| File missing, corrupt, tampered with or from an older version | Dropped and read again |
| Reader killed mid-refresh | Sources already saved are kept; lock released; the next reader continues |
| Machine sleeps during a refresh | Others show the last copy; the refresher continues or times out on waking |
| Clock moved back | Future-dated data dropped and read again |
| Folder not writable, for example in a sandbox | Show a readable snapshot with its age, otherwise `?`; no uncached fetch |
| Query field renamed by GitHub | Reads fail visibly; the last copy ages into `STALE` |
| No reader open | Nothing refreshes, by design; the next reader pays for one refresh |

## 8. Alternatives

| Option | Why not |
| --- | --- |
| Pinned query only, no snapshot | Simplest, and a valid stopping point. Each reader still pays separately and nothing useful shows during an outage, except the dashboard's own copy |
| Slow the tab to 900 s only | A third of the refreshes, still about 1,600 to 6,400 points an hour |
| `gh api --cache` | No visible age, no single refresher, no control over what is stored |
| SQLite | More machinery than one small replaceable file needs |
| Scheduled job, service or webhook | Ruled out by the constraints and ADR-0009 |
| One query for both boards | No fewer points, and harder paging |

## 9. Acceptance tests

Standard library, no network, using fake `gh` replies.

**Queries (increment 1)**
1. On fixtures from both readers, old and new give the same `build()` result and dashboard rows, including Done, draft, parked and linked-PR items.
2. Only the exact constants pass; changed text, extra flags, mutations and the removed shapes are refused before a process starts.
3. Missing pages, duplicate ids, cut-short nested lists, null fields and GraphQL errors give incomplete, never zero.
4. Live, once the allowance is back: record `cost` for each query. Target is 25 points or fewer per refresh.

**Snapshot (increment 2)**

5. Ten processes starting together on an old snapshot cause exactly one fetch per source. Repeat with no snapshot.
6. Kill the refresher mid-pass: the next reader refreshes the rest, and the file is valid at every moment.
7. A symlink, wrong owner, mode 644, oversize, deeply nested, future-dated, wrong-type or wrong-`shape` file causes no crash and shows none of its data.
8. File mode is 600 and folder mode 700 under any umask; a path inside a repository is refused.
9. Rate-limited: no GraphQL call before `blocked_until`, including with `--refresh`; one pass after it. A `blocked_until` far in the future is ignored.
10. Ages of 899 s and 901 s switch STALE, exit code and MERGE NOW correctly.
11. `--cached` never starts a process.
12. Saved files contain no full comment text, PR body or token-shaped string.
13. `board_snapshot.py` contains no process or network use; `board.py` still has one launch point and no file access.

**Integration (increments 2 and 3)**

14. BOARD and the dashboard, run within 540 s, cause one collection and show the same counts and read time.
15. Installed copy: apply, dry run and revert handle all three files; it runs under `python3 -B -I` with the checkout absent.

## 10. Increments

| # | Change | Depends on | Review |
| --- | --- | --- | --- |
| 0 | Keep the BOARD tab closed, or run on demand | Nothing | None |
| 1 | Pinned queries, converter, cost line, tests, `board-command.md` | PR #152 merged; ADR-0009 addendum | Code, Security |
| 2 | `board_snapshot.py`, reader states, `--cached` and `--refresh`, installer, `metrics.md` wording | 1 measured; owner approval confirmed | Code, Security, QA (concurrency) |
| 3 | Dashboard uses `collect()`; delete its cache, replay and `board.run` replacement | 2, and the dashboard's own PR | Code, Security |
| 4 | Coordinator use: role wording and exact command permission, per runtime | 2 | Code, Security |

**Ownership:** OpenCode owns `board.py` today. Do not add this to PR #152, because a new commit would invalidate its approvals at `a457517`. Start from `main` after it merges. The Delivery Manager must record one implementer for increments 1 and 2 before work starts, whichever runtime that is.

**Rollback:** 1 and 2 revert independently of GitHub data. Deleting the snapshot folder is always safe.

**Runtime independence:** plain Python and `gh`, with no runtime-specific code or model call. It works the same with Claude, OpenCode, both or neither running.

## 11. Assumptions and open questions

- `gnovoab` is a user account and the four field names match both boards. A missing field must read as unknown, not cause a failure. Check with the first live read.
- The cost rule and the 5,000-point hourly limit are recalled, not checked. The `rateLimit` field settles both.
- `gh api graphql` exits non-zero when a reply contains `errors`. The converter must reject `errors` anyway.
- Other consumers (OpenCode, status lines, reviews) are unmeasured, so exhaustion may still happen after this change.
- `flock` works on macOS and Linux. Windows is not supported.
