# Dependency deprecation notes

Dated release facts used by the Architect's upgrade and modernization work. Verify against official release notes before relying on them.

## Framework releases

- **Spring Boot 4.2.0 entries** (released 2026-11-19; source: spring.io blog and Spring Boot 4.2 release notes):
  - Deprecated: `RestTemplate` / `TestRestTemplate` (use `RestClient` / `RestTestClient`); `server.forward-headers-strategy` (use `server.request.header.forwarded.strategy`, where `native` is now `web-server`); Apache Pulsar support; `server.tomcat.use-relative-redirects` family (moved under `server.tomcat.servlet`).
  - Behavior changes: WebFlux multipart defaults (1 MB per part, 50 parts); Tomcat relative redirects default `true`; Redis `database` now applies to master/replica; Janino management removed; startup fails if both forwarded-header keys are set.
  - Build: default buildpack builder is Ubuntu Resolute. Paketo with Spring Cloud Bindings fails at startup unless `BP_SPRING_CLOUD_BINDINGS_DISABLED=true` is set when building the image (coordinate with DevOps / CI-CD). Pin both `builder` and `runImage` to specific versions for reproducible images; the run image is not pinned by default.
  - Starters: `spring-boot-starter-amqp` is now generic AMQP 1.0; RabbitMQ 0.9 needs `spring-boot-starter-rabbitmq`.
  - Removals: deprecations from Spring Boot 4.0 are removed in 4.2. Check code and configuration before upgrading from 4.1.
  - Behavior change: `X-Forwarded-Prefix` is ignored by default; enable prefix handling explicitly if an application relies on it.
- **Boot 4.0 entries** (for 3.x to 4.x migrations): Jackson 3 replaces Jackson 2 (`com.fasterxml.jackson` becomes `tools.jackson`, except `jackson-annotations`). `@JsonComponent` is now `@JacksonComponent`, `JsonSerializer` is now `ValueSerializer`, and `spring.jackson.read` / `write` moved under `spring.jackson.json`. `@MockBean` and `@SpyBean` were removed in favor of `@MockitoBean` and `@MockitoSpyBean`.

## Runtime

The entry below has no recorded source or date: unverified. The same applies to the Boot 4.0 entry above.

- Java 25 LTS (Spring Boot 4 supports it): `synchronized` no longer pins virtual threads (fixed in Java 24), `ScopedValue` is final, and generational ZGC is the default. Structured concurrency is still a preview API. Stay on Java 21 and do not adopt preview APIs until the baseline moves.
