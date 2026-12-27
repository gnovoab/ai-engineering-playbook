# Skill: Architecture Design

**Owners:** Architect (design), DevOps Manager (infrastructure), Security Reviewer (threat review)

## Purpose

Turn a need into a design that is proportionate, testable and explicit about what it trades away. Technology-neutral: version facts and product specifics live elsewhere.

## When to Use

- A new feature or change that moves a boundary, a data model, a contract or a quality target.
- A decision that is expensive to reverse.

For a change inside one module that alters none of these, a short note is enough.

## Standards

- **Simplest design that meets the stated targets.** A component, pattern or dependency is justified by a target or a risk, never by being well known.
- **Quality targets are measurable:** a number, a unit and the condition ("p95 under 300 ms at 20 requests per second"), each with the way it will be checked.
- **Boundaries follow the business:** group by capability; one owner per data set; other modules neither read nor write its storage directly, only through its public interface or events. Prefer high cohesion and few, explicit dependencies over shared layers.
- **Design tests:** cohesion, coupling and the SOLID principles. Model the domain: bounded contexts and the invariants each protects.
- **Communication:** choose synchronous or asynchronous and the integration pattern for each interaction, with the reason.
- **Scale and storage:** choose data store, cache (with invalidation) and messaging from the access pattern and stated load; say how the design scales.
- **Data:** name the source of truth, the transaction boundary and the consistency needed for each operation. Change schemas in compatible steps (add, migrate, remove).
- **Distributed work:** assume calls time out, messages repeat and arrive out of order, and outcomes can be unknown. For every action outside the system's control, say what makes a repeat safe and how an unknown outcome is settled; until it is settled it stays unresolved, never success or failure. A complete method for this is not yet in the framework: each such design needs review by the Principal Developer, with the Security Reviewer where money, identity or personal data are involved. Technology-specific patterns: [resilience](../backend/resilience-patterns.md), [concurrency](../backend/concurrency-and-security-hardening.md).
- **Security and privacy by design:** draw the trust boundaries; for each, list who can abuse what and the control that stops it, enforced on the trusted side. Classify personal data, minimise it, and state retention, access and logging.
- **Operability:** say how the design is observed, degraded and rolled back. See [observability](../backend/observability-setup.md). Infrastructure belongs to the DevOps Manager.
- **Frontend and backend (default):** a presentation-focused frontend over authoritative backend services.
  - Frontend: experience, interaction, rendering, presentation and formatting, temporary interface state, client performance, loading, empty, error and recovery states, immediate-feedback validation, consuming APIs and streams, showing authoritative outcomes. "Presentation-focused" means premium, fast, accessible and reliable engineering, not a simple frontend.
  - Backend: business rules and domain model, calculations, authoritative state, authentication and authorisation enforcement, transactions, persistence, business events, integrations, protected algorithms, authoritative validation and outcomes.
  - Business logic is not duplicated. Client validation never replaces server validation. The frontend never decides an outcome or a financial consequence.
  - Static delivery where appropriate. No extra production server, backend-for-frontend or duplicate API by default.
  - **Exceptions** (server-side rendering, session intermediary and the like) need a stated benefit, the cost in operation, security and duplication, and the alternative rejected. Framework support is not a reason. Show significant deviations to the Business Owner.
  - Frontend structure and state: [OpenAPI, auth and state](../frontend/openapi-auth-and-state.md).

## Steps

1. **State the problem, constraints and quality targets.** Note assumptions and open questions; do not fill gaps silently.
2. **Read what exists** with [codebase assessment](codebase-assessment.md) when the change touches existing code.
3. **Choose boundaries and data ownership,** then the interactions between them and their failure behaviour.
4. **Compare at least one realistic alternative** against the targets; record why it lost.
5. **Walk the failures and abuses:** what happens when each dependency is slow, down, wrong or repeated, or its outcome stays unknown, and how each boundary could be misused.
6. **Define fitness checks** that keep the decision true (dependency rules, contract tests, load or budget checks).
7. **Plan the change** as small reversible slices with migration and rollback.
8. **Record** significant decisions as an ADR (context, decision, alternatives, consequences). Diagram only what helps, using the context, container and component levels of the [C4 model](https://c4model.com/).

## Definition of Done

- [ ] Targets are measurable and each has a check.
- [ ] Boundaries, data owners and transaction boundaries are named.
- [ ] A rejected alternative and the reason are recorded.
- [ ] Failure, abuse and privacy cases have a control, or a named risk accepted by the person with authority to accept it.
- [ ] Each external state-changing action states its repeat guarantee and how an unknown outcome is settled, or is listed as unresolved; its independent review is recorded or marked not done.
- [ ] Migration and rollback steps are stated, and anything irreversible is named.
- [ ] Assumptions and open questions are listed.
