# Skill: Design System & UX Standards

**Owners:** Product Designer (`design/ui-spec.md`, `design/tokens.json`), Frontend Developer (implementation), QA Engineer (accessibility & visual verification), Code Reviewer (token & primitive compliance)

## Purpose

Ensure every frontend screen consumes `design/tokens.json` and `design/ui-spec.md` consistently, handles every required UI and error state, meets WCAG 2.2 AA accessibility standards, and stays within responsive and performance budgets.

## When to Use

- Bootstrapping the shared UI foundation and token pipeline for a frontend app.
- Implementing any new screen, flow, form, modal, or reusable component.
- Reviewing UI changes for design fidelity, accessibility, compliance UX, or bundle regressions.

## Standards

### 1. Design Tokens & Shared Primitives

- **Single token source:** Transform `design/tokens.json` covering `color`, `typography`, `spacing`, `radius`, `elevation`, `zIndex`, `breakpoints`, and `motion` into CSS custom properties (e.g., `--color-surface-primary`, `--space-4`, `--radius-md`).
- **No magic values or inline overrides:** Feature code must reference semantic CSS custom properties only. Raw hex colors, ad-hoc pixel values, and one-off `style={{ ... }}` overrides are forbidden outside documented dynamic coordinates (such as charts or canvas containers).
- **Primitive reuse:** Build and reuse shared primitives (`Button`, `Input`, `Select`, `Modal`, `Banner`, `Table`, `Skeleton`) in `src/components/`. Do not re-implement form controls, dialogs, or alerts inside feature modules.

### 2. Required Screen & Component States

Every screen and interactive component must explicitly implement and test:

- **`default`:** Primary content and actions in steady state.
- **`loading`:** Accessible loading indicator or skeleton (`aria-busy="true"`) plus a double-submit guard that disables submit triggers while a mutation is in flight.
- **`empty`:** Clear explanation of why no data is present and a single primary next action when applicable.
- **Inline `validation error`:** Field-level messages linked to inputs plus a top-of-form summary for multi-field errors.
- **RFC 9457 `ProblemDetail` API errors:** Map structured errors to user-safe copy. Honor `429 Too Many Requests` `Retry-After` guidance (countdown or explicit wait message) and render a non-destructive degraded-service banner on `503 Service Unavailable`.
- **`not yet confirmed` (screens that submit a state-changing action):** When the outcome is unresolved, including after a timeout, say so, show neither success nor failure, tell the user what not to repeat, and keep resubmission disabled until the outcome is known. See [integrity and uncertain outcomes](../architecture/integrity-and-uncertain-outcomes.md).
- **`permission-denied` / unauthenticated:** Redirect unauthenticated users cleanly (preserving a validated same-origin return path) and render an explicit access-denied state without leaking restricted data.
- **`disabled`:** Visually distinct and non-interactive (`disabled` or `aria-disabled="true"` with explanation where helpful).

### 3. Accessibility Standards (WCAG 2.2 AA)

- **Contrast:** Maintain at least `4.5:1` for normal text and `3:1` for large text (`>= 18pt` or `14pt` bold), UI component boundaries, and focus indicators.
- **Target size:** Interactive pointer/touch targets must be at least `24x24` CSS px (WCAG 2.2 AA minimum), with `44x44` CSS px recommended for primary actions and mobile controls.
- **Focus visibility & non-obscured focus:** Every interactive element must show a clear `:focus-visible` ring and must never be obscured by sticky headers, footers, or floating overlays (`scroll-margin-top`/`scroll-margin-bottom`).
- **Dialogs & modals:** Trap keyboard focus inside open modals, close on `Escape` (unless an irreversible confirmation explicitly requires choice), and restore focus to the triggering element on close.
- **Forms:** Pair every control with an explicit `<label htmlFor>` (or `aria-labelledby`), set `aria-invalid="true"` on invalid fields, link error/hint text via `aria-describedby`, and move focus to the error summary or first invalid field on failed submit.
- **Live regions:** Use `aria-live="polite"` for routine status updates and async completions; reserve `aria-live="assertive"` or `role="alert"` strictly for urgent blocking errors and session-termination notices.
- **Motion & reflow:** Respect `@media (prefers-reduced-motion: reduce)` by disabling or simplifying non-essential transitions, and verify content reflows cleanly at `320px` CSS width / `400%` zoom without horizontal scrolling for reading content.

### 4. Irreversible & Compliance-Sensitive UX Guardrails

- **Explicit consequence copy:** State clearly what will happen, the effective duration or scope, and whether the action can be undone before the user confirms.
- **Intentional confirmation friction:** Require an explicit confirmation step (e.g., confirmation dialog, unchecked acknowledgment, or typed confirmation) for destructive or legally binding actions (such as permanent account closure, opt-out, or self-imposed restrictions).
- **Zero promotional chrome:** Restriction, opt-out, and account-closure flows must contain zero upsells, promotional banners, or retention dark patterns.
- **Immediate session-clear feedback:** When an action revokes access or ends a session, display a clear confirmation and reflect the cleared session immediately.

### 5. Responsive & Performance Budgets

- **Core Web Vitals:** Target `LCP <= 2.5s`, `INP <= 200ms`, and `CLS <= 0.1` on representative mid-tier devices.
- **Bundle budgets:** Enforce a CI production bundle-size budget, use route-level code splitting for heavy views, and treat budget regressions as build failures unless approved by an ADR.

## Steps

1. **Sync tokens:** Generate or update CSS custom properties from `design/tokens.json` before styling any screen.
2. **Audit primitives:** Check `src/components/` for existing primitives; extend or add shared primitives before building feature views.
3. **Implement all states:** Wire `default`, `loading`, `empty`, validation error, `ProblemDetail` (`429`/`503`/domain errors), `not yet confirmed` where it applies, `permission-denied`, and `disabled` states per `design/ui-spec.md`.
4. **Verify keyboard & screen-reader flow:** Tab through the entire flow, trigger form validation, open/close modals, and verify `320px` reflow and `prefers-reduced-motion`.
5. **Check budgets:** Run the production build and verify bundle size stays within the configured CI budget.

## Common Failure Modes

- Hardcoding hex colors or pixel spacing in feature CSS instead of consuming `design/tokens.json` variables.
- Leaving submit buttons active during async requests, allowing duplicate submissions.
- Hiding `:focus-visible` outlines (`outline: none`) or letting sticky headers cover focused inputs.
- Using `role="alert"` for non-urgent toasts, causing screen readers to interrupt user input.
- Placing promotional banners or retention prompts on opt-out, restriction, or deletion screens.

## Definition of Done

- [ ] All styling consumes CSS custom properties generated from `design/tokens.json` with zero raw hex/px magic values or one-off inline styles.
- [ ] All required states (`default`, `loading` with double-submit guard, `empty`, validation error, `ProblemDetail` including `429`/`503`, `not yet confirmed` where it applies, `permission-denied`, `disabled`) are implemented.
- [ ] Contrast (`>= 4.5:1` / `>= 3:1`), target size (`>= 24x24` px), `:focus-visible`, modal focus trap/restore, form ARIA wiring, live-region politeness, `prefers-reduced-motion`, and `320px` reflow pass verification.
- [ ] Irreversible or compliance-sensitive flows enforce consequence copy, confirmation friction, zero promotional chrome, and immediate session-clear feedback.
- [ ] Production build passes Core Web Vitals expectations and CI bundle-size budgets.
