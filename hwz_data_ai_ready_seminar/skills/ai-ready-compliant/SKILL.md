---
name: ai-ready-compliant
description: "Assess and remediate the COMPLIANT factor of AI-ready data (Snowflake-Labs AI-Ready Data Framework, Factor 5) for one Snowflake schema: classification/tags, column masking of PII, row access policies, retention, access audit, purpose limitation; for free text: PII inside reviews/chunks before indexing. Use when: check PII, masking, governance for AI, Datenschutz prüfen, 6C Compliant. Triggers: ai-ready compliant, compliance check, PII check, column masking, classification."
---

# AI-Ready: Compliant (Factor 5)

Data is governed with explicit ownership, enforced access boundaries and AI-specific safeguards. Agents amplify governance gaps – personal data in a table or a search index can end up in an answer.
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
Ask: database + schema, profile, the role the agent/users will run as (e.g. `ACME_ANALYST`) and the role allowed to see PII (e.g. `ACME_PII`).
Note: `ACCOUNT_USAGE`-based checks (audit, tag references) lag up to ~2 h; use `INFORMATION_SCHEMA` table functions where possible.
**⚠️ STOP**: Confirm scope and roles.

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
| classification | 0.70 | 0.50 | objects with a governance tag: `SELECT COUNT(DISTINCT object_name) FROM TABLE({db}.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('{db}.{schema}.{obj}', 'table'))` per object / objects (optionally run `SYSTEM$CLASSIFY` to find PII candidates) |
| column_masking | 1.00 | 1.00 | PII columns (`EMAIL`, `PHONE`, names, tagged PII) with a masking policy: `TABLE({db}.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => '{db}.{schema}.{obj}', REF_ENTITY_DOMAIN => 'table'))` / PII columns |
| row_access_policy | 0.50 | – | tables/views with a row access policy (same function, `policy_kind = 'ROW_ACCESS_POLICY'`) – score and status exactly as the repo check |
| consent_coverage | 0.30 | – | personal-data records/objects with a documented consent basis (consent column or tag) – use repo `check.md` |
| retention_policy | 0.30 | 0.30 | objects with a documented retention (comment/tag or `DATA_RETENTION_TIME_IN_DAYS` set deliberately) |
| access_audit_coverage | 0.90 | 0.80 | `ACCOUNT_USAGE.ACCESS_HISTORY` captures reads on the schema (Enterprise+); «nicht messbar» on Standard/trial or if empty |
| purpose_limitation | 0.50 | 0.30 | access only via dedicated roles (no grants to PUBLIC): `SHOW GRANTS ON SCHEMA ...` / `SHOW GRANTS TO ROLE PUBLIC` |

Free-text PII (rag, decisive before indexing):
`SELECT 1 - COUNT_IF(REGEXP_LIKE(txt, '.*([A-Za-z0-9._-]+@[A-Za-z0-9.-]+|0[0-9]{2} [0-9]{3} [0-9]{2}).*')) / COUNT(*) AS value FROM reviews`

Write one row per requirement × object to `AI_READY_RESULTS` as described in **Conventions** (`C = 'Compliant'`, `DATENART`, `PHASE`, `BEFUNDE`, `FIX_TYPE` for failures). Never print full PII values in the report – show counts and masked examples.

### Step 3: Report (German)
Group by `DATENART` (strukturiert | unstrukturiert); mark each failure as «Verbessern» or «Pipeline».
Requirement | Objekt | Score | Schwelle | Status | Befund («200 E-Mail-Adressen im Klartext», «13 Bewertungen mit Telefonnummer»).
Warum wichtig: personal data would appear in agent answers or in the search index; the agent can never see more than its role – so the role must be restricted.

**⚠️ STOP**: Ask which gaps to close.

### Step 4: Remediate (only after approval; skipped in `check-only`)
Do `verbessern` fixes first, then `pipeline` fixes.
- Tags: `CREATE TAG IF NOT EXISTS PII; ALTER VIEW v MODIFY COLUMN email SET TAG PII = 'email'`; owner tag `DATA_OWNER`
- Masking: `CREATE MASKING POLICY MASK_PII AS (val STRING) RETURNS STRING -> CASE WHEN IS_ROLE_IN_SESSION('{pii_role}') THEN val ELSE '*** maskiert ***' END;` then `ALTER VIEW v MODIFY COLUMN email SET MASKING POLICY MASK_PII`
- Free text: `AI_REDACT(txt)` once into the clean table (persist, AI cost), index only the redacted table
- Access: grant SELECT on data products to the analyst role only; revoke PUBLIC
- Retention: document it; Time Travel/retention changes only on request

Show SQL, wait for «ja», execute.

### Step 5: Verify
Re-run Step 2 (`PHASE = 'nachher'`). Prove masking under the analyst role: `USE ROLE {analyst_role}; USE SECONDARY ROLES NONE; SELECT email FROM v LIMIT 1;` → masked, then switch back. Show vorher/nachher.

## Stopping Points
- ✋ Step 1 · ✋ Step 3 · ✋ Step 4 (policies affect every consumer – confirm roles)

## Output
Scored Compliant stage in `AI_READY_RESULTS`, tags + masking in place, redacted text, restricted access.
