# Skill: JVM Performance & Observability Standards

**Owners:** Backend Developer (instrumentation and remediation), DevOps / CI-CD (runtime telemetry, capacity, and persistent monitoring), QA Engineer (performance verification), Security Reviewer (data hygiene and diagnostic handling)

## Purpose
Measure and improve JVM service performance and operational behavior with evidence-bound baselines before changing code, configuration, or infrastructure. Use existing instrumentation first, keep diagnostics safe and proportionate, and separate software instrumentation from transient diagnostics and persistent telemetry. Instrumentation conventions remain in [Observability Setup](observability-setup.md); this skill owns measurement-first performance analysis and runtime diagnostics.

## When to Use
- A performance, latency, throughput, memory, GC, thread, lock, database-pool, query, async-backlog, or resilience concern is reported or changes a stated NFR/SLO.
- A change touches request paths, persistence, pooling, caching, retries, timeouts, async processing, or container/JVM resources.
- Observability evidence is missing or contradictory during an incident, load test, or capacity review.
- A synthetic critical-journey check is being considered to close an evidence gap.

## Standards

### Measurement-first and evidence-bound baselines
- Measure before tuning and after every change. Record the bound artifact/version/SHA, JVM version and flags, container CPU/memory limits, environment, workload/load profile, dataset size, warm-up and steady-state window, timestamp, and evidence source.
- State the target (NFR, SLO, acceptance criterion, or regression threshold) before interpreting results. Do not tune speculatively or present a guess as a measured improvement.
- Compare like with like: same workload, data class, environment, and window. Label evidence as Verified, Proxy, or Unavailable per [Metrics Guidance](../../docs/metrics.md); keep gaps explicit.
- Measure end-to-end and at the suspect boundary. Distinguish cold start from steady state, single-request from sustained load, and business transaction from synthetic probe.

### What to measure (as applicable)
- **Memory:** Heap used/committed/max, non-heap (metaspace, code cache), direct/off-heap and native memory, allocation rate, promotion and tenuring, and leak growth across windows.
- **Garbage collection:** Pause latency percentiles and maximum, frequency, GC CPU/overhead, throughput, large/humongous allocations, and safepoint pauses where relevant.
- **CPU, container, and threads:** CPU usage against container limit and quota, throttling, process/thread counts, runnable/blocked/waiting threads, lock contention or deadlocks, and virtual-thread pinning where virtual threads are used.
- **Database:** Connection-pool pending, acquire time, active/idle usage, and timeouts; query latency, execution plans, row counts, slow queries, index usage, N+1 patterns, and transaction duration.
- **HTTP/API:** Latency percentiles (p50, p95, p99, max), throughput, error rate, saturation, queueing, and payload size (never payload content containing sensitive data).
- **Async and background work:** Queue depth, backlog or consumer lag, processing latency, retries, dead letters, timeouts, and circuit-breaker transitions.
- Report only what evidence supports; mark uninstrumented dimensions Unavailable instead of estimating.

### Candidate instruments
- Existing Spring Boot Actuator, Micrometer metrics, OpenTelemetry traces/metrics, and structured logs (see [Observability Setup](observability-setup.md)).
- JVM Flight Recorder (JFR), JDK Mission Control (JMC), GC logs, thread dumps, heap analysis, and environment-supported profilers (for example async-profiler where installed) as bounded diagnostics.
- Bounded load or soak tests in non-production with synthetic data.
- Treat every tool as a candidate only: do not add dependencies, agents, exporters, or platform components without separate owner approval and Security Reviewer review where data is involved.

### Instrumentation and telemetry stages
1. **Software instrumentation:** Bounded metrics, timers, counters, traces, structured logs, and pool/queue instruments in the service. Use low-cardinality tags, route templates, and no PII or secrets.
2. **Transient diagnostics:** JFR recordings, profiler output, GC logs, thread dumps, or heap analysis collected for a bounded window with explicit owner and security approval. Never commit recordings or dumps, attach them to issues or PRs, or send them to third-party or AI tools; follow Security Reviewer boundaries for secrets and PII.
3. **Persistent telemetry and continuous profiling:** Dashboards, SLO alerts, long-term retention, or continuous profilers only through a separate named-gap proposal and explicit approval. They are not assumed or enabled by this skill.

### Safe synthetic critical-journey monitoring
- Consider synthetic monitoring only when existing user, trace, or SLO evidence cannot answer a named critical-journey question. Prefer existing engineering automation and non-production or staging checks first.
- Cover critical customer journeys first; use synthetic data only; use bounded frequency, rate, and timeout; make checks non-destructive and unable to move real money or alter production business state; include no PII or secrets.
- Give each check an owner, environment, alerting, and evidence binding (artifact version, timestamp, freshness). Journey catalogue, verification levels, evidence freshness, and monitoring governance live in [Product QA Journey Assurance](../product/product-qa-journey-assurance.md).
- No speculative tuning, continuous profiling, destructive probes, real-money probes, or artificial workloads to generate activity.

### Guardrails
- No PII, secrets, tokens, credentials, full request/response bodies, or sensitive SQL values in logs, metrics, traces, dumps, or reports. No unbounded metric tag cardinality.
- No production data in non-production; no real-money or ledger-affecting test actions; no destructive probes.
- No tuning change without a baseline, post-change measurement, and rollback consideration. Preserve quality, security, resilience, and reliability gates.
- No automatic capacity or runtime configuration change, no new telemetry infrastructure, no continuous polling, and no artificial workload without explicit approval.

## Steps
1. **Frame the question.** State the symptom, affected journey or endpoint, target NFR/SLO/acceptance criterion, scope, and success measure.
2. **Capture the baseline.** Record environment, artifact/version/SHA, JVM and container settings, workload, data class, window, and evidence reference.
3. **Read existing evidence first.** Correlate Actuator/Micrometer metrics, traces, logs, pool metrics, and queue metrics; identify the measured bottleneck and mark evidence gaps.
4. **Choose bounded diagnostics.** If existing telemetry is insufficient, propose the minimum transient diagnostic (JFR, profiler, thread/GC inspection, query plan) with approval and safe handling.
5. **Change the smallest cause.** Propose or implement the minimal code, instrumentation, configuration, pool, query, or resource change; state rollback and risk.
6. **Re-measure and compare.** Repeat the same workload and window, compare with baseline, record outcome, limitations, and residual risk, and label reliability per [Metrics Guidance](../../docs/metrics.md).
7. **Hand off persistent work.** Pass dashboards, SLO alerts, and capacity findings to DevOps / CI-CD; keep transient diagnostics local and safe.
8. **Escalate new tooling needs.** If new telemetry, profiler agents, credentials, continuous profiling, or infrastructure is needed, stop and propose it through `project-coordinator` for explicit approval.

## Definition of Done
- [ ] Baseline and post-change measurements are bound to artifact/version, environment, workload, data, and time window.
- [ ] Applicable memory, GC, container/CPU, thread/lock, DB-pool/query, latency-percentile, async-backlog, and retry/timeout dimensions were measured or explicitly marked Unavailable.
- [ ] Any diagnostic use is bounded, approved, and handled without committing or exporting heap dumps, JFR recordings, thread dumps, PII, or secrets.
- [ ] No speculative tuning, continuous profiling, destructive or real-money probes, or artificial workloads were introduced.
- [ ] Software instrumentation follows the Observability Setup conventions and produces low-cardinality, safe telemetry.
- [ ] Persistent monitoring or new tooling is handed off with owner, evidence, limits, and explicit approval where required.
