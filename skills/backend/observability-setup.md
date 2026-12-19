# Skill: Observability Setup

**Owners:** Backend Developer (instrumentation), DevOps / CI-CD (exporters, dashboards, alerts), Security Reviewer (data hygiene)

## Purpose
Make every service observable through structured logs, metrics, and distributed traces that correlate with each other and never expose sensitive data. For measurement-first performance analysis, JVM/GC/thread/lock/pool/query/latency/async diagnostics, instrumentation-versus-telemetry stages, and evidence-bound baselines, see [JVM Performance & Observability](jvm-performance-and-observability.md); this skill remains the primary home for instrumentation conventions.

## When to Use
- Adding a new service, endpoint, or external integration.
- Adding business or technical metrics.
- Investigating a production incident and finding a telemetry gap.

## Standards
- **Logs:** Structured (JSON) logs with level, timestamp (UTC), service name, `traceId`, `spanId`, and correlation ID. Use placeholders, not string concatenation.
- **Metrics:** Micrometer metrics exported in Prometheus format. Names use lowercase dot-separated notation (e.g., `orders.created.total`).
- **Tracing:** OpenTelemetry via Micrometer Tracing. Propagate W3C `traceparent` on all inbound and outbound calls.
- **OpenTelemetry & OTLP (Spring Boot 4.2+):**
  - Set `management.observations.conventions: open-telemetry` to use stable OpenTelemetry semantic conventions across metrics and traces. This is opt-in. With it enabled, `management.observations.http.server.requests.name` no longer takes effect, so do not rely on it for naming.
  - Configure OTLP once under `management.opentelemetry.otlp` (`endpoint`, `compression`, `headers`) as the shared fallback for traces, logs, and metrics. Override per signal only when needed.
  - Keep OTLP header values such as auth tokens in environment variables (for example `${OTEL_AUTHORIZATION}`). Never commit them to configuration files.
- **Health:** Actuator liveness and readiness probes (`/actuator/health/liveness`, `/actuator/health/readiness`).
- **Data hygiene:** No PII, tokens, passwords, or full request bodies in logs, metric tags, or span attributes.
- **Connection pool (virtual-thread services):** Expose HikariCP pending and acquire-time metrics and P99 request latency. Alert on pending > 0 sustained.
- **Verbose data logging:** Do not enable PostgreSQL `log_statement=all` or Hibernate bind-parameter TRACE logging outside `dev` (values can contain PII).
- **Actuator exposure:** Expose endpoints by explicit allowlist (`management.endpoints.web.exposure.include=health,info,...`), never `include=*`.
- **Cardinality:** Never use unbounded values (user IDs, UUIDs, raw URLs) as metric tags. Use route templates instead.

## Steps
1. **Configure structured logging.** Use Spring Boot's built-in structured logging (`logging.structured.format.console` / `.file` set to `ecs`). Do not add `logstash-logback-encoder` or a custom `logback-spring.xml`. MDC entries and SLF4J `addKeyValue(...)` pairs become JSON fields, so use `addKeyValue` for per-event context instead of string concatenation. Trace and span IDs come from Micrometer Tracing. Cap stack traces with `logging.structured.json.stacktrace.*` (verify the key names in the Spring Boot reference for the version in use).
2. **Add a correlation filter** that reads or generates `X-Correlation-Id` and places it in the MDC and response headers. In a `finally`, remove only the MDC keys the filter added. Avoid `MDC.clear()`, which can also drop `traceId` and `spanId`.
3. **Enable Micrometer metrics** and expose only the required Actuator endpoints. Keep `/actuator/prometheus` restricted.
4. **Add business metrics** with clear names, units in the name where relevant (e.g., `.duration.seconds`), and bounded tags.
5. **Enable tracing** through Micrometer Tracing and the OpenTelemetry exporter. Configure sampling per environment.
6. **Instrument external calls** with timers and error counters (see the Resilience Patterns skill).
7. **Verify locally:**
   - Logs contain `traceId` and `correlationId`.
   - Metrics appear at the Prometheus endpoint.
   - A request produces a connected trace across inbound and outbound spans.
   - No sensitive values appear in logs or traces.
8. **Hand off to DevOps** for exporter endpoints, dashboards, and alert rules.

## Definition of Done
- [ ] Logs are structured and include trace and correlation IDs.
- [ ] New metrics follow naming rules and have bounded tag cardinality.
- [ ] Traces propagate across inbound and outbound calls.
- [ ] Liveness and readiness probes respond correctly.
- [ ] Security review confirms no PII or secrets in telemetry.
