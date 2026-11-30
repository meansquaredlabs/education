# HWZ Seminar: AI Data Readiness

This repository builds **curriculum, teaching content, and demos** for the HWZ one-day seminar *AI Data Readiness* (“Vom Datenchaos zur intelligenten Nutzung”). Work here should produce classroom materials **and** a take-home **blueprint / framework** participants can apply in their organisations.

Co-teachers: **Pascal Baur** (Snowflake) and **Benjamin Saladin** (bi concepts GmbH). Delivery language is **German**; source concepts and Snowflake artefacts are often English.

**Language rule:** all seminar materials are German (Swiss standard German, `ss` not `ß`): slides, speaker notes, handouts, exercises, `curriculum.md`, `framework.md`, `framework.html`. Address participants with informal **«ihr»**. Keep the 6 C names (Clean, Contextual, Consumable, Current, Correlated, Compliant) and Snowflake product names (Cortex Code, Semantic View, Cortex Agents, Snowflake Intelligence, Time Travel, …) in English; translate generic workshop terms (Praxisübung, Lernkontrolle, Prüfung). Only this file (`AGENTS.md`, agent instructions) stays English.

## Seminar facts

- **Landing page:** https://fh-hwz.ch/de/weiterbildung/seminar/seminar-ai-data-readiness-hwz
- **Dates (public):** 10 Dec 2026 and 20 May 2027 · **Duration:** 1 day · **Fee:** CHF 990
- **Audience:** project leads and innovation owners who must steer data-for-AI; IT-affine managers; data-affine business users and analysts. **AI basics assumed; no programming required.**
- **Positioning:** conceptual + strategic, with Snowflake as the practice example. Cover collect → process → catalog → monitor → version → analyse. Show how a modern cloud data platform is the foundation for enterprise AI, and how natural-language agents let non-developers build pipelines, apps, dashboards, and semantic models.
- **Part of:** CAS AI Innovation HWZ. Also offered as an in-house course (DE/EN).

### Official content blocks (must map to the day)

The designed day is in `curriculum.md`. How to explain AI-ready data (layers × checks × structured vs unstructured) is in `framework.md`. Pedagogy for blocks 1–3: **slides / theory first, then instructor demo + participant hands-on**. Spoken narrative: **Bergbahn AG credit committee** (fees table + Kreditpolitik.pdf) through all three blocks. Lab overlay: Tasty Bytes stands in for those two objects.

1. **Daten bereit für KI** — data lifecycle and governance. Explain layers, then 6 C checks **on the matching layer**, split structured vs unstructured (`framework.md`). Close with a fees-table + Kreditpolitik scorecard.
2. **Moderne Datenplattform in Aktion** — Cortex Code / coding agent: pipelines, business semantics, BI agent. Close with participants building pipeline + semantic model.
3. **Von AI-ready Data zum KI-Agenten** — natural-language insights and workflow automation. Close with participants building an agent on the Block 2 platform.
4. **Q&A** — recap the nested take-home blueprint.

## Working slide deck

Classroom file (German, four HWZ blocks, theory then demo/lab): `HWZ_Seminar_AI_Data_Readiness_v22.pptx` in the project root (working deck, 77 slides). v20 → `slides/migrate_v21.py` (two layers: Rohdaten + semantische Schicht) → v21 (then edited by hand) → `slides/migrate_v22.py` (Block 1: new «Moderne Datenplattform» slide, light-theme rework of «Lebenszyklus», and slides after «Plattform als Fundament»: Lebenszyklus, Katalogisieren, Governance, Rollen auf Snowflake) → v22. When v21 is edited by hand, rerun `migrate_v22.py` on it to rebuild v22. The HTML deck is regenerated from the pptx with `python3 slides/build_html.py <deck.pptx>`. Older chain: v16 → `slides/patch_v17.py` (curriculum alignment) → v17 → `slides/patch_v18.py` (one action-title message per slide, ≤3 points, redundant slides hidden) → v18 → `slides/patch_v19.py` (layout fixes, Snowflake CoWork rename, Goal-Plan-Action evaluations) → v19 → `slides/patch_v20.py` (independent review: one blueprint, duplicates hidden, consistent C mapping) → v20. Theme untouched. Render check: PowerPoint for Mac via AppleScript «save as PDF», then inspect pages. `slides/build_deck.py` (58 slides) and the HTML deck are **out of sync** with v17; do not regenerate from `build_deck.py` without porting the v11–v17 changes first. Speaker notes are German and follow `curriculum.md`.

Interactive HTML version of the same 58 slides (German, for presenting in class): `slides/HWZ_Seminar_AI_Data_Readiness.html`. Open it in a browser; arrow keys navigate, `N` toggles speaker notes, `P` opens the presenter view, `O` the overview, `F` fullscreen. A few slides are interactive (nested blueprint, layer stack, check placement, RAG loop, 6 C scorecard, before/after semantics, Lernkontrolle quizzes) and link out to `framework.html` for the full check catalogue. It is a standalone file, not generated: when slide text changes, update `build_deck.py` and the HTML together so they stay in sync.

For now the deck is **story-neutral**: no Bergbahn AG, Kreditpolitik, Tasty Bytes or other named-dataset references on slides or in speaker notes. Generic examples only (one table, one document) until the user asks to bring the narrative in.

English Snowflake draft (reference only, do not present): `slides/HWZ_Seminar_Dezember.pdf`

Deck spine (mapped onto the day in `curriculum.md`; do not invent a competing structure unless the user asks):

1. Foundation: data and context (three layers — physical, logical, semantic).
2. How to get data AI-ready (six factors / 6 Cs on the matching layer), plus unstructured extras (parse → chunk → embed → retrieve → evaluate).
3. Build: coding agents, skills, semantic views, Cortex Agents, RBAC, observability.

When editing slides, change `build_deck.py` and regenerate rather than adding a parallel framework. After the day is designed, keep changes **minimal**.

## Canonical references (always consult)

Treat these as the knowledge base for this project. **Fetch the live page or repo** (Context7, web fetch, clone) instead of relying on memory. Incorporate their approaches into curriculum **and** the take-home blueprint. Do not present Snowflake product features as the whole framework; Snowflake is the illustration.

### 1. HWZ seminar page

https://fh-hwz.ch/de/weiterbildung/seminar/seminar-ai-data-readiness-hwz

Source of truth for audience, learning goals, timebox, and the four blocks. All artefacts must stay teachable in **one day without coding**.

### 2. Snowflake-Labs AI-Ready Data (open framework + agent skill)

https://github.com/Snowflake-Labs/ai-ready-data

Open standard: **six factors**, **62 measurable requirements**, **five workload profiles** (scan, rag, feature-serving, training, agents). The installable skill scans / assesses / remediates (Snowflake first). CC BY 4.0 content, Apache 2.0 code.

**Use for:** definitions of the 6 Cs, requirement-level take-home checklist, demo of Scan → Assess → Remediate, mapping “agents” vs “RAG” profiles to seminar demos.

Six factors (same as the draft deck):

| Factor | Meaning |
| --- | --- |
| Clean | Accurate, complete, valid enough for the workload — not “perfect” |
| Contextual | Meaning colocated with data (no wiki/tribal knowledge at inference) |
| Consumable | Right format and latency for AI (not BI-style seconds/minutes) |
| Current | Freshness enforced by infrastructure, not convention |
| Correlated | Traceable from source to every decision |
| Compliant | Ownership, access boundaries, AI-specific safeguards (embeddings, purpose, EU AI Act, etc.) |

### 3. Snowflake AI Readiness Score (operational score for agents)

https://www.snowflake.com/en/blog/engineering/ai-readiness-score-data-framework0/

Two conditions for agent-ready analytics: **consumption-ready (CR) tables** (behavioural: activity, breadth, speed, freshness) and **semantic views** AI can query correctly. Composite 0–100 from:

- Demand coverage (analytical queries on CR tables vs raw/pipeline)
- Semantic view coverage (CR tables with ≥1 SV)
- Semantic view quality (PKs, relationships, metrics, descriptions, verified queries, …)

Gap types: build CR tables → create SVs → expand SV coverage → improve SV quality. Skill: `/ai-readiness-score` in Cortex Code CLI or Snowsight cloud agents (`ACCOUNT_USAGE`).

**Use for:** Block 2–3 demos, “how do we know we are ready?”, take-home diagnostic that is Snowflake-specific but maps to Contextual + Consumable + Current.

### 4. Academic framework (data publishers / AI-ready datasets)

Majithia, Carey-Wilson, Simperl, Shadbolt. *An actionable framework for AI-ready data.* **AI Magazine** 2026. DOI [10.1002/aaai.70054](https://doi.org/10.1002/aaai.70054) · https://onlinelibrary.wiley.com/doi/10.1002/aaai.70054

Defines AI-ready data for **publishers**, critiques gaps in prior frameworks, and gives **actionable criteria** plus worked dataset examples (Open Data Institute lineage). Complements the Snowflake-Labs *platform/workload* 6 Cs with a **dataset / publishing** lens (quality, bias, evaluation sets, documentation).

**Use for:** conceptual Block 1, vendor-neutral take-home criteria, discussion of quality vs bias vs evaluation data. If the full text is paywalled, use the abstract + DOI and ask the user for a PDF rather than inventing the criteria list.

## Take-home blueprint (required deliverable)

Participants leave with a **single framework** they can apply without Snowflake:

1. **Layers:** physical → logical → semantic (from the deck). Teaching map: `framework.md`.
2. **6 Cs + requirements** (Snowflake-Labs), applied **only where they belong** on a layer; structured (text-to-SQL) vs unstructured (RAG) checks differ. Short non-technical checklist.
3. **Publisher / dataset criteria** (Wiley paper) where they apply to source data products.
4. **Optional Snowflake overlay:** CR tables + semantic views + AI Readiness Score for those on Snowflake.

Do not ship three disconnected models. Show how they nest: layers are *where* data lives; 6 Cs are *what good looks like*; the score is *how to measure on Snowflake*; the Wiley criteria are *how to judge datasets you publish or buy*.

## Demos and hands-on constraints

- No-code / natural language first (Cortex Code, semantic models, agents).
- Spoken thread is Bergbahn AG (10:00 credit committee). Lab stand-in is Tasty Bytes (`FACT_ORDERS` + franchise PDF) across pipeline → semantic model → agent. Say the mapping once, then stay in the bank story.
- Snowflake: one database, one schema (project convention). Python 3.11 + Anaconda Snowflake channel for scripts / stored procedures / classic Streamlit; SPCS Streamlit may use current Python and PyPI via uv.
- SQL: standalone scripts (no script-to-script references); verify syntax against current Snowflake docs.
- Clean up unused files; modify in place; move discarded experiments to `trash/` rather than leaving dead paths.

## How the agent should work in this repo

- Read this file and the references above before inventing new frameworks.
- Align new content to `curriculum.md`, HWZ blocks, audience, and the existing deck spine. After the curriculum is agreed, change the day structure only if the user asks.
- Keep product demos honest: illustrate the framework; do not equate “AI-ready” with a single Snowflake feature.
- After design is agreed, change only what is needed to finish or fix materials.
