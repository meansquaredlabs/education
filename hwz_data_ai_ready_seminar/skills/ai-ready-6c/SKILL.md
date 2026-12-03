---
name: ai-ready-6c
description: "Run all six AI-ready data checks (Snowflake-Labs AI-Ready Data Framework: Clean, Contextual, Consumable, Current, Correlated, Compliant) on one Snowflake schema, for structured tables and unstructured text/chunks, and produce one German 6C scorecard with an improvement list (Verbessern vs Pipeline). Orchestrates the six ai-ready-* skills in check-only mode; makes no changes. Use when: 6C-Check, alle 6 C prüfen, how AI-ready is this schema, AI-Readiness-Scorecard, vorher/nachher comparison. Triggers: ai-ready 6c, 6c check, 6C-Check, alle 6 C, AI-ready prüfen, scorecard."
---

# AI-Ready: 6C-Check (all factors)

Runs the six factor skills one after another and consolidates their results. It contains no check logic of its own – each factor's checks live in its skill and stay the single source of truth.

All user-facing output is **German (Swiss, `ss`, address «ihr»)**. Keep the C names and requirement keys in English.

## Workflow

### Step 1: Scope (one question block)
Ask only what is not already given:
- database + schema (lab default: `ACME_AI_READY.LAB`)
- structured objects (profile `agents`) and unstructured objects (profile `rag`). Lab default: structured `RAW_ORDERS`, `RAW_CUSTOMERS`, `RAW_PRODUCTS`; unstructured `RAW_REVIEWS`, `RAW_CHUNKS`.
- phase: `vorher` (raw objects) or `nachher` (data products: `GOLD_ORDERS`, `REVIEWS_CLEAN`, `POLICY_CHUNKS`)
- which C: `alle` (default) or `restliche` (the user says «nur die restlichen C», «was noch fehlt»). For `restliche`, find the Cs already checked in this phase and skip them:
  ```sql
  SELECT DISTINCT C FROM {db}.{schema}.AI_READY_RESULTS WHERE PHASE = '{phase}';
  ```
  Print one line, e.g. «Bereits geprüft: Clean, Compliant – ich prüfe jetzt Contextual, Consumable, Current, Correlated.» If all six are done, go straight to Step 3.

Set `RUN_ID = '6C-' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD-HH24MISS')`.
**⚠️ STOP**: Confirm scope, then run without further questions.

### Step 2: Run the six factor skills (check-only)
For each C still to run (all six, or only the remaining ones), in this order, read the factor skill's `SKILL.md` and run its Steps 2–3 in `check-only` mode with the scope, phase and `RUN_ID` from Step 1:

| # | C | Skill |
|---|---|---|
| 1 | Clean | `ai-ready-clean` |
| 2 | Contextual | `ai-ready-contextual` |
| 3 | Consumable | `ai-ready-consumable` |
| 4 | Current | `ai-ready-current` |
| 5 | Correlated | `ai-ready-correlated` |
| 6 | Compliant | `ai-ready-compliant` |

Skill files: `.snowflake/cortex/skills/<skill>/SKILL.md` (Snowsight workspace, uploaded via «Upload Skill Folder(s)») or `.cortex/skills/<skill>/SKILL.md` (local project). Source folder in the seminar download: `skills/`.
- Each factor writes its rows to `AI_READY_RESULTS` (schema in the factor skills' **Conventions**), with the shared `RUN_ID`.
- After each factor print one progress line, e.g. «✓ Clean geprüft – 3 Befunde strukturiert, 2 unstrukturiert».
- Keep AI-function checks on samples (≤ 200 rows) to keep cost low.
- Never change data or metadata in this skill.
- **Same checks as the repo:** each factor runs exactly the requirements and `min` thresholds of the repo profile (`profiles/agents.yaml` for strukturiert, `profiles/rag.yaml` for unstrukturiert) with the SQL from `requirements/<key>/snowflake/check.md`. Before the scorecard, verify completeness: every requirement of both profiles has a row in `AI_READY_RESULTS` for this `RUN_ID` (value, or `N/A` with reason). List any missing one instead of hiding it.

### Step 3: Scorecard (German)
The scorecard always covers all six C: for each C it takes the latest run of this phase (from this skill or an earlier single-C skill).
```sql
WITH r AS (
  SELECT * FROM {db}.{schema}.AI_READY_RESULTS WHERE PHASE = '{phase}'
  QUALIFY RUN_ID = FIRST_VALUE(RUN_ID) OVER (PARTITION BY C ORDER BY CHECKED_AT DESC))
SELECT C,
  COUNT_IF(DATENART = 'strukturiert'   AND NOT PASSED) AS STRUKTURIERT_OFFEN,
  COUNT_IF(DATENART = 'unstrukturiert' AND NOT PASSED) AS UNSTRUKTURIERT_OFFEN,
  SUM(IFF(NOT PASSED, BEFUNDE, 0)) AS BEFUNDE
FROM r
GROUP BY C ORDER BY ARRAY_POSITION(C::VARIANT, ['Clean','Contextual','Consumable','Current','Correlated','Compliant']);
```
Present:
1. **Scorecard** 6 C × (strukturiert | unstrukturiert) with ✓ (no open requirement) or the number of open requirements.
2. **Top 5 Befunde** with business impact («Warum wichtig»), e.g. a top customer ranks too low because of orphaned orders.
3. **Massnahmenliste**, two blocks:
   - **Verbessern** (`FIX_TYPE = 'verbessern'`): metadata and governance on existing objects.
   - **Pipeline** (`FIX_TYPE = 'pipeline'`): new data products to build.
   Each line names the responsible factor skill.

If phase is `nachher` and a `vorher` run exists, add a vorher/nachher table per C and data type (latest run of each phase).

### Step 4: Hand-off
Offer next steps, do not execute them:
- «Verbessern» → run the listed factor skill in `full` mode (e.g. `ai-ready-contextual` for comments, `ai-ready-compliant` for masking).
- «Pipeline» → build the listed data products, then run this skill again with phase `nachher`.

## Stopping Points
- ✋ Step 1 scope. Everything else is read-only.

## Output
One `RUN_ID` in `AI_READY_RESULTS` covering all six C (or only the remaining ones), a scorecard over all six C for both data types, a German scorecard, top findings and a Massnahmenliste split into Verbessern and Pipeline. No changes to data.
