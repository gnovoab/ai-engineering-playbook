# Skill: Performance and Troubleshooting

**Owners:** Backend Developer

## Purpose

Find the cause of a fault or a missed target from evidence, fix it and show that the fix worked. This skill is the stack-neutral method. The measurement, evidence and safety rules have their own home and apply on every stack.

## When to Use

- Debugging a defect, supporting an incident, or investigating latency, resource use or a performance target.

## Standards

### Rules that live elsewhere

| Topic | Follow |
| --- | --- |
| Defects and incidents: order of work, including the failing test before the fix | [bug-fixing](../../workflows/bug-fixing.md) |
| Targets, baselines, comparison, instrumentation, dumps and recordings, load testing, alerting, on any stack; JVM tools | [jvm-performance-and-observability](jvm-performance-and-observability.md) |
| Logs, metrics and traces to emit | [observability-setup](observability-setup.md) |

### Debugging and diagnosis

- State the symptom, when it started, what changed and who is affected.
- Keep a short list of hypotheses; test the cheapest that would rule out the most, one change at a time.
- A hypothesis is confirmed only when you predict what a change will do and then observe it.
- Separate the trigger from the root cause.
- If the cause is not found, say so. Do not present a mitigation or a vanished symptom as a fix. A check that was not run is reported as not run.
- In a live incident restore service first, within your authority, keeping evidence. Production changes need the authority the project grants.

### Performance metrics and targets

Targets, latency percentiles (p50, p95, p99, maximum), throughput, error rate, saturation and the conditions for comparing runs are defined in the measurement skill. Also measure, where they apply: query count and time per request with execution plans, and cache hit rate.

**Regression detection:** after a performance fix, keep a repeatable measurement and the value it must meet, and say when it runs. Add it as a gate only where the project has approved one.

### Finding the bottleneck

- Follow one slow request end to end before profiling a part.
- Check the usual causes: repeated queries per item, missing index, lock waits, exhausted pool, blocking calls, unbounded result or fan-out, excess allocation, a slow dependency.
- Profile rather than guess. A microbenchmark says nothing about the system unless that part matters in the system.
- **Load** shows behaviour at expected volume, **stress** past it, **endurance** over time (leaks, growth). Stub shared and third-party dependencies unless their owner authorised the test, and set a stop condition.

## Steps

1. Record the baseline or reproduction. For a defect, follow the bug-fixing workflow.
2. Localise, then confirm the cause.
3. Apply the smallest fix, re-measure or re-run the failing test, and check for functional regression.
4. Record the cause, what was ruled out and any follow-up signal needed.

## Common Failure Modes

- Optimising what was never measured.
- Raising timeouts or pool sizes to hide the cause.

## Definition of Done

- [ ] Cause stated with evidence, or stated as unknown.
- [ ] A defect has a test that failed before the fix; a performance fix has before and after measurements under the same conditions.
