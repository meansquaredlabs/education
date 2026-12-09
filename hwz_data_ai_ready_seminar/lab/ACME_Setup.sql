-- =====================================================================
-- ACME GmbH · HWZ-Seminar «AI Data Readiness» · Setup pro Trial-Account
-- =====================================================================
-- Ausführen (Schritt für Schritt im README.md):
--   Dieses Skript in eine SQL-Datei im Workspace kopieren, Rolle ACCOUNTADMIN,
--   «Run All». Dauer ca. 2 Minuten (wartet auf den ersten Lauf der Pipeline). Die letzte Zeile muss melden:
--   «OK – ACME_AI_READY.LAB ist bereit für Lab 1».
--   Erneutes «Run All» setzt alles zurück.
--
-- Was entsteht (alles in ACME_AI_READY.LAB, Warehouse ACME_LAB_WH XS):
--   Rohdaten: RAW_ORDERS, RAW_ORDERS_DELTA, RAW_CUSTOMERS, RAW_PRODUCTS, CUSTOMER_ID_MAP
--   -> alles bereit für die 6-C-Prüfung, jedes C findet Mängel
--   Engineering-Schicht: STG_ORDERS, STG_CUSTOMERS, STG_SALES_DAILY, geladen von
--   Stream STR_RAW_ORDERS und Task-Graph TSK_LOAD_STG_ORDERS -> TSK_LOAD_STG_CUSTOMERS -> TSK_AGG_DAILY
--   (Lineage in Snowsight; Task-Lineage erscheint mit bis zu ca. 3 Std. Verzögerung -> Setup am Vorabend)
--   AI_READY_RESULTS (leer, hier schreiben die Skills hinein), ACME_EVAL_SET (Lab 3)
--   Prozedur ACME_STATUS() meldet, ob das Lab bereit ist
--   Prozedur ACME_CHECKPOINT('PHASE_1'..'PHASE_4' | 'VOR_LAB3') für alle, die aufholen müssen
-- =====================================================================

USE ROLE ACCOUNTADMIN;
ALTER ACCOUNT SET CORTEX_ENABLED_CROSS_REGION = 'ANY_REGION';

CREATE WAREHOUSE IF NOT EXISTS ACME_LAB_WH
  WAREHOUSE_SIZE = XSMALL AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE;
USE WAREHOUSE ACME_LAB_WH;

-- Zurücksetzen: Lab-Datenbank jedes Mal neu anlegen
CREATE OR REPLACE DATABASE ACME_AI_READY COMMENT = 'HWZ-Seminar AI Data Readiness – Lab ACME GmbH';
CREATE SCHEMA ACME_AI_READY.LAB;
DROP SCHEMA IF EXISTS ACME_AI_READY.PUBLIC;
USE SCHEMA ACME_AI_READY.LAB;

-- Rollen: ACME_ANALYST sieht maskierte Daten, ACME_PII sieht Klartext
CREATE ROLE IF NOT EXISTS ACME_ANALYST;
CREATE ROLE IF NOT EXISTS ACME_PII;
GRANT ROLE ACME_ANALYST TO ROLE ACCOUNTADMIN;
GRANT ROLE ACME_PII TO ROLE ACCOUNTADMIN;
GRANT USAGE ON WAREHOUSE ACME_LAB_WH TO ROLE ACME_ANALYST;
GRANT USAGE ON DATABASE ACME_AI_READY TO ROLE ACME_ANALYST;
GRANT USAGE ON SCHEMA ACME_AI_READY.LAB TO ROLE ACME_ANALYST;
GRANT SELECT ON FUTURE VIEWS IN SCHEMA ACME_AI_READY.LAB TO ROLE ACME_ANALYST;
GRANT SELECT ON FUTURE SEMANTIC VIEWS IN SCHEMA ACME_AI_READY.LAB TO ROLE ACME_ANALYST;
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE ACME_ANALYST;

-- Stichtag: alle Daten und Fragen beziehen sich darauf
CREATE TABLE ACME_CONFIG AS SELECT CURRENT_DATE() AS AS_OF_DATE;
SET AS_OF = (SELECT AS_OF_DATE FROM ACME_CONFIG);

-- ---------------------------------------------------------------------
-- Produkte (20) – P07 «ACME Turbo X» ist das Sorgenkind
-- ---------------------------------------------------------------------
CREATE TABLE RAW_PRODUCTS (PROD_ID VARCHAR, PROD_NAME VARCHAR, CAT VARCHAR, LIST_PRICE NUMBER(10,2));
INSERT INTO RAW_PRODUCTS VALUES
 ('P01','ACME Bohrmaschine Pro','Werkzeug',189.00),('P02','ACME Schlagschrauber S2','Werkzeug',229.00),
 ('P03','ACME Winkelschleifer W1','Werkzeug',139.00),('P04','ACME Stichsäge Flex','Werkzeug',119.00),
 ('P05','ACME Kreissäge K5','Werkzeug',279.00),('P06','ACME Akku 18V 4Ah','Zubehör',89.00),
 ('P07','ACME Turbo X','Werkzeug',249.00),('P08','ACME Ladegerät Duo','Zubehör',59.00),
 ('P09','ACME Werkzeugkoffer XL','Zubehör',79.00),('P10','ACME Laser-Distanzmesser','Messtechnik',99.00),
 ('P11','ACME Kreuzlinienlaser','Messtechnik',169.00),('P12','ACME Feuchtemesser','Messtechnik',49.00),
 ('P13','ACME Arbeitsleuchte LED','Zubehör',39.00),('P14','ACME Nass-Trockensauger','Reinigung',199.00),
 ('P15','ACME Hochdruckreiniger H3','Reinigung',249.00),('P16','ACME Exzenterschleifer','Werkzeug',129.00),
 ('P17','ACME Bohrer-Set 50tlg','Zubehör',29.00),('P18','ACME Schutzbrille','Arbeitsschutz',15.00),
 ('P19','ACME Gehörschutz','Arbeitsschutz',25.00),('P20','ACME Arbeitshandschuhe','Arbeitsschutz',12.00);

-- ---------------------------------------------------------------------
-- Kunden (200) – Nr. 17 = Müller Bau AG (B2B, Region Ost)
-- Mängel: uneinheitliche Regionsnamen, E-Mail/Telefon im Klartext
-- ---------------------------------------------------------------------
CREATE TABLE RAW_CUSTOMERS AS
WITH g AS (SELECT SEQ4() + 1 AS N FROM TABLE(GENERATOR(ROWCOUNT => 200))),
b AS (
  SELECT N, IFF(N <= 60, 'B2B', 'B2C') AS SEGMENT, IFF(N = 17, 2, MOD(N, 4)) AS REG_IDX,
    ARRAY_CONSTRUCT('Keller','Huber','Meier','Schmid','Weber','Frei','Graf','Brunner','Baumann','Gerber',
                    'Moser','Steiner','Wyss','Fischer','Zimmermann','Roth','Suter','Kunz','Bühler','Hofmann') AS LN,
    ARRAY_CONSTRUCT('Anna','Marco','Laura','Daniel','Sara','Lukas','Nina','Simon','Lea','Jonas',
                    'Mia','David','Elena','Reto','Sandra','Urs','Petra','Beat','Carla','Fabio') AS FN,
    ARRAY_CONSTRUCT('Bau','Holzbau','Elektro','Sanitär','Gartenbau','Malerei','Metallbau','Haustechnik') AS BR
  FROM g)
-- Namen eindeutig: B2B Branche für Nr. 1–20 um eins verschoben, B2C Nachname pro 20er-Block verschoben
SELECT N AS CUST_NO,
  CASE WHEN N = 17 THEN 'Müller Bau AG'
       WHEN SEGMENT = 'B2B' THEN GET(LN, MOD(N, 20))::STRING || ' ' || GET(BR, MOD(N + IFF(N <= 20, 1, 0), 8))::STRING || IFF(MOD(N,3)=0,' GmbH',' AG')
       ELSE GET(FN, MOD(N * 7, 20))::STRING || ' ' || GET(LN, MOD(N * 3 + FLOOR(N / 20), 20))::STRING END AS NAME,
  CASE REG_IDX WHEN 0 THEN IFF(MOD(N, 9) = 0, 'nord', 'Nord') WHEN 1 THEN IFF(MOD(N, 9) = 0, 'Sued', 'Süd')
    WHEN 2 THEN IFF(MOD(N, 5) = 0, 'Osten', 'Ost') ELSE IFF(MOD(N, 9) = 0, 'WEST ', 'West') END AS REGION,
  SEGMENT AS SEG,
  LOWER(REPLACE(REPLACE(REPLACE(CASE WHEN N = 17 THEN 'info.muellerbau' ELSE GET(FN, MOD(N * 7, 20))::STRING || '.' || GET(LN, MOD(N * 3 + FLOOR(N / 20), 20))::STRING END,'ü','ue'),'ä','ae'),' ','')) || '@example.ch' AS EMAIL,
  '+41 79 ' || LPAD(MOD(ABS(HASH(N, 'tel')), 900) + 100, 3, '0') || ' ' || LPAD(MOD(ABS(HASH(N, 'tel2')), 9000) + 1000, 4, '0') AS PHONE
FROM b;
GRANT SELECT ON TABLE ACME_AI_READY.LAB.RAW_CUSTOMERS TO ROLE ACME_ANALYST;

-- ---------------------------------------------------------------------
-- Bestellungen: zuerst die «Wahrheit» (GT_ORDERS), dann Rohdaten mit Mängeln
-- Story: Turbo X verliert in Ost seit 90 Tagen ~30 % Umsatz und hat viele Retouren,
--        B2C hat Spitze im Nov/Dez, Müller Bau ist Top-Kunde.
-- ---------------------------------------------------------------------
CREATE TABLE GT_ORDERS AS
WITH g AS (SELECT SEQ4() + 1 AS N FROM TABLE(GENERATOR(ROWCOUNT => 7000))),
o AS (
  SELECT N, DATEADD(day, -1 - MOD(ABS(HASH(N, 'd')), 540), $AS_OF) AS ORDER_DATE,
    IFF(N <= 70, 17, 1 + MOD(ABS(HASH(N, 'c')), 200)) AS CUSTOMER_ID,
    'P' || LPAD(IFF(MOD(ABS(HASH(N, 'x')), 100) < 12, 7, 1 + MOD(ABS(HASH(N, 'p')), 20)), 2, '0') AS PRODUCT_ID,
    1 + MOD(ABS(HASH(N, 'q')), 4) AS Q, MOD(ABS(HASH(N, 's')), 100) AS S
  FROM g)
SELECT 100000 + ROW_NUMBER() OVER (ORDER BY o.N) AS ORDER_ID, o.ORDER_DATE, o.CUSTOMER_ID, o.PRODUCT_ID,
  o.Q * IFF(c.SEG = 'B2B', 3, 1) AS QUANTITY,
  o.Q * IFF(c.SEG = 'B2B', 3, 1) * p.LIST_PRICE AS AMOUNT_CHF,
  CASE WHEN o.PRODUCT_ID = 'P07' AND o.ORDER_DATE > DATEADD(day, -90, $AS_OF) THEN MOD(ABS(HASH(o.N,'r')),100) < 25
       ELSE MOD(ABS(HASH(o.N,'r')),100) < 3 END AS IS_RETURNED
FROM o JOIN RAW_CUSTOMERS c ON c.CUST_NO = o.CUSTOMER_ID JOIN RAW_PRODUCTS p ON p.PROD_ID = o.PRODUCT_ID
WHERE NOT (c.SEG = 'B2C' AND MONTH(o.ORDER_DATE) NOT IN (11, 12) AND o.S < 45)
  AND NOT (o.PRODUCT_ID = 'P07' AND c.REGION ILIKE 'ost%' AND o.ORDER_DATE > DATEADD(day, -90, $AS_OF) AND o.S < 40);

-- Rohdaten = Wahrheit + Mängel. Bis 40 Tage vor Stichtag in RAW_ORDERS,
-- die letzten 40 Tage in RAW_ORDERS_DELTA («verspätete Lieferung», Fix für Current)
CREATE TABLE RAW_ORDERS AS
WITH base AS (
  SELECT g.*, ROW_NUMBER() OVER (PARTITION BY (CUSTOMER_ID = 17) ORDER BY ORDER_ID) AS RN_M
  FROM GT_ORDERS g WHERE ORDER_DATE <= DATEADD(day, -40, $AS_OF))
SELECT ORDER_ID, IFF(CUSTOMER_ID = 17 AND RN_M <= 30, 9017, CUSTOMER_ID) AS CUST_NO, PRODUCT_ID AS PROD_ID, QUANTITY AS QTY,
  CASE MOD(ORDER_ID, 3) WHEN 0 THEN 'CHF ' || TRIM(TO_CHAR(AMOUNT_CHF, '999990.00')) WHEN 1 THEN TRIM(TO_CHAR(AMOUNT_CHF, '999990.00'))
       ELSE REPLACE(TRIM(TO_CHAR(AMOUNT_CHF, '999990.00')), '.', ',') END AS AMT,
  CASE MOD(ORDER_ID, 3) WHEN 0 THEN TO_CHAR(ORDER_DATE, 'YYYY-MM-DD') WHEN 1 THEN TO_CHAR(ORDER_DATE, 'DD.MM.YYYY')
       ELSE TO_CHAR(ORDER_DATE, 'MM/DD/YYYY') END AS DT,
  IS_RETURNED AS RET
FROM base;
-- 25 Duplikate (Konkurrenten von Müller Bau, grosse Bestellungen): fest 12 bei Kunde 40, 13 bei Kunde 55,
-- damit beide in jedem Account vor der Müller Bau AG liegen (Rang 3 in den Rohdaten)
INSERT INTO RAW_ORDERS SELECT ORDER_ID, CUST_NO, PROD_ID, QTY, AMT, DT, RET FROM RAW_ORDERS WHERE CUST_NO IN (55, 40)
  QUALIFY ROW_NUMBER() OVER (PARTITION BY CUST_NO
    ORDER BY TRY_TO_NUMBER(REPLACE(REPLACE(AMT,'CHF ',''),',','.'),12,2) DESC, ORDER_ID) <= IFF(CUST_NO = 40, 12, 13);
-- 40 Zeilen ohne Betrag, 15 mit negativer Menge
INSERT INTO RAW_ORDERS SELECT 900000 + SEQ4(), 1 + MOD(SEQ4() * 13, 200), 'P' || LPAD(1 + MOD(SEQ4(), 20), 2, '0'), 1, NULL,
  TO_CHAR(DATEADD(day, -100 - SEQ4(), $AS_OF), 'YYYY-MM-DD'), FALSE FROM TABLE(GENERATOR(ROWCOUNT => 40));
INSERT INTO RAW_ORDERS SELECT 950000 + SEQ4(), 1 + MOD(SEQ4() * 7, 200), 'P' || LPAD(1 + MOD(SEQ4() * 3, 20), 2, '0'), -2, '-120.00',
  TO_CHAR(DATEADD(day, -200 - SEQ4(), $AS_OF), 'DD.MM.YYYY'), FALSE FROM TABLE(GENERATOR(ROWCOUNT => 15));

CREATE TABLE RAW_ORDERS_DELTA AS
SELECT ORDER_ID, CUSTOMER_ID AS CUST_NO, PRODUCT_ID AS PROD_ID, QUANTITY AS QTY, TRIM(TO_CHAR(AMOUNT_CHF, '999990.00')) AS AMT,
  TO_CHAR(ORDER_DATE, 'YYYY-MM-DD') AS DT, IS_RETURNED AS RET
FROM GT_ORDERS WHERE ORDER_DATE > DATEADD(day, -40, $AS_OF);

-- Alte Kundennummern -> neue (Fix für Correlated)
CREATE TABLE CUSTOMER_ID_MAP (OLD_CUST_NO NUMBER, NEW_CUST_NO NUMBER, COMMENT VARCHAR);
INSERT INTO CUSTOMER_ID_MAP VALUES (9017, 17, 'Müller Bau AG: Kundennummer aus Altsystem (Migration 2025)');

-- ---------------------------------------------------------------------
-- Ergebnistabelle der 6-C-Prüfungen (Skills schreiben hier hinein)
-- ---------------------------------------------------------------------
CREATE TABLE AI_READY_RESULTS (
  RUN_ID VARCHAR, PHASE VARCHAR, C VARCHAR, DATENART VARCHAR, REQUIREMENT VARCHAR, OBJEKT VARCHAR,
  VALUE FLOAT, THRESHOLD FLOAT, PASSED BOOLEAN, BEFUNDE NUMBER, DETAIL VARCHAR, FIX_TYPE VARCHAR,
  CHECKED_AT TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP())
  COMMENT = 'Ergebnisse der 6-C-Prüfungen (Lab 1 vorher, Lab 2 nachher), geschrieben von den ai-ready-* Skills';

-- ---------------------------------------------------------------------
-- Evaluationsfragen für Lab 3 (Erwartungen aus der Wahrheit berechnet)
-- ---------------------------------------------------------------------
SET D1 = TO_CHAR(DATEADD(day, -90, $AS_OF), 'DD.MM.YYYY');
SET D0 = TO_CHAR(DATEADD(day, -1, $AS_OF), 'DD.MM.YYYY');
SET TX_CHANGE = (SELECT ROUND(100 * (SUM(IFF(g.ORDER_DATE > DATEADD(day,-90,$AS_OF), AMOUNT_CHF, 0)) / NULLIF(SUM(IFF(g.ORDER_DATE BETWEEN DATEADD(day,-180,$AS_OF) AND DATEADD(day,-91,$AS_OF), AMOUNT_CHF, 0)), 0) - 1))
  FROM GT_ORDERS g JOIN RAW_CUSTOMERS c ON c.CUST_NO = g.CUSTOMER_ID WHERE g.PRODUCT_ID = 'P07' AND c.REGION ILIKE 'ost%');
SET TOP_REV = (SELECT ROUND(SUM(AMOUNT_CHF)) FROM GT_ORDERS WHERE CUSTOMER_ID = 17);
SET TX_RET = (SELECT ROUND(100 * AVG(IFF(IS_RETURNED, 1, 0))) FROM GT_ORDERS WHERE PRODUCT_ID = 'P07' AND ORDER_DATE > DATEADD(day, -90, $AS_OF));
SET TOP_CAT = (SELECT p.CAT FROM GT_ORDERS g JOIN RAW_PRODUCTS p ON p.PROD_ID = g.PRODUCT_ID GROUP BY p.CAT ORDER BY SUM(g.AMOUNT_CHF) DESC LIMIT 1);
SET TOP_CAT_SHARE = (SELECT ROUND(100 * MAX(U) / SUM(U)) FROM (SELECT SUM(g.AMOUNT_CHF) AS U FROM GT_ORDERS g JOIN RAW_PRODUCTS p ON p.PROD_ID = g.PRODUCT_ID GROUP BY p.CAT));
SET MB_ORDERS = (SELECT COUNT(*) FROM GT_ORDERS WHERE CUSTOMER_ID = 17);

CREATE TABLE ACME_EVAL_SET (EVAL_ID NUMBER, KATEGORIE VARCHAR, INPUT_QUERY VARCHAR, GROUND_TRUTH VARIANT);
INSERT INTO ACME_EVAL_SET SELECT 1, 'Trend', 'Wie hat sich der Umsatz des ACME Turbo X in der Region Ost zwischen ' || $D1 || ' und ' || $D0 || ' im Vergleich zu den 90 Tagen davor verändert?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Der Umsatz des ACME Turbo X in der Region Ost ist um rund ' || ABS($TX_CHANGE) || ' % gesunken (Toleranz ±5 Prozentpunkte). Die Antwort muss einen Rückgang nennen.',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 2, 'Rangliste', 'Welcher Kunde hat insgesamt den höchsten Umsatz gebracht?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Müller Bau AG ist der umsatzstärkste Kunde mit rund CHF ' || $TOP_REV || ' (Toleranz ±2 %).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 3, 'Saison', 'In welchen Monaten kaufen Privatkunden am meisten ein?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Bei Privatkunden (B2C) liegt der Umsatz im November und Dezember deutlich am höchsten.',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 4, 'Anteil', 'Welche Produktkategorie bringt den meisten Umsatz, und wie gross ist ihr Anteil?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Die Kategorie ' || $TOP_CAT || ' bringt den meisten Umsatz, rund ' || $TOP_CAT_SHARE || ' % des Gesamtumsatzes (Toleranz ±3 Prozentpunkte).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 5, 'Synonym', 'Wie viele Aufträge hat die Firma Müller Bau AG insgesamt erteilt?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Die Müller Bau AG hat ' || $MB_ORDERS || ' Bestellungen erteilt (Toleranz ±1).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 6, 'Kennzahl fehlt (scheitert bewusst)', 'Wie hoch war die Retourenquote des ACME Turbo X zwischen ' || $D1 || ' und ' || $D0 || '?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Die Retourenquote des ACME Turbo X lag bei rund ' || $TX_RET || ' % (Toleranz ±3 Prozentpunkte).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);

-- Die «Wahrheit» braucht es nur zum Erzeugen. Weg damit, sonst rechnen Skills
-- und Agent mit sauberen Daten statt mit den Rohdaten. Übrig bleiben zwei Sollwerte
-- für die Kontrolle der Pipeline.
CREATE TABLE ACME_SOLL COMMENT = 'Sollwerte für die Kontrolle der Gold-Tabelle (Anzahl Bestellungen, Umsatz)' AS
SELECT COUNT(*) AS ANZAHL_BESTELLUNGEN, SUM(AMOUNT_CHF) AS UMSATZ_CHF FROM GT_ORDERS;
DROP TABLE GT_ORDERS;

-- =====================================================================
-- Engineering-Schicht: bestehende Pipeline aus Stream und Tasks (Lineage)
--   RAW_ORDERS -> Stream STR_RAW_ORDERS -> Task TSK_LOAD_STG_ORDERS -> STG_ORDERS
--   RAW_CUSTOMERS -> Task TSK_LOAD_STG_CUSTOMERS -> STG_CUSTOMERS
--   STG_ORDERS + STG_CUSTOMERS -> Task TSK_AGG_DAILY -> STG_SALES_DAILY
-- Bewusst nur halb fertig: Datum und Betrag sind typisiert (Consumable),
-- aber Duplikate, fehlende Beträge, negative Mengen, Altnummern, Regionsnamen,
-- Personendaten und die letzten 40 Tage sind noch wie in den Rohdaten.
-- =====================================================================
CREATE TABLE STG_ORDERS (
  ORDER_ID NUMBER, CUST_NO NUMBER, PROD_ID VARCHAR, QTY NUMBER,
  ORDER_DATE DATE, AMOUNT_CHF NUMBER(12,2), IS_RETURNED BOOLEAN,
  LOADED_AT TIMESTAMP_LTZ)
  COMMENT = 'Staging: Bestellungen typisiert (Datum, Betrag), geladen per Stream und Task';
CREATE TABLE STG_CUSTOMERS (
  CUST_NO NUMBER, NAME VARCHAR, REGION VARCHAR, SEG VARCHAR, EMAIL VARCHAR, PHONE VARCHAR,
  LOADED_AT TIMESTAMP_LTZ)
  COMMENT = 'Staging: Kundenstamm, täglich vollständig neu geladen';
CREATE TABLE STG_SALES_DAILY (
  ORDER_DATE DATE, PROD_ID VARCHAR, REGION VARCHAR, ORDERS NUMBER, AMOUNT_CHF NUMBER(14,2),
  LOADED_AT TIMESTAMP_LTZ)
  COMMENT = 'Staging: Tagesumsatz pro Produkt und Region (aus STG_ORDERS und STG_CUSTOMERS)';
GRANT SELECT ON TABLE STG_ORDERS TO ROLE ACME_ANALYST;
GRANT SELECT ON TABLE STG_CUSTOMERS TO ROLE ACME_ANALYST;
GRANT SELECT ON TABLE STG_SALES_DAILY TO ROLE ACME_ANALYST;

-- Stream mit Anfangsbestand, damit der erste Task-Lauf alle Rohdaten übernimmt
CREATE STREAM STR_RAW_ORDERS ON TABLE RAW_ORDERS SHOW_INITIAL_ROWS = TRUE
  COMMENT = 'Neue Bestellungen in RAW_ORDERS für den Lade-Task';

CREATE TASK TSK_LOAD_STG_ORDERS
  WAREHOUSE = ACME_LAB_WH
  SCHEDULE = '60 MINUTE'
  COMMENT = 'Lädt neue Bestellungen aus dem Stream nach STG_ORDERS (nur wenn Daten da sind)'
  WHEN SYSTEM$STREAM_HAS_DATA('ACME_AI_READY.LAB.STR_RAW_ORDERS')
AS
  INSERT INTO ACME_AI_READY.LAB.STG_ORDERS
  SELECT ORDER_ID, CUST_NO, PROD_ID, QTY,
    COALESCE(TRY_TO_DATE(DT, 'YYYY-MM-DD'), TRY_TO_DATE(DT, 'DD.MM.YYYY'), TRY_TO_DATE(DT, 'MM/DD/YYYY')),
    TRY_TO_NUMBER(REPLACE(REPLACE(AMT, 'CHF ', ''), ',', '.'), 12, 2),
    RET, CURRENT_TIMESTAMP()
  FROM ACME_AI_READY.LAB.STR_RAW_ORDERS
  WHERE METADATA$ACTION = 'INSERT';

CREATE TASK TSK_LOAD_STG_CUSTOMERS
  WAREHOUSE = ACME_LAB_WH
  COMMENT = 'Lädt den Kundenstamm vollständig neu nach STG_CUSTOMERS'
  AFTER TSK_LOAD_STG_ORDERS
AS
  INSERT OVERWRITE INTO ACME_AI_READY.LAB.STG_CUSTOMERS
  SELECT CUST_NO, TRIM(NAME), REGION, SEG, EMAIL, PHONE, CURRENT_TIMESTAMP()
  FROM ACME_AI_READY.LAB.RAW_CUSTOMERS;

CREATE TASK TSK_AGG_DAILY
  WAREHOUSE = ACME_LAB_WH
  COMMENT = 'Berechnet den Tagesumsatz pro Produkt und Region nach STG_SALES_DAILY'
  AFTER TSK_LOAD_STG_CUSTOMERS
AS
  INSERT OVERWRITE INTO ACME_AI_READY.LAB.STG_SALES_DAILY
  SELECT o.ORDER_DATE, o.PROD_ID, c.REGION, COUNT(*), SUM(o.AMOUNT_CHF), CURRENT_TIMESTAMP()
  FROM ACME_AI_READY.LAB.STG_ORDERS o
  LEFT JOIN ACME_AI_READY.LAB.STG_CUSTOMERS c ON c.CUST_NO = o.CUST_NO
  GROUP BY o.ORDER_DATE, o.PROD_ID, c.REGION;

-- Task-Graph einmal ausführen, auf das Ende warten, dann einschalten.
-- Danach prüft der Root-Task stündlich den Stream; ohne neue Daten startet er nicht.
EXECUTE IMMEDIATE $$
DECLARE
  n_done NUMBER DEFAULT 0;
  n_fail NUMBER DEFAULT 0;
  i NUMBER DEFAULT 0;
BEGIN
  ALTER TASK ACME_AI_READY.LAB.TSK_AGG_DAILY RESUME;
  ALTER TASK ACME_AI_READY.LAB.TSK_LOAD_STG_CUSTOMERS RESUME;
  EXECUTE TASK ACME_AI_READY.LAB.TSK_LOAD_STG_ORDERS;
  WHILE (i < 36) DO
    CALL SYSTEM$WAIT(5);
    SELECT COUNT_IF(STATE = 'SUCCEEDED'), COUNT_IF(STATE IN ('FAILED', 'CANCELLED')) INTO :n_done, :n_fail
      FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => 'TSK_AGG_DAILY'));
    IF (n_done > 0 OR n_fail > 0) THEN
      BREAK;
    END IF;
    i := i + 1;
  END WHILE;
  ALTER TASK ACME_AI_READY.LAB.TSK_LOAD_STG_ORDERS RESUME;
  RETURN IFF(n_done > 0, 'Pipeline gelaufen: STG_ORDERS, STG_CUSTOMERS, STG_SALES_DAILY',
                         'WARNUNG – Pipeline nicht fertig, Status mit SHOW TASKS prüfen');
END;
$$;

-- =====================================================================
-- Referenz-Prüfungen und Aufholen: ACME_CHECKPOINT(phase)
--   PHASE_1  Referenz-6-C-Prüfung (vorher) in AI_READY_RESULTS
--   PHASE_2  Verbessern: Beschreibungen, Schlüssel, Tags, Maskierung
--   PHASE_3  Pipeline: Gold-Tabelle GOLD_ORDERS (Dynamic Table)
--   PHASE_4  Semantic View SV_ACME_SALES auf GOLD_ORDERS
--   VOR_LAB3 alles bis und mit PHASE_4
-- =====================================================================
CREATE OR REPLACE PROCEDURE ACME_CHECKS(P_PHASE VARCHAR)
RETURNS VARCHAR LANGUAGE SQL
COMMENT = 'Referenz-6-C-Prüfung: vorher = Rohdaten und Staging (Lab 1), nachher = Datenprodukt GOLD_ORDERS (Lab 2)'
EXECUTE AS CALLER
AS
$$
DECLARE
  run_id VARCHAR DEFAULT 'REFERENZ-' || :P_PHASE || '-' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD-HH24MISS');
  n_masked_raw NUMBER DEFAULT 0;
  n_masked_stg NUMBER DEFAULT 0;
BEGIN
  USE SCHEMA ACME_AI_READY.LAB;
  IF (LOWER(:P_PHASE) = 'nachher') THEN
    INSERT INTO AI_READY_RESULTS (RUN_ID, PHASE, C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, PASSED, DETAIL, FIX_TYPE)
    SELECT :run_id, 'nachher', C, 'strukturiert', REQUIREMENT, 'GOLD_ORDERS', BEFUNDE, BEFUNDE = 0, DETAIL, IFF(BEFUNDE = 0, NULL, 'pipeline') FROM (
     SELECT 'Clean' C, 'uniqueness' REQUIREMENT, (SELECT COUNT(*) - COUNT(DISTINCT ORDER_ID) FROM GOLD_ORDERS) BEFUNDE, 'Doppelte Bestellnummern' DETAIL
     UNION ALL SELECT 'Clean','data_completeness', (SELECT COUNT_IF(AMOUNT_CHF IS NULL) FROM GOLD_ORDERS), 'Bestellungen ohne Betrag'
     UNION ALL SELECT 'Clean','value_range_validity', (SELECT COUNT_IF(QUANTITY <= 0) FROM GOLD_ORDERS), 'Mengen kleiner gleich null'
     UNION ALL SELECT 'Clean','categorical_validity', (SELECT COUNT_IF(REGION NOT IN ('Nord','Süd','Ost','West')) FROM GOLD_ORDERS), 'Regionen ausserhalb Nord, Süd, Ost, West'
     UNION ALL SELECT 'Contextual','semantic_documentation', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME = 'GOLD_ORDERS' AND COMMENT IS NULL), 'Spalten ohne Beschreibung'
     UNION ALL SELECT 'Consumable','native_format', (SELECT COUNT_IF(ORDER_DATE IS NULL OR AMOUNT_CHF IS NULL) FROM GOLD_ORDERS), 'Datum oder Betrag nicht typisiert'
     UNION ALL SELECT 'Current','data_freshness', (SELECT GREATEST(DATEDIFF(day, MAX(ORDER_DATE), (SELECT AS_OF_DATE FROM ACME_CONFIG)) - 1, 0) FROM GOLD_ORDERS), 'Tage Rückstand über dem SLA von 1 Tag'
     UNION ALL SELECT 'Correlated','referential_integrity', (SELECT COUNT(*) FROM GOLD_ORDERS g LEFT JOIN RAW_CUSTOMERS c ON c.CUST_NO = g.CUSTOMER_ID WHERE c.CUST_NO IS NULL), 'Bestellungen ohne gültigen Kunden'
     UNION ALL SELECT 'Compliant','pii_protection', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME = 'GOLD_ORDERS' AND COLUMN_NAME IN ('EMAIL','PHONE')), 'Personendaten im Datenprodukt'
    );
    RETURN 'Referenzprüfung nachher (GOLD_ORDERS) gespeichert: RUN_ID ' || :run_id;
  END IF;

  SELECT COUNT(*) INTO :n_masked_raw FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'ACME_AI_READY.LAB.RAW_CUSTOMERS', REF_ENTITY_DOMAIN => 'table'));
  SELECT COUNT(*) INTO :n_masked_stg FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'ACME_AI_READY.LAB.STG_CUSTOMERS', REF_ENTITY_DOMAIN => 'table'));
  INSERT INTO AI_READY_RESULTS (RUN_ID, PHASE, C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, PASSED, DETAIL, FIX_TYPE)
  SELECT :run_id, :P_PHASE, C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, BEFUNDE = 0, DETAIL, IFF(BEFUNDE = 0, NULL, FIX_TYPE) FROM (
   -- Rohdaten
   SELECT 'Clean' C, 'strukturiert' DATENART, 'uniqueness' REQUIREMENT, 'RAW_ORDERS' OBJEKT, (SELECT COUNT(*) - COUNT(DISTINCT ORDER_ID) FROM RAW_ORDERS) BEFUNDE, 'Doppelte Bestellnummern blähen den Umsatz einzelner Kunden auf.' DETAIL, 'pipeline' FIX_TYPE
   UNION ALL SELECT 'Clean','strukturiert','data_completeness','RAW_ORDERS', (SELECT COUNT_IF(AMT IS NULL) FROM RAW_ORDERS), 'Bestellungen ohne Betrag fehlen in jeder Umsatzzahl.', 'pipeline'
   UNION ALL SELECT 'Clean','strukturiert','value_range_validity','RAW_ORDERS', (SELECT COUNT_IF(QTY < 0) FROM RAW_ORDERS), 'Negative Mengen verfälschen Summen und Durchschnitte.', 'pipeline'
   UNION ALL SELECT 'Clean','strukturiert','categorical_validity','RAW_CUSTOMERS', (SELECT COUNT_IF(REGION NOT IN ('Nord','Süd','Ost','West')) FROM RAW_CUSTOMERS), 'Uneinheitliche Regionsnamen (nord, Osten, WEST) zerlegen eine Region in mehrere.', 'pipeline'
   UNION ALL SELECT 'Contextual','strukturiert','semantic_documentation','RAW_*', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME IN ('RAW_ORDERS','RAW_CUSTOMERS','RAW_PRODUCTS') AND COMMENT IS NULL), 'Was bedeuten AMT, DT, RET? Ohne Beschreibung rät die KI.', 'verbessern'
   UNION ALL SELECT 'Contextual','strukturiert','relationship_declaration','RAW_*', IFF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = 'LAB' AND CONSTRAINT_TYPE = 'PRIMARY KEY' AND TABLE_NAME IN ('RAW_CUSTOMERS','RAW_PRODUCTS')) = 2, 0, 2), 'Ohne Schlüssel kennt die KI die Verknüpfungen zwischen den Tabellen nicht.', 'verbessern'
   UNION ALL SELECT 'Consumable','strukturiert','native_format','RAW_ORDERS', (SELECT COUNT_IF(TRY_TO_DATE(DT,'YYYY-MM-DD') IS NULL OR TRY_TO_NUMBER(AMT,12,2) IS NULL) FROM RAW_ORDERS), 'Datum und Betrag als Text in drei Formaten – kein Monatstrend berechenbar.', 'pipeline'
   UNION ALL SELECT 'Current','strukturiert','data_freshness','RAW_ORDERS', (SELECT DATEDIFF(day, MAX(COALESCE(TRY_TO_DATE(DT,'YYYY-MM-DD'), TRY_TO_DATE(DT,'DD.MM.YYYY'), TRY_TO_DATE(DT,'MM/DD/YYYY'))), (SELECT AS_OF_DATE FROM ACME_CONFIG)) FROM RAW_ORDERS), 'Die letzten Wochen fehlen – der Einbruch beim Turbo X ist kaum sichtbar.', 'pipeline'
   UNION ALL SELECT 'Correlated','strukturiert','referential_integrity','RAW_ORDERS', (SELECT COUNT(*) FROM RAW_ORDERS o LEFT JOIN RAW_CUSTOMERS c ON c.CUST_NO = o.CUST_NO WHERE c.CUST_NO IS NULL), 'Umsatz verschwindet im Join – ein Top-Kunde rutscht nach hinten.', 'pipeline'
   UNION ALL SELECT 'Compliant','strukturiert','pii_protection','RAW_CUSTOMERS', 2 - LEAST(:n_masked_raw, 2), 'E-Mail und Telefon im Klartext können in Agenten-Antworten landen.', 'verbessern'
   -- Staging (bestehende Pipeline aus Stream und Tasks)
   UNION ALL SELECT 'Clean','strukturiert','uniqueness','STG_ORDERS', (SELECT COUNT(*) - COUNT(DISTINCT ORDER_ID) FROM STG_ORDERS), 'Der Lade-Task übernimmt Duplikate unverändert.', 'pipeline'
   UNION ALL SELECT 'Clean','strukturiert','data_completeness','STG_ORDERS', (SELECT COUNT_IF(AMOUNT_CHF IS NULL) FROM STG_ORDERS), 'Bestellungen ohne Betrag kommen auch im Staging an.', 'pipeline'
   UNION ALL SELECT 'Clean','strukturiert','value_range_validity','STG_ORDERS', (SELECT COUNT_IF(QTY < 0) FROM STG_ORDERS), 'Negative Mengen werden nicht gefiltert.', 'pipeline'
   UNION ALL SELECT 'Clean','strukturiert','categorical_validity','STG_CUSTOMERS', (SELECT COUNT_IF(REGION NOT IN ('Nord','Süd','Ost','West')) FROM STG_CUSTOMERS), 'Regionsnamen werden nicht vereinheitlicht.', 'pipeline'
   UNION ALL SELECT 'Contextual','strukturiert','semantic_documentation','STG_*', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME IN ('STG_ORDERS','STG_CUSTOMERS','STG_SALES_DAILY') AND COMMENT IS NULL), 'Die Tabellen haben eine Beschreibung, die Spalten nicht.', 'verbessern'
   UNION ALL SELECT 'Consumable','strukturiert','native_format','STG_ORDERS', (SELECT COUNT_IF(ORDER_DATE IS NULL) FROM STG_ORDERS), 'Datum und Betrag sind typisiert – das hat die Pipeline schon gelöst.', 'pipeline'
   UNION ALL SELECT 'Current','strukturiert','data_freshness','STG_ORDERS', (SELECT DATEDIFF(day, MAX(ORDER_DATE), (SELECT AS_OF_DATE FROM ACME_CONFIG)) FROM STG_ORDERS), 'Die Pipeline läuft, transportiert aber nur den veralteten Bestand weiter.', 'pipeline'
   UNION ALL SELECT 'Correlated','strukturiert','referential_integrity','STG_ORDERS', (SELECT COUNT(*) FROM STG_ORDERS o LEFT JOIN STG_CUSTOMERS c ON c.CUST_NO = o.CUST_NO WHERE c.CUST_NO IS NULL), 'Altnummern werden nicht umgeschlüsselt.', 'pipeline'
   UNION ALL SELECT 'Correlated','strukturiert','lineage_completeness','STG_*', (SELECT 3 - COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME IN ('STG_ORDERS','STG_CUSTOMERS','STG_SALES_DAILY') AND ROW_COUNT > 0), 'Jede Staging-Tabelle wird von einem Task geladen – die Herkunft ist in der Lineage sichtbar.', 'pipeline'
   UNION ALL SELECT 'Compliant','strukturiert','pii_protection','STG_CUSTOMERS', 2 - LEAST(:n_masked_stg, 2), 'Die Pipeline kopiert E-Mail und Telefon ungeschützt ins Staging.', 'verbessern'
  );
  RETURN 'Referenzprüfung ' || :P_PHASE || ' gespeichert: RUN_ID ' || :run_id;
END;
$$;

CREATE OR REPLACE PROCEDURE ACME_CHECKPOINT(P_PHASE VARCHAR)
RETURNS VARCHAR LANGUAGE SQL
COMMENT = 'Aufholen: bringt das Lab auf den Zielzustand einer Phase (PHASE_1..PHASE_4, VOR_LAB3)'
EXECUTE AS CALLER
AS
$$
DECLARE
  ph VARCHAR DEFAULT UPPER(:P_PHASE);
BEGIN
  USE SCHEMA ACME_AI_READY.LAB;
  IF (ph NOT IN ('PHASE_1','PHASE_2','PHASE_3','PHASE_4','VOR_LAB3')) THEN
    RETURN 'Unbekannte Phase. Erlaubt: PHASE_1, PHASE_2, PHASE_3, PHASE_4, VOR_LAB3';
  END IF;

  IF (ph = 'PHASE_1') THEN
    CALL ACME_CHECKS('vorher');
    RETURN 'PHASE_1 bereit: Referenz-6-C-Prüfung (vorher) in AI_READY_RESULTS';
  END IF;

  -- PHASE_2 · Verbessern (Metadaten und Governance auf bestehenden Objekten)
  COMMENT ON TABLE RAW_ORDERS IS 'Bestellungen der ACME GmbH aus dem ERP (Rohdaten)';
  COMMENT ON COLUMN RAW_ORDERS.ORDER_ID IS 'Bestellnummer';
  COMMENT ON COLUMN RAW_ORDERS.CUST_NO IS 'Kundennummer (teilweise noch Altnummern, siehe CUSTOMER_ID_MAP)';
  COMMENT ON COLUMN RAW_ORDERS.PROD_ID IS 'Produktnummer, z. B. P07 = ACME Turbo X';
  COMMENT ON COLUMN RAW_ORDERS.QTY IS 'Bestellte Menge in Stück';
  COMMENT ON COLUMN RAW_ORDERS.AMT IS 'Bestellwert in CHF ohne MWST (Text, gemischte Formate)';
  COMMENT ON COLUMN RAW_ORDERS.DT IS 'Bestelldatum (Text, gemischte Formate)';
  COMMENT ON COLUMN RAW_ORDERS.RET IS 'TRUE, wenn die Bestellung retourniert wurde';
  COMMENT ON TABLE RAW_CUSTOMERS IS 'Kundenstamm der ACME GmbH (Rohdaten)';
  COMMENT ON COLUMN RAW_CUSTOMERS.CUST_NO IS 'Kundennummer';
  COMMENT ON COLUMN RAW_CUSTOMERS.NAME IS 'Firmen- oder Personenname';
  COMMENT ON COLUMN RAW_CUSTOMERS.REGION IS 'Verkaufsregion: Nord, Süd, Ost, West (Schreibweise uneinheitlich)';
  COMMENT ON COLUMN RAW_CUSTOMERS.SEG IS 'B2B = Geschäftskunde, B2C = Privatkunde';
  COMMENT ON COLUMN RAW_CUSTOMERS.EMAIL IS 'E-Mail (Personendaten, maskiert)';
  COMMENT ON COLUMN RAW_CUSTOMERS.PHONE IS 'Telefon (Personendaten, maskiert)';
  COMMENT ON TABLE RAW_PRODUCTS IS 'Produktkatalog der ACME GmbH';
  COMMENT ON COLUMN RAW_PRODUCTS.PROD_ID IS 'Produktnummer';
  COMMENT ON COLUMN RAW_PRODUCTS.PROD_NAME IS 'Produktname';
  COMMENT ON COLUMN RAW_PRODUCTS.CAT IS 'Produktkategorie';
  COMMENT ON COLUMN RAW_PRODUCTS.LIST_PRICE IS 'Listenpreis in CHF';
  -- Schlüssel können schon existieren (selbst gebaut oder früherer Checkpoint)
  BEGIN ALTER TABLE RAW_CUSTOMERS ADD PRIMARY KEY (CUST_NO); EXCEPTION WHEN OTHER THEN NULL; END;
  BEGIN ALTER TABLE RAW_PRODUCTS ADD PRIMARY KEY (PROD_ID); EXCEPTION WHEN OTHER THEN NULL; END;
  IF ((SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME = 'RAW_ORDERS' AND CONSTRAINT_TYPE = 'FOREIGN KEY') = 0) THEN
    ALTER TABLE RAW_ORDERS ADD FOREIGN KEY (PROD_ID) REFERENCES RAW_PRODUCTS (PROD_ID);
  END IF;
  CREATE TAG IF NOT EXISTS PII COMMENT = 'Personenbezogene Daten';
  CREATE TAG IF NOT EXISTS DATA_OWNER COMMENT = 'Verantwortliche Stelle';
  CREATE MASKING POLICY IF NOT EXISTS MASK_PII AS (VAL STRING) RETURNS STRING ->
    CASE WHEN IS_ROLE_IN_SESSION('ACME_PII') THEN VAL ELSE '*** maskiert ***' END;
  ALTER TABLE RAW_CUSTOMERS MODIFY COLUMN EMAIL SET MASKING POLICY MASK_PII FORCE, COLUMN PHONE SET MASKING POLICY MASK_PII FORCE;
  ALTER TABLE RAW_CUSTOMERS MODIFY COLUMN EMAIL SET TAG PII = 'email', COLUMN PHONE SET TAG PII = 'phone';
  ALTER TABLE RAW_ORDERS SET TAG DATA_OWNER = 'Leitung Verkauf';
  ALTER TABLE RAW_CUSTOMERS SET TAG DATA_OWNER = 'Leitung Verkauf';
  -- dieselben Massnahmen auf der Staging-Schicht (bestehende Pipeline)
  COMMENT ON COLUMN STG_ORDERS.ORDER_ID IS 'Bestellnummer (noch mit Duplikaten)';
  COMMENT ON COLUMN STG_ORDERS.CUST_NO IS 'Kundennummer (teilweise noch Altnummern, siehe CUSTOMER_ID_MAP)';
  COMMENT ON COLUMN STG_ORDERS.PROD_ID IS 'Produktnummer, z. B. P07 = ACME Turbo X';
  COMMENT ON COLUMN STG_ORDERS.QTY IS 'Bestellte Menge in Stück';
  COMMENT ON COLUMN STG_ORDERS.ORDER_DATE IS 'Bestelldatum';
  COMMENT ON COLUMN STG_ORDERS.AMOUNT_CHF IS 'Bestellwert in CHF ohne MWST';
  COMMENT ON COLUMN STG_ORDERS.IS_RETURNED IS 'TRUE, wenn die Bestellung retourniert wurde';
  COMMENT ON COLUMN STG_ORDERS.LOADED_AT IS 'Ladezeitpunkt durch den Task TSK_LOAD_STG_ORDERS';
  COMMENT ON COLUMN STG_CUSTOMERS.CUST_NO IS 'Kundennummer';
  COMMENT ON COLUMN STG_CUSTOMERS.NAME IS 'Firmen- oder Personenname';
  COMMENT ON COLUMN STG_CUSTOMERS.REGION IS 'Verkaufsregion: Nord, Süd, Ost, West (Schreibweise uneinheitlich)';
  COMMENT ON COLUMN STG_CUSTOMERS.SEG IS 'B2B = Geschäftskunde, B2C = Privatkunde';
  COMMENT ON COLUMN STG_CUSTOMERS.EMAIL IS 'E-Mail (Personendaten, maskiert)';
  COMMENT ON COLUMN STG_CUSTOMERS.PHONE IS 'Telefon (Personendaten, maskiert)';
  COMMENT ON COLUMN STG_CUSTOMERS.LOADED_AT IS 'Ladezeitpunkt durch den Task TSK_LOAD_STG_CUSTOMERS';
  COMMENT ON COLUMN STG_SALES_DAILY.ORDER_DATE IS 'Bestelldatum';
  COMMENT ON COLUMN STG_SALES_DAILY.PROD_ID IS 'Produktnummer';
  COMMENT ON COLUMN STG_SALES_DAILY.REGION IS 'Verkaufsregion (Schreibweise uneinheitlich)';
  COMMENT ON COLUMN STG_SALES_DAILY.ORDERS IS 'Anzahl Bestellungen';
  COMMENT ON COLUMN STG_SALES_DAILY.AMOUNT_CHF IS 'Umsatz in CHF';
  COMMENT ON COLUMN STG_SALES_DAILY.LOADED_AT IS 'Ladezeitpunkt durch den Task TSK_AGG_DAILY';
  ALTER TABLE STG_CUSTOMERS MODIFY COLUMN EMAIL SET MASKING POLICY MASK_PII FORCE, COLUMN PHONE SET MASKING POLICY MASK_PII FORCE;
  ALTER TABLE STG_CUSTOMERS MODIFY COLUMN EMAIL SET TAG PII = 'email', COLUMN PHONE SET TAG PII = 'phone';
  ALTER TABLE STG_ORDERS SET TAG DATA_OWNER = 'Data Engineering';
  ALTER TABLE STG_CUSTOMERS SET TAG DATA_OWNER = 'Data Engineering';
  ALTER TABLE STG_SALES_DAILY SET TAG DATA_OWNER = 'Data Engineering';
  IF (ph = 'PHASE_2') THEN
    RETURN 'PHASE_2 bereit: Beschreibungen, Schlüssel, Tags, Maskierung';
  END IF;

  -- PHASE_3 · zweite Pipeline: Datenprodukt auf der Staging-Schicht
  CREATE OR REPLACE DYNAMIC TABLE GOLD_ORDERS (
      ORDER_ID COMMENT 'Eindeutige Bestellnummer',
      ORDER_DATE COMMENT 'Bestelldatum',
      CUSTOMER_ID COMMENT 'Kundennummer (Altnummern bereits umgeschlüsselt)',
      CUSTOMER_NAME COMMENT 'Firmen- oder Personenname des Kunden',
      REGION COMMENT 'Verkaufsregion: Nord, Süd, Ost, West',
      SEGMENT COMMENT 'B2B = Geschäftskunde, B2C = Privatkunde',
      PRODUCT_ID COMMENT 'Produktnummer, z. B. P07 = ACME Turbo X',
      PRODUCT_NAME COMMENT 'Produktname',
      CATEGORY COMMENT 'Produktkategorie',
      QUANTITY COMMENT 'Bestellte Menge in Stück',
      AMOUNT_CHF COMMENT 'Bestellwert in CHF (Umsatz, ohne MWST)',
      IS_RETURNED COMMENT 'TRUE, wenn die Bestellung retourniert wurde'
    )
    TARGET_LAG = '1 hour' WAREHOUSE = ACME_LAB_WH
    COMMENT = 'Gold-Tabelle: bereinigte Bestellungen der ACME GmbH mit Kunde und Produkt, eine Zeile pro Bestellung, ohne Personendaten'
  AS
  WITH u AS (
    SELECT ORDER_ID, CUST_NO, PROD_ID, QTY, ORDER_DATE, AMOUNT_CHF, IS_RETURNED FROM STG_ORDERS
    UNION ALL
    SELECT ORDER_ID, CUST_NO, PROD_ID, QTY, TRY_TO_DATE(DT, 'YYYY-MM-DD'),
      TRY_TO_NUMBER(REPLACE(REPLACE(AMT, 'CHF ', ''), ',', '.'), 12, 2), RET FROM RAW_ORDERS_DELTA),
  o AS (
    SELECT u.ORDER_ID, u.ORDER_DATE,
      COALESCE(m.NEW_CUST_NO, u.CUST_NO) AS CUSTOMER_ID, u.PROD_ID, u.QTY, u.AMOUNT_CHF, u.IS_RETURNED
    FROM u LEFT JOIN CUSTOMER_ID_MAP m ON m.OLD_CUST_NO = u.CUST_NO
    WHERE u.AMOUNT_CHF IS NOT NULL AND u.QTY > 0
    QUALIFY ROW_NUMBER() OVER (PARTITION BY u.ORDER_ID ORDER BY u.ORDER_ID) = 1)
  SELECT o.ORDER_ID, o.ORDER_DATE, o.CUSTOMER_ID, c.NAME,
    CASE WHEN TRIM(c.REGION) ILIKE 'nord%' THEN 'Nord' WHEN TRIM(c.REGION) ILIKE 'süd%' OR TRIM(c.REGION) ILIKE 'sued%' THEN 'Süd'
         WHEN TRIM(c.REGION) ILIKE 'ost%' THEN 'Ost' ELSE 'West' END,
    c.SEG, o.PROD_ID, p.PROD_NAME, p.CAT, o.QTY, o.AMOUNT_CHF, o.IS_RETURNED
  FROM o JOIN STG_CUSTOMERS c ON c.CUST_NO = o.CUSTOMER_ID
         JOIN RAW_PRODUCTS p ON p.PROD_ID = o.PROD_ID;
  ALTER DYNAMIC TABLE GOLD_ORDERS SET TAG DATA_OWNER = 'Leitung Verkauf';

  GRANT SELECT ON DYNAMIC TABLE GOLD_ORDERS TO ROLE ACME_ANALYST;
  IF (ph = 'PHASE_3') THEN
    RETURN 'PHASE_3 bereit: GOLD_ORDERS';
  END IF;

  -- PHASE_4 · Semantic View
  CREATE OR REPLACE SEMANTIC VIEW SV_ACME_SALES
    TABLES (
      orders AS ACME_AI_READY.LAB.GOLD_ORDERS PRIMARY KEY (ORDER_ID) WITH SYNONYMS ('Bestellungen', 'Aufträge', 'Verkäufe') COMMENT = 'Bereinigte Bestellungen der ACME GmbH mit Kunde und Produkt'
    )
    FACTS (
      orders.amount AS AMOUNT_CHF COMMENT = 'Bestellwert in CHF',
      orders.quantity AS QUANTITY COMMENT = 'Menge in Stück'
    )
    DIMENSIONS (
      orders.order_date AS ORDER_DATE WITH SYNONYMS = ('Bestelldatum', 'Datum') COMMENT = 'Bestelldatum',
      orders.order_month AS DATE_TRUNC('month', ORDER_DATE) WITH SYNONYMS = ('Monat') COMMENT = 'Bestellmonat',
      orders.customer_name AS CUSTOMER_NAME WITH SYNONYMS = ('Kunde', 'Kundenname', 'Firma') COMMENT = 'Name des Kunden',
      orders.region AS REGION WITH SYNONYMS = ('Verkaufsgebiet', 'Gebiet') COMMENT = 'Verkaufsregion: Nord, Süd, Ost, West',
      orders.segment AS SEGMENT WITH SYNONYMS = ('Kundensegment', 'Kundentyp') COMMENT = 'B2B = Geschäftskunden, B2C = Privatkunden',
      orders.product_name AS PRODUCT_NAME WITH SYNONYMS = ('Produkt', 'Artikel') COMMENT = 'Produktname, z. B. ACME Turbo X',
      orders.category AS CATEGORY WITH SYNONYMS = ('Kategorie', 'Warengruppe') COMMENT = 'Produktkategorie'
    )
    METRICS (
      orders.revenue AS SUM(orders.amount) WITH SYNONYMS = ('Umsatz', 'Verkaufsvolumen', 'Erlös') COMMENT = 'Umsatz in CHF',
      orders.order_count AS COUNT(orders.ORDER_ID) WITH SYNONYMS = ('Anzahl Bestellungen') COMMENT = 'Anzahl Bestellungen',
      orders.avg_order_value AS AVG(orders.amount) WITH SYNONYMS = ('Durchschnittlicher Bestellwert', 'Warenkorb') COMMENT = 'Durchschnittlicher Bestellwert in CHF'
    )
    COMMENT = 'ACME GmbH: Umsatz, Bestellungen, Kunden und Produkte (auf der Gold-Tabelle GOLD_ORDERS)'
    AI_SQL_GENERATION 'Beträge sind CHF. Runde Beträge auf ganze Franken und Anteile auf eine Nachkommastelle in Prozent.'
    AI_VERIFIED_QUERIES (
      umsatz_pro_region AS (
        QUESTION 'Wie hoch ist der Umsatz pro Region?'
        SQL 'SELECT region, SUM(amount_chf) AS umsatz FROM orders GROUP BY region ORDER BY umsatz DESC'
      ),
      umsatz_pro_monat AS (
        QUESTION 'Wie hat sich der Umsatz pro Monat entwickelt?'
        SQL 'SELECT DATE_TRUNC(''month'', order_date) AS monat, SUM(amount_chf) AS umsatz FROM orders GROUP BY monat ORDER BY monat'
      ),
      top_kunde AS (
        QUESTION 'Welcher Kunde hat den höchsten Umsatz?'
        SQL 'SELECT customer_name, SUM(amount_chf) AS umsatz FROM orders GROUP BY customer_name ORDER BY umsatz DESC LIMIT 1'
      )
    );
  RETURN ph || ' bereit: GOLD_ORDERS und Semantic View SV_ACME_SALES';
END;
$$;

-- ---------------------------------------------------------------------
-- Status: ist das Lab bereit? Kann beliebig oft laufen.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE ACME_STATUS()
RETURNS VARCHAR LANGUAGE SQL
COMMENT = 'Prüft, ob die Rohdaten für das Lab vollständig sind'
EXECUTE AS CALLER
AS
$$
BEGIN
  IF ((SELECT COUNT(*) FROM ACME_AI_READY.LAB.RAW_ORDERS) > 4000 AND (SELECT COUNT(*) FROM ACME_AI_READY.LAB.RAW_ORDERS_DELTA) > 100
      AND (SELECT COUNT(*) FROM ACME_AI_READY.LAB.RAW_CUSTOMERS) = 200 AND (SELECT COUNT(*) FROM ACME_AI_READY.LAB.ACME_EVAL_SET) = 6
      AND (SELECT COUNT(*) FROM ACME_AI_READY.LAB.STG_ORDERS) > 4000 AND (SELECT COUNT(*) FROM ACME_AI_READY.LAB.STG_SALES_DAILY) > 0) THEN
    RETURN 'OK – ACME_AI_READY.LAB ist bereit für Lab 1 (Stichtag '
      || (SELECT TO_CHAR(AS_OF_DATE, 'DD.MM.YYYY') FROM ACME_AI_READY.LAB.ACME_CONFIG) || ')';
  END IF;
  RETURN 'FEHLER – Rohdaten unvollständig, bitte Setup mit «Run All» neu ausführen';
END;
$$;

CALL ACME_STATUS();
