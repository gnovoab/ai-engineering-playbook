# Skill: Interaction Design

**Owners:** Product Designer

## Purpose

Turn requirements into flows, structure, states and words that people can use and developers can build.

## When to Use

- A new or changed journey, screen, form, navigation or message.

## Standards

### Who owns what

The Product Manager says which journeys matter. The Requirements Analyst says what must happen and how it is accepted. The Product Designer says how the user experiences it. A gap in the first two goes back to its owner.

### Proportionate documentation

Match the record to the change. A small change needs a short note: what changes, the affected states, the words. A larger one adds as needed: journey, information architecture, wireframes, state table, interaction specification, tokens, handover notes. There are no word limits and no mandatory full document for a small change. These are contents, not separate files: record them in the project's UI specification (`design/ui-spec.md`) or the handover note.

### Users and evidence

- Label every unverified belief about users as an **assumption**, with what would confirm it.
- Reuse existing patterns and components before inventing new ones.

### Structure and flow

- Organise by the user's tasks and words, not by system structure.
- Show where the user is, how they got there and how to leave.
- Make features and content findable: clear navigation, search where there is much to search, and labels in the user's words.
- Remove steps, fields and decisions that serve no one. Do not ask twice for what is known, except for re-authentication or confirmation that security needs.
- Design the unhappy paths: cancel, back, interrupted, resumed, timed out, concurrent change.

### States

The required screen and component states are in [design-system-and-ux-standards](../frontend/design-system-and-ux-standards.md) §2. Also decide, where they can happen: success, partial data, stale data, offline, and result unknown (the request may or may not have happened; never show it as failed or succeeded). For an unknown result, say how it is resolved: check the outcome first, retry only as the same request, and offer no edited or new submission until the outcome is known ([resilience-patterns](../backend/resilience-patterns.md), [openapi-auth-and-state](../frontend/openapi-auth-and-state.md)).

### Words

- Lead with what matters. Use the user's words and no internal codes.
- Buttons name the action ("Delete report"), not "OK" or "Yes".
- Errors say what happened, what it means and what to do, without blame or leaked internals. Sign-in, recovery and access errors do not reveal whether an account or restricted item exists.

### Ethics and privacy

- Consent is specific, optional where it can be, unticked by default, and as easy to withdraw as to give.
- Ask only for data the task needs, say why, and say who sees it.
- No manipulative patterns: false urgency, guilt wording, hidden costs, preselected extras, obstructed cancellation.
- Consequence wording and safeguards for consequential, destructive and compliance-sensitive actions are in [design-system-and-ux-standards](../frontend/design-system-and-ux-standards.md) §4. Legal and compliance wording belongs to the project.

## Steps

1. State the user, goal and starting point; list assumptions.
2. Map the journey, including failure and return.
3. Sketch structure and low-detail wireframes (text is enough). Mock-ups are disposable, live only in authorised locations and are never production code.
4. Specify states, words, keyboard behaviour and focus ([accessibility](accessibility.md)).
5. Hand over: each acceptance criterion mapped to a screen or state, data needed from the API, open questions.

## Common Failure Modes

- Only the happy path designed.
- A rule invented where a requirement is missing.
- Placeholder words left for developers to write.

## Definition of Done

- [ ] Every acceptance criterion maps to a screen or state.
- [ ] Assumptions are labelled; open questions have an owner.
- [ ] A developer can build it without guessing anything material.
