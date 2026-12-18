# ADR 0002: The agent proposes the plan and the learner approves it

- **Status:** Accepted, signed by Alejandro Caldentey on 18 Dec 2026.
- **In use since:** November 2026. Written down on 17 December 2026.

## Context

The agent can read hundreds of market signals, but it does not know how much time I have this week or
where I want to go. A wrong plan costs hours of study and nobody notices until it is too late.

## Decision

Every plan is saved with `approved = false`, together with the signal behind it. It only counts once I
say yes in a session. The agent may argue for a topic, but it does not decide.

## What we rejected

These options were compared while writing this ADR.

| Option | Why not |
|---|---|
| The agent plans and starts on its own | Faster, but it optimises for what the market asks, not for what I need. The learner stops thinking about why |
| A fixed syllabus | Predictable, but it does not react to the market or to what the learner fails |
| The learner chooses without a proposal | We tend to study what we already like, and the gaps stay hidden |

## Consequences

- It has already changed a plan: in the first one, a topic was replaced after discussing it.
- It creates a bottleneck. With no session there is no plan: 3 plans in the first 5 weeks.
- Today approval is a rule that the agent follows and a yes/no column. The database does not stop the
  agent from setting it, and does not store who approved or when. Both are next steps.

## When to revisit

With many learners, one approval per plan does not scale. A first option: approve the goal once and
review only the plans that move away from it.
