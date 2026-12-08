-- =====================================================================
-- ACME GmbH · HWZ-Seminar «AI Data Readiness» · Blick unter die Haube
-- =====================================================================
-- Was macht ein ai-ready-Skill eigentlich? Genau das hier: einfache SQL-
-- Abfragen, die einen Wert zwischen 0 und 1 berechnen und mit einer Schwelle
-- aus dem Snowflake-Labs-Framework vergleichen (Profil agents = Tabellen).
-- 1 = perfekt, bestanden wenn WERT >= SCHWELLE.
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
-- 1 · Current
-- ---------------------------------------------------------------------
-- data_freshness: wie viele Tage liegt die letzte Bestellung hinter dem Stichtag? (SLA 1 Tag)
SELECT 'data_freshness' AS REQUIREMENT, 'RAW_ORDERS' AS OBJEKT,
  DATEDIFF(day, MAX(COALESCE(TRY_TO_DATE(DT, 'YYYY-MM-DD'), TRY_TO_DATE(DT, 'DD.MM.YYYY'), TRY_TO_DATE(DT, 'MM/DD/YYYY'))),
           (SELECT AS_OF_DATE FROM ACME_CONFIG)) AS TAGE_IM_RUECKSTAND,
  1 AS SLA_TAGE
FROM RAW_ORDERS;

-- Dasselbe im Staging: die Pipeline (Stream + Task) läuft, transportiert aber nur den alten Bestand
SELECT 'data_freshness' AS REQUIREMENT, 'STG_ORDERS' AS OBJEKT,
  DATEDIFF(day, MAX(ORDER_DATE), (SELECT AS_OF_DATE FROM ACME_CONFIG)) AS TAGE_IM_RUECKSTAND,
  1 AS SLA_TAGE
FROM STG_ORDERS;

-- Und so steht die Pipeline da: letzter Lauf je Task
SELECT NAME AS TASK, STATE AS ZUSTAND, COMPLETED_TIME AS ENDE
FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.TASK_HISTORY())
WHERE DATABASE_NAME = 'ACME_AI_READY' AND STATE <> 'SCHEDULED'
QUALIFY ROW_NUMBER() OVER (PARTITION BY NAME ORDER BY SCHEDULED_TIME DESC) = 1;

-- ---------------------------------------------------------------------
-- 2 · Compliant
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
-- 3 · Ausblick: Clean (prüft der Gesamt-Skill vor der Mittagspause)
-- ---------------------------------------------------------------------
-- uniqueness: Anteil eindeutiger Bestellnummern (Schwelle 0.99)
SELECT 'uniqueness' AS REQUIREMENT, 'RAW_ORDERS' AS OBJEKT,
  COUNT(DISTINCT ORDER_ID) / NULLIF(COUNT(*), 0) AS WERT, 0.99 AS SCHWELLE,
  COUNT(*) - COUNT(DISTINCT ORDER_ID) AS BEFUNDE
FROM RAW_ORDERS;

-- Dasselbe im Staging: der Lade-Task übernimmt die Duplikate unverändert
SELECT 'uniqueness' AS REQUIREMENT, 'STG_ORDERS' AS OBJEKT,
  COUNT(DISTINCT ORDER_ID) / NULLIF(COUNT(*), 0) AS WERT, 0.99 AS SCHWELLE,
  COUNT(*) - COUNT(DISTINCT ORDER_ID) AS BEFUNDE
FROM STG_ORDERS;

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
-- 4 · Und so legt der Skill seine Ergebnisse ab
-- ---------------------------------------------------------------------
SELECT RUN_ID, C, REQUIREMENT, OBJEKT, BEFUNDE, PASSED, FIX_TYPE, DETAIL
FROM AI_READY_RESULTS WHERE PHASE = 'vorher'
ORDER BY CHECKED_AT DESC, C;
