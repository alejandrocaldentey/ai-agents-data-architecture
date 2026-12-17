#!/usr/bin/env bash
# Runs everything against the database in the standard PG* variables or DATABASE_URL.
# It creates the schema "agents", so use an empty database.
set -euo pipefail
cd "$(dirname "$0")/.."
run() { psql ${DATABASE_URL:+"$DATABASE_URL"} -X -v ON_ERROR_STOP=1 "$@"; }

for f in sql/shared_by_all_agents.sql agents/teacher/sql/*.sql tests/checks.sql; do
  echo "== $f"; run -q -f "$f"
done

echo "== two sessions claim the same item at the same time"
read -r item a b < <(run -qAt -F ' ' <<'SQL'
set search_path to agents;
insert into sessions (agent_name, capability, heartbeat_at) values ('race', 'race', now()), ('race', 'race', now());
insert into work_items (agent_name, type) values ('race', 'race');
select (select max(id) from work_items), min(id), max(id) from sessions where agent_name = 'race';
SQL
)
claim() { run -qAt -c "begin; select agents.claim_work_item($item, $1); select pg_sleep(1); commit;" | grep -E '^[tf]$'; }
tmp=$(mktemp -d); claim "$a" > "$tmp/a" & claim "$b" > "$tmp/b" & wait
won=$(cat "$tmp/a" "$tmp/b" | grep -c t || true)
[ "$won" = 1 ] && echo "Exactly one session won" || { echo "FAILED: $won sessions won"; exit 1; }
