# Skill: AI Interaction Design

**Owners:** Product Designer

## Purpose

Design interfaces where people understand what an AI did, is doing and may do, and stay in control.

## When to Use

- Features that generate, recommend, decide or act using AI; long-running or agent tasks; approvals and status views. Technical design of AI systems belongs to the Architect.

## Standards

- **Set expectations:** say what it can and cannot do, and mark AI-produced content and actions.
- **Verified versus reported:** never show an AI's claim of success as a confirmed outcome. Show separately: checked by evidence, reported by the agent, not checked, unknown.
- **Progress and ownership:** show the goal, current step, who or what owns it, last update time and what happens next. Silence must not look like progress.
- **Blockers:** state what is blocked, why, what still continues, and who can unblock it.
- **Approvals:** show the exact action, target and content, its consequences, whether it can be undone, and what happens if the person does not decide. No preselected approval, no bundling of unrelated actions, and no default to yes on timeout. Show the real pending action, not the AI's summary of it. No answer means the action does not run. An approval applies to the action and target version shown: if either changed or the approval expired, ask again, and resuming does not renew it. The system that performs the action enforces the approval; the screen alone is not a control.
- **Control:** people can stop, pause, correct, undo where possible and take over. Say what stopping does not reverse.
- **Interruption and recovery:** after a break, show what completed, what did not, what is uncertain and what is safe to retry.
- **Uncertainty:** show it where it changes what a person should do, in words; do not invent precision.
- **Cognitive load and notifications:** interrupt only for a needed decision or a material change; batch the rest; one clear action per message; state first.
- **Privacy:** before sending, say what goes to a model or third party; send only what the task needs and never credentials; say what is kept and how to remove it. Consent rules are in [interaction-design](interaction-design.md#ethics-and-privacy).

## Steps

1. List the actions the AI can take, rank them by consequence and reversibility, and set which need a person.
2. Design status, approval, failure, interruption and resume views.
3. Inspect the design (this is not user testing): could someone who sees only it say the state, what is verified, what they must decide and what happens if they do not?

## Common Failure Modes

- "Done" shown for work that was only attempted.
- Approval prompts so frequent or vague that people accept without reading.

## Definition of Done

- [ ] Verified, reported and unknown results are visibly different.
- [ ] Every consequential action has an explicit approval and a stated consequence.
- [ ] A person can stop the work and resume understanding it.
