# First-Engagement Owner Decision Packet — 2026-12-20

**Purpose:** Concentrate the genuine owner gates that must be decided before any real first client engagement, client-data handling, environment access, external exposure, or contractual commitment. This packet is prepared from the synthetic dry run in [synthetic-engagement-dry-run-2026-12-20.md](synthetic-engagement-dry-run-2026-12-20.md) and the templates in [docs/engagement-playbook.md](../engagement-playbook.md).

**Boundary and status:** This is a decision aid, not legal, commercial, tax, or security advice. No decision below is approved, no client exists in this record, no client data or secrets are present, and all client names, signatories, amounts, dates, and contract references are placeholders. The human code owner remains the sole authority for commitments, pricing, legal terms, data processing, access, release, and risk acceptance; qualified legal or commercial advisors must review contract, confidentiality, data, IP, licence, warranty, payment, and liability items before anything is offered or signed.

**Safe default until decided:** If any applicable gate is undecided or its owner named, the default is **stop**: no client commitment, no legal acceptance, no client-data processing or storage, no cloud/account provisioning, no public exposure, no environment access, no expenditure, no credential/config change, and no board mutation. Preserve existing quality gates, security review, SHA-bound review, and human merge authority.

**Related context:** [gnovoab/ai-task-board#179](https://github.com/gnovoab/ai-task-board/issues/179) umbrella requirements/roadmap; [gnovoab/ai-engineering-playbook#80](https://github.com/gnovoab/ai-engineering-playbook/pull/80) merged engagement playbook; [gnovoab/ai-task-board#221](https://github.com/gnovoab/ai-task-board/issues/221) commercial readiness tracking; [docs/software-factory-requirements-baseline.md](../software-factory-requirements-baseline.md) SF-REQ-14 commercial requirements. No private board content is reproduced here.

## A. Decision summary

| ID | Gate | Decision required | Default while undecided | Owner decision status |
| --- | --- | --- | --- | --- |
| OD-01 | Contract | Approve contract vehicle, SOW scope summary, signatory, and legal review path for a specific real client | No SOW/contract, no signature, no commitment | Pending — `<owner>`/`<legal-advisor>` |
| OD-02 | Contract/commercial | Approve pricing, payment/invoice, expense, and change-order rules; confirm no expenditure without owner approval | No price, payment, expense, or paid commitment | Pending — `<owner>` |
| OD-03 | Contract/legal | Approve IP, licence, ownership, warranty, liability, indemnity, and remedy positions with qualified advisor | No IP/licence/warranty/liability commitment | Pending — `<owner>`/`<legal-advisor>` |
| OD-04 | Acceptance | Approve contractual acceptance/UAT procedure, signatory, and separation from internal Product QA evidence | No acceptance claim beyond synthetic rehearsal; no sign-off | Pending — `<owner>`/`<client-signatory>` |
| OD-05 | Acceptance/change control | Approve baseline acceptance criteria, change-control authority, and invalidation triggers for scope/artifact/environment changes | Baseline v1.0 synthetic only; CR-SYN-001 unapproved | Pending — `<owner>` |
| OD-06 | Acceptance/support | Approve warranty, support duration, response expectations, escalation contacts, and handover closure criteria | No support/warranty/escalation commitment | Pending — `<owner>`/`<legal-advisor>` |
| OD-07 | Confidentiality | Approve NDA/confidentiality terms, permitted disclosures, and storage/handling rules for any real client material | No client material stored or shared | Pending — `<owner>`/`<legal-advisor>` |
| OD-08 | Confidentiality/data | Approve data classification, client-data processing/storage/retention/deletion, PII rules, and any data-processing terms | No client data or PII processed; synthetic data only | Pending — `<owner>`/`<legal-advisor>` |
| OD-09 | Environment/security | Approve the specific controlled non-production environment, synthetic-data-only rule, least-privilege/time-bound/auditable/revocable access, and environment owner | No client environment or access; local synthetic work only | Pending — `<owner>`/`<security-reviewer>`/`<devops>` |
| OD-10 | Environment/commercial | Approve whether any cloud provisioning, infrastructure expansion, public exposure, or expenditure is authorised and who owns it | None authorised; no provisioning/exposure/spend | Pending — `<owner>` |
| OD-11 | Environment/security | Approve client account/credential handling, secret storage, access revocation/transfer at closure, and no secret values in docs/board/chat | No client accounts/tokens/credentials created | Pending — `<owner>`/`<security-reviewer>` |
| OD-12 | Security/quality gates | Approve required security review/threat-model scope, dependency/OWASP/secret-scan gates, and preserved existing quality gates | Existing gates unchanged; no waiver; required checks stay green | Pending — `<owner>`/`<security-reviewer>` |
| OD-13 | Security/risk | Approve any risk acceptance or waiver path for a real engagement; none is assumed or pre-approved here | No waiver or risk acceptance granted | Pending — `<owner>` |
| OD-14 | Assurance/visibility | Approve independent Product QA level and non-production evidence expectations, and owner review before any sanitised client-shareable artifact is shared | No Product QA evidence claim; no external share/publication | Pending — `<owner>`/`<product-qa>` |

## B. Contract gates (OD-01 to OD-03)

**OD-01 — Contract vehicle, SOW, signatory, and legal review**

- **Decision required:** Name the real client engagement scope, contract/SOW vehicle, authorised signatory, and the qualified adviser who reviews the document before it is offered or signed.
- **Why now:** Template 2 in the engagement playbook is only a readable summary; it is not a contract, and agents must not state contractual terms as commitments.
- **Considerations / inputs:** `<client-legal-name>` and `<client-signatory>` placeholders; `<sow-draft-reference>` and version; `<owner>` authority; `<legal-advisor>` review record; scope/exclusions from the synthetic template 2 as a starting drafting aid only.
- **Safe default:** No SOW or contract text offered, no signature, no commitment.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`.

**OD-02 — Pricing, payment/invoice, expenses, and change orders**

- **Decision required:** Confirm pricing basis, payment/invoice timing, expense policy, and how approved scope changes affect price and schedule; confirm no estimate range in template 3 is shared as a price without owner approval.
- **Why now:** The dry-run estimate is an internal effort band with uncertainty only; commercial terms remain owner decisions.
- **Considerations / inputs:** Internal effort range and re-check date in the synthetic record; `<pricing-model>` placeholder; `<currency-and-amounts>` placeholder; change-order procedure aligned with template 5; explicit no-spend rule until approved.
- **Safe default:** No price, discount, fixed fee, payment schedule, expense, or expenditure stated or incurred.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`.

**OD-03 — IP, licence, ownership, warranty, liability, and remedies**

- **Decision required:** Confirm the owner/legal position on deliverable ownership, third-party/open-source licences, warranty, liability, indemnity, and remedies, with qualified adviser input. Do not invent contractual wording.
- **Why now:** These terms must be settled before client reliance; the playbook templates deliberately keep them as placeholders.
- **Considerations / inputs:** `<licence-and-ip-position>` placeholder; open-source/component inventory if any; `<warranty-position>` placeholder; `<liability-position>` placeholder; `<remedies-position>` placeholder.
- **Safe default:** No ownership, licence, warranty, liability, or remedy commitment.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<legal-advisor>`.

## C. Acceptance gates (OD-04 to OD-06)

**OD-04 — Contractual acceptance/UAT procedure and signatory**

- **Decision required:** Define the real client UAT scope, acceptance procedure, signatory, evidence expectations, and how client UAT stays distinct from independent Product QA evidence.
- **Why now:** Template 6 separates Product QA from client UAT; neither replaces the other, and acceptance cannot be implied from internal checks.
- **Considerations / inputs:** Acceptance criteria reference `<acceptance-baseline-id>`; `<client-signatory>`; environment/data gate OD-09/OD-08; approved UAT scripts location `<location>`; sign-off invalidation triggers.
- **Safe default:** No client acceptance, sign-off, or contractual acceptance claim; synthetic rehearsal is not acceptance.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`.

**OD-05 — Acceptance baseline, change control, and invalidation triggers**

- **Decision required:** Approve the baseline version, change-request approval authority, and invalidation triggers for new artifact SHA, scope change, environment/data change, or stale evidence; decide or defer the synthetic CR example.
- **Why now:** Template 5 and section 8 of the dry run show how changes invalidate prior acceptance evidence; the boundary must be explicit before work starts.
- **Considerations / inputs:** Baseline v1.0 and AC-01 to AC-05 as synthetic examples; `<change-request-authority>`; `<acceptance-expiry>`; CR-SYN-001 is a dry-run draft only and grants nothing.
- **Safe default:** Baseline stays draft; unapproved changes are not accepted and prior evidence is not treated as valid for changed scope.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`.

**OD-06 — Warranty, support boundary, escalation, and closure**

- **Decision required:** Define warranty/support duration, response expectations, escalation contacts, and handover closure criteria, or explicitly record that none are offered.
- **Why now:** Template 7 keeps warranty/support/escalation as placeholders; handover must state support boundaries honestly.
- **Considerations / inputs:** `<warranty-support-boundary>`; `<support-hours>`; `<escalation-contact-placeholder>`; access revocation/transfer checklist owner; residual-risk owner.
- **Safe default:** No warranty or support commitment; no real contact details recorded.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<legal-advisor>`.

## D. Confidentiality and data gates (OD-07 to OD-08)

**OD-07 — NDA, confidentiality, and permitted disclosure**

- **Decision required:** Confirm whether an NDA or confidentiality terms are required, who signs, what may be disclosed, and how private working notes versus client-shareable versions are reviewed before sharing.
- **Why now:** The playbook permits separate private and sanitised client-shareable versions; owner review is required before sharing and before storing client material.
- **Considerations / inputs:** `<nda-reference>` placeholder; `<confidentiality-scope>`; `<owner-review-before-share>`; rule that secrets, PII, real client data, and private board content never enter tracked docs, PRs, issues, or chats.
- **Safe default:** No NDA accepted or signed, no client material stored, no client-shareable copy shared.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<legal-advisor>`.

**OD-08 — Client-data classification, processing, retention, and deletion**

- **Decision required:** Confirm the data classification of any real client material, whether client data or PII will be processed at all, and the approved storage, access, retention, deletion, and data-processing terms if so.
- **Why now:** The dry run is synthetic-only; real client data processing requires explicit owner/legal authorisation and a separately approved environment.
- **Considerations / inputs:** `<data-classification>`; `<data-processing-terms-reference>`; `<retention-period>`; `<deletion-procedure>`; `<pii-assessment>` placeholder; no raw client data in tracked docs or board.
- **Safe default:** No client data or PII processed, stored, or shared; synthetic data only.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<legal-advisor>`.

## E. Environment and access gates (OD-09 to OD-11)

**OD-09 — Controlled non-production environment and access boundary**

- **Decision required:** Approve a specific non-production environment for demo/UAT/Product QA (if needed), with synthetic-data-only constraint, time-bound least-privilege auditable revocable access, named environment owner, and explicit exclusions for production, deployment, secret, and administrative rights.
- **Why now:** Product QA and UAT evidence require a controlled non-production environment; none exists for the synthetic dry run, so Product QA evidence is Unavailable.
- **Considerations / inputs:** `<environment-reference>` placeholder; `<environment-owner>`; `<access-recipients-and-duration>`; `<synthetic-data-plan>`; security review input from OD-12; no assumption that client environments, cloud capacity, or accounts exist.
- **Safe default:** No environment access or creation; local synthetic work only; Product QA remains Unavailable.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<security-reviewer>`/`<devops>`.

**OD-10 — Cloud provisioning, infrastructure expansion, and public exposure**

- **Decision required:** Confirm whether any cloud resource, infrastructure expansion, public exposure, or paid service is authorised for the engagement, and who bears any cost and approval.
- **Why now:** The engagement playbook boundary forbids provisioning, expenditure, or external exposure as a side effect; the dry run did none of these.
- **Considerations / inputs:** `<provisioning-request-reference>` (if any); `<cost-owner>`; `<expiry-or-teardown-plan>`; explicit owner spend approval separate from this packet if required.
- **Safe default:** No cloud provisioning, infrastructure expansion, public exposure, or expenditure.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`.

**OD-11 — Client accounts, credentials, secret handling, and revocation**

- **Decision required:** Approve how any client accounts/tokens/credentials are created, stored, used, and revoked or transferred at closure; confirm secret values never appear in docs, board, PRs, or chats and that an access revocation checklist is completed before closure.
- **Why now:** Template 7 requires an access revocation/transfer checklist recorded without exposing secret values; no accounts or credentials were created in the dry run.
- **Considerations / inputs:** `<account-owner>`; `<secret-storage-method>` placeholder; `<revocation-checklist-location>`; `<transfer-recipient>`; security review input from OD-12.
- **Safe default:** No client accounts, tokens, or credentials created; no secret values recorded.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<security-reviewer>`.

## F. Security and assurance gates (OD-12 to OD-14)

**OD-12 — Security review, threat model, and preserved quality gates**

- **Decision required:** Confirm the security review/threat-model scope required before any real client work (auth/session, exposed endpoints, dependencies/supply chain, secret scanning, data flows), and confirm existing quality gates, SHA-bound reviews, and human merge authority remain preserved and are not weakened.
- **Why now:** Existing security/assurance gates are non-negotiable and apply proportionately to real engagement scope; the synthetic dry run cannot substitute for them.
- **Considerations / inputs:** `<security-review-scope>`; trigger conditions for Security Reviewer and Principal Developer review; required checks `<required-checks>` in the target project repository; `<threat-model-reference>` if applicable; no control bypass.
- **Safe default:** Existing gates apply unchanged; no client work begins without required security review; no waiver.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<security-reviewer>`.

**OD-13 — Risk acceptance and waiver authority**

- **Decision required:** Confirm that only the owner may accept residual risk or approve a documented waiver, and state any pre-approved limits; no blanket waiver is granted by this packet.
- **Why now:** Handover and delivery readiness require residual risks recorded with owners and explicit acceptance rather than assumed readiness.
- **Considerations / inputs:** `<residual-risk-list>` from the real engagement; `<waiver-required-conditions>`; any override must follow the documented override path in `workflows/pr-review-loop.md` and be recorded on the PR; none granted by references to this packet.
- **Safe default:** No residual-risk acceptance or waiver; unresolved Blocker/Critical/High findings block according to existing merge rules.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`.

**OD-14 — Product QA level, evidence freshness, and client-shareable artifact review**

- **Decision required:** Approve the applicable Product QA verification level and environment/data prerequisites for a real engagement, and confirm owner review of any sanitised client-shareable artifact before external sharing or publication.
- **Why now:** Product QA evidence must be independent, artifact/environment-bound, fresh, and distinct from client UAT; external publication or client sharing requires human approval and removal of internal board content, credentials, strategy notes, and personal data.
- **Considerations / inputs:** `<product-qa-level-and-journeys>`; `<evidence-freshness-rule>`; `<shareable-artifact-review-record>`; OD-09 environment gate; no client data in shared artifacts; no cross-runtime communication or tracker created by this packet.
- **Safe default:** No Product QA evidence claim; no external sharing/publication; synthetic internal records only until owner approves.
- **Decision record:** Decision `<approve / reject / defer>`; conditions `<conditions>`; date `<date>`; evidence link `<link>`; approver `<owner>`/`<product-qa>`.

## G. Owner sign-off and preconditions for live engagement

**Preconditions before any real first engagement:**

- Every applicable OD item above is recorded as approved by the authorised owner (and qualified adviser where applicable), with conditions and scope identified; undecided items keep their safe default.
- A real client brief, baseline, estimate, change rule, and acceptance/UAT procedure are completed with real (owner-approved) inputs rather than synthetic placeholders, with no secrets, PII, client data, or private board content in tracked copies.
- The owner confirms whether the synthetic dry run is accepted as sufficient to adopt the playbook templates for live client work, records follow-up lessons, and authorises any publication through the existing coordinator/PR workflow. This dry run does not itself adopt the templates as standard or authorise a live engagement.
- Existing security review, quality gates, SHA-bound review, human merge authority, and release/handover gates remain preserved; no cloud provisioning, expenditure, external exposure, legal commitment, or infrastructure expansion occurs without separate explicit owner approval.

**Owner sign-off placeholder:**

| Field | Placeholder |
| --- | --- |
| Owner | `<owner>` |
| Date | `<date>` |
| Decision summary / approved OD IDs and conditions | `<decision-summary-or-link>` |
| Playbook adoption for live use | `<adopt / pilot-only / defer>` |
| Authorised next step (if any) | `<step>` |
| Evidence link | `<link>` |

No client commitments, contractual terms, legal advice, pricing, sign-off, or approval are recorded in this packet; all fields above remain placeholders pending the human owner and qualified advisers.
