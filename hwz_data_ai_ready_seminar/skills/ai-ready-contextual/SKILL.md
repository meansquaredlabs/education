---
name: ai-ready-contextual
description: "Assess and remediate the CONTEXTUAL factor of AI-ready data (Snowflake-Labs AI-Ready Data Framework, Factor 1) for one Snowflake schema: semantic documentation (comments, semantic views), primary keys, relationships, temporal scope, units of measure; for documents: titles, sections, language. Use when: check if meaning is documented, missing comments, Kontext prüfen, 6C Contextual. Triggers: ai-ready contextual, contextual check, Spaltenbeschreibungen, semantic documentation."
---

# AI-Ready: Contextual (Factor 1)

Meaning is explicit and colocated with the data – no wiki, no tribal knowledge at inference time. Schema metadata is the agent's only map.
Source: https://github.com/Snowflake-Labs/ai-ready-data (requirements.yaml, profiles `agents` + `rag`).

All user-facing output is **German (Swiss, `ss`, «ihr»)**. Requirement keys stay English.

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
Ask: database + schema, profile (`agents` / `rag`), which objects are the data products (tables/views) vs. raw.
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
| semantic_documentation (comments) | 0.95 | 0.90 | `SELECT COUNT_IF(c.comment IS NOT NULL AND c.comment <> '') / NULLIF(COUNT(*),0) AS value FROM {db}.INFORMATION_SCHEMA.COLUMNS c WHERE c.table_schema = '{schema}' AND c.table_name IN (...)` |
| semantic_documentation (semantic views) | variant | – | share of objects referenced in a semantic view: `SHOW SEMANTIC VIEWS IN SCHEMA {db}.{schema}` + `GET_DDL('SEMANTIC_VIEW', ...) ILIKE '%' \|\| table_name \|\| '%'` |
| entity_identifier_declaration | 0.95 | 0.80 | objects with a PRIMARY KEY: `{db}.INFORMATION_SCHEMA.TABLE_CONSTRAINTS WHERE constraint_type = 'PRIMARY KEY'` / objects; for views count a PK declared in the semantic view |
| relationship_declaration | 1.00 | – | semantic views whose DDL contains `RELATIONSHIPS (` / all semantic views (0 if none exist) |
| temporal_scope_declaration | 0.90 | 0.70 | objects with a date/validity column documented (comment or `VALID_FROM`/`AS_OF`) |
| unit_of_measure_declaration | 0.60 | – | numeric columns whose comment/name states a unit (`CHF`, `Stück`, `%`): `COUNT_IF(data_type = 'NUMBER' AND (comment ILIKE ANY ('%chf%','%stück%','%prozent%') OR column_name ILIKE '%_CHF'))` / numeric columns |
| schema_type_coverage | 0.80 | 0.80 | columns with a comment or a self-explaining name (not `AMT`, `DT`, `RET`, `CUST_NO`) |
| constraint_declaration | 0.70 | – | tables with declared constraints (PK/UNIQUE/FK in `TABLE_CONSTRAINTS`) / tables – use repo `check.md` |
| business_glossary_linkage | 0.50 | – | columns linked to a business term (glossary tag or semantic view synonym/description) – use repo `check.md` |

Unstructured extras (rag): chunks with title + section column filled; reviews with a language column:
`SELECT COUNT_IF(title IS NOT NULL AND section IS NOT NULL) / COUNT(*) FROM chunks` (score 0 if the columns do not exist – check `INFORMATION_SCHEMA.COLUMNS` first).

Write one row per requirement × object to `AI_READY_RESULTS` as described in **Conventions** (`C = 'Contextual'`, `DATENART`, `PHASE`, `BEFUNDE`, `FIX_TYPE` for failures).

### Step 3: Report (German)
Group by `DATENART` (strukturiert | unstrukturiert); mark each failure as «Verbessern» or «Pipeline».
Requirement | Objekt | Score | Schwelle | Status | Befund («17 Spalten ohne Beschreibung», «kein Primärschlüssel»).
Warum wichtig: without descriptions the AI guesses what `AMT` means; without relationships text-to-SQL joins wrongly; without document titles the agent cannot say which chapter a rule comes from.

**⚠️ STOP**: Ask which gaps to close.

### Step 4: Remediate (only after approval; skipped in `check-only`)
Do `verbessern` fixes first, then `pipeline` fixes.
- Comments: propose German descriptions per column (derive from names + sample values, mark guesses with «bitte prüfen»): `COMMENT ON COLUMN t.c IS '...'`, `COMMENT ON TABLE/VIEW ...`
- Readable names: views with aliases (`AMT AS AMOUNT_CHF`)
- Keys/relationships: prefer a semantic view (load the `agent-studio` skill for creation); for tables `ALTER TABLE ... ADD PRIMARY KEY (...)` (informational in Snowflake)
- Units: put the unit into comment and name
- Documents: metadata table (file, title, owner, valid_from, valid_to) joined into the chunk table; language via `AI_CLASSIFY(text, ['Deutsch','Französisch','Englisch']):labels[0]` (persist once, AI cost)

Show SQL, wait for «ja», execute.

### Step 5: Verify
Re-run Step 2 (`PHASE = 'nachher'`), show vorher/nachher.

## Stopping Points
- ✋ Step 1 · ✋ Step 3 · ✋ Step 4 per change set (comments are reviewed by a human before saving)

## Output
Scored Contextual stage in `AI_READY_RESULTS`, German summary, documented objects / semantic view.
