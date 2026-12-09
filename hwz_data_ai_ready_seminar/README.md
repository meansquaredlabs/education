# HWZ-Seminar «AI Data Readiness» – Hands-on

Vom Datenchaos zur intelligenten Nutzung. In diesem Download findet ihr alles für die Praxisübungen:

| Ordner / Datei | Inhalt |
| --- | --- |
| `lab/ACME_Setup.sql` | Setup-Skript: legt Rohdaten, eine bestehende Pipeline (Stream, Tasks, Staging-Tabellen) und Hilfsprozeduren für die ACME GmbH an |
| `skills/` | Skills für Cortex Code (`/ai-ready-6c`, `/ai-ready-clean`, …) |
| `lab/notebooks/01_Lab1_Daten_AI_ready.ipynb` | Begleit-Notebook zu Teil 1: 6 C prüfen, Befunde festhalten |
| `lab/notebooks/02_Lab2_Pipeline_Semantik.ipynb` | Begleit-Notebook zu Teil 2: Befunde beheben – verbessern, zweite Pipeline (`GOLD_ORDERS`), Lineage und Semantic View (`SV_ACME_SALES`) |
| `lab/notebooks/03_Lab3_Agent.ipynb` | Begleit-Notebook zu Teil 3: Cortex Agent bauen und evaluieren |
| `lab/ACME_6C_SQL_Blick.sql` | Optional: die 6-C-Prüfungen als reines SQL |
| `lab/ACME_Reset.sql` | Setzt die ganze Demo zurück (Aufräumen nach dem Seminar) |

Ihr braucht **keine Programmierkenntnisse** und **kein GitHub-Konto**, nur einen Browser und ca. 10 Minuten.

---

## Schritt 1 · Seminar-Code herunterladen

1. https://github.com/meansquaredlabs/education öffnen, **Code » Download ZIP**.
2. ZIP entpacken. Ihr braucht nur den Ordner `hwz_data_ai_ready_seminar`.

## Schritt 2 · Snowflake-Trial-Account anlegen

1. https://signup.snowflake.com öffnen.
2. Wählen: **Enterprise**, Cloud **AWS**, Region **Europe (Zurich)** oder **Europe (Frankfurt)**.
3. Mail bestätigen, Benutzer und Passwort setzen, in **Snowsight** anmelden.

Der Trial ist 30 Tage gratis und enthält genug Guthaben für alle drei Praxisteile.

## Schritt 3 · Setup-Skript ausführen

1. In Snowsight: **Projects » Workspaces**, dann **+ Add New » SQL File**.
2. `lab/ACME_Setup.sql` mit einem Texteditor öffnen, alles kopieren und in die SQL-Datei einfügen.
3. Oben rechts Rolle **ACCOUNTADMIN** wählen, dann **Run All**. Dauer ca. 2 Minuten (das Skript wartet, bis die Pipeline einmal gelaufen ist).
4. Die letzte Zeile muss **«OK – ACME_AI_READY.LAB ist bereit für Lab 1»** melden.

**Tipp:** Setup am Vorabend ausführen. Die Lineage der Tasks erscheint in Snowsight mit Verzögerung (meist Minuten, laut Dokumentation bis ca. 3 Stunden).

## Schritt 4 · Skills hochladen

1. Im selben Workspace im Datei-Menü (**+**) **Upload Skill Folder(s)** wählen.
2. Die sieben Ordner aus `skills/` auswählen (die Ordner selbst, nicht den Überordner `skills`). Snowsight legt sie im Workspace automatisch unter `.snowflake/cortex/skills/` ab. (`ai-ready-6c`, `ai-ready-clean`, `ai-ready-compliant`,
   `ai-ready-consumable`, `ai-ready-contextual`, `ai-ready-correlated`, `ai-ready-current`).
3. Kontrolle: rechts das **Cortex Code**-Panel öffnen und `/` tippen. `ai-ready-6c` muss in der Liste stehen.

Die Skills gelten nur in diesem Workspace. Arbeitet im Seminar immer in diesem Workspace.

---

## Im Seminar

Drei Praxisteile, alle im **Cortex Code**-Panel (Rolle **ACCOUNTADMIN**, Warehouse **ACME_LAB_WH**):

| Teil | Was ihr baut | Ergebnis in `ACME_AI_READY.LAB` |
| --- | --- | --- |
| 1 · 6 C prüfen | Skills auf Rohdaten und Staging-Tabellen der bestehenden Pipeline, Scorecard und Massnahmenliste | `AI_READY_RESULTS` |
| 2 · Befunde beheben | Massnahmen vom Typ Verbessern umsetzen, zweite Pipeline: Datenprodukt als Dynamic Table auf dem Staging, Lineage, darauf eine Semantic View | Beschreibungen, Schlüssel, Maskierung, `GOLD_ORDERS`, `SV_ACME_SALES` |
| 3 · Agent | Cortex Agent, der Fragen über die Semantic View beantwortet (Text-to-SQL) | `ACME_ASSISTENT` |

Alles arbeitet nur mit Tabellen: Bestellungen, Kunden und Produkte der ACME GmbH. Das Setup legt drei Schichten an:

- **Rohdaten** `RAW_*`: so wie sie aus dem ERP kommen.
- **Staging** `STG_ORDERS`, `STG_CUSTOMERS`, `STG_SALES_DAILY`: geladen von einer bestehenden Pipeline (Stream `STR_RAW_ORDERS`, Task-Graph `TSK_LOAD_STG_ORDERS` → `TSK_LOAD_STG_CUSTOMERS` → `TSK_AGG_DAILY`). Datum und Betrag sind typisiert, sonst ist noch nichts bereinigt.
- **Datenprodukt** `GOLD_ORDERS`: baut ihr in Teil 2.

### Datenmodell im Überblick

Alles liegt in `ACME_AI_READY.LAB`. Die Gruppen zeigen, wer das Objekt anlegt: das Setup oder ihr in Teil 1, 2 oder 3.

```mermaid
flowchart LR
  subgraph setup_raw ["Setup: Rohdaten (RAW)"]
    RAW_ORDERS["RAW_ORDERS: Bestellungen, Betrag und Datum als Text"]
    RAW_ORDERS_DELTA["RAW_ORDERS_DELTA: verspätete Lieferung, letzte 40 Tage"]
    RAW_CUSTOMERS["RAW_CUSTOMERS: Kunden mit E-Mail und Telefon"]
    RAW_PRODUCTS["RAW_PRODUCTS: 20 Produkte"]
    CUSTOMER_ID_MAP["CUSTOMER_ID_MAP: Altnummer zu neuer Nummer"]
  end

  subgraph setup_pipe ["Setup: bestehende Pipeline (Stream und Tasks)"]
    STR_RAW_ORDERS(["Stream STR_RAW_ORDERS"])
    TSK_LOAD_STG_ORDERS{{"Task TSK_LOAD_STG_ORDERS, stündlich"}}
    TSK_LOAD_STG_CUSTOMERS{{"Task TSK_LOAD_STG_CUSTOMERS"}}
    TSK_AGG_DAILY{{"Task TSK_AGG_DAILY"}}
  end

  subgraph setup_stg ["Setup: Staging (STG)"]
    STG_ORDERS["STG_ORDERS: typisiert, noch mit Duplikaten und Altnummern"]
    STG_CUSTOMERS["STG_CUSTOMERS: Kunden, Regionen uneinheitlich"]
    STG_SALES_DAILY["STG_SALES_DAILY: Tagesumsatz pro Produkt und Region"]
  end

  subgraph teil1 ["Teil 1: prüfen"]
    AI_READY_RESULTS[("AI_READY_RESULTS: 6-C-Befunde vorher und nachher")]
  end

  subgraph teil2 ["Teil 2: Befunde beheben"]
    MASK_PII["Masking Policy MASK_PII, Tags PII und DATA_OWNER, Beschreibungen"]
    GOLD_ORDERS["GOLD_ORDERS: Dynamic Table, bereinigt, ohne Personendaten"]
    SV_ACME_SALES["SV_ACME_SALES: Semantic View mit Kennzahlen und Synonymen"]
  end

  subgraph teil3 ["Teil 3: Agent"]
    ACME_ASSISTENT(["ACME_ASSISTENT: Cortex Agent in CoWork"])
    ACME_EVAL_SET[("ACME_EVAL_SET: 6 Testfragen")]
  end

  RAW_ORDERS --> STR_RAW_ORDERS --> TSK_LOAD_STG_ORDERS --> STG_ORDERS
  TSK_LOAD_STG_ORDERS -->|danach| TSK_LOAD_STG_CUSTOMERS
  RAW_CUSTOMERS --> TSK_LOAD_STG_CUSTOMERS --> STG_CUSTOMERS
  TSK_LOAD_STG_CUSTOMERS -->|danach| TSK_AGG_DAILY
  STG_ORDERS --> TSK_AGG_DAILY
  STG_CUSTOMERS --> TSK_AGG_DAILY
  TSK_AGG_DAILY --> STG_SALES_DAILY

  STG_ORDERS --> GOLD_ORDERS
  RAW_ORDERS_DELTA --> GOLD_ORDERS
  CUSTOMER_ID_MAP --> GOLD_ORDERS
  STG_CUSTOMERS --> GOLD_ORDERS
  RAW_PRODUCTS --> GOLD_ORDERS
  GOLD_ORDERS --> SV_ACME_SALES --> ACME_ASSISTENT
  ACME_EVAL_SET -.->|Evaluation| ACME_ASSISTENT

  MASK_PII -.->|schützt| RAW_CUSTOMERS
  MASK_PII -.->|schützt| STG_CUSTOMERS
  setup_stg -.->|geprüft| AI_READY_RESULTS
  GOLD_ORDERS -.->|geprüft| AI_READY_RESULTS
```

Durchgezogene Pfeile sind Datenflüsse (das zeigt auch die **Lineage** in Snowsight), gestrichelte Pfeile Prüfungen und Schutzmassnahmen. Die Gold-Tabelle hat eine Zeile pro Bestellung mit den Spalten `ORDER_ID`, `ORDER_DATE`, `CUSTOMER_ID`, `CUSTOMER_NAME`, `REGION`, `SEGMENT`, `PRODUCT_ID`, `PRODUCT_NAME`, `CATEGORY`, `QUANTITY`, `AMOUNT_CHF`, `IS_RETURNED`.

Kopiert die Prompts unten ins Cortex Code-Panel. Cortex Code zeigt euch das SQL, bevor es etwas ändert.
Die Notebooks in `lab/notebooks/` enthalten dieselben Schritte plus Kontrollzellen (Reserve, hochladen mit **+ » Upload Files**).

### Teil 1 · 6 C prüfen

1. **Zwei einzelne C gemeinsam prüfen (vorher):**
   > «/ai-ready-current Prüfe in ACME_AI_READY.LAB RAW_ORDERS (Datum DT) und STG_ORDERS (Datum ORDER_DATE), SLA 1 Tag, Stichtag ACME_CONFIG.AS_OF_DATE, Profil agents. Phase vorher. Nur prüfen, nichts ändern.»

   > «/ai-ready-compliant Prüfe in ACME_AI_READY.LAB RAW_CUSTOMERS und STG_CUSTOMERS auf Personendaten, Klassifizierung und Maskierung. Phase vorher. Nur prüfen, nichts ändern.»

   Befund: die letzten 40 Tage fehlen (Current), E-Mail und Telefon stehen im Klartext (Compliant) – in den Rohdaten und im Staging. Die Pipeline läuft, macht die Daten aber nicht AI-ready.
2. **Die restlichen C prüfen** (vor der Mittagspause abschliessen):
   > «/ai-ready-6c Prüfe ACME_AI_READY.LAB, Phase vorher, nur die restlichen C. Tabellen: RAW_ORDERS, RAW_CUSTOMERS, RAW_PRODUCTS, STG_ORDERS, STG_CUSTOMERS, STG_SALES_DAILY.»

   Ergebnis: Scorecard über alle 6 C je Schicht und eine Massnahmenliste **Verbessern** / **Pipeline**. Im Staging ist nur Consumable gelöst.
   Kontrolle: «Wer ist der umsatzstärkste Kunde in den Rohdaten?» → die **Müller Bau AG** steht nur auf Rang 3.

   Teil 1 endet hier: die Massnahmenliste ist der Auftrag für Teil 2.

Hinten nachgekommen? `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('PHASE_1');`

### Teil 2 · Befunde beheben: verbessern, Datenprodukt, Semantic View

1. **Befunde nochmals anschauen:**
   > «Zeige mir aus AI_READY_RESULTS die offenen Befunde des letzten 6C-Checks (Phase vorher), gruppiert nach Massnahme Verbessern und Pipeline.»

   Verbessern ändert Metadaten und Governance auf den bestehenden Tabellen (Contextual, Compliant). Pipeline braucht ein neues Datenprodukt (Clean, Current, Correlated).
2. **Verbessern** (ohne neue Tabellen):
   > «Setze die Massnahmen vom Typ Verbessern aus dem letzten 6C-Check um: Beschreibungen für alle Spalten von RAW_ORDERS, RAW_CUSTOMERS, RAW_PRODUCTS, STG_ORDERS, STG_CUSTOMERS, STG_SALES_DAILY; Primärschlüssel auf RAW_CUSTOMERS und RAW_PRODUCTS; Tag PII und Maskierung MASK_PII für EMAIL und PHONE in RAW_CUSTOMERS und STG_CUSTOMERS (Klartext nur für Rolle ACME_PII); Tag DATA_OWNER. Zeige mir das SQL vor dem Ausführen.»

   Kontrolle Maskierung: `USE ROLE ACME_ANALYST; USE SECONDARY ROLES NONE; SELECT NAME, EMAIL, PHONE FROM ACME_AI_READY.LAB.RAW_CUSTOMERS WHERE CUST_NO = 17;` → `*** maskiert ***`. Danach zurück auf `USE ROLE ACCOUNTADMIN;`.

   Hinten nachgekommen? `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('PHASE_2');`
3. **Datenprodukt bauen** (deklarativ, als Dynamic Table auf dem Staging):
   > «Baue in ACME_AI_READY.LAB die Dynamic Table GOLD_ORDERS (TARGET_LAG 1 Stunde, Warehouse ACME_LAB_WH) aus STG_ORDERS und RAW_ORDERS_DELTA (die verspätete Lieferung der letzten 40 Tage, Datum und Betrag noch als Text), mit Kunden aus STG_CUSTOMERS und Produkten aus RAW_PRODUCTS, eine Zeile pro Bestellung: ORDER_ID, ORDER_DATE (DATE), CUSTOMER_ID (Altnummern über CUSTOMER_ID_MAP), CUSTOMER_NAME, REGION (vereinheitlicht: Nord, Süd, Ost, West), SEGMENT, PRODUCT_ID, PRODUCT_NAME, CATEGORY, QUANTITY, AMOUNT_CHF (NUMBER), IS_RETURNED; ohne Duplikate, ohne fehlende Beträge, ohne negative Mengen, ohne E-Mail und Telefon, mit Spaltenbeschreibungen.»
4. **Kontrolle:** «Wer ist der umsatzstärkste Kunde in GOLD_ORDERS?» → **Müller Bau AG** (vorher Rang 3).
   Unter *Catalog » ACME_AI_READY » LAB » GOLD_ORDERS* zeigt **Lineage** die Herkunft über beide Pipelines: Rohdaten → Stream und Tasks → Staging → Dynamic Table (Correlated), **Refresh History** die automatische Aktualisierung (Current).
   Vorher/nachher: «/ai-ready-6c Prüfe ACME_AI_READY.LAB, Phase nachher, Tabelle GOLD_ORDERS, und vergleiche mit vorher.»
5. **Semantic View erstellen:**
   > «Erstelle die Semantic View SV_ACME_SALES auf ACME_AI_READY.LAB.GOLD_ORDERS mit den Kennzahlen Umsatz, Anzahl Bestellungen und durchschnittlicher Bestellwert, den Dimensionen Bestelldatum, Monat, Kunde, Region, Segment, Produkt und Kategorie, deutschen Synonymen (z. B. Region = Verkaufsgebiet) und drei verifizierten Fragen.»
6. **Testen:** «Wie hat sich der Umsatz des ACME Turbo X im Verkaufsgebiet Ost entwickelt? Nutze SV_ACME_SALES.» → der Einbruch der letzten Monate ist sichtbar (der laufende Monat ist noch nicht abgeschlossen; sein tiefer Wert ist kein Einbruch).

Hinten nachgekommen? `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('PHASE_3');` (Gold-Tabelle) bzw. `'PHASE_4'` (Semantic View).

### Teil 3 · Agent bauen und evaluieren

Voraussetzung: Teil 2 ist fertig (oder `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('VOR_LAB3');`).

1. **Agent erstellen:**
   > «Erstelle den Cortex Agent ACME_ASSISTENT für Snowflake CoWork mit dem Werkzeug ACME_Umsatz (Semantic View SV_ACME_SALES). Er soll auf Deutsch antworten, bei Zahlen Zeitraum und Einheit nennen und keine Zahlen erfinden. Stelle ihn in CoWork bereit.»
2. **In CoWork testen** (*AI & ML » CoWork* » ACME Assistent):
   - «Wie hat sich der Umsatz des ACME Turbo X in der Region Ost in den letzten 3 Monaten entwickelt?» (Trend: deutlicher Rückgang)
   - «Wer ist unser umsatzstärkster Kunde, und wie viel Umsatz macht er?» (Müller Bau AG)
   - «Welche Warengruppe bringt am meisten Umsatz?» (Synonym für Kategorie: Werkzeug)

   Bei einer Antwort die Details öffnen: wie der Agent die Frage verstanden hat und welche SQL-Abfrage er geschrieben hat.
3. **Evaluieren:**
   > «Evaluiere ACME_ASSISTENT mit den 6 Fragen aus ACME_EVAL_SET und vergleiche jede Antwort mit GROUND_TRUTH.»

   Frage 6 (Retourenquote) scheitert: die Semantic View kennt die Kennzahl nicht.
4. **Semantik verbessern, nochmals messen:**
   > «Ergänze in SV_ACME_SALES die Kennzahl Retourenquote (Anteil retournierter Bestellungen aus IS_RETURNED) mit den Synonymen Retourenquote, Rücksendequote, Retouren. Evaluiere danach Frage 6 nochmals.»

   Aus ✗ wird ✓, ohne den Agenten anzufassen: bessere Semantik ergibt einen besseren Agenten.

**Aufräumen oder Demo neu starten:** `lab/ACME_Reset.sql` mit **Run All** ausführen (entfernt Agent-Eintrag in CoWork, Datenbank, Warehouse und Rollen). Für eine neue Runde danach `lab/ACME_Setup.sql` ausführen.

---

## Häufige Probleme

| Meldung | Lösung |
| --- | --- |
| «FEHLER – Rohdaten unvollständig» | Setup nochmals mit **Run All** ausführen, dann `CALL ACME_AI_READY.LAB.ACME_STATUS();` |
| Nochmals **Run All** nötig? | Geht jederzeit. Alles wird zurückgesetzt. |
| `/ai-ready-6c` erscheint nicht | Schritt 4 im selben Workspace wiederholen. Skills aus einem anderen Workspace sind nicht sichtbar. |
| `Insufficient privileges` | Rolle oben rechts auf **ACCOUNTADMIN** stellen. |
| Staging-Tabellen leer oder «WARNUNG – Pipeline nicht fertig» | `SHOW TASKS IN SCHEMA ACME_AI_READY.LAB;` prüfen, dann `EXECUTE TASK ACME_AI_READY.LAB.TSK_LOAD_STG_ORDERS;` und `CALL ACME_AI_READY.LAB.ACME_STATUS();` |
| Lineage zeigt die Tasks noch nicht | Normal kurz nach dem Setup (Verzögerung). Später nochmals öffnen; die Dynamic Table erscheint sofort. |
