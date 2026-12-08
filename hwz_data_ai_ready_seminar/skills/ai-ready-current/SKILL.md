---
name: ai-ready-current
description: "Assess and remediate the CURRENT factor of AI-ready data (Snowflake-Labs AI-Ready Data Framework, Factor 3) for one Snowflake schema: data freshness vs. SLA, change detection (change tracking/streams), incremental updates. Use when: check if data is up to date, stale data, Aktualität prüfen, 6C Current. Triggers: ai-ready current, freshness check, data freshness, veraltete Daten."
---

# AI-Ready: Current (Factor 3)

Data reflects the present state, and freshness is enforced by infrastructure, not assumed by convention. A model treats every input as truth – stale data gives confident, wrong answers.
Source: https://github.com/Snowflake-Labs/ai-ready-data (requirements.yaml, profile `agents`).

All user-facing output is **German (Swiss, `ss`, «ihr»)**.

## Conventions (shared by all ai-ready-* skills)

**Modes**
- `full` (default, when invoked directly): Steps 1–5 with stopping points.
- `check-only` (when called by `ai-ready-6c`, or when the user says «nur prüfen» / «ändere nichts»): Steps 1–3 only, no fix offer, no changes. Scope comes from the caller – do not ask again.

**Data types** – this skill checks structured tables/views with typed business columns (orders, customers, products) using profile `agents`. Always write `DATENART = 'strukturiert'`.

**Results table** – created by the lab setup; create it only if missing:
```sql
CREATE TABLE IF NOT EXISTS {db}.{schema}.AI_READY_RESULTS (
  RUN_ID VARCHAR, PHASE VARCHAR, C VARCHAR, DATENART VARCHAR, REQUIREMENT VARCHAR, OBJEKT VARCHAR,
  VALUE FLOAT, THRESHOLD FLOAT, PASSED BOOLEAN, BEFUNDE NUMBER, DETAIL VARCHAR, FIX_TYPE VARCHAR,
  CHECKED_AT TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP());
```
- One row per requirement × object. `RUN_ID` = value passed by the caller, else `'{C}-' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD-HH24MISS')`.
- `PHASE` = `'vorher'` (raw objects `RAW_*` and staging objects `STG_*` of the existing pipeline) or `'nachher'` (data products after remediation).
- `BEFUNDE` = number of offending rows/columns (0 if passed); `DETAIL` = one German sentence with the business impact.
- `FIX_TYPE` for every failed row:
  - `verbessern` – metadata/governance on existing objects, no new data object: comments, PK/FK constraints, tags, masking/row policies, grants, change tracking.
  - `pipeline` – needs a new data product on top of the staging layer: typed/deduplicated view or dynamic table, semantic view.

**Lab objects (ACME_AI_READY.LAB)** – raw `RAW_ORDERS`, `RAW_ORDERS_DELTA`, `RAW_CUSTOMERS`, `RAW_PRODUCTS`, `CUSTOMER_ID_MAP`; staging `STG_ORDERS`, `STG_CUSTOMERS`, `STG_SALES_DAILY` (loaded by stream `STR_RAW_ORDERS` and the task graph `TSK_LOAD_STG_ORDERS` → `TSK_LOAD_STG_CUSTOMERS` → `TSK_AGG_DAILY`; check them like any table, but never alter the stream or tasks). Write the real table name to `OBJEKT`. When remediating, use exactly these names so the notebook checks work:
`GOLD_ORDERS` (built on `STG_ORDERS`), `SV_ACME_SALES`.

## Workflow

### Step 1: Scope
Ask: database + schema, profile, the date column per table, the freshness SLA (default: 1 day for agents), the reference date (`CURRENT_DATE()` or a config table such as `ACME_CONFIG.AS_OF_DATE`).
**⚠️ STOP**: Confirm SLA and reference date.

### Step 2: Run checks (read-only, score 0–1)

**Source of truth:** for every requirement below, first fetch the repo implementation and use its SQL (replace `{{ database }}`, `{{ schema }}`, `{{ asset }}` etc.):
- check: `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/requirements/<requirement>/snowflake/check.md`
- diagnostic (drill-down in Step 3): same path, `diagnostic.md`
- fix (Step 4): same path, `fix.md`
- platform notes: `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/platforms/snowflake.md`

**Requirement list and thresholds = repo profile.** Read the local profile `../ai-ready-6c/profiles/agents.yaml` (in a Snowsight workspace: `.snowflake/cortex/skills/ai-ready-6c/profiles/agents.yaml`, a copy of the repo file); only if it is missing, fetch `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/profiles/agents.yaml`. Run **every** requirement listed under this stage, with exactly its `min` threshold – no more, no fewer. The table below mirrors the profile; if the fetched profile differs, the profile wins. Report a requirement as `N/A` (with reason) only if its `check.md` returns NULL or the feature is unavailable – never drop it silently, never return a hard-coded 1.0/0.0. Follow the repo scoring conventions: `UPPER()` on both sides of `information_schema` filters, `NULLIF(denominator, 0)`, stable `ORDER BY` with `LIMIT` on `account_usage`. Use the inline SQL in the table below only if a file cannot be fetched or has no implementation, and say which source you used.

**Offline fallback (no web access, e.g. fetch blocked in a trial account):** try the first fetch once. If it fails, do not retry further URLs in this run: take the requirement list and thresholds from the table below, use its inline SQL, and for rows that only say "use repo `check.md`" write an equivalent check from the description (value 0–1, same threshold). Tell the user once: «Quelle: eingebaute Prüfungen (GitHub nicht erreichbar)».

| Requirement | agents | SQL |
|---|---|---|
| data_freshness | 1.00 | per table: `SELECT IFF(DATEDIFF(day, MAX(date_col), {ref_date}) <= {sla_days}, 1, 0) AS value, DATEDIFF(day, MAX(date_col), {ref_date}) AS days_behind FROM t` (parse text dates first) |
| change_detection | 1.00 | `SHOW TABLES IN SCHEMA {db}.{schema}` → share with `change_tracking = 'ON'` or a stream (`SHOW STREAMS`) |
| incremental_update_coverage | 0.50 | share of pipelines that load incrementally (streams/tasks, dynamic tables with `refresh_mode = INCREMENTAL`, MERGE-based loads) vs. full reload; 0 if no pipeline exists yet – report «noch keine Pipeline» |
| propagation_latency_compliance | 0.80 | only if dynamic tables exist: lag within SLA (`SHOW DYNAMIC TABLES`) – otherwise «n. a.» |

Write one row per requirement × object to `AI_READY_RESULTS` as described in **Conventions** (`C = 'Current'`, `DATENART`, `PHASE`, `BEFUNDE`, `FIX_TYPE` for failures).

### Step 3: Report (German)
Mark each failure as «Verbessern» or «Pipeline».
Requirement | Objekt | Score | Schwelle | Status | Befund («letzte Bestellung vor 40 Tagen»).
Warum wichtig: the recent weeks are missing, so a current drop is invisible.

**⚠️ STOP**: Ask which gaps to close.

### Step 4: Remediate (only after approval; skipped in `check-only`)
Do `verbessern` fixes first, then `pipeline` fixes.
- Missing recent data: load the late delivery / delta table and union it into the data product view
- Change detection: `ALTER TABLE t SET CHANGE_TRACKING = TRUE` (cheap) – streams/tasks only if a real pipeline needs them (cost)
- Freshness SLA: document it as a comment (`COMMENT = 'SLA: täglich'`) and optionally a data metric function (`data-quality` skill)

Keep it cheap: no scheduled tasks or dynamic tables unless the user asks.
Show SQL, wait for «ja», execute.

### Step 5: Verify
Re-run Step 2 (`PHASE = 'nachher'`), show vorher/nachher.

## Stopping Points
- ✋ Step 1 · ✋ Step 3 · ✋ Step 4

## Output
Scored Current stage in `AI_READY_RESULTS`, data product including the latest data.
