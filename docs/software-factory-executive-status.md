# Software Factory Executive Delivery Status

**Status:** Draft — current executive snapshot; awaiting owner approval  
**Owners:** Product Manager and Delivery Manager (joint maintenance)  
**Snapshot date / time:** 2026-12-20 (as of 01:00 UTC)  
**Connected canonical views:** [Product requirements register](software-factory-requirements-baseline.md) · [Capability roadmap](software-factory-capability-roadmap.md) · [Integrated delivery plan](software-factory-integrated-delivery-plan.md) · [Human handbook](human/README.md)  
**Execution sources:** GitHub Projects #3/#4 via Task Coordinator; existing issues #179/#211/#215/#216/#217–#223; merged PR #82/#85/#88/#89/#90; open PRs #83/#84/#86/#87; task-board-web PR #3; existing capacity/lifecycle evidence.

Evidence labels: **Verified / Proxy / Unavailable**. Progress reflects verified implementation, integration, validation, activation and acceptance evidence, not arbitrary completion percentages. Minimum commercial readiness (**A**, 31 Dec 2026 target) and full approved Software Factory evolution (**B**) are kept separate.

## 1. Executive summary — actual versus planned

| View | Planned target | Actual state at snapshot | Assessment |
| --- | --- | --- | --- |
| **Requirements preservation** | Durable canonical register published | PR #90 owner-merged 2026-12-20T00:49:06Z (`276582f…`); `docs/software-factory-requirements-baseline.md` on `main`; 24 parent categories, 119 child requirements, 143 entries; owner accepted preservation milestone | **Verified/Delivered** for preservation scope; final completeness, historical reconciliation, independent audit and implementation authorisation remain separate and not claimed |
| **A — minimum commercial readiness (31 Dec)** | Eligible WP-06/WP-07 execution started; minimum capabilities evidenced; owner decisions clear | WP-06/WP-07 exclusive ownership verification PASS; #221/#217/#218/#219/#222 In Progress with claims; WP-06 Lane A (synthetic dry run/owner packet) and WP-07 Lane B (local CI/artifact controls) active in separate worktrees; existing #211 open PRs #83/#84/#86/#87; WP-04 Claude-owned readiness continuing | **In progress — A not yet achieved.** Local implementation started; no WP-06/WP-07 outcome accepted yet; environment-dependent QA/deployment/rollback/remote-UAT evidence and first-engagement owner decisions remain |
| **B — full approved evolution** | Full capability roadmap and activation/evaluation completion | Requirements baseline preserved; multiple #211/#216/#223/gate items outstanding; PR #3 M1-A open at `c854c9f…`; WP-09 deferred; no primary runtime selected | **Not complete; not forecastable to 31 Dec.** Must not be conflated with A |

## 2. Accepted capabilities and verified delivery evidence

- **Owner-accepted preservation milestone:** PR #90 merge `276582ffae19e24108326af4035f555c32450ffc` (exact head `2ecafc4f…`; Code Reviewer approved, exact-head `lint`/`secrets` green); canonical requirements register on `main`. Final completeness/historical reconciliation/implementation authorisation remain separate.
- **Owner-merged framework work:** PR #82 (restricted Claude adapter integration), PR #85 (sanitised Claude lifecycle evidence and provider-reported capacity ledger), PR #88 (runtime-neutral Platform Operator role and Claude shim), PR #89 (Claude operator/profiles/autonomy-gap record) — all **Verified** by merged PR state; `.claude/activation` remains `coordinator=disabled`; live activation/security/L1–L3/L4/credential gates preserved.
- **Current work started today:** WP-06 Lane A synthetic first-engagement dry run + consolidated owner decision packet; WP-07 Lane B deterministic local CI and artifact digest/manifest controls. Both under verified exclusive ownership and existing #221/#218 tracking claims; outcomes pending, no completion claim.
- **Existing work continuing:** #211 context-lifecycle open PRs #83/#84/#86/#87; PR #86 Go Plus ledger reconciliation open; WP-04 independent Claude readiness owned by Claude under #216; WP-02/PR #3 `c854c9f…` open under existing exclusive Claude assignment; independent assurance/bounded delivery gates preserved.
- **No product-QA runtime acceptance or external/client acceptance is claimed**; no arbitrary completion percentage is used.

## 3. Outstanding work

- **WP-06:** complete executed synthetic first-engagement dry run evidence, review, owner decision packet and any remediation; obtain owner commercial/legal/confidentiality/environment gates before any real client work.
- **WP-07:** finish WP-07 Lane B local CI/artifact controls and verification; then Product QA acceptance assets (journeys/test data/outcome acceptance), local rollback/restore drill, observability/SLI/SLO/runbook verification and operational reliability evidence under non-overlapping lane ownership; controlled/deployed/remote evidence only after owner environment decisions.
- **WP-03 (#211):** complete review/evidence and activation-gate closure without silent activation; owner activation decision when prerequisites evidenced.
- **WP-04 (#216):** Claude-owned independent operational readiness; owner suspended dedicated GitHub account/additional credential proposals; Claude independently investigating equivalent security with existing GitHub authentication; activation checklist/owner decisions remain; no cross-runtime supervision/dependency.
- **WP-01:** permanent requirements intake/traceability and historical reconciliation, including #179 W0–W10, #133/#141, Task Management Evolution D1–D13 and canonical docs; independent Claude audit later after operational readiness without duplication.
- **WP-05:** continuing exact-head independent assurance and bounded delegated authority only within recorded #215 scope; no general merge authority.
- **WP-02 (off commercial critical path):** PR #3 review findings remediation/assurance/Product QA preview validation; existing Product QA preview access remains unavailable; no M1-A acceptance claimed.
- **WP-09:** deferred subsequent Control Centre Requirements Backlog visibility slice; no M1-A scope expansion.
- **WP-08/WP-10:** continue capacity/economics and independent runtime comparative evidence alongside delivery; no separate blocking assessment cycle.

## 4. Blockers, risks and recovery actions

| Item | Type | Impact and evidence | Recovery / next action |
| --- | --- | --- | --- |
| Controlled non-production/UAT/preview environment and provisioning/expenditure decisions | Genuine owner decision/blocker | Blocks executed Product QA evidence, deployment/rollback drills and remote-UAT evidence; no provisioning/expenditure authorised; local non-provisioning WP-07 work proceeds | Owner decision; keep WP-06/WP-07 local lanes moving; record gaps if unresolved; no claim deployed/remote acceptance |
| First-engagement legal/contract/confidentiality/environment/acceptance gates | Genuine owner decision/blocker | Blocks real client commitments/work, not synthetic WP-06 preparation | WP-06 prepares decision packet using placeholders/synthetic data; owner decisions; no client commitments without approval |
| #211 live activation | Genuine owner decision/blocker | Activation only; #211 R1–R6/terminal incident and evidence gates; open PRs #83/#84/#86/#87 | Continue review/evidence; owner activation decision once prerequisites and security/rollback evidence satisfied |
| Environment/tooling/credential constraints for execution | Operational risk/blocker | Current local environment lacks Spring Boot for some Gradle tasks; no new provisioning/expense; tooling/credential changes require owner approval | Continue eligible local/non-provisioning work; record exact substitute verification/limitations; escalate only genuine approval need |
| Capacity/cost evidence incompleteness | Evidence risk (Proxy/Unavailable) | PR #85 has provider-reported Claude snapshots (2026-12-19 23:14/23:42/23:55; monthly/API-equivalent Unavailable; private billing); PR #86 open Go Plus reconciliation; paid-through dates unverified; no cross-provider quota-equivalence | Continue milestone snapshots in existing records; owner-provided billing/paid-through evidence; no upgrade/expense; no activity-volume scoring |
| Review/complexity/rework | Delivery risk | One active review lane and review rounds are main cost/throughput lever; concurrent sessions consume quota; no broad throughput baseline | Preserve one active review lane, batch fixes/verify locally before push, reserve quota for assurance/continuity; record actual elapsed/review/rework/capacity data |
| Product QA runtime evidence and independent assurance capacity | Evidence/acceptance risk | Product QA acceptance for WP-07 needs local/controlled artifact and approved environment; M1-A preview access unavailable; no accepted outcomes yet | Complete local artifact/acceptance assets first; preserve independent verification; owner environment/access decision; no merge without gates |
| Requirements historical completeness / independent audit | Governance risk | Item-level reconciliation and independent Claude audit are pending; no complete-coverage claim; independent audit must not be duplicated | Continue normal intake/reconciliation in existing records; owner allocates audit to Claude after operational readiness; no cross-runtime communication |
| Schedule/scope pressure for 31 Dec | Forecast risk | A is conditional on non-provisioning work today, owner decisions and review capacity; B includes broader gated capabilities | Execute critical path WP-03→WP-04→WP-01→WP-05→WP-07→WP-06; keep WP-02/WP-09 off commercial path; defer full evolution rather than claim readiness |

## 5. Current delivery forecast

- **A — minimum commercial readiness by 31 December 2026:** **conditional / at risk, not achieved.** Recoverable by 31 Dec only if WP-06/WP-07 local execution and independent assurance progress today, review capacity is preserved, and owner legal/contract/confidentiality/environment decisions land promptly; otherwise target **early January 2027** for remaining evidence and record unresolved gaps transparently. Early-Jan first paid-development objective depends on A gates plus owner/legal/environment/client acceptance; no client commitment assumed.
- **B — full approved Software Factory evolution:** **not complete by 31 December 2026 and not forecastable to that date.** #211 activation, WP-09 visibility, broader operations/JVM/remote-UAT maturity, full runtime evaluation/primary selection and remaining approved capabilities stay outstanding and separately governed.

## 6. Outstanding owner decisions (genuine blockers or gates)

1. Controlled non-production/UAT/preview environment and any provisioning/expenditure decision (blocks executed Product QA, deployment/rollback and remote-UAT evidence; not local WP-07 work).
2. First-engagement legal/contract/confidentiality/environment/acceptance gates (block real client work, not WP-06 synthetic preparation).
3. #211 live activation decision when prerequisites/security/rollback evidence are ready.
4. Claude activation-path decisions (Task Coordinator credential option/activation review once checklist evidenced; dedicated GitHub account and additional credential proposals remain owner-suspended; Claude investigating existing GitHub auth).
5. Owner allocation of any unclaimed exclusive execution packages if parallel acceleration is wanted (WP-06/WP-07 core execution is authorized under OpenCode FRAMEWORK; Claude retains WP-02/WP-04; no reassignment).
6. Existing M1-A Product QA preview access/evidence relay if WP-02 preview acceptance is pursued (does not block commercial critical path).
7. Final owner approval of canonical roadmap/plan/status views; later final requirements baseline approval after historical reconciliation/independent audit; no new expenditure, subscription upgrade, external exposure or client commitment without approval.

## 7. Visibility gaps and next updates

- **Existing canonical requirements register:** [Software Factory Product Requirements Register and Backlog](software-factory-requirements-baseline.md) on `main` (merged PR #90) — **live direct link:** https://github.com/gnovoab/ai-engineering-playbook/blob/main/docs/software-factory-requirements-baseline.md
- **Roadmap, integrated plan and executive status:** these three connected drafts are being published together through existing version-controlled documentation; owner direct links are provided in the delivery response and will become main-branch links after owner merge. They are maintained permanently by Product Manager (roadmap/requirements) and Delivery Manager (plan/status integration) with Task Coordinator board traceability.
- **Execution board/tracking:** existing GitHub Projects #3/#4 and `gnovoab/ai-task-board` issues remain authoritative; no new board/app/database/tracker/view schema change is introduced. Existing direct project/view links are reported by Task Coordinator in the delivery response; board view schema changes require explicit owner approval.
- **Known gaps until next update:** WP-06/WP-07 execution outcomes and accepted evidence; updated roadmap/plan/status merge; board view/filter support separating A/B if not already available; actual capacity/billing/paid-through and accepted-outcome throughput; Product QA runtime acceptance; deployed observability/rollback/remote-UAT evidence; M1-A preview acceptance; independent requirements audit; final requirements baseline approval.
- **Update triggers:** WP-06/WP-07 lane outcomes, review/assurance results, owner decisions, material scope/dependency/capacity/forecast changes, or board/tracking state changes. Updates remain concise, exception-based and evidence-bound; no background polling or duplicate assessment cycle.
