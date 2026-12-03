---
name: ai-ready-clean
description: "Assess and remediate the CLEAN factor of AI-ready data (Snowflake-Labs AI-Ready Data Framework, Factor 0) for one Snowflake schema: completeness, uniqueness, referential integrity, schema conformity, value ranges, categorical validity, encoding. Structured tables and unstructured text (reviews, chunks). Use when: check if data is clean, find nulls/duplicates/orphans, Clean-Prüfung, 6C Clean. Triggers: ai-ready clean, clean check, Datenqualität prüfen, Duplikate finden."
---

# AI-Ready: Clean (Factor 0)

Clean data is accurate, complete and valid enough for the workload. Not "perfect" – good enough that an agent does not answer wrongly.
Source: https://github.com/Snowflake-Labs/ai-ready-data (requirements.yaml, profiles `agents` + `rag`).

All user-facing output is **German (Swiss, `ss`, address «ihr»)**. Keep requirement keys in English.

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
  - `pipeline` – needs a new data product next to the raw data: typed/deduplicated gold table (`GOLD_ORDERS`, dynamic table), cleaned/redacted text table, structure-aware chunk table, search service, semantic view.

**Lab objects (ACME_AI_READY.LAB)** – when remediating, use exactly these names so the notebook checks work:
`GOLD_ORDERS`, `REVIEWS_CLEAN`, `DOC_METADATA`, `POLICY_CHUNKS`, `SV_ACME_SALES`, `SEARCH_ACME_DOCS`.

## Workflow

### Step 1: Scope
Ask (one question block): database + schema, workload profile (`agents` = text-to-SQL on tables, `rag` = documents/free text), key/FK columns if not obvious.
Discover objects:
```sql
SELECT table_name, table_type, row_count FROM {db}.INFORMATION_SCHEMA.TABLES WHERE table_schema = '{schema}' ORDER BY 1;
```
**⚠️ STOP**: Confirm scope and profile.

### Step 2: Run checks (read-only, score 0–1)

**Source of truth:** for every requirement below, first fetch the repo implementation and use its SQL (replace `{{ database }}`, `{{ schema }}`, `{{ asset }}` etc.):
- check: `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/requirements/<requirement>/snowflake/check.md`
- diagnostic (drill-down in Step 3): same path, `diagnostic.md`
- fix (Step 4): same path, `fix.md`
- platform notes: `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/platforms/snowflake.md`

**Requirement list and thresholds = repo profile.** Fetch `https://raw.githubusercontent.com/Snowflake-Labs/ai-ready-data/main/skills/ai-ready-data/profiles/<profile>.yaml` (`agents` or `rag`) and run **every** requirement listed under this stage, with exactly its `min` threshold – no more, no fewer. The table below mirrors the profiles; if the fetched profile differs, the profile wins. Report a requirement as `N/A` (with reason) only if its `check.md` returns NULL or the feature is unavailable – never drop it silently, never return a hard-coded 1.0/0.0. Follow the repo scoring conventions: `UPPER()` on both sides of `information_schema` filters, `NULLIF(denominator, 0)`, stable `ORDER BY` with `LIMIT` on `account_usage`. Use the inline SQL in the table below only if a file cannot be fetched or has no implementation, and say which source you used.

**Offline fallback (no web access, e.g. fetch blocked in a trial account):** try the first fetch once. If it fails, do not retry further URLs in this run: take the requirement list and thresholds from the table below, use its inline SQL, and for rows that only say "use repo `check.md`" write an equivalent check from the description (value 0–1, same threshold). Tell the user once: «Quelle: eingebaute Prüfungen (GitHub nicht erreichbar)».
Each check returns `value` 0–1 (1 = perfect). Pass if `value >= threshold`.

| Requirement | agents | rag | SQL (per table/column) |
|---|---|---|---|
| data_completeness | 0.99 | 0.98 | `SELECT 1 - COUNT_IF(col IS NULL OR TRIM(col::STRING) = '') / NULLIF(COUNT(*),0) AS value FROM t` |
| uniqueness | 0.99 | 0.99 | `SELECT COUNT(DISTINCT key) / NULLIF(COUNT(*),0) AS value FROM t` (for text: key = `HASH(customer, product, text)`) |
| referential_integrity | 0.99 | – | `SELECT 1 - COUNT_IF(p.pk IS NULL) / NULLIF(COUNT(*),0) AS value FROM child c LEFT JOIN parent p ON p.pk = c.fk` |
| schema_conformity | 0.999 | 0.999 | share of values castable to the intended type: `SELECT COUNT_IF(TRY_TO_DATE(col) IS NOT NULL) / NULLIF(COUNT(*),0)` (dates/numbers stored as text fail) |
| syntactic_validity | 1.0 | 1.0 | share of values that parse in their declared syntax (e.g. JSON via `TRY_PARSE_JSON`, emails, IDs) – use repo `check.md` |
| value_range_validity | 0.999 | – | `SELECT COUNT_IF(qty > 0 AND amount >= 0) / NULLIF(COUNT(*),0) AS value FROM t` |
| categorical_validity | 0.999 | – | share of values in the declared code list, e.g. `COUNT_IF(region IN ('Nord','Süd','Ost','West'))` |
| encoding_validity | 1.0 | 1.0 | `SELECT 1 - COUNT_IF(col LIKE '%' \|\| CHR(65533) \|\| '%' OR col LIKE '%' \|\| CHR(0) \|\| '%') / NULLIF(COUNT(*),0)` |

Unstructured extra (rag): contradiction between rating and text, e.g. `COUNT_IF(stars = 5 AND AI_SENTIMENT(text):categories[0]:sentiment::STRING = 'negative')` on a sample (≤ 200 rows, AI cost).

Write one row per requirement × object to `AI_READY_RESULTS` as described in **Conventions** (`C = 'Clean'`, `DATENART`, `PHASE`, `BEFUNDE`, `FIX_TYPE` for failures).

### Step 3: Report (German)
Group by `DATENART` (strukturiert | unstrukturiert); mark each failure as «Verbessern» or «Pipeline».
Table: Requirement | Objekt | Score | Schwelle | Status (✓/✗) | Befund (count, e.g. «25 doppelte Bestellnummern»).
Add one line «Warum wichtig» per failure, e.g. duplicates inflate revenue of single customers; orphans make revenue vanish in joins.
Offer drill-down: show the offending rows (`LIMIT 10`).

**⚠️ STOP**: Ask which failures to remediate.

### Step 4: Remediate (only after approval; skipped in `check-only`)
Do `verbessern` fixes first, then `pipeline` fixes.
Never overwrite raw data. Build a cleaned view/table next to it:
- duplicates: `QUALIFY ROW_NUMBER() OVER (PARTITION BY key ORDER BY key) = 1`
- nulls / invalid ranges: filter or default, state which rows are dropped
- orphans: mapping table (old → new key) + `LEFT JOIN` + `COALESCE`
- mixed formats: `COALESCE(TRY_TO_DATE(x,'YYYY-MM-DD'), TRY_TO_DATE(x,'DD.MM.YYYY'), ...)`, `TRY_TO_NUMBER(REPLACE(...))`
- categories: `CASE` normalisation
- text: dedupe on hash, drop empty

Show the exact SQL, wait for «ja», execute.

### Step 5: Verify
Re-run Step 2 on the cleaned object, insert with `PHASE = 'nachher'`, show vorher/nachher per requirement. Remaining failures: fixed or explicitly accepted (with reason).

## Stopping Points
- ✋ Step 1 scope · ✋ Step 3 before any change · ✋ Step 4 each fix SQL

## Output
Scored Clean stage (vorher/nachher) in `AI_READY_RESULTS`, German summary, cleaned objects (views/CTAS) – raw data unchanged.
