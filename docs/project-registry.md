# Project Registry

## Purpose

This is the minimal deterministic mapping used by `task-coordinator` for board routing. Every task has one authoritative board for its task-management fields. This registry is the canonical routing source under [ADR-0003](decisions/0003-task-management-option-d-governance.md); it introduces no new infrastructure and makes no live board configuration change.

## Registry

| Scope | Location / repository | Authoritative board | Routing notes |
| --- | --- | --- | --- |
| Workspace / framework | `gnovoab/ai-engineering-playbook` framework and root work, Task Management Evolution, cross-project and workspace work | Board `#4` “workspace tasks” | Workspace membership; `Project` optional or absent defaults to `workspace`. |
| `online-casino` | `projects/online-casino`, repository `gnovoab/online-casino` | Board `#3` “Software Engineering Projects” | Board `#3` is the project-boundary board for Online Casino. `Project = online-casino` is the target project-boundary classification; existing live `Project` values `online-casino`, `slots`, `football` and `tennis` remain the current compatibility/workstream classifications for routing and visibility until a separately approved coordinated activation. Slots, Football and Tennis are domains/workstreams within Online Casino, not separate boards or project boundaries. Existing live values are not separate boards or project boundaries; no immediate rename, removal, consolidation or item move. Any future normalization (for example a single project-boundary value plus a secondary workstream taxonomy) is a configuration-dependent activation requiring explicit approval. |
| `task-board-web` | `projects/task-board-web`, repository `gnovoab/task-board-web` | Board `#4` “workspace tasks” | Approved target routing is workspace work. Existing board `#3` `Project` field still contains a `task-board-web` option; it is preserved unchanged for live configuration compatibility until separate explicit approval. Existing items remain where associated until coordinated migration approval; new `task-board-web` tasks route according to this registry to board `#4` workspace. Its evolution remains suspended per [ADR-0004](decisions/0004-suspend-task-board-web-evolution.md). |
| Future independent software engineering projects | `projects/<project>/` with a repository owned as a genuinely independent project | Board `#3` “Software Engineering Projects” | Use board `#3` unless a separately approved architectural decision establishes otherwise. Register the exact mapping and `Project` value here before the first task. Do not create a board per workstream, repository, feature or session; the existing shared board `#3` remains the default. |

## Deterministic routing rules

- `project-coordinator` includes the coordination scope `project:<name>` or `workspace` in dispatches and handoffs. `task-coordinator` resolves `projects/<registered-project>` through this registry before creating or updating board items. An unregistered project or ambiguous classification requires asking the human owner; do not guess.
- Never infer routing from legacy `project:*` labels. Preserve existing task associations, claims and dependencies; do not silently move items between boards.
- **Configuration compatibility and activation:** This registry makes no live `Project` field, option, view, workflow or label change. Existing `Project` options and labels are preserved. Target routing differences (`task-board-web` on `#4` workspace; `online-casino` workstream values as filters) are activation dependencies requiring later coordinated human-approved configuration and migration, with snapshot, revalidation and rollback. Do not break current live board configuration compatibility.

## Related

- [ADR-0003](decisions/0003-task-management-option-d-governance.md) — Option D architecture, routing and scope-based coordination.
- [gnovoab/ai-task-board#136](https://github.com/gnovoab/ai-task-board/issues/136).
