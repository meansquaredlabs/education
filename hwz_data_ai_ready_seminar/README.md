# HWZ-Seminar «AI Data Readiness» – Hands-on

Vom Datenchaos zur intelligenten Nutzung. In diesem Download findet ihr alles für die Praxisübungen:

| Ordner / Datei | Inhalt |
| --- | --- |
| `lab/ACME_Setup.sql` | Setup-Skript: legt Daten, Stage und Hilfsprozeduren für die ACME GmbH an |
| `lab/docs/` | Zwei Richtlinien-PDFs (2023 veraltet, 2026 gültig), ladet ihr von Hand hoch |
| `skills/` | Skills für Cortex Code (`/ai-ready-6c`, `/ai-ready-clean`, …) |
| `lab/notebooks/01_Lab1_Daten_AI_ready.ipynb` | Lab 1 (Reserve): Daten mit den 6 C prüfen und AI-ready machen |
| `lab/notebooks/02_Lab2_Agent.ipynb` | Lab 2 (Reserve): Semantic View und Cortex Agent bauen und evaluieren |
| `lab/ACME_6C_SQL_Blick.sql` | Optional: die 6-C-Prüfungen als reines SQL |

Ihr braucht **keine Programmierkenntnisse** und **kein GitHub-Konto**, nur einen Browser und ca. 15 Minuten.

---

## Schritt 1 · Seminar-Code herunterladen

1. https://github.com/meansquaredlabs/education öffnen, **Code » Download ZIP**.
2. ZIP entpacken. Ihr braucht nur den Ordner `hwz_data_ai_ready_seminar`.

## Schritt 2 · Snowflake-Trial-Account anlegen

1. https://signup.snowflake.com öffnen.
2. Wählen: **Enterprise**, Cloud **AWS**, Region **Europe (Zurich)** oder **Europe (Frankfurt)**.
3. Mail bestätigen, Benutzer und Passwort setzen, in **Snowsight** anmelden.

Der Trial ist 30 Tage gratis und enthält genug Guthaben für beide Labs.

## Schritt 3 · Setup-Skript ausführen

1. In Snowsight: **Projects » Workspaces**, dann **+ Add New » SQL File**.
2. `lab/ACME_Setup.sql` mit einem Texteditor öffnen, alles kopieren und in die SQL-Datei einfügen.
3. Oben rechts Rolle **ACCOUNTADMIN** wählen, dann **Run All**. Dauer ca. 2 Minuten.
4. Die letzte Zeile meldet **«Noch keine PDFs im Stage DOCS»**. Das ist richtig, weiter mit Schritt 4.

## Schritt 4 · PDFs hochladen

1. Links im Menü **Ingestion » Add Data** öffnen, dann **Load files into a Stage**.
2. Die zwei PDFs aus `lab/docs/` hineinziehen, als Ziel **ACME_AI_READY.LAB** und Stage **DOCS** wählen, **Upload**.
   Dateinamen nicht ändern und keinen Pfad (Unterordner) angeben.
3. Zurück in die SQL-Datei, nur die letzte Zeile markieren und ausführen:

   ```sql
   CALL ACME_LOAD_DOCS();
   ```

4. Die Meldung muss **«OK – ACME_AI_READY.LAB ist bereit für Lab 1»** lauten.

## Schritt 5 · Skills hochladen

1. Im selben Workspace im Datei-Menü (**+**) **Upload Skill Folder(s)** wählen.
2. Die sieben Ordner aus `skills/` auswählen (`ai-ready-6c`, `ai-ready-clean`, `ai-ready-compliant`,
   `ai-ready-consumable`, `ai-ready-contextual`, `ai-ready-correlated`, `ai-ready-current`).
3. Kontrolle: rechts das **Cortex Code**-Panel öffnen und `/` tippen. `ai-ready-6c` muss in der Liste stehen.

Die Skills gelten nur in diesem Workspace. Arbeitet im Seminar immer in diesem Workspace.

---

## Im Seminar

Drei Praxisteile, alle im **Cortex Code**-Panel (Rolle **ACCOUNTADMIN**, Warehouse **ACME_LAB_WH**):

| Teil | Was ihr baut | Ergebnis in `ACME_AI_READY.LAB` |
| --- | --- | --- |
| 1 · 6 C prüfen und verbessern | `/ai-ready-6c` auf den Rohdaten, Befunde beheben | `AI_READY_RESULTS` (vorher/nachher), Beschreibungen, Schlüssel, Maskierung |
| 2 · Pipeline und Semantik | Gold-Tabelle als Dynamic Table, darauf eine Semantic View | `GOLD_ORDERS`, `SV_ACME_SALES` |
| 3 · Agent | Cortex Agent mit Semantic View (Zahlen) und Suche über die gültige Richtlinie (Regeln) | `ACME_ASSISTENT`, `SEARCH_ACME_DOCS` |

Kopiert die Prompts unten ins Cortex Code-Panel. Cortex Code zeigt euch das SQL, bevor es etwas ändert.
Die Notebooks in `lab/notebooks/` enthalten dieselben Schritte plus Kontrollzellen (Reserve, hochladen mit **+ » Upload Files**).

### Teil 1 · 6 C prüfen und verbessern

1. **Prüfen (vorher):**
   > «/ai-ready-6c Prüfe ACME_AI_READY.LAB, Phase vorher. Strukturiert: RAW_ORDERS, RAW_CUSTOMERS, RAW_PRODUCTS. Unstrukturiert: RAW_REVIEWS, RAW_CHUNKS.»

   Ergebnis: Scorecard über alle 6 C und eine Massnahmenliste **Verbessern** / **Pipeline**.
2. **Verbessern** (ohne neue Tabellen):
   > «Setze die Massnahmen vom Typ Verbessern aus dem letzten 6C-Check um: Beschreibungen für alle Spalten von RAW_ORDERS, RAW_CUSTOMERS, RAW_PRODUCTS; Primärschlüssel auf RAW_CUSTOMERS und RAW_PRODUCTS; Tag PII und Maskierung MASK_PII für EMAIL und PHONE (Klartext nur für Rolle ACME_PII); Tag DATA_OWNER; Tabelle DOC_METADATA mit Titel, Verantwortlicher und Gültigkeit der beiden Richtlinien (2023 gültig bis 31.12.2025). Zeige mir das SQL vor dem Ausführen.»

Hinten nachgekommen? `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('PHASE_2');`

### Teil 2 · Pipeline: Gold-Tabelle und Semantic View

1. **Gold-Tabelle und bereinigte Texte bauen:**
   > «Setze die Massnahmen vom Typ Pipeline aus dem letzten 6C-Check um und baue in ACME_AI_READY.LAB:
   > 1. Dynamic Table GOLD_ORDERS (TARGET_LAG 1 Stunde, Warehouse ACME_LAB_WH) aus RAW_ORDERS und RAW_ORDERS_DELTA, eine Zeile pro Bestellung: ORDER_ID, ORDER_DATE (DATE), CUSTOMER_ID (Altnummern über CUSTOMER_ID_MAP), CUSTOMER_NAME, REGION (vereinheitlicht: Nord, Süd, Ost, West), SEGMENT, PRODUCT_ID, PRODUCT_NAME, CATEGORY, QUANTITY, AMOUNT_CHF (NUMBER), IS_RETURNED; ohne Duplikate, ohne fehlende Beträge, ohne negative Mengen, ohne E-Mail und Telefon, mit Spaltenbeschreibungen.
   > 2. Tabelle REVIEWS_CLEAN aus RAW_REVIEWS: ohne leere und doppelte Texte, Personendaten mit AI_REDACT entfernt, SENTIMENT (AI_SENTIMENT) und LANGUAGE (AI_CLASSIFY) ergänzt, SOURCE_TYPE = 'REVIEW'. KI-Ergebnisse einmal in REVIEWS_AI_CACHE speichern.
   > 3. Tabelle POLICY_CHUNKS aus DOC_PARSED_AI_CACHE: nur gültige Fassungen laut DOC_METADATA, mit SPLIT_TEXT_RECURSIVE_CHARACTER (markdown, 700/100) zerlegt, mit FILE_NAME, PAGE_NO, TITLE, SECTION, VALID_FROM, VALID_TO, SOURCE_TYPE = 'POLICY'.»
2. **Nochmals prüfen (nachher):**
   > «/ai-ready-6c Prüfe ACME_AI_READY.LAB, Phase nachher, auf GOLD_ORDERS, REVIEWS_CLEAN, POLICY_CHUNKS und vergleiche mit vorher.»
3. **Kontrolle:** «Wer ist der umsatzstärkste Kunde in GOLD_ORDERS?» → **Müller Bau AG** (vorher Rang 3).
4. **Semantic View erstellen:**
   > «Erstelle die Semantic View SV_ACME_SALES auf ACME_AI_READY.LAB.GOLD_ORDERS mit den Kennzahlen Umsatz, Anzahl Bestellungen und durchschnittlicher Bestellwert, den Dimensionen Bestelldatum, Monat, Kunde, Region, Segment, Produkt und Kategorie, deutschen Synonymen (z. B. Region = Verkaufsgebiet) und drei verifizierten Fragen.»
5. **Testen:** «Wie hat sich der Umsatz des ACME Turbo X im Verkaufsgebiet Ost entwickelt? Nutze SV_ACME_SALES.» → der Einbruch der letzten Monate ist sichtbar.

Hinten nachgekommen? `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('PHASE_3');` (Gold-Tabelle) bzw. `'PHASE_4'` (Semantic View).

### Teil 3 · Agent bauen und evaluieren

Voraussetzung: Teil 2 ist fertig (oder `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('VOR_LAB2');`).

1. **Suchdienst (RAG):**
   > «Erstelle den Cortex Search Service SEARCH_ACME_DOCS über POLICY_CHUNKS und REVIEWS_CLEAN mit den Attributen SOURCE_TYPE, PRODUCT_NAME, SENTIMENT, Warehouse ACME_LAB_WH und TARGET_LAG 1 day.»

   Test: «Bis zu welchem Rabatt darf ich ohne Freigabe gehen? Nutze SEARCH_ACME_DOCS, nur SOURCE_TYPE = POLICY.» → **10 %**, Richtlinie 2026, Ziffer 2.1.
2. **Agent erstellen:**
   > «Erstelle den Cortex Agent ACME_ASSISTENT für Snowflake CoWork mit zwei Werkzeugen: ACME_Umsatz (Semantic View SV_ACME_SALES, für Zahlen) und ACME_Dokumente (SEARCH_ACME_DOCS, für Richtlinien und Bewertungen). Er soll auf Deutsch antworten, Quellen zitieren und Regeln nur aus SOURCE_TYPE = POLICY nehmen. Stelle ihn in CoWork bereit.»
3. **In CoWork testen** (*AI & ML » CoWork* » ACME Assistent):
   - «Wie hat sich der Umsatz des ACME Turbo X in der Region Ost in den letzten 3 Monaten entwickelt?» (Zahlen)
   - «Was bemängeln Kunden am ACME Turbo X?» (Texte)
   - «Die Müller Bau AG verlangt 12 % Kulanz. Ist sie ein wichtiger Kunde, und darf ich das selbst bewilligen?» (beides: Top-Kunde, aber über 10 % braucht es eine Freigabe)

   Bei einer Antwort die Details öffnen: welches Werkzeug, welche SQL-Abfrage, welche Quelle.
4. **Evaluieren:**
   > «Evaluiere ACME_ASSISTENT mit den 8 Fragen aus ACME_EVAL_SET und vergleiche jede Antwort mit GROUND_TRUTH.»

   Frage 8 (Retourenquote) scheitert: die Semantic View kennt die Kennzahl nicht.
5. **Semantik verbessern, nochmals messen:**
   > «Ergänze in SV_ACME_SALES die Kennzahl Retourenquote (Anteil retournierter Bestellungen aus IS_RETURNED) mit den Synonymen Retourenquote, Rücksendequote, Retouren. Evaluiere danach Frage 8 nochmals.»

   Aus ✗ wird ✓, ohne den Agenten anzufassen: bessere Semantik ergibt einen besseren Agenten.

**Aufräumen nach dem Seminar:** `DROP DATABASE ACME_AI_READY; DROP WAREHOUSE ACME_LAB_WH;`

---

## Häufige Probleme

| Meldung | Lösung |
| --- | --- |
| «Noch keine PDFs im Stage DOCS» | Schritt 4: PDFs hochladen, dann `CALL ACME_LOAD_DOCS();` |
| «FEHLER – im Stage DOCS fehlt eine der zwei Richtlinien» | Beide PDFs mit Originalnamen direkt in `DOCS` hochladen (kein Unterordner), dann `CALL ACME_LOAD_DOCS();` |
| Nochmals **Run All** nötig? | Geht jederzeit. Alles wird zurückgesetzt, die hochgeladenen PDFs werden übernommen. |
| `/ai-ready-6c` erscheint nicht | Schritt 5 im selben Workspace wiederholen. Skills aus einem anderen Workspace sind nicht sichtbar. |
| `Insufficient privileges` | Rolle oben rechts auf **ACCOUNTADMIN** stellen. |
