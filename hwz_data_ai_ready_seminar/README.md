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

- Hauptweg: die Skills im Cortex Code-Panel, z. B. `/ai-ready-6c` für den 6C-Check auf `ACME_AI_READY.LAB`.
- Reserve: die Notebooks aus `lab/notebooks/` in den Workspace hochladen (**+ » Upload Files**).
  Jede Phase hat einen Prompt zum Kopieren, die Zellen schauen nur nach, was Cortex Code gemacht hat.

**Hinten nachgekommen?** `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('PHASE_1');` (bis `PHASE_4`) stellt den Zielzustand einer Phase her.
Vor Lab 2 reicht `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('VOR_LAB2');`.

---

## Häufige Probleme

| Meldung | Lösung |
| --- | --- |
| «Noch keine PDFs im Stage DOCS» | Schritt 4: PDFs hochladen, dann `CALL ACME_LOAD_DOCS();` |
| «FEHLER – im Stage DOCS fehlt eine der zwei Richtlinien» | Beide PDFs mit Originalnamen direkt in `DOCS` hochladen (kein Unterordner), dann `CALL ACME_LOAD_DOCS();` |
| Nochmals **Run All** nötig? | Geht jederzeit. Alles wird zurückgesetzt, die hochgeladenen PDFs werden übernommen. |
| `/ai-ready-6c` erscheint nicht | Schritt 5 im selben Workspace wiederholen. Skills aus einem anderen Workspace sind nicht sichtbar. |
| `Insufficient privileges` | Rolle oben rechts auf **ACCOUNTADMIN** stellen. |
