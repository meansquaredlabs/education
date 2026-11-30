-- =====================================================================
-- ACME GmbH · HWZ-Seminar «AI Data Readiness» · Blick unter die Haube
-- =====================================================================
-- Was macht ein ai-ready-Skill eigentlich? Genau das hier: einfache SQL-
-- Abfragen, die einen Wert zwischen 0 und 1 berechnen und mit einer Schwelle
-- aus dem Snowflake-Labs-Framework vergleichen (Profil agents = Tabellen,
-- Profil rag = Texte). 1 = perfekt, bestanden wenn WERT >= SCHWELLE.
--
-- Ausführen: in Snowsight ein neues SQL-Worksheet öffnen, einfügen und
-- Block für Block ausführen (Cursor in den Block, Ctrl/Cmd + Enter).
-- Nur lesen – nichts wird verändert, nichts wird in AI_READY_RESULTS geschrieben.
-- Quelle der Prüfungen: https://github.com/Snowflake-Labs/ai-ready-data
-- =====================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE ACME_LAB_WH;
USE SCHEMA ACME_AI_READY.LAB;

-- ---------------------------------------------------------------------
-- 1 · Current – strukturiert und unstrukturiert
-- ---------------------------------------------------------------------
-- data_freshness strukturiert: wie viele Tage liegt die letzte Bestellung hinter dem Stichtag? (SLA 1 Tag)
SELECT 'data_freshness' AS REQUIREMENT, 'RAW_ORDERS' AS OBJEKT,
  DATEDIFF(day, MAX(COALESCE(TRY_TO_DATE(DT, 'YYYY-MM-DD'), TRY_TO_DATE(DT, 'DD.MM.YYYY'), TRY_TO_DATE(DT, 'MM/DD/YYYY'))),
           (SELECT AS_OF_DATE FROM ACME_CONFIG)) AS TAGE_IM_RUECKSTAND,
  1 AS SLA_TAGE
FROM RAW_ORDERS;

-- version_currency unstrukturiert: wie viele Fassungen der Richtlinie stecken in den Chunks? (soll: 1)
SELECT 'version_currency' AS REQUIREMENT, 'RAW_CHUNKS' AS OBJEKT,
  COUNT(DISTINCT REGEXP_SUBSTR(CHUNK_TEXT, 'Gültig ab [0-9.]+')) AS FASSUNGEN,
  COUNT(DISTINCT REGEXP_SUBSTR(CHUNK_TEXT, 'Gültig ab [0-9.]+')) - 1 AS BEFUNDE
FROM RAW_CHUNKS;

-- ---------------------------------------------------------------------
-- 2 · Compliant – strukturiert
-- ---------------------------------------------------------------------
-- column_masking: sind EMAIL und PHONE durch eine Masking Policy geschützt? (Schwelle 1.0)
SELECT 'column_masking' AS REQUIREMENT, 'RAW_CUSTOMERS' AS OBJEKT,
  COUNT(*) / 2 AS WERT, 1.0 AS SCHWELLE, 2 - COUNT(*) AS BEFUNDE
FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.POLICY_REFERENCES(
  REF_ENTITY_NAME => 'ACME_AI_READY.LAB.RAW_CUSTOMERS', REF_ENTITY_DOMAIN => 'table'))
WHERE POLICY_KIND = 'MASKING_POLICY' AND REF_COLUMN_NAME IN ('EMAIL', 'PHONE');

-- classification: welche Spalten tragen einen Governance-Tag? (vorher: keine)
SELECT OBJECT_NAME, COLUMN_NAME, TAG_NAME, TAG_VALUE
FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('ACME_AI_READY.LAB.RAW_CUSTOMERS', 'table'));

-- ---------------------------------------------------------------------
-- 3 · Compliant – unstrukturiert
-- ---------------------------------------------------------------------
-- pii_in_text: Anteil Bewertungen ohne E-Mail/Telefon im Freitext (entscheidend vor dem Suchindex)
SELECT 'pii_in_text' AS REQUIREMENT, 'RAW_REVIEWS.TXT' AS OBJEKT,
  1 - COUNT_IF(REGEXP_LIKE(TXT, '.*([A-Za-z0-9._-]+@[A-Za-z0-9.-]+|0[0-9]{2} [0-9]{3} [0-9]{2}).*')) / NULLIF(COUNT(*), 0) AS WERT,
  1.0 AS SCHWELLE,
  COUNT_IF(REGEXP_LIKE(TXT, '.*([A-Za-z0-9._-]+@[A-Za-z0-9.-]+|0[0-9]{2} [0-9]{3} [0-9]{2}).*')) AS BEFUNDE
FROM RAW_REVIEWS;

-- ---------------------------------------------------------------------
-- 4 · Ausblick: Clean – strukturiert (Profil agents, läuft in der Pause im Gesamt-Skill)
-- ---------------------------------------------------------------------
-- uniqueness: Anteil eindeutiger Bestellnummern (Schwelle 0.99)
SELECT 'uniqueness' AS REQUIREMENT, 'RAW_ORDERS' AS OBJEKT,
  COUNT(DISTINCT ORDER_ID) / NULLIF(COUNT(*), 0) AS WERT, 0.99 AS SCHWELLE,
  COUNT(*) - COUNT(DISTINCT ORDER_ID) AS BEFUNDE
FROM RAW_ORDERS;

-- data_completeness: Anteil Bestellungen mit Betrag (Schwelle 0.99)
SELECT 'data_completeness' AS REQUIREMENT, 'RAW_ORDERS.AMT' AS OBJEKT,
  1 - COUNT_IF(AMT IS NULL OR TRIM(AMT) = '') / NULLIF(COUNT(*), 0) AS WERT, 0.99 AS SCHWELLE,
  COUNT_IF(AMT IS NULL OR TRIM(AMT) = '') AS BEFUNDE
FROM RAW_ORDERS;

-- value_range_validity: Anteil Bestellungen mit positiver Menge (Schwelle 0.999)
SELECT 'value_range_validity' AS REQUIREMENT, 'RAW_ORDERS.QTY' AS OBJEKT,
  COUNT_IF(QTY > 0) / NULLIF(COUNT(*), 0) AS WERT, 0.999 AS SCHWELLE,
  COUNT_IF(QTY <= 0) AS BEFUNDE
FROM RAW_ORDERS;

-- categorical_validity: Anteil Regionen aus der Werteliste (Schwelle 0.999)
SELECT 'categorical_validity' AS REQUIREMENT, 'RAW_CUSTOMERS.REGION' AS OBJEKT,
  COUNT_IF(REGION IN ('Nord', 'Süd', 'Ost', 'West')) / NULLIF(COUNT(*), 0) AS WERT, 0.999 AS SCHWELLE,
  COUNT_IF(REGION NOT IN ('Nord', 'Süd', 'Ost', 'West')) AS BEFUNDE
FROM RAW_CUSTOMERS;

-- Drill-down: welche Schreibweisen gibt es?
SELECT REGION, COUNT(*) AS KUNDEN FROM RAW_CUSTOMERS GROUP BY REGION ORDER BY REGION;

-- ---------------------------------------------------------------------
-- 5 · Ausblick: Clean – unstrukturiert (Profil rag)
-- ---------------------------------------------------------------------
-- uniqueness: Anteil eindeutiger, nicht leerer Texte (Schwelle 0.99)
SELECT 'uniqueness' AS REQUIREMENT, 'RAW_REVIEWS.TXT' AS OBJEKT,
  COUNT(DISTINCT IFF(TRIM(TXT) <> '', HASH(CUST_NO, PROD_ID, TXT), NULL)) / NULLIF(COUNT(*), 0) AS WERT, 0.99 AS SCHWELLE,
  COUNT(*) - COUNT(DISTINCT IFF(TRIM(TXT) <> '', HASH(CUST_NO, PROD_ID, TXT), NULL)) AS BEFUNDE
FROM RAW_REVIEWS;

-- label_consistency: 5 Sterne, aber negativer Text (hier per Stichwort;
-- der Skill nutzt dafür AI_SENTIMENT auf einer Stichprobe)
SELECT 'label_consistency' AS REQUIREMENT, 'RAW_REVIEWS' AS OBJEKT,
  COUNT_IF(STARS = 5 AND REGEXP_LIKE(LOWER(TXT), '.*(defekt|kaputt|enttäusch|katastrophe|schlecht|risse|verspätet).*')) AS BEFUNDE
FROM RAW_REVIEWS;

-- ---------------------------------------------------------------------
-- 6 · Und so legt der Skill seine Ergebnisse ab
-- ---------------------------------------------------------------------
SELECT RUN_ID, C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, PASSED, FIX_TYPE, DETAIL
FROM AI_READY_RESULTS WHERE PHASE = 'vorher'
ORDER BY CHECKED_AT DESC, C, DATENART;
