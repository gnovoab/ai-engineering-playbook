# Skill: Performance and Troubleshooting

**Owners:** Backend Developer

## Purpose

Find the cause of a fault or a missed target from evidence, fix it and show that the fix worked. Applies to any stack; JVM tools and baselines are in [jvm-performance-and-observability](jvm-performance-and-observability.md). Signals to emit are in [observability-setup](observability-setup.md).

## When to Use

- A defect, incident, latency or resource problem, or a performance target.

## Standards

### Diagnosis

- Reproduce, or capture evidence, before changing code. State the symptom, when it started, what changed and who is affected.
- Keep a short list of hypotheses; test the cheapest that would rule out the most, one change at a time.
- Separate the trigger from the root cause. Fix the cause and add the test or signal that would have caught it.
- If the cause is not found, say so. Do not present a mitigation or a disappeared symptom as a fix.
- In a live incident restore service first within your authority, keeping evidence. Production changes need the authority the project grants.

### Performance metrics and targets

- Agree the target before optimising: workload, data size, environment and pass value.
- Measure latency as p50, p95, p99 and maximum, never only an average; throughput; error rate; and saturation: CPU, memory, collection pauses, thread, connection and queue pools, concurrency limits.
- For data access, measure query time and count per request, and execution plans; for caches, hit rate.
- Compare before and after under the same conditions, with repeated runs; report the spread.

### Finding the bottleneck

- Follow one slow request end to end (traces, timings) before profiling a part.
- Check the usual causes: repeated queries per item, missing index, lock waits, exhausted pool, blocking calls, unbounded result or fan-out, excess allocation, a slow dependency.
- Profile rather than guess. A microbenchmark says nothing about the system unless the part matters in the system.
- **Load** shows behaviour at expected volume, **stress** past it, **endurance** over time (leaks, growth). Run them only against environments you are authorised to load.

### Evidence hygiene

- Dumps, traces and logs can contain secrets and personal data: keep them private, out of the repository and pull requests, and delete them when done.

## Steps

1. Record the baseline or reproduction.
2. Localise, then confirm the cause by predicting what a change will do.
3. Apply the smallest fix, re-measure and check for functional regression.
4. Add a regression test or alert, and record what was ruled out.

## Common Failure Modes

- Optimising what was never measured.
- Raising timeouts or pool sizes to hide the cause.
- Comparing runs with different data, load or machines.

## Definition of Done

- [ ] Cause stated with evidence, or stated as unknown.
- [ ] Before and after measured under the same conditions.
- [ ] A test or signal guards against recurrence.
