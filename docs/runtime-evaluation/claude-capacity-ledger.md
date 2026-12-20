# Claude Code runtime capacity ledger (sanitised)

Provider-reported utilisation percentages are not compute units and must not be compared across providers. Billing details (plan price, purchase and paid-through dates) are held in private tracking, not in this public repository. Labels: ACTUAL-BILLING, PROVIDER-REPORTED, API-EQUIVALENT-ESTIMATE, UNAVAILABLE.

## Snapshots at delivery milestones (on demand, no polling)

| Date (UTC) | Milestone | Five-hour window | Weekly | Label |
| --- | --- | --- | --- | --- |
| 2026-12-19 23:14 | Environment preparation complete | 37% used | 5% | PROVIDER-REPORTED |
| 2026-12-19 23:42 | M1-A review round 2 (three concurrent reviewer sessions plus main session) | 51% used, 22 minutes into the window | 10% | PROVIDER-REPORTED |
| 2026-12-19 23:55 | After round 3 and acceptance preparation | 56% used, 35 minutes into the window | 11% | PROVIDER-REPORTED |

## Attributable consumption (one session, about one hour)

| Item | Turns | Output tokens | Cache-read tokens | Label |
| --- | --- | --- | --- | --- |
| Main session (implementation, remediation, preparation) | 206 | about 262k | about 47M | measured from transcript |
| Independent reviewer sessions, rounds 1 and 2 (code, security, architect each) | 14 to 32 each | 7k to 14k each | 0.2M to 0.9M each | measured; per-model attribution is by role default, not billing |

## Observations and capacity rules

- Concurrent multi-session work consumed roughly half of one five-hour window in about 35 minutes; concurrency, context size (cache reads dominate tokens) and review rounds are the main cost levers.
- Review rounds are the largest avoidable overhead: each push to a pull request voids prior approvals, so three rounds were needed. Batch fixes and verify locally before pushing.
- Scheduling rule adopted: one active session at a time unless the remaining window clearly supports completion and review; reserve capacity for independent assurance and continuity; never reduce quality or security checks to save quota.
- Monthly allowance: UNAVAILABLE (the CLI exposes five-hour and seven-day windows only). API-equivalent cost: not computed.
