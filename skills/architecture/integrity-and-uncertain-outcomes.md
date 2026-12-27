# Skill: Integrity and Uncertain Outcomes

**Owners:** Architect (design), developers (implementation), Principal Developer (audit), QA Engineer (failure verification)

## Purpose

Keep business and financial state correct when work is concurrent, repeated or interrupted, and when the system cannot tell whether an action took effect. This is the only authoritative method for uncertain outcomes; other files link here. If a summary elsewhere reads differently, correct the summary.

## When to Use

- Designing or reviewing an action on something outside the system's control: another service, a provider, a device, a person, or a data store whose commit reply can be lost.
- Designing or reviewing retry, reconciliation, recovery, reservation, compensation, escalation or manual correction.
- Any write that moves value, consumes a limited resource or must happen exactly once in effect.

**Proportion:** if being wrong in either direction breaks no invariant and harms nobody (a read, a cache refresh), record that in one line and stop.

## Terms

- **Operation:** one business intent, with one identity for its whole life. **Attempt:** one try at it. An operation can have many attempts.
- **Outcome:** what happened to the operation in the outside world. It is *unresolved*, *took effect* (with the actual amount or extent, which may be partial) or *did not take effect*.
- **Decision:** what the business chooses to do. It is recorded beside the outcome and never replaces it.

## Method for Uncertain Outcomes

### 1. Record before acting

Before the first attempt, durably commit the operation identity, the exact intent, what is reserved for it, and the state *unresolved*. A crash at any later point then leaves a visible unresolved operation, not a gap. Exhausted retries, an open circuit breaker or a cancelled wait describe our attempts, not the outcome: the state stays *unresolved*.

### 2. Settle only on reliable evidence

Evidence must be authentic, identify this operation, match its content (parties, amount, target) and be final under the contract of the party that owns the effect. It must cover every attempt made. Evidence of a partial effect settles only the part it covers; the rest stays unresolved.

| Settles the outcome | Does not settle it |
| --- | --- |
| **Took effect:** the owner's final record of this operation | Receipt, acceptance or "processing" |
| **Did not take effect:** the owner's final rejection, documented to mean no effect now or later | Timeout, lost connection, or an error that does not say whether the effect happened |
| **Did not take effect:** a confirmed cancellation or expiry *enforced by the owner*, so that a delayed attempt is refused | Our own deadline, a cancelled wait, elapsed time or silence |
| **Did not take effect:** a "not found" that the owner guarantees is complete for this operation *and* that no attempt can still arrive or be applied | Any other "not found", an empty report or a missing callback |
| **Did not take effect:** proof that no attempt left our control and none still can | A missing log line, or an attempt we merely believe was not sent |
| Either: the final reply to a safe repeat (step 3), when the owner guarantees it reports the one operation | The act of resending, or a rejection of a repeat that speaks only for that attempt |
| | An operator's belief, an approval, a write-off or a successful compensation |

If no source can ever settle the outcome, that is a design finding: obtain a guarantee, change the interaction, or have the business accept the named exposure before launch.

### 3. Repeat only when it is safe

A repeat, whether automatic, by a user or by an operator, is allowed only if one of these holds:

- the owner of the effect guarantees that the same identity and same content take effect at most once, including while an earlier attempt is still running, and remembers the identity for longer than any possible repeat (redelivery and manual replay included);
- the action sets an absolute state and carries a condition that makes a late or out-of-order copy harmless;
- the outcome is already settled as *did not take effect*.

Otherwise do not repeat; enquire. Reuse the original identity and content. A new identity, an edited request or another provider is a **new operation**: while the first is unresolved it is allowed only as an exposure authorised and funded under step 5. Deduplication on our side does not prove deduplication on theirs.

### 4. Hold what either outcome could need

While unresolved, take only actions that keep every invariant true **whichever outcome proves correct**.

- **Keep held:** reserved money, stock, capacity or entitlement; the operation identity; the evidence. A reservation timer must not release a resource tied to an unresolved operation. If an outside party's hold can lapse, renew it or escalate before it does.
- **Do not:** spend, reassign or return the resource, report success or failure, or start dependent irreversible work.
- **Compensation and reversal** are operations of their own, with their own identity and possibly uncertain outcome. Run them only against an effect that is settled as having happened, each at most once, and in total never for more than that effect. Undoing something that may not have happened creates the opposite error. A cancellation the owner guarantees is safe under both outcomes may be used while unresolved.
- **Show the truth:** users and downstream systems see "not yet confirmed", with what to do and what not to repeat.
- Keep the hold as narrow as possible so that unrelated work continues.

### 5. Enquire, then escalate at the deadline

Give each kind of operation an enquiry schedule, a deadline, a named owner and a next escalation level. **A deadline changes who is working on it, never the outcome.** At the deadline: alert the owner, keep the holds, and seek evidence by another route (the other party's support, statements, physical check). Escalation continues until the outcome is settled or an authorised decision is recorded.

**If evidence never arrives,** an authorised person may accept a loss or exposure:

- Record who decided, their authority, the reason, the amount and the limit, as a separate fact. The outcome **stays unresolved**; nothing is relabelled as failed or succeeded.
- Fund the exposure with its own entries, so that the books and resource limits hold under both outcomes. Only then may equivalent value be given to the customer. The original hold stays with the unresolved operation. A unique item has no equivalent: offer a substitute and keep the item held.
- Active enquiry may stop. The identity, the evidence and the route for late evidence remain.

### 6. Accept late and contradicting evidence

- Always record it, append-only and deduplicated, even when the operation looks closed, expired or written off. Never discard it as stale because of its arrival time; order it by the source's own sequence.
- **Unresolved:** settle it if step 2 is met. If a loss had been accepted, adjust or recover it with new linked entries.
- **Settled and agreeing:** no further effect.
- **Settled and contradicting:** do not overwrite and do not ignore. If the new evidence is authentic and identifies this operation, mark it disputed, treat the outcome as unresolved again, stop further dependent actions and escalate. If the hold is already gone, record the exposure under step 5. When the owner of the effect settles it, correct with new linked entries, never by editing history.
- **A later reversal by the other party** is a new event on a settled effect, not a contradiction: record it as its own operation.

### 7. Apply the settlement once

Under the lock, re-read the current state, then in **one local transaction** move the operation from *unresolved* to its settled outcome with a guarded update, make the matching entries, consume or release the hold and queue follow-up work. If the guard matches nothing, another worker got there first: re-read and go to step 6. Automatic handlers, reconciliation jobs and manual tools all use this same path.

**Manual operation** follows every rule above. An operator can add evidence, request a safe repeat, or record an authorised decision; no tool lets anyone simply choose the outcome. Record the person, reason and evidence reference, and require a second person where the value or harm justifies it.

## Integrity Rules

- **Idempotency:** one identity per intent, stored under a uniqueness constraint with the content and result. The same identity with different content is rejected; a duplicate during the first run gets "in progress", not a second run. For local-only work, store it in the same transaction as the write; before an outside action, commit it first (step 1).
- **Atomic guarded update:** state the precondition in the write itself and check that it applied, instead of read, decide, write.
- **Lock ordering:** one documented order for all flows that share resources, and bounded waits.
- **Re-check under lock:** anything read before a wait or an outside call is re-checked before commit. If the outside effect already happened and the check now fails, record the effect and compensate; do not drop it.
- **No outside calls inside a local transaction or while holding its locks.**
- **Outbox:** queue must-happen messages in the same transaction as the state change. Delivery repeats, so the receiver must meet step 3; "delivered" is not "took effect". A message set aside after failed deliveries is unresolved work with an owner, not an end state.
- **Conservation:** value is moved by balanced, append-only entries. Totals, limits and "never more than the original" are checked by constraint or guarded update, not by convention.
- **Reconciliation:** compare with the outside record on a schedule and in both directions: ours without theirs, theirs without ours, and differing content. Allow for the source's delay. A difference is evidence to assess under step 2, not permission to overwrite either side.

## Steps

1. **List the outside actions** and apply the proportion test. State the invariants each could break.
2. **For each remaining action, complete one row:** identity; owner of the effect; what settles each outcome, citing the contract; whether a repeat is safe and for how long; what is held; enquiry schedule, deadline, owner and escalation; who may accept a loss and up to what limit.
3. **Walk the failures** and write the resulting state and next action for each: crash before sending, after sending and after the reply; reply lost; duplicate and concurrent attempts; effect after our deadline; evidence never arriving; compensation itself uncertain; late evidence after a decision; contradicting evidence.
4. **Check both outcomes.** For every action allowed while unresolved, show that the invariants hold if it did take effect and if it did not.
5. **Specify the tests** for the failures above, and the signals: count, age and value of unresolved operations, deadline breaches, disputes and reconciliation differences.

**When reviewing,** take the same row and failures and look for evidence in the design or code. Treat as blocking: any path from a deadline, retry limit, "not found", operator action or business decision to a settled outcome or a released hold without step 2 evidence; value given out for an unresolved operation without step 5 authority and funding; a repeat without a cited guarantee; and late evidence that is dropped.

## Definition of Done

- [ ] Every outside action has a completed row or a one-line reason why it needs none.
- [ ] Identity, intent and hold are durable before the first attempt.
- [ ] Each settling source and each safe repeat cites a guarantee; anything unverified is listed as open.
- [ ] No timer, retry limit, manual action or business decision sets an outcome.
- [ ] Holds, compensation and release keep the invariants true under both outcomes.
- [ ] Every unresolved operation has a deadline, an owner and an escalation path, and is visible in monitoring.
- [ ] Accepting a loss is authorised, funded, and recorded separately from the outcome.
- [ ] Late and contradicting evidence has a defined route, including after closure.
- [ ] Settlement is applied once, through one path, and the failure walk has tests.
