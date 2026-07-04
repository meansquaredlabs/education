# education
Repository with course and seminar content

## Seminar: Vom Datenchaos zur intelligenten Nutzung

Wie Sie Ihre Unternehmensdaten für KI bereit machen — HWZ Academy, 4 Stunden, max. 16 Teilnehmende.

Seminarleitung: Benjamin Saladin (bi concepts), Pascal Baur (Snowflake).

### Ablauf

#### 0. Begrüssung & Einstieg (~10 Min)
- Vorstellung Referenten, Seminarziele, Erwartungsabgleich mit Teilnehmenden
- **Demo-Idee:** Live-Poll "Wie reif ist eure Datenbasis für KI?" (1–5) — Ergebnis am Ende des Tages wieder aufgreifen

#### 1. Daten bereit für KI: Daten-Lebenszyklus & Governance (~40 Min · Theorie/Diskussion)
**Kernbotschaft:** Rohdaten sind das Fundament — aber erst der Kontext macht sie KI-tauglich.
- Die Kernphasen des Datenmanagements: sammeln, prozessieren, katalogisieren, überwachen, versionieren, analysieren
- **Zwei Ebenen der KI-Readiness:**
  - *Rohdaten-Ebene:* Vollständigkeit, Qualität, Aktualität, Zugänglichkeit
  - *Kontext-/Semantik-Ebene:* Business-Bedeutung, Beziehungen zwischen Datenpunkten, Metadaten und Katalogisierung — erst dadurch "versteht" eine KI, was eine Zahl oder ein Feld tatsächlich bedeutet
  - These: Ohne diese Kontextschicht bleibt jede KI-Anwendung ein Ratespiel auf sauberen Zahlen — Governance heisst deshalb auch Kontext-Governance, nicht nur Datenqualität
- Daten als geschäftskritischer Erfolgsfaktor — Diskussion: wo steht die eigene Organisation?
- **Brücke zu Segment 2:** genau diese Kontextschicht (Business-Semantik) wird gleich praktisch aufgebaut

**Demo-Ideen:**
- Vorher/Nachher-Tabelle: rohe, unkommentierte Spalten (`temp`, `amt`, `flag_2`, `cust_id_2`) vs. dieselbe Tabelle mit Business-Glossar-Tags und Beschreibungen (z.B. `flag_2` → "Kunde hat Rechnung >30 Tage überfällig")
- Live-Rätsel: Teilnehmende raten Bedeutung einer rohen Kennzahl (z.B. Spalte "score", Werte 0–100) ohne Kontext, dann Auflösung mit Metadaten/Semantik
- Kurzer Blick in einen Datenkatalog (z.B. Snowflake Horizon/Tagging) — wie ein Feld von "roh" zu "dokumentiert" wird

*Kurzpause (~10 Min)*

#### 2. Moderne Datenplattform in Aktion (~75 Min · Demo → Hands-on)
- Mit natürlicher Sprache (Cortex Code) Data-Engineering-Pipelines entwickeln
- Daten mit Business-Semantik anreichern (die Kontextschicht aus Segment 1 wird konkret)
- Aufbau eines Business-Intelligence-Agenten
- **Hands-on:** Teilnehmende erstellen eigene Datenpipeline + semantisches Modell + Agent

**Demo-Ideen:**
- Live-Demo Cortex Code: Prompt in natürlicher Sprache, z.B. *"Verbinde die Tabellen Orders und Customers und berechne den monatlichen Umsatz pro Land"* — generierte Pipeline live zeigen
- Semantik-Demo: Business-Begriff "Umsatz" als semantische Definition hinterlegen, danach beantwortet ein BI-Agent *"Wie hoch war unser Umsatz letzten Monat?"* in natürlicher Sprache
- Hands-on mit Beispiel-Datensatz (z.B. Retail-Sample: Orders, Customers, Products): Teilnehmende bauen in Kleingruppen ihre eigene Mini-Pipeline + semantisches Modell für einen Begriff ihrer Wahl (z.B. "aktiver Kunde")

*Kurzpause (~10 Min)*

#### 3. Von AI-ready Data zum KI-Agenten (~75 Min · Demo → Hands-on)
- Mit Agenten in natürlicher Sprache Business Insights generieren
- Workflows automatisieren
- Ausblick: das daten- und KI-getriebene Unternehmen
- **Hands-on:** Teilnehmende bauen ihren eigenen Agenten auf der erarbeiteten Datenplattform und automatisieren einen Prozess

**Demo-Ideen:**
- Live-Demo: Agent beantwortet *"Was waren unsere Top-5-Produkte letztes Quartal?"* und löst danach automatisch eine Folgeaktion aus (z.B. Report-Entwurf generieren)
- Anomalie-Beispiel: Agent entdeckt selbstständig eine Auffälligkeit (z.B. "Umsatz in Region X ist 40% unter Vormonat") und schlägt proaktiv nächste Schritte vor
- Hands-on: Teilnehmende erweitern ihren Segment-2-Agenten um einen automatisierten Schritt (z.B. Schwellenwert-Benachrichtigung)

#### 4. Q&A & Abschluss (~30 Min)
- Offene Fragen, Transfer in die eigene Organisation
- Zusammenfassung der Kernbotschaften
- Schlusswort — z.B. mit dem Drucker-Zitat: *"The best way to predict the future is to create it."*
- **Demo-Idee:** kurzes "Show & Tell" — 2–3 Teilnehmende zeigen ihren eigenen Agenten aus Segment 3, verbindet sich mit dem Eingangs-Poll ("reif für KI?")

### Didaktische Logik
Theorie/Governance zuerst (inkl. Kontext-Konzept), dann Praxis in zwei aufeinander aufbauenden Demo→Hands-on-Blöcken (Plattform bauen → Agent nutzen), abgeschlossen mit Reflexion/Transfer.
