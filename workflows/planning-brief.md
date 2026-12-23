# Planning Brief

For work that spans several parts. Not for small fixes.

## What the owner gives

- **Outcome:** what must be true when the work is done.
- **Why:** the reason it matters now.
- **Limits:** money, date, and what must not change.

## What happens next

1. **Plan first, no code.** In parallel and read-only, gather: board state, plus open designs and PRs from other lanes that touch the same parts. Architect, devops, security, and delivery manager each give their view.
2. **Challenge the estimate.** The delivery manager questions the estimate and names the smallest version that works.
3. **Specialists settle technical choices.** Ask the owner only about new spending, a real security risk, a product choice, or a step only the owner can do. Put these in one message with a recommendation.
4. **Review the design before any code starts.**
5. **Size each PR before it is written.** Every PR must fit under the size limit before work on it begins.

## Existing authority

- Lightweight paths: [engineering-lifecycle.md](engineering-lifecycle.md). Size limit (about 400 changed production lines unless the code owner approves another ceiling): [slice-delivery.md](slice-delivery.md).
- This brief adds no role, gate, tracker, label, or authority. Coordinator dispatch authority, SHA-bound review, and human gates are unchanged.
