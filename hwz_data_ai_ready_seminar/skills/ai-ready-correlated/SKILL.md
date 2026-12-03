---
name: ai-ready-correlated
description: "Assess and remediate the CORRELATED factor of AI-ready data (Snowflake-Labs AI-Ready Data Framework, Factor 4) for one Snowflake schema: data provenance, lineage, record-level traceability (orphans, source ids), agent attribution (query tags); for documents: chunks traceable to file and page. Use when: check traceability, where does this data come from, lineage, Nachvollziehbarkeit prüfen, 6C Correlated. Triggers: ai-ready correlated, lineage check, provenance, traceability."
---

# AI-Ready: Correlated (Factor 4)

Data is traceable from source to every decision it informs. When an agent answers wrongly you must trace back: which record, which document, which transformation, which agent.
Source: https://github.com/Snowflake-Labs/ai-ready-data (requirements.yaml, profiles `agents` + `rag`).

All user-facing output is **German (Swiss, `ss`, «ihr»)**.

## Conventions (shared by all ai-ready-* skills)

**Modes**
- `full` (default, when invoked directly): Steps 1–5 with stopping points.
- `check-only` (when called by `ai-ready-6c`, or when the user says «nur prüfen» / «ändere nichts»): Steps 1–3 only, no fix offer, no changes. Scope comes from the caller – do not ask again.

**Data types** – classify every object before checking:
- `strukturiert`: tables/views with typed business columns (orders, customers, products) → profile `agents`.
- `unstrukturiert`: free text or document chunks (reviews, `*_CHUNKS`, parsed documents) → profile `rag`.
Run the checks that apply to each data type; report both separately.

**Results table** – created by the lab setup; create it only if missing:
```sql
CREATE TABLE IF NOT EXISTS {db}.{schema}.AI_READY_RESULTS (
  RUN_ID VARCHAR, PHASE VARCHAR, C VARCHAR, DATENART VARCHAR, REQUIREMENT VARCHAR, OBJEKT VARCHAR,
  VALUE FLOAT, THRESHOLD FLOAT, PASSED BOOLEAN, BEFUNDE NUMBER, DETAIL VARCHAR, FIX_TYPE VARCHAR,
  CHECKED_AT TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP());
```
- One row per requirement × object. `RUN_ID` = value passed by the caller, else `'{C}-' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD-HH24MISS')`.
- `PHASE` = `'vorher'` (raw objects) or `'nachher'` (data products after remediation).
- `BEFUNDE` = number of offending rows/columns/chunks (0 if passed); `DETAIL` = one German sentence with the business impact.
- `FIX_TYPE` for every failed row:
  - `verbessern` – metadata/governance on existing objects, no new data object: comments, PK/FK constraints, tags, masking/row policies, document metadata (title, owner, validity), grants, change tracking.
  - `pipeline` – needs a new data product next to the raw data: typed/deduplicated view, cleaned/redacted text table, structure-aware chunk table, search service, semantic view.

**Lab objects (ACME_AI_READY.LAB)** – when remediating, use exactly these names so the notebook checks work:
`GOLD_ORDERS`, `REVIEWS_CLEAN`, `DOC_METADATA`, `POLICY_CHUNKS`, `SV_ACME_SALES`, `SEARCH_ACME_DOCS`.

## Workflow

### Step 1: Scope
Ask: database + schema, profile, raw vs. data product objects, the foreign keys that link records.
Note: lineage and query history come from `SNOWFLAKE.ACCOUNT_USAGE` with up to ~3 h latency and need `IMPORTED PRIVILEGES` on SNOWFLAKE. In a fresh trial account report those checks as «noch nicht messbar», never as failed.
**⚠️ STOP**: Confirm scope.

### Step 2: Run checks (read-only, score 0–1)

**Source of truth:** for every requirement below, first fetch the repo implementation and use its SQL (replace `{{ database }}`, `{{ schema }}`, `{{ asset }}` etc.):
- check: `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/requirements/<requirement>/snowflake/check.md`
- diagnostic (drill-down in Step 3): same path, `diagnostic.md`
- fix (Step 4): same path, `fix.md`
- platform notes: `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/platforms/snowflake.md`

**Requirement list and thresholds = repo profile.** Fetch `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/profiles/<profile>.yaml` (`agents` or `rag`) and run **every** requirement listed under this stage, with exactly its `min` threshold – no more, no fewer. The table below mirrors the profiles; if the fetched profile differs, the profile wins. Report a requirement as `N/A` (with reason) only if its `check.md` returns NULL or the feature is unavailable – never drop it silently, never return a hard-coded 1.0/0.0. Follow the repo scoring conventions: `UPPER()` on both sides of `information_schema` filters, `NULLIF(denominator, 0)`, stable `ORDER BY` with `LIMIT` on `account_usage`. Use the inline SQL in the table below only if a file cannot be fetched or has no implementation, and say which source you used.

**Offline fallback (no web access, e.g. fetch blocked in a trial account):** try the first fetch once. If it fails, do not retry further URLs in this run: take the requirement list and thresholds from the table below, use its inline SQL, and for rows that only say "use repo `check.md`" write an equivalent check from the description (value 0–1, same threshold). Tell the user once: «Quelle: eingebaute Prüfungen (GitHub nicht erreichbar)».

| Requirement | agents | rag | SQL |
|---|---|---|---|
| record_level_traceability | 0.30 | 0.50 | records that resolve to a source/parent record: `SELECT 1 - COUNT_IF(p.pk IS NULL) / COUNT(*) FROM child c LEFT JOIN parent p ON p.pk = c.fk`; for chunks: `COUNT_IF(file_name IS NOT NULL AND page_no IS NOT NULL) / COUNT(*)` (0 if the columns do not exist) |
| data_provenance | 0.50 | 0.50 | objects whose comment or tag names the origin system / owner: `COUNT_IF(comment IS NOT NULL) ` on `INFORMATION_SCHEMA.TABLES` + `TAG_REFERENCES` for a source/owner tag |
| lineage_completeness | 0.50 | 0.50 | data products whose upstream objects are known: `SNOWFLAKE.CORE.GET_LINEAGE('{db}.{schema}.{obj}', 'TABLE', 'UPSTREAM', 2)` (or `ACCOUNT_USAGE.OBJECT_DEPENDENCIES` for views) – load the `lineage` skill for details |
| agent_attribution | 0.80 | 0.30 | share of write queries on the schema with a `QUERY_TAG` (`ACCOUNT_USAGE.QUERY_HISTORY`, last 7 days) – «nicht messbar» if history is empty |
| pipeline_execution_audit | 0.50 | – | only if tasks/dynamic tables exist: runs recorded in `TASK_HISTORY` – otherwise «n. a.» |

Write one row per requirement × object to `AI_READY_RESULTS` as described in **Conventions** (`C = 'Correlated'`, `DATENART`, `PHASE`, `BEFUNDE`, `FIX_TYPE` for failures).

### Step 3: Report (German)
Group by `DATENART` (strukturiert | unstrukturiert); mark each failure as «Verbessern» or «Pipeline».
Requirement | Objekt | Score | Schwelle | Status | Befund («30 Bestellungen ohne gültigen Kunden», «Chunks ohne Datei/Seite»).
Warum wichtig: orphans make revenue vanish – a top customer drops in the ranking; an answer without source cannot be cited or checked.

**⚠️ STOP**: Ask which gaps to close.

### Step 4: Remediate (only after approval; skipped in `check-only`)
Do `verbessern` fixes first, then `pipeline` fixes.
- Orphans: mapping table (old id → new id, with comment on why) + `COALESCE` in the data product view; never delete
- Chunks: keep `FILE_NAME`, `PAGE_NO`, `CHUNK_ID` and use them as id/title columns in the search service (citations)
- Provenance: `COMMENT ON TABLE ... IS 'Quelle: ERP, täglich'` and a `DATA_OWNER` tag
- Lineage: build data products as views/CTAS on the raw tables (Snowflake records the dependency); show the lineage graph in Snowsight
- Attribution: `ALTER SESSION SET QUERY_TAG = 'lab:<step>'` for pipeline/agent runs

Show SQL, wait for «ja», execute.

### Step 5: Verify
Re-run Step 2 (`PHASE = 'nachher'`), show vorher/nachher.

## Stopping Points
- ✋ Step 1 · ✋ Step 3 · ✋ Step 4

## Output
Scored Correlated stage in `AI_READY_RESULTS`, resolved orphans, citable chunks, documented provenance.
