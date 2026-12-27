# Skill: Implementation and Domain Design

**Owners:** Backend Developer

## Purpose

Turn approved requirements and design into code whose business rules are easy to find, hard to break and cheap to change. Applies to any language; framework specifics live in the framework skills.

## When to Use

- Implementing business behaviour, modelling a domain or refactoring.
- Business boundaries, data ownership and store choice are design decisions: raise them with the Architect.

## Standards

### Simplicity and structure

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
- **Domain event:** a past-tense fact other parts may act on. It is not a command.

### Invariants and defensive programming

- State each business invariant, enforce it in one place and test it. The server enforces authorisation, invariants and calculations whatever the client does.
- Validate at trust boundaries; inside them, make invalid states unrepresentable where the language allows.
- Fail early with a specific error. Never swallow one or turn a failure into an empty success.
- Model lifecycle states explicitly and reject transitions that are not allowed.

### Refactoring and technical debt

- Change structure or behaviour in a step, not both.
- Cover behaviour with tests before refactoring code that has none.
- Record debt taken on: what, why, the risk and when to repay it.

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

- [ ] Each invariant has one home and a test that fails without it.
- [ ] Domain tests run without web or database.
- [ ] Names match the business language.
