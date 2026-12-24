# GitHub API consumption measurement (#228)

Date: 2026-12-24. Read-only. No repository or GitHub changes, no new credentials.
Allowance: 5000 GraphQL points per hour. It stayed above 4300 throughout.

## Verdict

Yes. A shared snapshot has material value for one thing: the engineering board read
(`gh project item-list 3`). The evidence does not support caching PR, CI or issue data.

- First increment: a disposable local file holding only the board item-list result (boards 3 and 4),
  with a fetched-at time, written by the existing `board.py` and read by BOARD and task-coordinator
  for informational reads.
- Protected actions still read GitHub live.
- The size of the saving for coordinator reads is NOT measured (see "Not done").
- Writes are frequent (612 board or issue writes against 70 direct full board-3 reads). A snapshot
  that is invalidated by every write may save much less than one that tolerates a stated age.

## (a) Cost of one refresh (measured)

| Command | GraphQL points | Note |
|---|---|---|
| item-list 3 (297 items) | 102, then 101 | measured twice |
| item-list 4 (173 items) | 0, then 1 | measured twice; why it is so much cheaper is unexplained |
| pr list, playbook | 3 | |
| pr list, online-casino | 0 (at most about 1) | |
| run list, each repo | 0 | REST (core); core counter readings lag, about 2 requests each is an estimate |
| issue view #228 with comments | 0 (at most about 1) | |
| issue view #228 --json | 0 (at most about 1) | |

One `board.py` refresh: about 105 points (measured parts summed). Board 3 is about 96% of it.

Noise: two idle 30 s windows showed 1 and 3 points used by others. `rate_limit` readings appear to lag,
so single readings of 0-3 points are weak.

Deviations from "once each": item-list 3 and 4 were each repeated once (the board 4 reading of 0 was
implausible). Two extra `--limit 1` item-list calls and one extra `--json` issue view were also run.
My total visible consumption was about 213 points, including other sessions' noise.

## (b) Claude call counts, 2026-12-23 and 24 (UTC)

Source: transcripts in the ai-engineering-playbook Claude project directory only, main and subagent.
5600 gh or board.py invocations counted. 969 are in commands containing loops and are counted once,
so counts are a lower bound.

| Role | Calls | Full board-3 reads | board.py runs | Estimated points (2 days) |
|---|---|---|---|---|
| task-coordinator (subagent) | 3172 | 68 | 0 | 9974 |
| frontend-developer | 161 | 0 | 17 | 1920 |
| qa-engineer | 30 | 0 | 9 | 962 |
| devops-cicd | 694 | 1 | 3 | 867 |
| main sessions (claude) | 629 | 0 | 0 | 440 |
| project-coordinator | 390 | 0 | 0 | 415 |
| architect | 212 | 0 | 2 | 363 |
| backend-developer | 169 | 0 | 2 | 347 |
| default (ASESOR) | 69 | 1 | 0 | 145 |
| others (BA, operator, designer, process) | 74 | 0 | 0 | 75 |

| Session (top) | Calls | Est. points | Active hours | Points per active hour | Peak hour |
|---|---|---|---|---|---|
| FRAMEWORK 03ce3549 | 521 | 3702 | 8 | 463 | 2321 |
| SLOTS ea7b8e01 | 1027 | 3160 | 8 | 395 | 1028 |
| CASINO 3cebfb76 | 677 | 2160 | 7 | 309 | 1527 |
| local casino delivery c8951fd6 | 958 | 1901 | 10 | 190 | 981 |
| coordinator: online-casino b1004732 | 489 | 1645 | 3 | 548 | 818 |
| FRAMEWORK ead1e0bb | 921 | 1500 | 8 | 188 | 872 |
| BOARD 71c6b553 (Claude session) | 103 | 124 | 3 | 41 | 55 |

Session figures include their subagents.

Most frequent commands: issue view 1429, api REST 657, pr view 641, issue comment 587,
project item-edit 338, issue list 268, pr checks 256, pr list 230, item-add 147, pr comment 137,
issue create 112, full item-list 3 70, board.py 33, full item-list 4 31.

## (c) Points per hour (estimated from measured unit costs)

Weights: item-list 3 full 101, item-list 4 full 1, partial item-list 3 10 (guess), board.py 105,
pr list 2, run and REST 0, every other GraphQL call 1 (assumed, not measured). Writes may cost more.

| Consumer | Points per hour | Label |
|---|---|---|
| BOARD terminal tab, `scripts/board-tab.sh` (300 s loop) | about 1260 (25% of allowance) while running | measured unit cost x scripted interval; whether and how long it ran is not known |
| task-coordinator (all sessions) | about 356 per active hour, peak 1948 | estimated |
| Coordinator sessions including subagents | about 190-550 per active hour, peak 2321 | estimated |
| Specialists other than task-coordinator | mostly under 40; frontend and QA higher (148, 160) due to board.py runs | estimated |

- Total estimate over both days: about 15,500 points. About two thirds is board-3 reads (103 x 101).
- All 33 board.py runs were by builder roles, apparently while building board.py. That is one-off
  traffic. Without it: about 12,000 points, of which direct board-3 reads are about 59%.
- Busiest hours: 12-24 17:00 about 2455 (2312 from board reads), 12-23 10:00 about 2399.
- In hours with any board read, the average was about 6 reads per hour; the peak was about 23.
- 29 gh tool results matched a rate-limit-exceeded message (12-23 14-18h, 12-24 02h, 17-18h).
  Proxy only: issue text mentioning rate limits could match. Errors at hours where the Claude estimate
  is well below 5000 are unexplained: uncounted consumers, loops, secondary limits or false matches.

## Not visible / not counted

- OpenCode usage: not visible. Its data directory is read-denied and was not accessed. If it uses the
  same GitHub user, it draws on the same allowance.
- The BOARD terminal tab and any script or CI run outside Claude transcripts.
- Claude transcripts in other project directories (online-casino, stations, worktrees).

## Not done

A simulation of snapshot hit rates (60 s, 5 min, 15 min, with and without write invalidation) was
refused by the permission check: "sed reads 'c.py' after a cd whose target cannot be resolved, and a
deny rule (~/.config/casino-dispatch/**) names that file under a directory it may run in". It was not
retried or worked around, per instruction. A final rate_limit reading in the same command did not run.

## Cheaper steps to consider alongside (not measured)

1. Lengthen the BOARD tab interval: 900 s would be about 420 points per hour instead of 1260.
2. task-coordinator: look up a single item instead of listing all of board 3 before an edit.
3. Check whether archiving Done items on board 3 lowers its read cost.
