# Skill: AI System Design

**Owners:** Architect (design), Security Reviewer (threats), QA Engineer (evaluation)

## Purpose

Design features and agent systems that use models, where output is not deterministic and input can be hostile.

## When to Use

- A model reads, decides, generates or calls tools.
- Agents, retrieval or persistent model context are involved.

## Standards

- **Simplest pattern first:** ordinary code, then one model call, then a fixed workflow, then an agent with tools, then several agents. Each step up needs a reason. See Anthropic, [Building effective agents](https://www.anthropic.com/engineering/building-effective-agents).
- **Untrusted content is data:** user text, documents, web pages, retrieved passages and tool results can carry instructions. Draw the boundary and assume injection sometimes succeeds. Risk catalogue: [OWASP GenAI Security Project](https://genai.owasp.org/).
- **Enforce outside the model.** No security property rests on prompt wording or on the model noticing an attack. Permissions, identity, limits and recipients are checked in code.
- **Model output is untrusted too:** encode it for where it is used, parameterise queries, never execute it directly, and restrict links and remote content to an allowlist.
- **Bounded runs:** maximum steps, time, tokens and spend per run and per user, enforced outside the model, with a defined stop.
- **Least tool access:** remove, narrow or justify each tool; bind lookups to the verified subject of the case; limit amounts, rates and destinations.
- **Human approval** for irreversible, financial, external or privilege-changing actions, naming action and condition. The approver sees what is needed to judge, and the model cannot skip the step. Approval binds to the exact action and parameters, expires, is used once and is checked in code at execution; any change needs a new approval.
- **Non-determinism:** validate structured output before acting; make side effects idempotent; define the fallback for failure, low confidence and outage. A tool call that changes something and gives no clear result is unresolved: the model neither decides its outcome nor repeats it on its own judgement. Enforce this in code.
- **Context and records:** give each call only what it needs; keep durable state in authoritative records, not conversation memory. For retrieval, state the sources, who may see them, freshness and how poisoned content is handled.
- **Provider independence:** put models behind an interface; record model and prompt versions; re-evaluate on any change. Choose the cheapest model that passes. Local models are an option when data may not leave.
- **Agent responsibilities:** one accountable role per outcome, explicit handovers, no agent approving its own work. For this framework see [ADR-0007](../../docs/decisions/0007-consolidated-platform-architecture.md) and the [adapter contract](../../adapters/README.md).
- **Privacy:** what goes to the provider, its retention and use, and what is logged. Keep an audit record linking each action to its approver and to a reference or redacted copy of its input, with access control and retention. Secrets never enter prompts.

## Steps

1. State the task, the value and what a wrong answer costs.
2. Pick the pattern and say why the simpler one is not enough.
3. Map inputs by trust, tools by effect and data by sensitivity.
4. List abuse cases and the control outside the model for each.
5. Place approval points and fallbacks.
6. Define evaluation before building: data set including adversarial cases, measures, numeric thresholds, when it runs (release and every model or prompt change) and what a failure does. Unauthorised actions and data disclosure have a threshold of zero observed, with the number of cases and repeated runs stated; this supports the controls outside the model and does not replace them. Scenarios for agent behaviour: [behavioural evaluation](../../docs/behavioural-evaluation.md).

## Definition of Done

- [ ] Trust boundaries and abuse cases are explicit, with controls outside the model.
- [ ] Each tool's access is justified and bounded.
- [ ] Approval points and fallbacks are named.
- [ ] Evaluation has data, thresholds and a failure action; it is reported as not run until it has run.
- [ ] Run limits, output validation, the audit record and the handling of unresolved tool calls are stated.
- [ ] Provider, model change and privacy handling are stated.
