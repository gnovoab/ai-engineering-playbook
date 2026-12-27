# Skill: Messaging and Events

**Owners:** Backend Developer

## Purpose

Exchange messages and events so that duplicates, reordering, delay and failure do not lose or double a business effect. Broker-neutral.

## When to Use

- Producing or consuming messages or events (queues, publish/subscribe, event streams, stream processing), or coordinating services through them.
- Whether to distribute at all, and which broker, are design decisions for the Architect.

## Standards

- **Avoid needless distribution.** Use a direct call when the caller needs the answer now and both sides fail together acceptably. Use messaging to decouple availability or load, or to fan out.
- **Delivery:** assume at-least-once. An "exactly once" feature of a broker covers only what that broker controls; effects outside it still need idempotent handling.
- **Reliable publication:** a must-happen message is stored in the same transaction as the business change (outbox) and relayed. Rules: [concurrency-and-security-hardening](concurrency-and-security-hardening.md).
- **Idempotent consumers:** record the message identity with the effect in one transaction. Acknowledge, or commit the offset, only after the effect is durable.
- **Ordering:** rely on it only within the scope the broker guarantees (for example one partition or group). Choose the key accordingly. A stale event never overwrites newer state: compare a version.
- **Retries and dead letters:** retry transient failures a bounded number of times with backoff. Move a message that cannot succeed to a dead-letter destination so it does not block others, with an owner, an alert and a safe way to replay it. Retrying out of band breaks ordering; say when that is acceptable.
- **Replay:** reprocessing old messages must not repeat external effects.
- **Backpressure:** bound concurrency, fetch size and in-flight messages; watch lag and queue depth; decide what happens when consumers fall behind.
- **Schema evolution:** version every message; make additive changes; consumers ignore unknown fields; agree a migration before a breaking change.
- **Workflows across services:** no hidden distributed transaction. Make each step, its failure and its compensation explicit, and keep the state visible. An outcome that cannot be confirmed stays unresolved.
- **Contents:** carry what consumers need and no secrets; minimise personal data, considering how long the broker retains it. Authorise producers and consumers.
- **Stream processing:** state the time basis, window, lateness handling and how state is recovered.

## Steps

1. Name the events in business terms, their producer, consumers and owner.
2. Define key, ordering need, delivery handling, retry limit and dead-letter path.
3. Implement publication and consumption as above, with trace and correlation identifiers ([observability-setup](observability-setup.md)).
4. Test duplicates, reordering, poison messages, a crash between save and publish, and recovery after a downstream outage.

## Common Failure Modes

- Publishing inside or after the transaction without an outbox.
- Acknowledging before the work is durable.
- A dead-letter queue nobody reads.

## Definition of Done

- [ ] A duplicated or reordered message causes no double or regressed effect (tested).
- [ ] A must-happen message survives a crash (tested).
- [ ] Retry limit, dead-letter owner and lag signal exist.
