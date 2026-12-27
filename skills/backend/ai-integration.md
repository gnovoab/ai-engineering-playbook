# Skill: AI Integration

**Owners:** Backend Developer; Architect (design), Security Reviewer (threats)

## Purpose

Call models, tools and retrieval from server code safely. Whether to use a model, the pattern, the trust boundaries and the evaluation approach are Architect decisions; this skill implements them.

## When to Use

- Calling a hosted or local model, using tool calling or the Model Context Protocol (MCP), or building retrieval (RAG, embeddings, vector search).

## Standards

- **Provider boundary:** one interface owned by the application; no provider types in domain code. Model and prompt versions are configuration and are recorded.
- **Calls:** explicit timeouts, bounded retries and rate-limit handling per [resilience-patterns](resilience-patterns.md); a limit on tokens, steps, time and spend per request and per user that stops further calls; a defined fallback. Reserve budget before the call.
- **Structured output:** validate against a schema and business rules before use. Reject invalid output safely; do not repair it into an action.
- **Untrusted content:** user text, retrieved passages and tool results may carry instructions. Assume injection sometimes succeeds. Permissions, limits and recipients are enforced in code, never by prompt wording.
- **Tools:** expose the fewest, narrowly; validate arguments; authorise with the end user's rights; make effects idempotent. Use only reviewed, pinned MCP servers with scoped credentials and treat their tool descriptions as untrusted. Restrict outbound destinations, and encode or sanitise model output before rendering. A tool call with an unknown outcome is not repeated by the model's choice.
- **Human approval:** for irreversible, financial, external or privilege-changing actions, approval is given by an authenticated person entitled to give it, never by the model; it is bound to the exact action and parameters, expires and is used once. At execution, re-check authorisation and state and consume the approval in one guarded update ([concurrency](concurrency-and-security-hardening.md)); an unknown outcome does not release it.
- **Retrieval:** filter by the caller's permissions before content reaches the model; record sources; define freshness and re-indexing; treat ingested content as untrusted. Store the embedding model and version with each vector.
- **Data:** send only what the task needs; know the provider's retention and use; no secrets in prompts; no secrets or personal data in logs.
- **Observability:** latency, errors, tokens, cost, refusals, validation failures and tool actions.
- **Testing:** unit and failure tests run offline against a fake provider; evaluation against real models is separate, with a fixed data set, thresholds and repeated runs.
- **AI-assisted engineering systems:** the same rules apply; no agent approves its own work.

## Steps

1. Take the approved design: task, pattern, tools, data classes and approval points.
2. Implement the boundary, validation and limits before the happy path.
3. Test malformed output, injected instructions, retrieval of content the caller may not see, timeouts, missing approval and cost limit with a fake provider.
4. Run the agreed evaluation and report results and what was not evaluated.

## Common Failure Modes

- Trusting output because it parsed.
- Permissions that exist only in the prompt.
- Tests that need a live paid model.

## Definition of Done

- [ ] Invalid output and injected input cause no unauthorised action (tested).
- [ ] Limits and approvals are enforced in code (tested).
- [ ] A second fake provider replaces the first without domain changes (tested).
- [ ] Retrieval returns nothing the caller may not see (tested, where retrieval is used).
