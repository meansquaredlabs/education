---
name: ai-ready-consumable
description: "Assess and remediate the CONSUMABLE factor of AI-ready data (Snowflake-Labs AI-Ready Data Framework, Factor 2) for one Snowflake schema: native formats (no text-encoded dates/numbers), chunk readiness, search/embedding coverage, search optimization, evaluation sets. Use when: check if data is in the right format for AI, chunks too large, no search index, Konsumierbarkeit prüfen, 6C Consumable. Triggers: ai-ready consumable, consumable check, chunk readiness, embedding coverage."
---

# AI-Ready: Consumable (Factor 2)

Data is served in the right format and at the right latency for AI – typed columns, chunks sized for context windows, an index the agent can query, and evaluation sets that prove it works.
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
Ask: database + schema, profile (`agents` / `rag`), which tables hold text/documents (chunk tables) and which search services exist (`SHOW CORTEX SEARCH SERVICES IN SCHEMA {db}.{schema}`).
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
| native_format_availability | 0.70 | – | share of columns whose content matches a native type, e.g. dates/amounts stored as VARCHAR fail: `SELECT COUNT_IF(TRY_TO_DATE(dt,'YYYY-MM-DD') IS NOT NULL AND TRY_TO_NUMBER(amt,12,2) IS NOT NULL) / COUNT(*) FROM t` |
| chunk_readiness | – | 0.90 | share of chunks between 80 and 1'500 characters that end on a sentence boundary: `SELECT COUNT_IF(LENGTH(txt) BETWEEN 80 AND 1500 AND RIGHT(RTRIM(txt),1) IN ('.',':',')')) / COUNT(*) FROM chunks` |
| embedding_coverage | – | 0.90 | chunk tables covered by a Cortex Search service (managed embeddings) or a VECTOR column / chunk tables |
| vector_index_coverage | – | 0.90 | same as above, counting only services in state `ACTIVE` (`SHOW CORTEX SEARCH SERVICES`) |
| search_optimization | 0.80 | 0.80 | `SHOW TABLES` → `search_optimization = 'ON'` / tables. Score exactly as the repo check; for small lab tables you may add the note «bei < 1 Mio. Zeilen kaum nötig», but keep the score and status |
| eval_coverage | 0.30 | 0.30 | data products with an evaluation set (table with question + expected answer, e.g. `*_EVAL_SET`) or verified queries in a semantic view |
| access_optimization | 0.80 | – | large tables with a clustering key (`SHOW TABLES` → `cluster_by`) – use repo `check.md` |
| point_lookup_availability | 0.70 | – | tables usable for fast key lookups (clustering/search optimization on the key) – use repo `check.md` |
| serving_latency_compliance | 0.90 | – | share of recent queries on the schema within the latency target (`ACCOUNT_USAGE.QUERY_HISTORY`) – use repo `check.md`; N/A if no history |
| embedding_dimension_consistency | – | 1.00 | VECTOR columns with one consistent dimension per embedding model – use repo `check.md`; N/A if no VECTOR columns |
| retrieval_recall_compliance | – | 0.85 | recall of the search service on an evaluation set – use repo `check.md`; N/A if no eval set |

Critical-content check (rag): a key rule must sit in one chunk, e.g. `COUNT_IF(txt ILIKE '%höchstens 10 %%ohne weitere Freigabe%')` ≥ 1.

Write one row per requirement × object to `AI_READY_RESULTS` as described in **Conventions** (`C = 'Consumable'`, `DATENART`, `PHASE`, `BEFUNDE`, `FIX_TYPE` for failures).

### Step 3: Report (German)
Group by `DATENART` (strukturiert | unstrukturiert); mark each failure as «Verbessern» or «Pipeline».
Requirement | Objekt | Score | Schwelle | Status | Befund («4 Chunks mitten im Satz geschnitten», «kein Suchindex»).
Warum wichtig: without a uniform date no monthly trend; a split rule is retrieved only by half; without an index the agent cannot find the document; without an eval set nobody knows whether answers are right.

**⚠️ STOP**: Ask which gaps to close.

### Step 4: Remediate (only after approval; skipped in `check-only`)
Do `verbessern` fixes first, then `pipeline` fixes.
- Types: cleaned view with `TRY_TO_DATE` / `TRY_TO_NUMBER`
- Chunks: parse once `AI_PARSE_DOCUMENT(TO_FILE('@stage', path), {'mode':'LAYOUT','page_split':TRUE})` into a cache table, then `SNOWFLAKE.CORTEX.SPLIT_TEXT_RECURSIVE_CHARACTER(text, 'markdown', 700, 100)`; strip page headers; drop chunks < 40 characters
- Search: `CREATE CORTEX SEARCH SERVICE ... ON <text> ATTRIBUTES <filters> WAREHOUSE = <xs_wh> TARGET_LAG = '1 day' AS SELECT ...` (cost: keep lag long, drop after the lab)
- Eval set: table `(input_query VARCHAR, ground_truth VARIANT)` with 5–10 questions and expected answers
- Search optimization only for large tables (cost)

Show SQL, wait for «ja», execute.

### Step 5: Verify
Re-run Step 2 (`PHASE = 'nachher'`), run one test search with `SNOWFLAKE.CORTEX.SEARCH_PREVIEW`, show vorher/nachher.

## Stopping Points
- ✋ Step 1 · ✋ Step 3 · ✋ Step 4 (search services cost credits – confirm warehouse and lag)

## Output
Scored Consumable stage in `AI_READY_RESULTS`, typed views, clean chunk table, search service, eval set.
