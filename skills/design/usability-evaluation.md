# Skill: Usability Evaluation

**Owners:** Product Designer (assessing an existing interface), Product QA (independent review of the built experience)

## Purpose

Find usability problems in an existing interface or a design, and say exactly how sure you are.

## When to Use

- Before redesigning an existing journey; reviewing a design or a built screen.

## Standards

### Evidence and honesty

- **Observed:** seen in a running interface, or visible in a screenshot (which shows no keyboard, focus or announcement behaviour). **Inspected:** read from code or specification. **Assumed:** neither. Label each finding.
- An agent's or expert's inspection is never reported as user testing. Only real people using the product give user evidence.
- Never report a check as performed unless the tool or capability was confirmed to work and the check ran. Otherwise say **not checked** and why.
- No one evaluates their own design as the independent review.
- Use synthetic data; keep personal data, tokens and secrets out of screenshots and findings.

### Heuristics

Check: status is visible; words match the user's world; users can undo and leave; consistency; errors are prevented; choices are visible rather than recalled; frequent tasks are efficient; no irrelevant content; errors are recoverable; help is available where needed. These follow widely used usability heuristics (Nielsen).

### Severity

| Severity | Meaning |
| --- | --- |
| Blocker | A user cannot finish the task, or risks harm, loss or exposure |
| High | Many users will fail or make serious errors |
| Medium | Slows or confuses; a workaround exists |
| Low | Polish |

These rate effect on users. They are not pull request review severities or a merge gate.

## Steps

1. State the user, the tasks, the version and what you can actually observe.
2. Walk each task, including errors, empty and interrupted states, at narrow and wide sizes.
3. Check the heuristics and [accessibility](accessibility.md).
4. Record each finding: what happens, where, evidence label, severity, effect on the user, proposed fix.
5. Rank, and say what was not covered and what only user testing could settle.

## Common Failure Modes

- Preferences reported as problems.
- Findings from code presented as seen behaviour.

## Definition of Done

- [ ] Every finding has a location, evidence label and severity.
- [ ] Limits of the evaluation are stated.
