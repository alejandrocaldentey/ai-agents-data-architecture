# ADR 0001: The teacher's memory lives in Postgres, not in the chat

- **Status:** Accepted, signed by Alejandro Caldentey on 18 Dec 2026.
- **In use since:** August 2026. Written down on 17 December 2026.

## Context

Learning takes months and a chat session takes an hour. The agent starts every session from zero, so
something outside the chat must hold the plans, the decisions and the mistakes. At one point a copy of
the rules in a Markdown file contradicted the database, and nothing said which one was right.

## Decision

Postgres is the only source of truth. The agent reads it when a session starts and writes to it before
the session ends. If a conversation or a file says something else, the database wins.

## What we rejected

| Option | Why not |
|---|---|
| The memory of the chat | It cannot be queried, versioned or audited, and it changes without notice |
| Rules and notes in Markdown files | Rejected when the conflict appeared: two copies, and no way to know which is current |
| A vector database | Compared while writing this ADR. "What did the learner get wrong last week?" needs an exact answer, not the most similar text |

## Consequences

- Any session can start from zero, and the history of the learner is plain SQL.
- The model can be replaced without losing the learner's history.
- Writing things down depends on the agent following its rules. What it does not write is lost.
- If the database is down, the agent stops. It does not improvise from memory.

## When to revisit

When there is enough long text (answers, essays) to need search by meaning. Postgres can add that next
to these tables.
