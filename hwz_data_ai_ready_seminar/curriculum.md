# Curriculum: Seminar AI Data Readiness HWZ

Didaktisches Konzept für das eintägige öffentliche Seminar. Durchführungssprache ist **Deutsch**; alle Seminarunterlagen (Folien, Sprechernotizen, Handouts, Konzeptdokumente) sind deutsch. Die Namen der 6 Cs und Snowflake-Produktnamen bleiben englisch.

**Massgebliche Quelle für den Tag:** [HWZ-Seminarseite](https://fh-hwz.ch/de/weiterbildung/seminar/seminar-ai-data-readiness-hwz)  
**Didaktik:** Jeder Hauptblock beginnt mit Folien / Theorie, gefolgt von einer Demo der Dozierenden. Die Praxisübungen der Teilnehmenden gliedern sich in **drei Labs**: Lab 1 nach Block 1 (6 C prüfen, Befunde festhalten), Lab 2 nach Block 2 (Befunde beheben: verbessern, Pipeline für Datenprodukt + Semantic View) und Lab 3 nach Block 3 (Agent erstellen, konfigurieren und evaluieren).  
**Roter Faden: ACME GmbH** (Folien, Sprechernotizen und Lab). Ein Vertriebsteam fragt den Assistenten: *Warum bricht der Umsatz mit **Turbo X** ein, und wer ist unser umsatzstärkster Kunde?* Drei Rohtabellen: Bestellungen (`RAW_ORDERS` + `RAW_ORDERS_DELTA`), Kunden (`RAW_CUSTOMERS` + `CUSTOMER_ID_MAP`) und Produkte (`RAW_PRODUCTS`).  
**Geschichten in den Daten:** Turbo X hat seit 90 Tagen ein Qualitätsproblem (Umsatz Ost −30 %, Retourenquote stark erhöht). Müller Bau AG steht vor der Bereinigung auf Rang 3, danach auf Rang 1. Die Datenmängel in den 6 Cs verfälschen genau diese Antworten. Eine Snowflake-Datenbank (`ACME_AI_READY`), ein Schema (`LAB`); kein Cortex Search Service im Hands-on.

Zielgruppe: Projektleitende, Innovationsverantwortliche, IT-affine Führungskräfte, datenaffine Fachanwender. KI-Grundlagen vorausgesetzt; **keine Programmierung**. Snowflake ist das Praxisbeispiel, nicht die Definition von «AI-ready».

---

## Lernziele (Ende des Tages)

Die Teilnehmenden können:

1. den Datenlebenszyklus für KI steuern: sammeln, prozessieren, katalogisieren, überwachen, versionieren, analysieren.
2. erklären, warum eine governte Cloud-Datenplattform das Fundament für Enterprise-KI ist (Rohdaten → semantische Schicht).
3. Daten mit den **6 Cs** auf der **richtigen Schicht** (Rohdaten / semantische Schicht) beurteilen und strukturierte von unstrukturierten Prüfungen unterscheiden.
4. mit natürlicher Sprache (Coding Agent) eine Pipeline bauen, Daten mit Business-Semantik anreichern und einen BI-/Daten-Agenten aufsetzen – ohne Code zu schreiben.
5. den Zusammenhang zwischen Datenqualität / Semantik und Agentenleistung erkennen: AI-ready Data ist die direkte Grundlage für nutzbare Assistenten.
6. **einen verschachtelten Blueprint** mitnehmen, den sie im Arbeitsalltag anwenden können (mit oder ohne Snowflake).

---

## Verschachtelter Blueprint zum Mitnehmen (einmal eingeführt, den ganzen Tag genutzt)

Keine drei konkurrierenden Modelle präsentieren. Auf jeder Folie, die ein Framework braucht, diesen Stack verwenden:

| Ebene des Blueprints | Welche Frage sie beantwortet | Quelle |
| --- | --- | --- |
| **Zwei Schichten** | Wo liegen die Daten und ihre Bedeutung? Rohdaten → semantische Schicht darüber | Entwurfsdeck; `framework.md` |
| **6 Cs + Prüfungen pro Schicht** | Wie sieht «AI-ready» aus – nur dort, wo die Prüfung gilt; strukturiert und unstrukturiert unterscheiden sich | [Snowflake-Labs/ai-ready-data](https://github.com/Snowflake-Labs/ai-ready-data); `framework.md` |
| **Kriterien für Datensätze / Publisher** | Ist dieser *Quelldatensatz* geeignet, um ihn für KI zu veröffentlichen oder einzukaufen? | [Majithia et al., AI Magazine](https://doi.org/10.1002/aaai.70054) |
| **Snowflake-Overlay (optional)** | Wie *messen* wir hier die Agent-Readiness? Consumption-ready Tables + Semantic Views + [AI Readiness Score](https://www.snowflake.com/en/blog/engineering/ai-readiness-score-data-framework0/) | Snowflake |

---

## Tagesübersicht (09:00–17:00, Stundenraster)

Jeder Slot dauert eine Stunde. Kurze Pausen liegen an den Stundenwechseln bzw. im Puffer der Labs. Das Lab-Setup führen die Teilnehmenden **vor dem Seminar** aus (Einladung mit Trial-Anleitung, «Run All», letzte Zeile «OK»); um 09:00 wird nur noch der Status geprüft.

| Zeit | Block | Format |
| --- | --- | --- |
| 09:00–10:00 | **1. Daten bereit für KI** | Eröffnung + Setup-Statuscheck (10 Min.), Folien / Theorie, **Lab 1 – 6 C prüfen** |
| 10:00–11:00 | **2. Moderne Datenplattform in Aktion** | Folien / Theorie + Demo Coding Agent / Pipeline / Semantic View |
| 11:00–12:00 | **Lab 2 – Befunde beheben: verbessern, Pipeline, Semantic View** | 45 Min. Praxisübung + 10 Min. Debrief + 5 Min. Puffer |
| 12:00–13:00 | Mittag | Aufholen: Checkpoint vor Lab 3 |
| 13:00–14:00 | **3. Von AI-ready Data zum KI-Agenten** | Folien / Theorie + Demo inkl. Evaluationen |
| 14:00–15:00 | **Lab 3 – Agent bauen und evaluieren** | 45 Min. Praxisübung + 10 Min. Debrief + 5 Min. Puffer |
| 15:00–16:00 | **4. Q&A + Blueprint** | Blueprint, Transfer, integrierte Lernkontrolle (15 Min.) |
| 16:00–17:00 | Feedback + offene Fragen | Feedback, eigene Use Cases, wie weiter; AI Readiness Score als optionaler «zu Hause»-Tipp; Puffer |

Dieselbe Situation über die Blöcke 1–3, damit der Nachmittag eine Fortsetzung ist und kein neuer Fall. Die Frage zu Turbo X und Müller Bau ist der Auftrag; Bestellungen, Kunden und Produkte sind die Objekte.

---

## Eröffnung (09:00–09:10, Teil von Block 1)

- Mit der ACME-Frage beginnen: Warum bricht Turbo X ein, und darf Müller Bau AG 12 % Kulanz bekommen?
- Warum dieses Seminar: Modelle sind austauschbar; **Daten + Kontext** sind der Wettbewerbsvorteil. Der Agent, der antwortet, ist nur so gut wie Bestellungen, Bewertungen und Richtlinie – auf der richtigen Schicht.
- Versprechen des Tages: mit einem Blueprint und einem funktionierenden Agenten nach Hause gehen, der auf Daten läuft, die *ihr selbst* AI-readier gemacht habt.
- Organisatorisches: Durchführung auf Deutsch, kein Programmieren, Snowflake als Lab, ACME GmbH als durchgehendes Beispiel.
- Die vier HWZ-Blöcke, die drei Labs und das Stundenraster vorstellen.
- **Setup-Statuscheck:** Wer hat die letzte Zeile «OK»? Bei «FEHLER: …» helfen die Dozierenden bis Lab 1.

---

## Block 1 – Daten bereit für KI (Lebenszyklus & Governance)

**HWZ-Absicht:** Sammeln, Katalogisieren, Prozessieren und Analysieren als geschäftskritischer Erfolgsfaktor.

### Theorie / Folien (09:10–10:00)

Konzeptionell bleiben. Produkt-UI nur zur Illustration.

1. **Warum Agenten scheitern** – nicht wegen schwacher Modelle, sondern wegen fehlender gemeinsamer Wahrheit, lückenhaftem Kontext und selbstsicher falschen Antworten.
2. **Was Enterprise-KI braucht** – Rohdaten *und* Kontext; strukturiert (Text-to-SQL) vs. unstrukturiert (RAG); ein Agent, der beides nutzen kann.
3. **Zwei Datenschichten** – Rohdaten (Tabellen, Dateien, Freitext, wie sie aus den Quellen kommen) → semantische Schicht darüber (Schlüssel, Beziehungen, Geschäftsbedeutung, Metriken, KPI-Regeln). Details für den Unterricht: `framework.md` §1.
4. **Lebenszyklus auf einer Plattform** – organisieren → speichern → abfragen → bearbeiten (versionieren) → entfernen; verbinden / transformieren / DataOps. HWZ-Verben zuordnen: sammeln, prozessieren, katalogisieren, überwachen, versionieren, analysieren.
5. **Medallion + Governance** – Raw / Transformed / Curated (oder Bronze / Silver / Gold) mit Katalog, RBAC und Maskierung als Querschnitt. Menschen *und* Agenten sind Konsumenten; Agenten erben dieselben Kontrollen.
6. **Die 6 Cs als Prüfungen, pro Schicht angewendet** – Clean, Contextual, Consumable, Current, Correlated, Compliant. Nicht jede Prüfung gehört auf jede Schicht (leer = n. a.). Zentrale Lehrmatrix: `framework.md` §3. Betonen: Clean heisst «gut genug für den Workload», nicht perfekt. Kontextuelle Bedeutung muss zur Inferenzzeit *bei* den Daten liegen. Compliant umfasst KI-spezifische Risiken (Embeddings, Zweckbindung, EU AI Act).
7. **Strukturiert vs. unstrukturiert** – dieselben 6 Cs, andere Nachweise. Strukturiert (Text-to-SQL) ist vor allem Modellierung (Schlüssel, Semantic Views). Unstrukturiert (RAG) ergänzt Parsen → Chunken → Embedden → Abrufen → Evaluieren. Keine Vektorindex-Prüfungen auf Faktentabellen und keine Fremdschlüssel-Prüfungen auf Embeddings. Folie: `framework.md` §4.
8. **Datensatz-Perspektive (Wiley)** – wer einen Datensatz *veröffentlicht oder einkauft*, hat zusätzliche Pflichten: Qualität, Bias, Evaluationsdatensätze, Dokumentation. Unter Clean + Compliant einordnen; kein zweites Framework starten.
9. **Wie wir heute messen** – Scorecard Schicht × 6 C (herstellerneutral); Snowflake-Score (CR-Tables + Semantic Views) als **strukturiertes** Lab-Overlay für die Blöcke 2–3 – er deckt RAG nicht ab.

**Diskussion (5 Min., noch im Theorieteil):** «Dateneigenschaften / Probleme nach Typ» aus dem Entwurfsdeck – strukturiert vs. unstrukturiert, was für KI bricht. Die Tabelle aus §4 als Tafelbild nutzen.

**Folienzuordnung:** `slides/HWZ_Seminar_AI_Data_Readiness.pptx`. Pro Block Theorie, dann Trennfolie Demo/Lab. Prüfungen sitzen **auf einer Schicht** und sind nach strukturiert/unstrukturiert getrennt.

**Praxis zu Block 1 (Lab 1 – 6 C prüfen):**
- Ausgangslage: Rohdaten `RAW_*` und eine bestehende Pipeline des Data-Engineering-Teams (Stream `STR_RAW_ORDERS`, Task-Graph → Staging `STG_ORDERS`, `STG_CUSTOMERS`, `STG_SALES_DAILY`) inkl. Lineage. Leitfrage: ist «durch eine Pipeline gelaufen» dasselbe wie «AI-ready»?
- Gemeinsam zwei einzelne Skills auf Rohdaten und Staging ausführen (`/ai-ready-current` auf `RAW_ORDERS` + `STG_ORDERS`, `/ai-ready-compliant` auf `RAW_CUSTOMERS` + `STG_CUSTOMERS`), danach die restlichen Cs mit `/ai-ready-6c` prüfen, **vor der Mittagspause abgeschlossen** → Scorecard je Schicht + Massnahmenliste (**Verbessern** / **Pipeline**). Im Staging ist nur Consumable gelöst.
- Kontrolle: Müller Bau AG steht in den Rohdaten nur auf Rang 3.
- Lab 1 endet mit den Befunden, noch ohne Korrekturen: die Massnahmenliste ist der Auftrag für Lab 2. Checkpoint: `ACME_CHECKPOINT('PHASE_1')`.

---

## Block 2 – Moderne Datenplattform in Aktion

**HWZ-Absicht:** Mit natürlicher Sprache + Coding Agent (Cortex Code) Pipelines entwickeln, Business-Semantik ergänzen und einen BI-Agenten erstellen.

### Theorie / Folien (10:00–10:25)

Kurz halten. Die 6 Cs sind bekannt; in diesem Block geht es darum, «wie eine Plattform sie umsetzt».

1. **Was eine moderne Datenplattform bieten muss** – eine governte Engine für alle Datentypen; Pipelines, die beobachtbar und versioniert sind; Katalog; Semantik neben den Daten.
2. **Consumption-ready Tables** – für Analysten gedacht, schnell, aktuell, tatsächlich genutzt. Der Grossteil der analytischen Abfragen sollte hier landen, nicht auf Raw-/Pipeline-Tabellen. Entspricht Clean + Consumable + Current.
3. **Semantic Views als semantischer Vertrag für KI** – Primärschlüssel, Beziehungen, Metriken, Beschreibungen, verifizierte Beispielfragen. Entspricht Contextual. Qualitätssignale aus dem AI Readiness Score (ohne den Nachmittag in einen Produktworkshop zu verwandeln).
4. **Coding Agent in natürlicher Sprache** – Cortex Code / Skills als Weg, wie Nicht-Entwickler Pipelines und Semantik spezifizieren. Skills kodieren wiederholbare «mach das AI-ready»-Workflows (Scan / Assess / Remediate).
5. **Heutiger Bauweg** – Rohdaten und bestehende Task-Pipeline (Staging) aus Lab 1 → zweite Pipeline (Datenprodukt `GOLD_ORDERS` als Dynamic Table) → Semantic View (`SV_ACME_SALES`) → Agent (`ACME_ASSISTENT`). Dieselbe ACME-Frage wie in Block 1.

### Demo der Dozierenden (10:25–11:00, ca. 30 Min. + 5 Min. Puffer)

1. In natürlicher Sprache eine **Pipeline** in eine kuratierte / consumption-ready Gold-Tabelle `GOLD_ORDERS` (Dynamic Table) bauen (Duplikate, Typisierung, Nachlieferung, ID-Mapping, Kunde und Produkt angereichert, ohne Personendaten).
2. Eine **Semantic View** erstellen oder anreichern: `SV_ACME_SALES` mit Metrik **Umsatz**, Synonymen und verifizierter Frage *«Umsatz Turbo X nach Region, letzte 3 Monate?»*.
3. Eine erste Antwort im Stil von **BI / Cortex Analyst** zeigen, *vor* der Bereinigung Müller Bau auf Rang 3 zeigt und `AMT` falsch deutet, *danach* Rang 1 und eine brauchbare Antwort.

---

## Lab 2 – Befunde beheben: verbessern, Pipeline, Semantic View (11:00–12:00)

Praxis zu Block 2. 45 Min. Übung + 10 Min. Debrief + 5 Min. Puffer. Kein SQL: Ausgangspunkt sind die Befunde aus Lab 1. Der Coding Agent setzt die Massnahmen vom Typ Verbessern um, baut eine zweite Pipeline (Datenprodukt) auf dem Staging und darauf die Semantic View.

| Schritt | Min. | Wer baut | Inhalt |
| --- | --- | --- | --- |
| 2a Befunde + Verbessern | 8 | **Coding Agent** | Offene Befunde aus `AI_READY_RESULTS` nach Verbessern / Pipeline gruppieren; Verbessern umsetzen (ohne neue Tabellen): Spaltenbeschreibungen, Primärschlüssel, PII-Tag und Maskierung `MASK_PII` für E-Mail/Telefon (als Rolle `ACME_ANALYST` testen). Checkpoint: `ACME_CHECKPOINT('PHASE_2')` |
| 2b Pipeline (Datenprodukt) | 15 | **Coding Agent** | Dynamic Table `GOLD_ORDERS` auf dem Staging (`STG_ORDERS` + `RAW_ORDERS_DELTA`, `STG_CUSTOMERS`) bauen (Duplikate, Nachlieferung, `CUSTOMER_ID_MAP`, vereinheitlichte Regionen, ohne PII) |
| 2c Kontrolle Datenprodukt | 5 | **Coding Agent** | Kontrolle: Müller Bau AG jetzt Rang 1 (vorher Rang 3); Lineage über beide Pipelines (Rohdaten → Stream/Tasks → Staging → Dynamic Table, Correlated), Refresh History (Current), 6 C vorher/nachher |
| 2d Semantic View | 12 | **Coding Agent** | `SV_ACME_SALES` auf `GOLD_ORDERS` erstellen: Kennzahlen (Umsatz, Anzahl Bestellungen, durchschnittlicher Bestellwert), Dimensionen, deutsche Synonyme und drei verifizierte Fragen |
| 2e Testfrage + Lernkontrolle | 5 | **Coding Agent** | Testfrage in natürlicher Sprache über `SV_ACME_SALES` («Umsatz ACME Turbo X im Verkaufsgebiet Ost») |

**Debrief (10 Min.):** Die bestehende Task-Pipeline löste nur Consumable; Verbessern löst Compliant und den Metadaten-Teil von Contextual auf den bestehenden Tabellen; das Datenprodukt löst Clean, Current und Correlated; die Semantic View liefert Contextual.

**Lernkontrolle:** Die Teilnehmenden haben die Befunde aus Lab 1 nach Verbessern / Pipeline zugeordnet, die Massnahmen vom Typ Verbessern umgesetzt, auf dem Staging der bestehenden Pipeline ein Datenprodukt (`GOLD_ORDERS`) und darauf eine Semantic View (`SV_ACME_SALES`) gebaut, können die Lineage lesen und können die zwei Snowflake-Hebel benennen (Consumption-ready Table + Semantic View).

**Mittag (12:00–13:00):** Wer nicht fertig wurde, führt den Checkpoint vor Lab 3 aus (`ACME_CHECKPOINT('VOR_LAB3')` – Gold-Tabelle und Semantic View bereit).

---

## Block 3 – Von AI-ready Data zum KI-Agenten

**HWZ-Absicht:** Business-Insights generieren und Workflows in natürlicher Sprache automatisieren; Ausblick auf ein daten- und KI-getriebenes Unternehmen. Die Teilnehmenden bauen **ihren eigenen Agenten auf der Plattform aus Block 2**.

### Theorie / Folien (13:00–13:30)

1. **Ein Agent auf einem Fundament, nicht anstelle eines Fundaments** – Tools: Semantic Views, Suche (unstrukturiert), eigene Tools; Instruktionen; der Agent kann nie mehr als die Berechtigungen des Users.
2. **Zugriff** – bestehendes RBAC; Oberflächen (Snowflake Intelligence / Snowsight); Identität. Die Governance aus Block 1 gilt weiterhin.
3. **Beobachten und iterieren** – Traces, Feedback, Evaluationen («Agent GPA»: Korrektheit, Tool-Wahl). Ein Eval-Set mit erwarteten Werten ist der Massstab, nicht das Bauchgefühl. Verbindung zu Correlated (warum hat er das geantwortet?).
4. **Von Q&A zum Workflow** – eine verlässliche Erkenntnis ist der erste Schritt; eine governte Aktion (Alert, Ticket, Refresh) der zweite. Das Automatisierungsbeispiel klein und umkehrbar halten.

### Demo der Dozierenden (13:30–14:00, ca. 25 Min. + 5 Min. Puffer)

- Den Agenten **`ACME_ASSISTENT`** auf `SV_ACME_SALES` konfigurieren (ohne Cortex Search Service).
- Die zentralen Fragen stellen: *Warum bricht Turbo X im Verkaufsgebiet Ost ein?* und *Wer ist unser umsatzstärkster Kunde?* Generiertes SQL und Trace zeigen.
- Ein kleiner, umkehrbarer Workflow (Antwort zu Turbo X an die Produktverantwortlichen posten oder als Wochenbericht planen).
- Eine **Evaluation** laufen lassen: Eval-Set mit erwarteten Werten (`ACME_EVAL_SET`), eine Frage scheitert strukturell (fehlende Metrik Retourenquote), nach dem Ergänzen der Metrik in `SV_ACME_SALES` erneut laufen lassen.

---

## Lab 3 – Agent bauen und evaluieren (14:00–15:00)

Praxis zu Block 3. 45 Min. Übung + 10 Min. Debrief + 5 Min. Puffer. Die Teilnehmenden bauen, konfigurieren und evaluieren **ihren** Agenten auf der Semantic View aus Lab 2 (ohne Cortex Search Service).

| Schritt | Min. | Inhalt |
| --- | --- | --- |
| 3a Agent erstellen & konfigurieren | 10 | Cortex Agent `ACME_ASSISTENT` mit Werkzeug `ACME_Umsatz` (`SV_ACME_SALES`) anlegen; Instruktionen auf Deutsch (Zeitraum und Einheit nennen, keine Zahlen erfinden) und in Snowflake CoWork bereitstellen |
| 3b Test in Snowflake CoWork | 10 | 3 Fragen stellen (Turbo X Trend Ost, umsatzstärkster Kunde, Synonym Warengruppe), Trace und generiertes SQL ansehen |
| 3c Evaluation + Semantik-Fix | 20 | `ACME_ASSISTENT` gegen die 6 Fragen aus `ACME_EVAL_SET` evaluieren; Frage 6 (Retourenquote) scheitert an fehlender Metrik → Kennzahl `Retourenquote` mit Synonymen in `SV_ACME_SALES` ergänzen → Frage 6 erneut evaluieren (✗ → ✓, ohne den Agenten anzufassen) |
| 3d Aufräumen | 5 | Agent löschen oder am Seminarende Datenbank & Warehouse entfernen, Notebook schliessen |

**Lernkontrolle:** ein funktionierender, konfigurierter und evaluierter Agent auf *ihren* AI-readieren Daten, plus ein Satz dazu, was sie im eigenen Unternehmen als Nächstes verbessern würden (welches C).

---

## Block 4 – Q&A + Blueprint (15:00–16:00)

- Den verschachtelten Blueprint (eine Folie, ein Handout) an derselben ACME-Frage wiederholen.
- Transfer: Wie sieht das Pendant im eigenen Unternehmen aus?
- **Integrierte Lernkontrolle (15 Min.)** über den ganzen Tag (Schichten, 6 Cs, strukturiert vs. unstrukturiert, Evaluation).
- Typische Fragen: «Brauchen wir Snowflake?» → nein; ihr braucht Schichten + 6 Cs; Snowflake war das Lab. Ausserdem: «Wo fangen wir bei Legacy an?», «Wem gehört die Semantik?», «Was ist mit unstrukturierten Daten / RAG?»

## Feedback + offene Fragen (16:00–17:00)

- Feedback zum Seminar.
- Eigene Use Cases der Teilnehmenden, offene Fragen, wie weiter.
- Auf den CAS AI Innovation HWZ und die Inhouse-Durchführung hinweisen.
- Abschluss: Nächste Woche die 6-C-Scorecard auf das *eigene* Pendant zu ACME (eine Tabelle, ein Freitext, eine Richtlinie) anwenden. Optional «zu Hause, am nächsten Tag»: den **AI Readiness Score** (`/ai-readiness-score`) auf dem Lab-Account laufen lassen.
- Puffer für Nachzügler aus den Labs.

---

## Was wir bewusst nicht behandeln

- SQL, Python oder dbt von Grund auf schreiben.
- Vollständiges ML-Training / Feature-Store-Engineering (die Workload-Profile erwähnen, nicht durchführen).
- RAG im Produktivbetrieb in der Tiefe (der unstrukturierte Loop ist konzeptionell + optionale Anbindung einer Suche).
- ACCOUNT_USAGE-Interna des Scoring-Skills über die Idee des Scores hinaus.

---

## Zu erstellende Unterlagen (abgeleitet aus diesem Curriculum)

| Unterlage | Sprache | Hinweise |
| --- | --- | --- |
| Foliensatz, auf die vier Blöcke zugeschnitten | DE | `slides/HWZ_Seminar_AI_Data_Readiness.pptx` (Quelle: `slides/build_deck.py`), inkl. deutscher Sprechernotizen. Englischer Snowflake-Entwurf als `slides/HWZ_Seminar_Dezember.pdf` (nur Referenz) |
| Interaktive HTML-Version desselben Foliensatzes | DE | `slides/HWZ_Seminar_AI_Data_Readiness.html` — zum Präsentieren im Browser, mit interaktiven Folien (Blueprint, Schichten, Prüfungen, RAG-Loop, Scorecard, Vorher/Nachher, Lernkontrollen). Text manuell mit dem PPT synchron halten |
| 6-C-Scorecard (1–2 Seiten) | DE | Zum Mitnehmen; Ampeln **pro Schicht** + Spalten strukturiert vs. unstrukturiert; leer = n. a. |
| Blueprint-Onepager | DE | Schichten + 6 Cs + Datensatzkriterien + optionales Snowflake-Overlay; abgeleitet aus `framework.md` |
| Interaktive Framework-Seite | DE | `framework.html` – Schichten anklicken, 6 Cs filtern, strukturiert vs. unstrukturiert |
| Lab-Anleitung Blöcke 2–3 | DE | Klickpfad / Prompts; kein Code nötig |
| Demo-Skript der Dozierenden | DE | Zeitlich getaktet; inkl. «Vorher-/Nachher»-Fragen |
| Lab-Account + ACME-Umgebung | – | `lab/ACME_Setup.sql`, vor dem Seminar ausgeführt; eine DB, ein Schema; unaufgeräumter Startzustand mit Mängeln in allen 6 Cs, plus bestehende Pipeline (Stream, Task-Graph, Staging-Tabellen) für die Lineage |

Wiley-Paper: Publisher-Kriterien nur aus dem Volltext (PDF oder DOI) in den Onepager übernehmen, nicht aus dem Abstract.

---

## Co-Teaching

Die Seminarleitung ist geteilt (Benjamin Saladin, bi concepts; Pascal Baur, Snowflake). Eine naheliegende Aufteilung, sofern nichts anderes vereinbart wird:

- **Theorie Block 1** – gemeinsam; Governance / Organisation vs. Plattformschichten.
- **Blöcke 2–3 + Demos** – unter Snowflake-Leitung; bi concepts zu Business-Semantik und dazu, «wie gut aussieht» für die Fragen an den Agenten.
- **Lab 1 + Lab 2 + Lab 3** – beide im Raum; eine Person moderiert, die andere hilft bei Account-Problemen.
- **Block 4 + Feedback** – gemeinsam.

---

## Erfolgskriterien für eine Durchführung

- Alle Teilnehmenden haben die 6-C-Scorecard ausgefüllt (Lab-Daten; idealerweise auch eine Notiz zu den eigenen Daten).
- Alle Teilnehmenden mit funktionierendem Lab-Account haben ein semantisches Modell und einen Agenten erstellt, der mindestens zwei beabsichtigte Fragen beantwortet.
- Die Abschlussfolie zeigt **denselben** Blueprint wie am Morgen, nun illustriert durch das, was sie gebaut haben – kein neues Framework.
