# Client Engagement Playbook (Lightweight Templates)

Practical, reusable option checklists for a first client engagement. They reuse existing roles, workflows, evidence, and board issues; they do not add an agent, tracker, portal, board field, label, status, or mandatory process layer.

**Boundary and authority:** These templates are working options and checklists, not contractual or legal advice. The human code owner and qualified legal or commercial advisors must approve any client commitments and any data processing, confidentiality, IP, licence, warranty, payment, or liability terms before they are offered or signed. Do not invent contractual commitments, accept liability, authorise client-data processing, provision cloud resources, expose anything publicly, incur expenditure, or expand enterprise infrastructure. That includes client accounts, credentials, environments, or production access. Do not paste secrets, PII, real client data, or private board content into tracked docs, PRs, issues, or chats; use placeholders such as `<client>`, `<signatory>`, `<head-sha>`.

**Two different gates:** Internal engineering readiness (quality gates, SHA-bound review, Product QA evidence, operational readiness, integrated handover) is not the same as first-engagement-specific contractual, environment, confidentiality, security, and client-acceptance gates. Satisfying the internal milestones never authorises client access, client-data handling, contractual acceptance, or a paid commitment. The owner decides which additional gates apply, records each decision, and remains the sole release, commercial, and merge authority.

**How to use:** Keep only the templates the engagement needs. Store the filled records in existing project artifacts, planning notes, board issues (`gnovoab/ai-task-board` via `task-coordinator`), PR evidence, or owner-approved client-shareable documents. A private working version and a sanitised client-shareable version may be separate; derive the shareable version by removing internal board content, credentials, strategy notes, and personal data, and have the owner review it before sharing. Pilot these templates on the first engagement with a dry run (see the final checklist) before treating them as standard.

## Existing mechanisms these templates reuse

| Need | Reuse instead of creating |
| --- | --- |
| Product direction, journeys, feedback | `agents/01-discovery/product-manager.md` |
| Requirements, acceptance criteria, solution docs | `agents/01-discovery/business-analyst.md` |
| Delivery plan, critical path, handover, outcome review | `agents/meta/delivery-manager.md`; `workflows/engineering-lifecycle.md` |
| Technical test strategy and gates | `agents/04-verify/qa-engineer.md`; `skills/backend/spring-boot-testing.md` |
| Independent product acceptance evidence | `agents/04-verify/product-qa.md`; `skills/product/product-qa-journey-assurance.md` |
| Architecture, contract, UI, operations decisions | `architect`, `api-designer`, `product-designer`, `devops-cicd` roles |
| Task tracking and change records | Existing issue or planning artifact maintained by `task-coordinator` |
| Evidence milestones | The nine non-status milestones in `workflows/engineering-lifecycle.md` |
| Release readiness and handover | `workflows/release-management.md`; `docs/human/README.md` |

## 1. Engagement brief and client onboarding

Purpose: agree why the engagement exists, who decides, and what is explicitly out of scope. Keep the private version for internal working notes; share only an owner-reviewed sanitised version.

```text
Engagement / project:            <name>
Client sponsor:                 <name, role>
Client stakeholders:            <name, role, interest>
Decision authority:             <who accepts scope, changes, deliverables, invoices>
Our owner / coordinator:        <owner, project-coordinator>
Goals:                          <business outcomes sought>
Target outcomes / measures:     <measurable outcome, evidence source>
Hard constraints:               <dates, budget, technology, regulatory, contract references>
Data classification:            <public / internal / confidential / restricted; placeholder only>
Confidentiality needs:          <NDA reference placeholder; owner/legal to confirm>
Non-goals:                      <explicitly excluded outcomes>
Open questions:                 <question, owner, due date>
Shareable version reviewed by:  <owner, date>
```

Rules: do not record client secrets, personal data, or private board content; record only placeholder or classification-level detail until owner/legal approves storage. Confirm client-data handling, access, and confidentiality terms with the owner before any client material is stored or processed. Onboarding access, accounts, and environments stay within the owner-approved scope; never provision them as a side effect of drafting the brief.

## 2. Scope/SOW summary and acceptance baseline

Purpose: give a readable summary of what will be delivered and how acceptance is assessed. SOW and contract wording remains an owner/legal decision; this summary is not the contract.

```text
Baseline reference:             <spec, ticket, or SOW draft placeholder; version/date>
Deliverables:                   <item, format, evidence link>
Exclusions:                     <explicitly not delivered>
Assumptions:                    <condition the estimate depends on>
Dependencies:                   <client or third-party input, owner, needed-by date>
Milestones:                     <milestone, outcome, target date>
Acceptance criteria reference:  <BA/spec IDs; Given-When-Then baseline location>
Contractual acceptance / UAT:   <procedure placeholder; owner/legal to define>
Change rule:                    <how changes are raised and approved; template 5>
Open scope questions:           <question, owner, due date>
```

Acceptance criteria should reference the existing Business Analyst or specification baseline in Given-When-Then form rather than being rewritten here. Note clearly where contractual acceptance, payment, service levels, or remedies would sit; those are owner/legal decisions and must not be stated as commitments by agents.

## 3. Estimate one-pager

Purpose: explain the estimate and its uncertainty without story-point ceremony. The owner owns pricing and all commercial terms.

```text
Scope basis:                    <baseline reference and version>
Size signal:                    <deliverable count / rough effort band; no story points required>
Confidence and range:           <low / medium / high; optimistic-likely-pessimistic range>
Effort and competency drivers:  <roles and specialist input assumed>
Assumptions and exclusions:     <what the range depends on; link template 2>
Key risks to the estimate:      <risk, impact, trigger>
Change triggers:                <what would require re-estimating>
Expiry or re-check date:        <date or condition>
Approval boundary:              <owner approves estimate before any client commitment>
```

Record confidence and range in plain language. Do not present internal effort bands as a price, and do not agree a fixed price, discount, or payment schedule; refer commercial terms to the owner.

## 4. Delivery, milestone, and demo plan

Purpose: show how work is organized, what can run in parallel, and when the client sees progress. Build on the Delivery Manager's integrated view and existing evidence milestones.

```text
Streams:                        <stream, owner role, outcome>
Dependencies:                   <stream or external dependency, owner>
Critical path:                  <ordered items that gate delivery>
Parallel lanes:                 <safe concurrent lanes, isolation/worktree note, shared hotspots>
Milestones:                     <milestone mapped to lifecycle evidence milestone(s)>
Demo cadence:                   <date or trigger, audience, environment placeholder>
Release cadence:                <candidate release checkpoints and release gate>
Capacity / quota admission:     <admission placeholder: context, quota, review capacity; no auto-provisioning>
Risks and escalations:          <risk or blocker, owner, escalation path>
```

Map each delivery milestone to the relevant lifecycle evidence milestones by name or number rather than creating new statuses. Parallel lanes need explicit ownership, isolated worktrees or interfaces, and a consolidation point. Do not assume client environments, cloud capacity, or accounts exist; treat capacity and environment access as owner-approved prerequisites with safe placeholders until confirmed.

## 5. Change and scope-control record

Purpose: record a proposed change against the agreed baseline using an existing board issue or planning artifact, not a new tracker.

```text
Change reference:               <existing issue or planning artifact link>
Baseline delta:                 <what changes relative to template 2 baseline>
Reason:                         <driver for the change>
Scope impact:                   <additions, removals, affected deliverables>
Time and cost impact:           <schedule effect; commercial note referred to owner>
Risk and quality impact:        <verification, security, operations effects>
Decision authority:             <owner / client signatory as applicable>
Approval record:                <comment link, approver, date, placeholder for contract amendment>
Evidence link:                  <updated spec, estimate, plan, or PR>
Invalidation note:              <what prior approvals or evidence this change invalidates>
```

Any pricing or contractual change remains with the owner and legal advisors; agents record the request and impact only. If the decision changes acceptance criteria or approved scope, note which prior evidence must be refreshed.

## 6. UAT, client acceptance, and sign-off record

Purpose: capture client-facing acceptance separately from independent Product QA evidence. Product QA evidence and client UAT answer different questions; neither replaces the other.

```text
Acceptance baseline:            <acceptance criteria and journey catalogue references>
Client UAT scope:               <journeys or criteria the client will exercise>
UAT scripts / criteria:         <derived from journey catalogue or ACs; location>
Environment and data:           <controlled non-production environment; synthetic data only>
Scenarios and results:          <scenario, expected, actual, pass/fail, evidence link>
Final business state:           <post-scenario state verified, owner>
Defects and triage:             <defect, severity, disposition, owner>
Product QA evidence:            <independent evidence link and freshness note>
Sign-off field:                 <signatory placeholder, role, date>
Invalidation triggers:          <new head SHA, scope change, environment/data change, expiry>
Contractual acceptance decision: <owner/legal decide; placeholder only>
```

Use synthetic, controlled non-production data only; never use real client personal data or production access without owner/legal authorisation and a separate approved environment. Record Product QA evidence as independent internal evidence and keep client UAT distinct. Define what invalidates the sign-off (for example a new artifact SHA, changed criteria, or stale evidence) up front. Contractual acceptance, invoices, and remedies are owner/legal decisions.

## 7. Handover and support-readiness pack

Purpose: hand over a complete, verifiable package and make support boundaries explicit.

```text
Deliverables and artifact SHA:  <item, version, full head SHA, location>
Acceptance status:              <internal readiness and client acceptance references>
Runbooks:                       <operational, incident, and support runbook links>
Operational notes:              <monitoring, alerts, SLOs, configuration summary>
Rollback and restore notes:     <rollback path, backup/restore verification, data considerations>
Known issues and residual risk: <issue, severity, mitigation, owner>
Credentials and access checklist: <accounts or tokens created, owner, revocation status; never list secret values>
Client acceptance record:       <template 6 sign-off reference>
Warranty / support boundary:    <placeholder; owner/legal to define>
Escalation contacts:            <placeholder; owner/legal to confirm>
Portability / export list:      <source, data exports, documentation, licenses to hand over>
```

Complete the access revocation or transfer checklist before engagement closure and record outcomes without exposing secret values. State warranty, support duration, response expectations, and escalation contacts only as placeholders until the owner and legal advisors approve them. If any operations capability is not yet verified, record it as an open risk rather than assuming it is ready.

## 8. Feedback log and repeatable execution checklist

Purpose: capture client feedback and outcomes, then turn them into repeatable practice. The Product Manager, Delivery Manager, and Product QA provide readiness recommendations; the owner decides release and handover.

```text
Feedback / opportunity:          <source, date, summary>
Type:                           <defect / clarification / new opportunity / outcome observation>
Disposition:                    <board issue link, owner, status>
Post-delivery outcome review:    <outcome vs template 1 measures; evidence or limitation label>
Repeatable lessons:             <what to reuse or change next engagement>
PM readiness recommendation:    <product readiness note, evidence link>
DM readiness recommendation:    <delivery/handover readiness note, evidence link>
Product QA recommendation:      <acceptance evidence status and freshness>
Owner release / handover gate:  <owner decision, date, evidence link>
```

Give outcome evidence a clear label (Verified, Proxy, or Unavailable) as in `docs/metrics.md`; do not invent metrics. Feed repeatable lessons back to the appropriate owner for any playbook or role change rather than silently editing canonical files.

### Template index and reuse summary

| # | Template | Primary owner | Typical home |
| --- | --- | --- | --- |
| 1 | Engagement brief and onboarding | Product Manager / owner | Project notes; sanitised client copy |
| 2 | Scope/SOW summary and acceptance baseline | Business Analyst / owner | Spec summary and board issue |
| 3 | Estimate one-pager | Delivery Manager / owner | Planning artifact; commercial terms stay with owner |
| 4 | Delivery, milestone, and demo plan | Delivery Manager | Integrated plan and existing evidence milestones |
| 5 | Change and scope-control record | Delivery Manager | Existing issue or planning artifact |
| 6 | UAT and client acceptance record | Product QA / owner | Existing release or acceptance evidence |
| 7 | Handover and support-readiness pack | Delivery Manager / DevOps | Release record and handover comment |
| 8 | Feedback log and execution checklist | Product Manager / Delivery Manager | Board issue and outcome review |

These templates are references, not substitutes for the canonical roles, workflows, review rules, quality gates, or security boundaries. They add no tracker, board schema, or automatic approval; every contractual, data-handling, access, and release decision remains with the human owner and, where relevant, legal or commercial advisors.

### First-engagement dry-run checklist

- [ ] Confirm owner, coordinator, and client sponsor roles and decision authority in template 1.
- [ ] Confirm which templates are used, their storage location, and private versus client-shareable handling.
- [ ] Confirm no secrets, PII, real client data, or private board content appear in shared or tracked copies.
- [ ] Confirm contractual, confidentiality, data processing, IP, licence, warranty, payment, and liability items are placeholders referred to owner/legal, not commitments.
- [ ] Confirm no cloud provisioning, public exposure, client account creation, client-data processing, expenditure, or infrastructure expansion is implied or performed.
- [ ] Map chosen milestones to existing lifecycle evidence milestones and name the integration points with existing roles and workflows.
- [ ] Dry-run one realistic example per used template with the owner and record improvements as follow-up notes before adopting the templates for live client work.
- [ ] Confirm escalation paths, support boundaries, and acceptance/invalidation triggers are explicit drafts with owner ownership.
