# HWZ-Seminar «AI Data Readiness» – Hands-on

Vom Datenchaos zur intelligenten Nutzung. In diesem Repo findet ihr alles für die Praxisübungen:

| Ordner / Datei | Inhalt |
| --- | --- |
| `lab/ACME_Setup.sql` | Setup-Skript: legt Daten, Dokumente und Hilfsprozeduren für die ACME GmbH an |
| `lab/notebooks/01_Lab1_Daten_AI_ready.ipynb` | Lab 1: Daten mit den 6 C prüfen und AI-ready machen |
| `lab/notebooks/02_Lab2_Agent.ipynb` | Lab 2: Semantic View und Cortex Agent bauen und evaluieren |
| `lab/docs/` | Zwei Richtlinien-PDFs (2023 veraltet, 2026 gültig) |
| `lab/ACME_6C_SQL_Blick.sql` | Optional: die 6-C-Prüfungen als reines SQL |
| `.cortex/skills/` | Skills für Cortex Code (`/ai-ready-6c`, `/ai-ready-clean`, …) |

Ihr braucht dafür **keine Programmierkenntnisse**, nur einen Browser, ein GitHub-Konto und ca. 20 Minuten vor dem Seminar.

---

## Schritt 1 · Code herunterladen und in euer GitHub-Repo pushen

1. https://github.com/meansquaredlabs/education öffnen, **Code » Download ZIP**, entpacken.
   Ihr braucht nur den Ordner `hwz_data_ai_ready_seminar`.
2. Auf https://github.com/new ein neues Repo anlegen, z. B. `hwz_data_ai_ready_seminar`.
   - **Public** ist am einfachsten. **Private** geht auch, dann braucht ihr in Schritt 3 einen Token.
   - README, `.gitignore` und Lizenz **nicht** ankreuzen (das Repo muss leer sein).
3. Im Terminal in den entpackten Ordner wechseln und pushen (`<euer-github-name>` ersetzen):

   ```bash
   cd hwz_data_ai_ready_seminar
   git init
   git add -A
   git commit -m "HWZ-Seminar Lab"
   git branch -M main
   git remote add origin https://github.com/<euer-github-name>/hwz_data_ai_ready_seminar.git
   git push -u origin main
   ```

   Fragt git nach einem Passwort, gebt einen **Personal Access Token** ein, nicht euer GitHub-Passwort
   (https://github.com/settings/tokens » *Generate new token (classic)* » Häkchen bei `repo`).

   Ohne Terminal: im leeren Repo auf **uploading an existing file** klicken und den Inhalt des Ordners hineinziehen.
   Achtung: der versteckte Ordner `.cortex/` muss mit, sonst fehlen die Skills.

> Wichtig: Der Seminar-Code muss im **Hauptordner** eures Repos liegen (also `lab/` direkt unter dem Repo).
> Liegt er in einem Unterordner, tragt diesen in Schritt 3 bei `ACME_REPO_DIR` ein.

## Schritt 2 · Snowflake-Trial-Account anlegen

1. https://signup.snowflake.com öffnen.
2. Wählen: **Enterprise**, Cloud **AWS**, Region **Europe (Zurich)** oder **Europe (Frankfurt)**.
3. Mail bestätigen, Benutzer und Passwort setzen, in **Snowsight** anmelden.

Der Trial ist 30 Tage gratis und enthält genug Guthaben für beide Labs.

## Schritt 3 · Setup-Skript ausführen

1. In Snowsight: **Projects » Workspaces » + Add New » SQL File**.
2. Inhalt von `lab/ACME_Setup.sql` hineinkopieren.
3. Ganz oben die Variablen anpassen:

   ```sql
   SET ACME_REPO_URL = 'https://github.com/<euer-github-name>/hwz_data_ai_ready_seminar';
   SET ACME_REPO_DIR = '';            -- nur ausfüllen, wenn der Code in einem Unterordner liegt
   SET ACME_GITHUB_USER = '';         -- nur bei privatem Repo
   SET ACME_GITHUB_TOKEN = '';        -- nur bei privatem Repo (Token mit Leserecht)
   ```

4. Rolle **ACCOUNTADMIN** wählen und **Run All**. Dauer ca. 2 Minuten.
5. Die letzte Zeile muss **OK – ACME_AI_READY.LAB ist bereit für Lab 1** melden.

Was das Skript mit Git macht:

- `ACME_GIT_INTEGRATION` (API Integration): erlaubt Snowflake, auf `https://github.com/` zuzugreifen.
- `ACME_GIT_SECRET` (nur bei privatem Repo): speichert euren GitHub-Namen und Token.
- `ACME_LAB_REPO` (Git Repository): ein Abbild eures Repos in Snowflake. Daraus kopiert das Skript die PDFs in den Stage `DOCS`.

Das Skript kann beliebig oft wiederholt werden, es setzt die Lab-Datenbank `ACME_AI_READY` jeweils zurück.

## Schritt 4 · Workspace aus eurem Repo anlegen

1. **Projects » Workspaces**, oben im Workspace-Menü **From Git repository**.
2. **Repository URL**: dieselbe URL wie in Schritt 3.
3. **API Integration**: `ACME_GIT_INTEGRATION`.
4. Authentifizierung:
   - öffentliches Repo: **Public repository**
   - privates Repo: **Personal access token**, Secret `ACME_AI_READY.LAB.ACME_GIT_SECRET`
5. **Create**. Der Workspace zeigt nun alle Dateien eures Repos, inklusive der Skills in `.cortex/skills/`.

## Schritt 5 · Hands-on im Seminar

1. Im Workspace `lab/notebooks/01_Lab1_Daten_AI_ready.ipynb` öffnen.
   Rolle **ACCOUNTADMIN**, Warehouse **ACME_LAB_WH**.
2. Rechts das **Cortex Code**-Panel öffnen. Jede Phase im Notebook hat einen Prompt zum Kopieren,
   die Zellen schauen nur nach, was Cortex Code gemacht hat.
3. Danach `lab/notebooks/02_Lab2_Agent.ipynb` für den Cortex Agent.

**Hinten nachgekommen?** Jede Phase hat eine Zelle `CALL ACME_CHECKPOINT('PHASE_…')`.
Sie stellt den Zielzustand der Phase her. Vor Lab 2 reicht `CALL ACME_AI_READY.LAB.ACME_CHECKPOINT('VOR_LAB2');`.

---

## Häufige Probleme

| Meldung | Lösung |
| --- | --- |
| `Git repository ... not found` / `Authentication failed` | URL prüfen (genau `https://github.com/<name>/<repo>`). Privates Repo: Name und Token in Schritt 3 eintragen. |
| `FEHLER` in der letzten Zeile, `DOCS` ist leer | Die PDFs liegen nicht unter `lab/docs/` im Hauptordner. `ACME_REPO_DIR` setzen oder Repo-Struktur prüfen. |
| Notebook findet die Skills nicht | Ordner `.cortex/` wurde beim Hochladen vergessen. Nachpushen, dann im Workspace **Pull**. |
| `Insufficient privileges` | Rolle oben rechts auf **ACCOUNTADMIN** stellen. |

Änderungen an eurem Repo holt ihr mit **Pull** im Workspace. Das Setup-Skript holt sie mit `ALTER GIT REPOSITORY ACME_AI_READY.LAB.ACME_LAB_REPO FETCH;`.
