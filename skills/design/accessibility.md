# Skill: Accessibility

**Owners:** Product Designer (designs for it), Frontend Developer (implements), QA Engineer (technical verification, including keyboard and screen reader), Product QA (independent review of the built experience)

## Purpose

One source for web accessibility requirements and how each is checked. The baseline is WCAG 2.2 Level A and AA. Criterion numbers and titles refer to the W3C Recommendation of 12 December 2024 (<https://www.w3.org/TR/WCAG22/>, checked 27 December 2026). The wording of each check is ours; the Recommendation is authoritative.

## When to Use

- Designing, building, reviewing or testing any user interface.

## Standards

### 1. What a check may claim

- **Manual:** a person or agent must inspect or operate the interface. **Both:** a tool finds some failures and manual checking is still needed. No criterion is shown to be met by automation alone.
- A clean automated scan is not conformance. Which criteria a tool covers depends on its version and configuration; check before relying on it.
- Report each criterion as met, not met, not applicable or not checked, and label each result with its evidence: observed or inspected. A criterion that can only be judged by operating the interface stays **not checked** without a run; not checked is not a pass. Reporting rules are in [usability-evaluation](usability-evaluation.md#evidence-and-honesty).

### 2. Perceivable

| SC | Title | Level | Check | What to confirm |
| --- | --- | --- | --- | --- |
| 1.1.1 | Non-text Content | A | Both | Images, icons and controls have a useful text alternative; decoration is hidden from assistive technology |
| 1.2.1 | Audio-only and Video-only (Prerecorded) | A | Manual | A transcript or equivalent exists |
| 1.2.2 | Captions (Prerecorded) | A | Both | Accurate captions |
| 1.2.3 | Audio Description or Media Alternative (Prerecorded) | A | Manual | Visual information is described or given as text |
| 1.2.4 | Captions (Live) | AA | Manual | Live audio in synchronised media is captioned |
| 1.2.5 | Audio Description (Prerecorded) | AA | Manual | Video has audio description |
| 1.3.1 | Info and Relationships | A | Both | Headings, lists, tables, labels and groups exist in structure, not only visually |
| 1.3.2 | Meaningful Sequence | A | Manual | Reading order matches meaning |
| 1.3.3 | Sensory Characteristics | A | Manual | Instructions do not rely only on shape, colour, position or sound |
| 1.3.4 | Orientation | AA | Both | Works in portrait and landscape unless one is essential |
| 1.3.5 | Identify Input Purpose | AA | Both | Fields for the user's own data declare their purpose (autocomplete) |
| 1.4.1 | Use of Color | A | Both | Colour is never the only cue |
| 1.4.2 | Audio Control | A | Both | Sound that starts by itself and lasts over 3 seconds can be stopped or turned down |
| 1.4.3 | Contrast (Minimum) | AA | Both | Text 4.5:1; large text (18pt, or 14pt bold) 3:1 |
| 1.4.4 | Resize Text | AA | Both | Text reaches 200% without losing content or function |
| 1.4.5 | Images of Text | AA | Manual | Real text is used instead of pictures of text |
| 1.4.10 | Reflow | AA | Manual | At 320 CSS px width (256 px height for horizontally scrolling content), no two-way scrolling except where layout is essential |
| 1.4.11 | Non-text Contrast | AA | Manual | Control boundaries, states, focus indicators and meaningful graphics reach 3:1 |
| 1.4.12 | Text Spacing | AA | Both | User-increased line, paragraph, letter and word spacing loses nothing |
| 1.4.13 | Content on Hover or Focus | AA | Manual | Content shown on hover or focus can be dismissed and hovered, and stays until dismissed, hover or focus leaves, or it is no longer valid |

### 3. Operable

| SC | Title | Level | Check | What to confirm |
| --- | --- | --- | --- | --- |
| 2.1.1 | Keyboard | A | Both | Everything works by keyboard |
| 2.1.2 | No Keyboard Trap | A | Manual | Focus can always leave |
| 2.1.4 | Character Key Shortcuts | A | Manual | Single-character shortcuts can be turned off, remapped or need focus |
| 2.2.1 | Timing Adjustable | A | Both | Time limits can be removed, adjusted or extended, unless essential. Session limits follow the project's security policy: warn, and offer extension within it |
| 2.2.2 | Pause, Stop, Hide | A | Both | Moving or auto-updating content can be paused or hidden |
| 2.3.1 | Three Flashes or Below Threshold | A | Manual | Nothing flashes more than three times a second above the threshold |
| 2.4.1 | Bypass Blocks | A | Both | Repeated blocks can be skipped |
| 2.4.2 | Page Titled | A | Both | The title says what the page is |
| 2.4.3 | Focus Order | A | Manual | Focus moves in a meaningful order, including after dialogs and route changes |
| 2.4.4 | Link Purpose (In Context) | A | Both | A link's purpose is clear from it and its context |
| 2.4.5 | Multiple Ways | AA | Manual | More than one way to find a page, unless it is a step in a process |
| 2.4.6 | Headings and Labels | AA | Manual | They describe their topic or purpose |
| 2.4.7 | Focus Visible | AA | Manual | Keyboard focus is visible |
| 2.4.11 | Focus Not Obscured (Minimum) | AA | Manual | A focused element is not entirely hidden by overlaid content |
| 2.5.1 | Pointer Gestures | A | Manual | Multipoint or path gestures can be done with a single pointer without a path, unless essential |
| 2.5.2 | Pointer Cancellation | A | Manual | An action does not fire on press alone without a way to abort or undo |
| 2.5.3 | Label in Name | A | Both | The accessible name contains the visible label |
| 2.5.4 | Motion Actuation | A | Manual | Motion input has a control alternative and can be disabled |
| 2.5.7 | Dragging Movements | AA | Manual | Dragging has a single-pointer alternative |
| 2.5.8 | Target Size (Minimum) | AA | Both | Targets are 24×24 CSS px or meet a stated exception, such as spacing |

### 4. Understandable and robust

| SC | Title | Level | Check | What to confirm |
| --- | --- | --- | --- | --- |
| 3.1.1 | Language of Page | A | Both | The page language is set correctly |
| 3.1.2 | Language of Parts | AA | Both | Passages in another language are marked |
| 3.2.1 | On Focus | A | Manual | Focus alone changes no context |
| 3.2.2 | On Input | A | Manual | Changing a value changes no context without warning |
| 3.2.3 | Consistent Navigation | AA | Manual | Repeated navigation keeps its relative order |
| 3.2.4 | Consistent Identification | AA | Manual | The same function has the same name everywhere |
| 3.2.6 | Consistent Help | A | Manual | Help appears in the same relative place across pages |
| 3.3.1 | Error Identification | A | Both | The field in error is identified and the error described in text |
| 3.3.2 | Labels or Instructions | A | Both | Inputs have labels or instructions |
| 3.3.3 | Error Suggestion | AA | Manual | A known correction is suggested unless that would harm security or purpose |
| 3.3.4 | Error Prevention (Legal, Financial, Data) | AA | Manual | Submissions can be reversed, checked or confirmed |
| 3.3.7 | Redundant Entry | A | Manual | Information already given in a process is filled in or selectable, except where re-entry is essential, needed for security, or the earlier value is no longer valid |
| 3.3.8 | Accessible Authentication (Minimum) | AA | Manual | No memory or puzzle test without an alternative or help (object recognition and the user's own content are allowed at AA); paste and password managers work |
| 4.1.2 | Name, Role, Value | A | Both | Custom controls expose name, role, state and value |
| 4.1.3 | Status Messages | AA | Manual | Status changes are announced without moving focus |

4.1.1 Parsing is obsolete and removed in WCAG 2.2.

### 5. Cognitive accessibility

Good practice beyond the criteria above; report it as usability findings, not conformance failures.

- Plain words, one idea per message, and the same term for the same thing.
- Few choices at once; the next action is obvious.
- Nothing has to be remembered from an earlier screen.
- Work survives interruption, and mistakes can be undone.

## Steps: manual keyboard and screen-reader check

1. Record the build, browser, screen reader and versions, viewport and zoom.
2. Put the pointer aside. Complete each task with Tab, Shift+Tab, Enter, Space, arrows and Escape; note traps, order, visibility and unreachable controls.
3. With the screen reader, read each page in order (reading order, text alternatives), then move by headings, landmarks, links, tables and form controls; check names, roles, states and errors. Close each dialog and check focus returns.
4. Trigger validation errors, loading, async updates and dialogs; check what is announced and where focus goes.
5. Repeat at 320 px width and at 200% text size, and with reduced motion on.
6. Record findings by criterion with steps to reproduce and a fix.

If you cannot run a screen reader or operate a browser, say which steps were **not checked** (section 1).

## Definition of Done

- [ ] Every applicable criterion is marked met, not met, not applicable or not checked.
- [ ] Manual steps state what was run and with which tools.
