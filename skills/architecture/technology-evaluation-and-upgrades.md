# Skill: Technology Evaluation and Upgrades

**Owners:** Architect (recommendation), developers and DevOps (execution), Security Reviewer (vulnerability triage)

## Purpose

Decide whether, when and how to adopt, replace or upgrade a language, framework, library or tool.

## When to Use

- A new dependency or platform is proposed.
- A version is deprecated, near end of support or affected by a vulnerability.

## Standards

- **Actual usage first:** the declared and resolved versions, end-of-life dates, transitive conflicts and the APIs and configuration used, taken from the code and build files.
- **Primary sources:** vendor release notes, support policy, licence text, advisories. Cite the address and date checked. Mark anything unverified and do not rely on it. Version facts are recorded with source and date in the relevant technology skill or [dependency notes](../../docs/dependency-deprecation-notes.md), never in a role file.
- **Urgency:**
  - **Immediate:** a vulnerability that applies to this usage (the Security Reviewer confirms that one does not; until then treat it as Immediate), an unsupported runtime, broken compatibility.
  - **Scheduled:** known removal version or support end within the planning horizon.
  - **Defer or watch:** new major lines, experimental features, little value. State the trigger to revisit.
- **Cost as well as benefit:** licence, compatibility of the runtime, build tool and dependencies, operational change, skills, exit cost.
- **Small reversible steps.** No milestone or preview releases in production without an explicit experiment.
- Modern idioms are worth adopting only when they improve safety or maintainability, or the old way is going away.

## Steps

1. Assess current usage ([codebase assessment](codebase-assessment.md)).
2. Gather sources; list breaking changes and deprecations that touch this usage.
3. For a new technology, compare it with what the stack already provides.
4. Check licence and compatibility.
5. Recommend one option with target, timing, main risk and rejected alternative.
6. Give ordered migration steps (with automated migration tools where they exist, for example OpenRewrite), verification using the repository's real checks (name their gaps) and rollback, including anything irreversible.

## Definition of Done

- [ ] Current usage has file references, with an inventory of deprecated items and their replacements and removal timelines.
- [ ] Every claim the recommendation rests on has a source and date.
- [ ] Urgency has a date or trigger.
- [ ] Verification and rollback are stated.
- [ ] Security-driven urgency is escalated to the Security Reviewer.
