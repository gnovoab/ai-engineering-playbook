# Skill: Implementation and Domain Design

**Owners:** Backend Developer

## Purpose

Turn approved requirements and design into code whose business rules are easy to find, hard to break and cheap to change. Applies to any language; framework specifics live in the framework skills.

## When to Use

- Implementing business behaviour, modelling a domain or refactoring.
- Business boundaries, data ownership and store choice are design decisions: raise them with the Architect.

## Standards

### Clean code, modularity and simplicity

- Write clean code: names that say intent, small focused units, no hidden side effects, comments for why rather than what.
- **Modularity and SOLID:** one reason to change per module; extend behaviour without editing stable code where variation is real; a substitute honours the contract it replaces; interfaces stay narrow; policy depends on abstractions, not on details.

- Choose the simplest design that meets the need. Add an abstraction when a second real case or a test seam needs it, not for a guess about the future.
- High cohesion, low coupling: keep what changes together in one place; depend on narrow interfaces.
- Keep the domain apart from transport, storage and vendors. Business rules run and are tested without a web server or database.
- Use patterns by the problem they solve, and follow the pattern the codebase already uses unless it is the problem.
- Prefer a maintained library to hand-written infrastructure, within the architecture's choices.

### Domain-driven design: strategic

- **Ubiquitous language:** use the business's terms in code, tests and messages; one term per concept inside a boundary.
- **Bounded context:** a term may mean something else elsewhere. Translate at the edge; do not share one model across contexts.
- Put most modelling effort where the business differs from others. Do not model simple record keeping as a rich domain.

### Domain-driven design: tactical

- **Value object:** immutable, compared by value, valid from construction (money, quantity, date range).
- **Entity:** has identity and a lifecycle; its state changes only through its own operations.
- **Aggregate:** the boundary within which invariants hold at commit. Keep it small; refer to other aggregates by identity; change one per transaction unless an invariant truly spans them.
- **Domain service:** behaviour that belongs to no single object.
- **Domain event:** a past-tense fact other parts may act on. It is not a command. Delivering it after commit follows the outbox rules in [concurrency-and-security-hardening](concurrency-and-security-hardening.md).

### Invariants and defensive programming

- State each business invariant, give it one authoritative definition and test it. The server enforces authorisation, invariants and calculations whatever the client does.
- An in-memory check does not hold under concurrent writes. Back it in the store (guarded update, unique constraint, version check or lock) and test it against the real database. That enforcement is not duplication, and where the two guidances differ the [concurrency skill](concurrency-and-security-hardening.md) wins.
- Validate at trust boundaries; inside them, make invalid states unrepresentable where the language allows.
- Fail early with a specific error inside the system; at the trust boundary return a safe error without internal detail. Never swallow one or turn a failure into an empty success.
- Model lifecycle states explicitly and reject transitions that are not allowed.

### Refactoring and technical debt

- Keep refactoring and behaviour changes apart, as [slice-delivery](../../workflows/slice-delivery.md) requires.
- Cover behaviour with tests before refactoring code that has none.
- Record debt taken on (what, why, risk, when to repay) on the task board through `delivery-lead`, not only in a pull request.

## Steps

1. List the requirement's rules, invariants, states and failure cases; return gaps to their owner.
2. Name the concepts in the business's words and find the boundary that owns each rule.
3. Write failing tests for the rules, then the smallest code that passes.
4. Connect transport and storage at the edges, using the related skills for [resilience](resilience-patterns.md) and [concurrency](concurrency-and-security-hardening.md).

## Common Failure Modes

- Rules spread across controllers, queries and clients, enforced differently in each.
- Data objects with no behaviour and a service holding every rule.
- Layers and interfaces that only pass calls through.

## Definition of Done

- [ ] Each invariant has one definition and a test that fails without it; contended ones are tested against the real database.
- [ ] Domain tests run without web or database.
- [ ] Names match the business language.
