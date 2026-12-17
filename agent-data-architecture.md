# Agent data architecture

*Checked against the live database on 17 December 2026. Everything here is in use unless marked **Partial** or **Designed only**.*

## 1. The idea

AI agents forget: each new conversation starts from zero, and two open conversations can repeat or contradict each other. This system keeps every rule, task, decision and lesson in Postgres, so any session can pick up where the last one stopped. A conversation belongs to one session, while a database row can be shared, versioned and searched.

## 2. The layers

```mermaid
flowchart LR
    H["Human owner<br/>approves rule changes"]
    subgraph PG["Postgres"]
        C["1. Common protocol<br/>how every agent works"]
        I["2. Agent instructions<br/>role, permissions, limits"]
        K["3. Capability contracts<br/>what is delivered"]
        D["5. Data<br/>sessions, queue, decisions,<br/>errors, reviews, knowledge"]
    end
    S["4. Skills<br/>how it is done"]
    H -->|approves| C
    C --> I --> K --> S
    S -->|reads and writes| D
    D -.->|proposals| H
```

If a skill conflicts with the instructions or the contract, the skill loses. Skills are stored outside Postgres, which holds only a pointer to each one.

Two groups of agents share the common protocol. The business group has four specialists (content, business development, client delivery, finance) and a supervisor. The second group has its own schema and supervisor. **Partial:** most of its contracts do not follow the common template yet.

## 3. Main tables

| Table | What it is for |
|---|---|
| `nucleo` (core) | Common protocol, versioned, with who approved each version |
| `agent_instructions` | Each agent's instructions; old versions are closed, not overwritten |
| `capability_versions` | One contract per capability: input, output, timing, quality, limits |
| `agent_runs` | Sessions: who, what, start, last activity, result |
| `work_items` | Queue of pending work: priority, date and the session holding it |
| `decisions` | What was decided and in what context |
| `agent_errors` | Confirmed mistakes, each with a one-sentence rule |
| `review_queue` | Proposals and alerts waiting for a person or the supervisor |
| `evals` | Scores and feedback for each agent |
| `knowledge_items` | Approved templates, criteria, patterns and pointers to skills |

## 4. One session, start to finish

1. **Load.** A short text in the agent's workspace sends it to the database for its current instructions and the common protocol.
2. **Register.** It opens a session row and checks for other active sessions of the same agent.
3. **Prepare.** It reads its pending work, the contract for the task, approved knowledge, its own error rules and recent decisions.
4. **Claim.** It reserves a task with a single atomic update. If another active session holds the task, the claim fails; after three hours without activity, it can be taken over.
5. **Work.** It follows the skill, updates its last activity and checks its error rules before delivering.
6. **Close.** It releases or completes the task, logs confirmed errors and unrecorded decisions, and closes the session with a short summary.

## 5. Control

- **Write permissions.** Instructions say which tables each agent may write to.
- **Human approval.** Required to change the protocol, instructions, contracts, approved knowledge or database structure. Outbound messages and publishing need it too, per item or by standing rule.
- **Evaluation.** The supervisor scores agents from 0 to 100 using existing records. A score is only a proposal until the owner approves it. Every two weeks it also reviews the whole system for consistency and drift. The two supervisors audit each other.
- **From error to rule.** A person confirms the mistake, and the agent logs it with a one-sentence rule that it must read in every later session. Similar rules are later merged into a checklist skill that the owner approves. **Partial:** only one agent has done this last step, with 18 rules.

## 6. Three architecture decisions

1. **Work continues from the database, not the session** (October 2026). We chose a queue with atomic claims, plus a "next step" on long client work. We rejected scheduled jobs that resume each agent's work, because the owner prefers agents to ask when a session starts. The trigger: two parallel sessions duplicated work. A few recurring jobs exist today.
2. **Instructions, contracts and skills are separate** (December 2026). Agents write their own skills. We rejected rewriting instructions whenever a method changed, because methods change often and roles and limits should not.
3. **The supervisor proposes and a person decides** (September 2026). We rejected an autonomous top-level agent able to redesign the system, because someone would have to audit that agent too, and these changes need business judgement.

## 7. What works and what does not

**Works well**
- 140 of the 143 business sessions opened in the last 30 days are closed with a summary.
- All 37 active business contracts follow one template, although seven have no skill yet.
- Rules have a history, and one protocol change reaches both groups.

**Does not work well yet**
- **Limits between agents rely on instructions, not on database permissions.**
- **Agents can skip steps.** One session has been open for over five days, and agents report their own success.
- **Written rules do not guarantee learning.** Similar mistakes have come back after being logged.
- **Evaluation is subjective.** A model gives every score, fewer than half of the 37 business evaluations are marked as approved, and the business supervisor has no scores of its own.
- **Some text lives outside the database and can drift.** A recent check found outdated text for three of five agents.
- **Instructions still change too often:** nine new business versions since 10 December.

**Designed only**
- Reference examples for testing agents: the type exists, with no entries.
- Draft-versus-final comparison in evaluations: the columns exist and are empty.
- Graduated autonomy: five levels exist, but every active business contract uses the same one.
