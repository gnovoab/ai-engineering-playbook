# OpenCode Tutorial (`opencode`)

This tutorial shows how to run the AI engineering framework in OpenCode, where every specialist role in `agents/` is a callable subagent instead of a file you paste into a prompt.

OpenCode reads `AGENTS.md` as project instructions and discovers `.opencode/agents/` natively, so there is nothing to install beyond OpenCode itself.

## Step 1: Install and Connect

```bash
curl -fsSL https://opencode.ai/v2/install | bash   # or: brew install anomalyco/tap/opencode-v2
opencode
```

Connect a model provider in the TUI with `/connect`. Pick a model with `/models`, or set `model` in `opencode.json`.

## Step 2: Start at the Repository Root

```bash
cd ~/Development/ai-engineering-playbook
opencode
```

Launch at the repository root. OpenCode finds `AGENTS.md` and `.opencode/agents/` by walking up from wherever you start, but paths you name in a prompt resolve from your working directory — and every prompt below uses `agents/…` and `skills/…` paths.

Application code lives under `projects/<project>/`. Point the agent there when it needs to build or edit project files; keep the framework root free of development work.

## Step 3: Launch a Role as a Subagent

Each role is a subagent named after its file. Ask the primary agent for one by name:

```text
Use the business-analyst subagent to turn my endpoint idea into an SDD plan with Given-When-Then criteria. Do not write code yet.
```

```text
Use the api-designer subagent to write the OpenAPI 3.1 contract for that plan.
```

```text
Use the backend-developer subagent to implement the first acceptance criterion with unit and integration tests.
```

The 20 agents (19 subagents plus 1 parent-only primary `project-coordinator`), by stage:

| Stage | Agents |
| --- | --- |
| 01 Discovery | `idea-validator`, `business-analyst` |
| 02 Design | `architect`, `api-designer`, `product-designer` |
| 03 Build | `project-scaffolder`, `backend-developer`, `frontend-developer`, `devops-cicd` |
| 04 Verify | `qa-engineer`, `security-reviewer`, `code-reviewer`, `principal-developer`, `enterprise-reviewer` |
| Meta | `project-coordinator` (`mode: primary`), `process-analyst`, `ai-cost-optimizer`, `upgrade-advisor`, `playbook-curator`, `task-coordinator` |

Subagents run in their own child session with fresh context, so give each one the files and constraints it needs. Specialist shims (`mode: subagent`) cannot be selected as your primary agent, whereas `project-coordinator` uses `mode: primary` as the top-level coordinator; `agent.list` (`<leader>a`) shows what is configured.

## Step 4: Follow a Workflow

For end-to-end work, name the workflow file you want followed:

```text
Follow `workflows/pr-review-loop.md`.
Act as the code-reviewer subagent against my current branch diff. If the PR touches a high-risk path listed in workflows/pr-review-loop.md, then follow up with the principal-developer subagent for the harmony review and deep audit. Routine backend slices, routine frontend UI, docs, and formatting-only changes stop after the Code Reviewer.
```

Agents record findings and SHA-bound approval comments. They never merge — that is the code owner's decision.

## Step 5: Run the Gates

Gates run in the project folder, from a separate terminal:

```bash
cd projects/<project>
./gradlew spotlessApply check
```

`check` is the required gate. Run `./gradlew pitest` before merge. The framework itself has no Gradle build: every `./gradlew` command stays in `projects/<project>`, and adding a root build would break the separation rule.

## Step 6: Headless Use (Optional)

`opencode run` executes a single prompt without opening the TUI:

```bash
opencode run "Act as the code-reviewer subagent and review git -C projects/<project> diff."
```

This works well in scripts and pre-commit hooks. Non-interactive runs still honor permissions, so add `--auto` only in trusted contexts where a permission prompt would otherwise block the run.

## Permissions

The `code-reviewer`, `security-reviewer`, and `principal-developer` shims deny the `edit` tool but keep `shell` for inspection; `enterprise-reviewer` denies both. Their read-only behaviour is therefore instruction-enforced rather than permission-enforced, and "agents never merge" is likewise a workflow policy, not a permission guarantee.

The full matrix is documented in [`adapters/opencode/README.md`](../adapters/opencode/README.md). Change a permission in `.opencode/agents/<role>.md`, never in the core role file.

## Verify the Setup

```bash
opencode debug agents | grep -c 'You are the \*\*'   # 20 on a clean setup; global agents add to the total
opencode debug agents | grep -q '"id": "code-reviewer"'
```

If a newly added shim does not appear, run `/reload` in the TUI — no restart needed.

## Notes

- The shims in `.opencode/agents/` are pointers. Edit missions, checklists, and standards in `agents/<stage>/<role>.md`; edit routing and permissions in the shim.
- Adding a role: create the core file, mirror it with a shim in `.opencode/agents/` and `.cursor/agents/`, then update the roster in `AGENTS.md`, the role table in `README.md`, and any shim counts. See [`adapters/opencode/README.md`](../adapters/opencode/README.md) and [`adapters/cursor/README.md`](../adapters/cursor/README.md).
- Project work is gitignored here; commit it in the project's own repository (`git init` inside `projects/<project>`).
