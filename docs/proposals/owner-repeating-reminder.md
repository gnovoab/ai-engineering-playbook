# Proposal: repeating reminder for open owner actions

**Status: proposal, NOT APPLIED.** Risk classes below are labels only; ADR-0011 is proposed and not in force.

## Short answer

**A true repeating reminder (one that fires on a clock, for example every two hours, while the owner sends nothing) cannot be done without a scheduler.** Something has to wake up on a timer, or watch for a condition, with no owner message to start it. That is a scheduler, daemon or poller by definition, and the playbook adds none of these.

What can be done without a scheduler is a reminder that repeats on events that already happen: every coordinator message, every session turn end, and the first owner message of each week. These are the options below.

## Scheduler-free options

| Option | Fires when | Repeats? | Needs |
| --- | --- | --- | --- |
| (a) `STILL WAITING ON YOU` line | every owner-facing coordinator message | Yes, on every message; never while the session is silent | Owner Message Standard rule 8 (this change set) |
| (b) Turn-end hook | each main-session turn that ends `WAITING ON YOU` | Yes, on every such turn end; never while the session is idle | The TOOLING hook request in [owner-notification-hook-request.md](owner-notification-hook-request.md); `R3` settings change |
| (c) Weekly owner digest | the coordinator's first owner message in a calendar week (Monday to Sunday) | Once per week, only if the owner or a running lane produces a message that week | One role line (below); no other change |

**Recommendation: (a) now, (b) if TOOLING confirms it can meet its requirements, and (c) only if the owner wants a weekly summary as well.** (a) and (b) cover the case the owner describes: an action buried by later messages in an active session. None of them reminds the owner while every session is idle; that gap remains.

### (c) Weekly owner digest

When the coordinator sends its first owner message of a calendar week, it adds one short `Details` paragraph: every owner action open for more than 7 days, with its age and the link to the card that first asked for it. Items follow the Content rule of the `STILL WAITING ON YOU` line. The trigger is the message itself, so nothing runs on a timer. The coordinator knows whether a message is the first of the week from its own session history; after context compaction, or when it cannot tell, it includes the digest (a repeat is harmless; a miss is not). It writes no state file.

This is the same trigger pattern as the weekly review proposed in the restriction-blocker rule (PR #127). This option does not depend on that PR; if both are adopted, the two can share the same first-message-of-the-week trigger.

Proposed role line (NOT APPLIED; `agents/meta/project-coordinator.md`, `## Core Responsibilities`, after the owner waiting line):

```text
- **Weekly owner digest:** In your first owner-facing message of each calendar week, add one Details paragraph listing every owner action open more than 7 days, with its age and the link to the card that first asked for it; items follow the Content rule of the STILL WAITING ON YOU line (docs/owner-message-standard.md). The message itself is the trigger; add no scheduler, daemon, poller or state file. If you cannot tell whether this is the first message of the week, include it.
```

## What a real timed reminder would need

For completeness, not as a recommendation: a reminder that fires on a clock would need an owner-run facility on the owner's own machine, outside the agents, such as an OS-level scheduled job. That is a scheduler. It would need the owner's explicit `R3` decision, a separate design for what it reads (it would have to find the open actions without a session, which means reading the board or PRs on a timer, which is polling), and a review of where it stores its credentials and state. This proposal does not recommend it.
