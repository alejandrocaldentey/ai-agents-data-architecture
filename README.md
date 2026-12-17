# The data architecture behind my AI agents

> **En castellano.** Tengo varios agentes de IA que trabajan conmigo durante meses. Este repositorio
> explica los datos que lo hacen posible, con mi agente profesor como ejemplo: propone qué estudiar
> según lo que pide el mercado, yo lo apruebo, lo practico en casos reales y después me examina. El
> modelo es Claude, de Anthropic; lo propio es la arquitectura. Los datos de ejemplo son inventados.

**The model is Claude, by Anthropic.** I did not train or fine-tune it. My work is the architecture
around it: what the agent stores, when it must ask me, and how one week feeds the next.

> **Status: 🚧 in use, loop not closed yet.** From market signal to practical case, it works. From exam to
> the next plan, it is designed and tested here with sample data, but not in production.

# Part A · The teacher agent

## The problem

A chat can explain anything, but by next month it has forgotten what you studied, why, and what you got
wrong. **Teaching needs memory, and memory is a data problem.**

## The cycle

```mermaid
flowchart LR
    S[("1 · Market<br/>signals")] --> P["2 · Weekly<br/>plan"]
    P --> A{"3 · My<br/>approval"}
    A -- "yes" --> C["4 · Practical<br/>case"]
    A -- "change it" --> P
    C --> E["5 · Oral<br/>exam"]
    E -.-> R["6 · Reinforce<br/>weak topics"]
    R -.-> N["7 · Next<br/>plan"]
    N -. "a new week starts" .-> A

    classDef works fill:#e6f4ea,stroke:#188038,color:#111
    classDef partial fill:#fef7e0,stroke:#b06000,color:#111
    classDef designed fill:#f1f3f4,stroke:#5f6368,color:#111,stroke-dasharray:5 4
    class S,P,A,C works
    class E partial
    class R,N designed
```

Green works today, amber works in part and dashed grey is designed only.

## What is stored at each step, and what for

| Step | What is stored | What for | Table |
|---|---|---|---|
| 1 · Market signals | Role and skills asked for in job postings | Choose topics from evidence, not from fashion | `market_signals` |
| 2 · Weekly plan | Topics, minutes, resources and the reason for each choice | Be able to ask "why am I studying this?" | `weekly_plans` |
| 3 · My approval | Yes or no on the plan, and the decision in words | The agent proposes, the learner decides | `weekly_plans`, `decisions` |
| 4 · Practical case | The task, its progress and the session that did it | Continue next week from where it stopped | `work_items`, `sessions` |
| 5 · Oral exam | **Today:** one line of text. **Designed:** each question, its result and what was missing | Know exactly what failed | `exams`, `exam_answers` |
| 6 · Reinforcement | Nothing new: it is calculated from the last exam of each topic | Review only what is weak | `topics_to_reinforce` (view) |
| 7 · Next plan | A new plan whose first topic comes from the exam | Close the loop. It also waits for my approval | `weekly_plans` |

The agent makes mistakes too. Each confirmed one becomes a rule in `error_rules`, read at every start.

## What works today

Checked against the production database on 17 December 2026.

| Part | Status | Evidence |
|---|---|---|
| Market signals | ✅ Works | 934 distinct job postings; the latest plan cites aggregated percentages |
| Weekly plan and approval | ✅ Works, not every week | 3 plans in 5 weeks, all approved |
| Practical cases | ✅ Works | Two public cases, still growing: [lakehouse](https://github.com/alejandrocaldentey/fabric-lakehouse-food-prices) and [open table formats](https://github.com/alejandrocaldentey/dbt-iceberg-multi-engine) |
| Errors turned into rules | 🟡 Just started | 1 rule: too early to say that it prevents repeats |
| Oral exam | 🟡 In part | 1 exam recorded, as free text. **No table stores the result of each question** |
| Reinforcement and next plan | ⚪ Designed only | [`sql/next/exam_results.sql`](sql/next/exam_results.sql), tested with sample data |

**What this does not prove yet:** that I learn more with it. It has one learner, and without a result
per question there is nothing to measure.

## Next steps

1. **Store the result of every exam question** and let the weak topics open the next plan. This closes
   the loop and gives the first measure of learning: how many gaps close in the next exam.
2. **Enforce approval in the database.** Today it is a rule the agent follows. It needs its own role
   with minimum permissions, plus who approved each plan and when.

## Decisions

| ADR | Decision | Status |
|---|---|---|
| [0001](docs/adr/0001-memory-in-postgres.md) | The teacher's memory lives in Postgres, not in the chat | Proposed |
| [0002](docs/adr/0002-the-learner-approves-the-plan.md) | The agent proposes the plan and the learner approves it | Proposed |

## Try it (2 minutes)

You need `psql` and an empty Postgres database (tested on version 16). It creates one schema, `agents`.

```bash
export DATABASE_URL=postgresql://user@localhost:5432/empty_db
psql "$DATABASE_URL" -f sql/01_shared_by_all_agents.sql  # sessions, backlog, decisions, rules
psql "$DATABASE_URL" -f sql/02_teacher_agent.sql         # market signals and weekly plans
psql "$DATABASE_URL" -f sql/03_sample_data.sql           # invented data
psql "$DATABASE_URL" -f sql/04_walkthrough.sql           # one week of the cycle, step by step
psql "$DATABASE_URL" -f sql/next/exam_results.sql        # designed part: from exam to next plan
```

[`tests/run.sh`](tests/run.sh) runs everything plus the checks on another empty database. This is a
simplified, translated version of the real schema; constraints marked `[sample]` are stricter here.

# Part B · What all my agents share

🚧 **In preparation.** The teacher is one of several agents on the same base: versioned instructions, one
contract per capability, sessions, a backlog, decisions and error rules. The tables are already in
[`sql/01_shared_by_all_agents.sql`](sql/01_shared_by_all_agents.sql).

---

No real instructions, keys, project identifiers or personal data. MIT licence.
