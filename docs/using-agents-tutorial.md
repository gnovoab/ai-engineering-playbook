# Using Agents Tutorial

This guide explains the different ways to interact with the specialist agents in `agents/`, when to use each pattern, and best practices for getting reliable results.

All patterns below work across tools (Cursor, OpenCode, Grok CLI, Claude Code, Codex) because the role definitions in `agents/` are plain Markdown.

Operating as the human code owner? Start with the [Human Handbook](human/README.md) for quick start, who to ask, owner visibility, and current/target capability status; this tutorial covers how to interact with roles once you are in a session.

---

## 1. Dedicated Session ("Act as ...")

Use this when you want a **multi-turn conversation** with one specialist role—such as working through a batch of articles, iterating on requirements, or brainstorming architecture—without re-launching a subagent on every message.

Start a fresh chat and assign the role for the whole session:

```text
Act as the Playbook Curator. Read `agents/meta/playbook-curator.md` and follow it for this whole session.
I'll send articles one at a time. For each one, give me the routing table and proposed diffs.
Don't edit any files until I approve.
```

Then send your inputs one by one (or in small batches) and approve changes as you go.

**Best for:**
- Processing a series of inputs (e.g., 10 blog posts or release notes with `playbook-curator`).
- Back-and-forth discovery (`idea-validator`, `business-analyst`) or design (`architect`, `api-designer`).
- Process retrospectives (`process-analyst`).

---

## 2. Delegated Task ("Launch the ... subagent")

Use this when you are working in a main chat and want to **hand off a self-contained task** to a specialist in its own isolated context. The subagent reads its role file, completes the task, and reports back to your main chat.

```text
Launch the playbook-curator subagent on this article: https://example.com/spring-boot-4-2-features.
Tell me where each finding should go and propose the edits. Don't change any files yet.
```

Another example for implementation:

```text
Launch the backend-developer subagent to add a `GET /api/players/{id}` endpoint in `projects/jobber` with OpenAPI 3.1 docs, unit tests, and integration tests.
```

**Best for:**
- Focused, bounded tasks where you want fresh context and clean separation from your main conversation.
- Read-only audits (`code-reviewer`, `security-reviewer`, `principal-developer`, `enterprise-reviewer`) where reviewer shims enforce read-only permissions.
- Keeping your main chat uncluttered while specialists handle specific slices.

---

## 3. Other Ways to Interact with Agents

### Resuming a Subagent
If a subagent finishes and you have a follow-up question or want it to iterate on its own output, ask the main assistant to **resume** that subagent instead of starting a new one. It keeps its earlier context without polluting your main chat.

```text
Resume the playbook-curator subagent and apply only the skill change and the upgrade-advisor note from its report.
```

### Running Subagents in Parallel
When tasks are independent—especially read-only reviews or research—ask for multiple subagents to run in parallel:

```text
Run the code-reviewer and security-reviewer subagents in parallel on the current branch diff in `projects/jobber`.
```

### Workflow-Driven Invocation
For multi-step delivery, point the assistant at a workflow file in `workflows/` so it coordinates the right agents in order:

```text
Follow `workflows/pr-review-loop.md` on the current branch in `projects/jobber`.
```

### Headless / Scripted Runs
For CI hooks or one-off checks from a terminal (for example in OpenCode):

```bash
opencode run "Act as the code-reviewer subagent and review git -C projects/<project> diff."
```

---

## Choosing the Right Mode

| Need | Recommended Mode |
| --- | --- |
| Multi-turn work with one role (e.g., 10 articles, discovery, design) | **Dedicated session** ("Act as ...") |
| Single, self-contained task from your main chat | **Launch a subagent** ("Launch the ... subagent ...") |
| Follow-up on a subagent's report | **Resume the subagent** |
| Independent reviews or audits at the same time | **Parallel subagents** |
| End-to-end delivery or PR review loop | **Workflow-driven** ("Follow `workflows/...`") |

---

## Best Practices

1. **Name the exact role and file path.** Naming the role (e.g., `playbook-curator` or `agents/meta/playbook-curator.md`) prevents the assistant from guessing or blending roles.
2. **State the boundary upfront.** Tell the agent whether it may edit files or only propose changes (e.g., *"Don't edit any files until I approve"*).
3. **Give subagents complete context.** A newly launched subagent does not see your earlier chat history. Include the project path (`projects/<project>`), target files, URLs, and constraints in the prompt.
4. **Paste text when URLs are gated.** If an article is behind a login or paywall, paste the relevant text directly into the prompt.
5. **Keep one role per chat or subagent.** Mixing roles in a single prompt blurs responsibilities and checklists. Switch via a new subagent or a new session instead.
6. **Respect read-only reviewers.** Use `code-reviewer`, `security-reviewer`, `principal-developer`, and `enterprise-reviewer` to produce findings; apply fixes with `backend-developer` / `frontend-developer` (or yourself) and re-run the review on the new SHA.
7. **Prefer skills over copy-pasting.** When you add new knowledge (via `playbook-curator` or manually), put repeatable procedures in `skills/` and have agents reference them rather than duplicating instructions across multiple agent files.
8. **Refresh after adding a new agent.** After adding or editing a shim in `.cursor/agents/` or `.opencode/agents/`, start a new chat in Cursor (or run `/reload` in OpenCode) so the tool picks up the change.
