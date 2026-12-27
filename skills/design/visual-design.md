# Skill: Visual Design

**Owners:** Product Designer

## Purpose

Make the important thing obvious, keep the interface consistent and stay readable at every size.

## When to Use

- Layout, visual hierarchy, typography, colour, spacing, responsive behaviour, tokens, tables, charts or dashboards.

## Standards

- **Follow the product first.** Its brand, tokens and existing components win; they live in the project repository. Set a visual direction only where none exists, and state who it is for and what it should feel like.
- **Hierarchy:** one primary action per view. Show importance through position, size, weight and space before colour. Group related things by proximity.
- **Typography:** a small type scale, comfortable line length (about 45 to 90 characters for running text) and line height; no long passages in capitals or centred.
- **Colour:** semantic roles (surface, text, action, success, warning, danger), each paired with a text or icon cue. Contrast thresholds are in [accessibility](accessibility.md).
- **Spacing and layout:** one spacing scale; align to a grid; leave space rather than adding borders.
- **Responsive:** design the narrowest width first. Say what reflows, stacks, hides behind disclosure or changes form. Never remove a capability on small screens without a stated reason.
- **Tokens:** name by purpose, not appearance; no raw values in specifications. Implementation rules are in [design-system-and-ux-standards](../frontend/design-system-and-ux-standards.md) §1.
- **Tables:** align numbers and use consistent units and precision; keep headers visible; define sorting, filtering, empty, and narrow-screen behaviour.
- **Charts:** choose by the question (compare: bar; change over time: line; part of a whole: stacked bar; relationship: scatter). Label directly, start bar axes at zero, state units, source and time of data, and give a text or table equivalent.
- **Dashboards:** each item answers a named question or prompts an action. Show what needs attention first and how old the data is.

## Steps

1. Identify the user's primary task and the information it needs.
2. Order content by importance, then choose layout and tokens.
3. Check narrow, wide, long content, empty and translated-length cases.

## Common Failure Modes

- Everything emphasised, so nothing is.
- A new colour or spacing value for one screen.
- Decoration that carries meaning only for people who see colour.

## Definition of Done

- [ ] The primary action is evident at narrow and wide sizes.
- [ ] Every value maps to a token or a proposed new one with a reason.
