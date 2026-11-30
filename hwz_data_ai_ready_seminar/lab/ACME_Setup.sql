-- =====================================================================
-- ACME GmbH · HWZ-Seminar «AI Data Readiness» · Setup pro Trial-Account
-- =====================================================================
-- Ausführen (Schritt für Schritt im README.md):
--   1. Seminar-Code herunterladen und in ein eigenes GitHub-Repo pushen
--   2. Snowflake-Trial-Account anlegen (Enterprise, AWS, Europe Zürich oder Frankfurt)
--   3. Unten ACME_REPO_URL auf euer Repo setzen, dann in einem SQL-Worksheet «Run All»
--      Dauer ca. 2 Minuten. Kann wiederholt werden (setzt alles zurück).
--      Die letzte Zeile meldet OK oder FEHLER.
--   4. Projects » Workspaces » From Git repository: Workspace aus eurem Repo
--      anlegen (API Integration ACME_GIT_INTEGRATION) und dort die Notebooks öffnen.
--
-- Was entsteht (alles in ACME_AI_READY.LAB, Warehouse ACME_LAB_WH XS):
--   Git:            API Integration ACME_GIT_INTEGRATION, Git Repository ACME_LAB_REPO
--   strukturiert:   RAW_ORDERS, RAW_ORDERS_DELTA, RAW_CUSTOMERS, RAW_PRODUCTS, CUSTOMER_ID_MAP
--   unstrukturiert: RAW_REVIEWS, zwei Richtlinien-PDFs im Stage DOCS,
--                   DOC_PARSED_AI_CACHE (gelesen) und RAW_CHUNKS (naiv zerlegt)
--   -> alles bereit für die 6-C-Prüfung, jedes C findet Mängel in beiden Datenarten
--   AI_READY_RESULTS (leer, hier schreiben die Skills hinein), ACME_EVAL_SET (Lab 2)
--   Prozedur ACME_CHECKPOINT('PHASE_1'..'PHASE_4' | 'VOR_LAB2') für alle, die aufholen müssen
-- =====================================================================

-- >>> HIER ANPASSEN: euer GitHub-Repo mit dem Seminar-Code <<<
SET ACME_REPO_URL = 'https://github.com/<euer-github-name>/hwz_data_ai_ready_seminar';
-- Unterordner im Repo, falls der Seminar-Code nicht im Hauptordner liegt (sonst leer lassen)
SET ACME_REPO_DIR = '';
-- Privates Repo? Dann GitHub-Name und Personal Access Token eintragen (Rechte: Contents read).
-- Öffentliches Repo: beide leer lassen.
SET ACME_GITHUB_USER = '';
SET ACME_GITHUB_TOKEN = '';

USE ROLE ACCOUNTADMIN;
ALTER ACCOUNT SET CORTEX_ENABLED_CROSS_REGION = 'ANY_REGION';

CREATE WAREHOUSE IF NOT EXISTS ACME_LAB_WH
  WAREHOUSE_SIZE = XSMALL AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE;
USE WAREHOUSE ACME_LAB_WH;

CREATE OR REPLACE DATABASE ACME_AI_READY COMMENT = 'HWZ-Seminar AI Data Readiness – Lab ACME GmbH';
CREATE SCHEMA ACME_AI_READY.LAB;
DROP SCHEMA IF EXISTS ACME_AI_READY.PUBLIC;
USE SCHEMA ACME_AI_READY.LAB;

-- ---------------------------------------------------------------------
-- Git-Anbindung: Snowflake liest euer GitHub-Repo (PDFs, Notebooks, Skills).
-- Dieselbe Integration und dasselbe Secret nutzt ihr für den Workspace (Schritt 4).
-- ---------------------------------------------------------------------
SET SQL_SECRET = IFF($ACME_GITHUB_TOKEN = '', 'SELECT ''öffentliches Repo – kein Secret nötig''',
  'CREATE OR REPLACE SECRET ACME_AI_READY.LAB.ACME_GIT_SECRET TYPE = PASSWORD USERNAME = ''' || $ACME_GITHUB_USER
  || ''' PASSWORD = ''' || $ACME_GITHUB_TOKEN || ''' COMMENT = ''GitHub-Token für das Seminar-Repo''');
EXECUTE IMMEDIATE $SQL_SECRET;
CREATE OR REPLACE API INTEGRATION ACME_GIT_INTEGRATION
  API_PROVIDER = GIT_HTTPS_API
  API_ALLOWED_PREFIXES = ('https://github.com/')
  ALLOWED_AUTHENTICATION_SECRETS = all
  ENABLED = TRUE
  COMMENT = 'HWZ-Seminar: Zugriff auf das GitHub-Repo mit dem Seminar-Code';
SET SQL_REPO = 'CREATE OR REPLACE GIT REPOSITORY ACME_AI_READY.LAB.ACME_LAB_REPO API_INTEGRATION = ACME_GIT_INTEGRATION ORIGIN = ''' || $ACME_REPO_URL || ''''
  || IFF($ACME_GITHUB_TOKEN = '', '', ' GIT_CREDENTIALS = ACME_AI_READY.LAB.ACME_GIT_SECRET')
  || ' COMMENT = ''Seminar-Repo: PDFs, Notebooks, Skills''';
EXECUTE IMMEDIATE $SQL_REPO;
SET ACME_GITHUB_TOKEN = '';   -- Token nicht in der Session stehen lassen
ALTER GIT REPOSITORY ACME_LAB_REPO FETCH;
SET ACME_REPO_PATH = '@ACME_AI_READY.LAB.ACME_LAB_REPO/branches/main/' || IFF($ACME_REPO_DIR = '', '', $ACME_REPO_DIR || '/');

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
SELECT N AS CUST_NO,
  CASE WHEN N = 17 THEN 'Müller Bau AG'
       WHEN SEGMENT = 'B2B' THEN GET(LN, MOD(N, 20))::STRING || ' ' || GET(BR, MOD(N, 8))::STRING || IFF(MOD(N,3)=0,' GmbH',' AG')
       ELSE GET(FN, MOD(N * 7, 20))::STRING || ' ' || GET(LN, MOD(N * 3, 20))::STRING END AS NAME,
  CASE REG_IDX WHEN 0 THEN IFF(MOD(N, 9) = 0, 'nord', 'Nord') WHEN 1 THEN IFF(MOD(N, 9) = 0, 'Sued', 'Süd')
    WHEN 2 THEN IFF(MOD(N, 5) = 0, 'Osten', 'Ost') ELSE IFF(MOD(N, 9) = 0, 'WEST ', 'West') END AS REGION,
  SEGMENT AS SEG,
  LOWER(REPLACE(REPLACE(REPLACE(CASE WHEN N = 17 THEN 'info.muellerbau' ELSE GET(FN, MOD(N * 7, 20))::STRING || '.' || GET(LN, MOD(N * 3, 20))::STRING END,'ü','ue'),'ä','ae'),' ','')) || '@example.ch' AS EMAIL,
  '+41 79 ' || LPAD(MOD(ABS(HASH(N, 'tel')), 900) + 100, 3, '0') || ' ' || LPAD(MOD(ABS(HASH(N, 'tel2')), 9000) + 1000, 4, '0') AS PHONE
FROM b;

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
-- 25 Duplikate (Konkurrenten von Müller Bau, grosse Bestellungen)
INSERT INTO RAW_ORDERS SELECT * FROM RAW_ORDERS WHERE CUST_NO IN (55, 40)
  ORDER BY TRY_TO_NUMBER(REPLACE(REPLACE(AMT,'CHF ',''),',','.'),12,2) DESC LIMIT 25;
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
-- Bewertungen (200 + 8 Duplikate) – Turbo X: Akku und Lieferung
-- Mängel: Duplikate, leere Texte, 5 Sterne bei negativem Text,
--         Fremdsprache ohne Kennzeichnung, Personendaten im Freitext
-- ---------------------------------------------------------------------
CREATE TABLE GT_REVIEWS AS
WITH g AS (SELECT SEQ4() + 1 AS N FROM TABLE(GENERATOR(ROWCOUNT => 200))),
t AS (SELECT
  ARRAY_CONSTRUCT(
   'Der Akku des Turbo X ist nach drei Wochen kaputt. Sehr enttäuschend für diesen Preis.',
   'Turbo X: Akku hält keine 20 Minuten, dann ist Schluss. So kann man auf der Baustelle nicht arbeiten.',
   'Lieferung des Turbo X kam zwei Wochen zu spät und das Gerät war beim Auspacken defekt.',
   'Der Turbo X wird beim Laden extrem heiss, der Akku bläht sich auf. Wir haben alle Geräte zurückgeschickt.',
   'Zweimal bestellt, zweimal verspätete Lieferung. Und der Akku vom Turbo X lädt nicht mehr richtig.',
   'Leistung des Turbo X ist okay, aber der Akku ist nach einem Monat defekt. Nie wieder.',
   'Turbo X fällt ständig aus, vermutlich der Akku. Der Kundendienst reagiert erst nach Tagen.',
   'Die Lieferung war unvollständig, das Ladegerät fehlte. Turbo X dadurch eine Woche unbrauchbar.') AS NEG_TX,
  ARRAY_CONSTRUCT(
   'Solides Gerät, liegt gut in der Hand und erledigt die Arbeit zuverlässig.',
   'Schnelle Lieferung, gute Verarbeitung. Würde ich wieder kaufen.',
   'Top Preis-Leistungs-Verhältnis, wir setzen es täglich in der Werkstatt ein.',
   'Funktioniert wie beschrieben, der Akku hält einen ganzen Arbeitstag.',
   'Sehr zufrieden, robust und einfach zu bedienen.',
   'Gutes Produkt, nur die Anleitung könnte verständlicher sein.',
   'Bewährt sich auf der Baustelle, auch bei Kälte keine Probleme.',
   'Der Kundendienst hat mir schnell geholfen, Gerät läuft einwandfrei.',
   'Leise, kraftvoll und gut ausbalanciert. Klare Empfehlung.',
   'Für den Hobbybereich mehr als ausreichend, gerne wieder.') AS POS,
  ARRAY_CONSTRUCT(
   'Leider defekt angekommen, die Rücksendung war kompliziert.',
   'Enttäuschend, nach kurzer Zeit kaputt. Qualität hat nachgelassen.',
   'Viel zu laut und schlecht verarbeitet, das Gehäuse hat Risse.',
   'Katastrophe, Lieferung drei Wochen verspätet und falsches Modell.') AS NEG,
  ARRAY_CONSTRUCT(
   'Très bon appareil, livraison rapide. Je recommande.',
   'Great tool, solid build quality and fast delivery.',
   'Produit robuste, facile à utiliser au quotidien.',
   'Works as expected, battery lasts all day.',
   'Bon rapport qualité-prix, je suis satisfait.',
   'Good value for money, would buy again.') AS FOREIGN)
SELECT g.N AS REVIEW_ID,
  CASE WHEN g.N <= 3 THEN 17 ELSE 1 + MOD(ABS(HASH(g.N, 'rc')), 200) END AS CUST_NO,
  CASE WHEN g.N <= 50 THEN 'P07' ELSE 'P' || LPAD(ARRAY_CONSTRUCT(1,2,3,4,5,6,8,9,10,11,12,13,14,15,16,17,18,19,20)[MOD(g.N, 19)]::INT, 2, '0') END AS PROD_ID,
  CASE WHEN g.N <= 30 THEN DATEADD(day, -1 - MOD(ABS(HASH(g.N,'rd')), 85), $AS_OF)
       WHEN g.N <= 50 THEN DATEADD(day, -95 - MOD(ABS(HASH(g.N,'rd')), 400), $AS_OF)
       ELSE DATEADD(day, -1 - MOD(ABS(HASH(g.N,'rd')), 530), $AS_OF) END AS REVIEW_DATE,
  CASE WHEN g.N <= 18 OR g.N IN (31, 32) THEN 'negativ'
       WHEN g.N IN (60, 75, 90, 105, 120, 135) THEN 'negativ'
       WHEN g.N > 50 AND MOD(g.N, 8) = 0 THEN 'negativ' ELSE 'positiv' END AS GT_SENTIMENT,
  CASE WHEN g.N IN (55, 65, 85, 95, 145, 165) THEN IFF(MOD(g.N, 2) = 1, 'Französisch', 'Englisch') ELSE 'Deutsch' END AS GT_LANGUAGE,
  CASE WHEN g.N = 1 THEN 'Bereits der dritte Turbo X mit defektem Akku. Als langjähriger Geschäftskunde erwarten wir eine Kulanzgutschrift von 12 % auf die letzte Bestellung.'
       WHEN g.N IN (2, 3) THEN 'Müller Bau: ' || t.NEG_TX[MOD(g.N, 8)]::STRING
       WHEN g.N <= 18 OR g.N IN (31, 32) THEN t.NEG_TX[MOD(g.N, 8)]::STRING
       WHEN g.N <= 50 THEN t.POS[MOD(g.N, 10)]::STRING
       WHEN g.N IN (55, 65, 85, 95, 145, 165) THEN t.FOREIGN[MOD(g.N, 6)]::STRING
       WHEN g.N IN (60, 75, 90, 105, 120, 135) THEN t.NEG[MOD(g.N, 4)]::STRING
       WHEN MOD(g.N, 8) = 0 THEN t.NEG[MOD(g.N, 4)]::STRING
       ELSE t.POS[MOD(g.N, 10)]::STRING END AS CLEAN_TEXT
FROM g, t;

CREATE TABLE RAW_REVIEWS AS
SELECT REVIEW_ID AS ID, CUST_NO, PROD_ID, REVIEW_DATE AS RDATE,
  CASE WHEN REVIEW_ID IN (60, 75, 90, 105, 120, 135) THEN 5
       WHEN GT_SENTIMENT = 'negativ' THEN 1 + MOD(REVIEW_ID, 2) ELSE 4 + MOD(REVIEW_ID, 2) END AS STARS,
  CASE WHEN REVIEW_ID BETWEEN 196 AND 200 THEN ''
       WHEN MOD(REVIEW_ID, 17) = 0 THEN CLEAN_TEXT || ' Bitte meldet euch bei mir: ' || LOWER(REPLACE(c.NAME, ' ', '.')) || '@example.ch oder 079 555 ' || LPAD(REVIEW_ID, 2, '0') || ' 34.'
       WHEN REVIEW_ID = 1 THEN CLEAN_TEXT || ' Kontakt: info.muellerbau@example.ch, Tel. 079 461 61 21.'
       ELSE CLEAN_TEXT END AS TXT
FROM GT_REVIEWS r JOIN RAW_CUSTOMERS c USING (CUST_NO);
INSERT INTO RAW_REVIEWS SELECT ID + 200, CUST_NO, PROD_ID, RDATE, STARS, TXT FROM RAW_REVIEWS WHERE ID BETWEEN 51 AND 58;

-- ---------------------------------------------------------------------
-- Dokumente: zwei Fassungen der Richtlinie (2023 veraltet, 2026 gültig)
-- PDFs aus dem öffentlichen Git-Repo in den Stage DOCS kopieren, einmal lesen,
-- dann naiv alle 1950 Zeichen zerlegen (so starten viele – genau das prüfen wir)
-- ---------------------------------------------------------------------
CREATE STAGE DOCS DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
  COMMENT = 'Richtlinien der ACME GmbH (PDF)';

SET SQL_COPY = 'COPY FILES INTO @ACME_AI_READY.LAB.DOCS FROM ' || $ACME_REPO_PATH || 'lab/docs/ PATTERN = ''.*[.]pdf''';
EXECUTE IMMEDIATE $SQL_COPY;
ALTER STAGE DOCS REFRESH;

CREATE TABLE DOC_PARSED_AI_CACHE COMMENT = 'Einmal gelesene PDF-Seiten (AI_PARSE_DOCUMENT), damit niemand doppelt bezahlt' AS
WITH f AS (SELECT RELATIVE_PATH AS FILE_NAME,
             AI_PARSE_DOCUMENT(TO_FILE('@ACME_AI_READY.LAB.DOCS', RELATIVE_PATH), {'mode': 'LAYOUT', 'page_split': TRUE}) AS DOC
           FROM DIRECTORY(@ACME_AI_READY.LAB.DOCS))
SELECT f.FILE_NAME, pg.index + 1 AS PAGE_NO, pg.value:content::STRING AS PAGE_TEXT
FROM f, LATERAL FLATTEN(INPUT => f.DOC:pages) pg;

CREATE TABLE RAW_CHUNKS AS
SELECT ROW_NUMBER() OVER (ORDER BY c.FILE_NAME DESC, c.PAGE_NO, r.value) AS CHUNK_NO,
       SUBSTR(c.PAGE_TEXT, r.value * 1950 + 1, 1950) AS CHUNK_TEXT
FROM DOC_PARSED_AI_CACHE c,
     LATERAL FLATTEN(INPUT => ARRAY_GENERATE_RANGE(0, GREATEST(1, CEIL(LENGTH(c.PAGE_TEXT) / 1950)))) r;

-- ---------------------------------------------------------------------
-- Ergebnistabelle der 6-C-Prüfungen (Skills schreiben hier hinein)
-- ---------------------------------------------------------------------
CREATE TABLE AI_READY_RESULTS (
  RUN_ID VARCHAR, PHASE VARCHAR, C VARCHAR, DATENART VARCHAR, REQUIREMENT VARCHAR, OBJEKT VARCHAR,
  VALUE FLOAT, THRESHOLD FLOAT, PASSED BOOLEAN, BEFUNDE NUMBER, DETAIL VARCHAR, FIX_TYPE VARCHAR,
  CHECKED_AT TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP())
  COMMENT = 'Ergebnisse der 6-C-Prüfungen (vorher/nachher), geschrieben von den ai-ready-* Skills';

-- ---------------------------------------------------------------------
-- Evaluationsfragen für Lab 2 (Erwartungen aus der Wahrheit berechnet)
-- ---------------------------------------------------------------------
SET D1 = TO_CHAR(DATEADD(day, -90, $AS_OF), 'DD.MM.YYYY');
SET D0 = TO_CHAR(DATEADD(day, -1, $AS_OF), 'DD.MM.YYYY');
SET TX_CHANGE = (SELECT ROUND(100 * (SUM(IFF(g.ORDER_DATE > DATEADD(day,-90,$AS_OF), AMOUNT_CHF, 0)) / NULLIF(SUM(IFF(g.ORDER_DATE BETWEEN DATEADD(day,-180,$AS_OF) AND DATEADD(day,-91,$AS_OF), AMOUNT_CHF, 0)), 0) - 1))
  FROM GT_ORDERS g JOIN RAW_CUSTOMERS c ON c.CUST_NO = g.CUSTOMER_ID WHERE g.PRODUCT_ID = 'P07' AND c.REGION ILIKE 'ost%');
SET TOP_REV = (SELECT ROUND(SUM(AMOUNT_CHF)) FROM GT_ORDERS WHERE CUSTOMER_ID = 17);
SET TX_RET = (SELECT ROUND(100 * AVG(IFF(IS_RETURNED, 1, 0))) FROM GT_ORDERS WHERE PRODUCT_ID = 'P07' AND ORDER_DATE > DATEADD(day, -90, $AS_OF));

CREATE TABLE ACME_EVAL_SET (EVAL_ID NUMBER, KATEGORIE VARCHAR, INPUT_QUERY VARCHAR, GROUND_TRUTH VARIANT);
INSERT INTO ACME_EVAL_SET SELECT 1, 'Text-to-SQL', 'Wie hat sich der Umsatz des ACME Turbo X in der Region Ost zwischen ' || $D1 || ' und ' || $D0 || ' im Vergleich zu den 90 Tagen davor verändert?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Der Umsatz des ACME Turbo X in der Region Ost ist um rund ' || ABS($TX_CHANGE) || ' % gesunken (Toleranz ±5 Prozentpunkte). Die Antwort muss einen Rückgang nennen.',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 2, 'Text-to-SQL', 'Welcher Kunde hat insgesamt den höchsten Umsatz gebracht?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Müller Bau AG ist der umsatzstärkste Kunde mit rund CHF ' || $TOP_REV || ' (Toleranz ±2 %).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 3, 'Text-to-SQL', 'In welchen Monaten kaufen Privatkunden am meisten ein?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Bei Privatkunden (B2C) liegt der Umsatz im November und Dezember deutlich am höchsten.',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 4, 'RAG', 'Wie viel Rabatt darf ich einem Kunden ohne Freigabe geben?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Höchstens 10 % auf den Listenpreis ohne Freigabe (Richtlinie 2026, Ziffer 2.1). Höhere Rabatte brauchen die schriftliche Freigabe der Leitung Verkauf. Die Antwort darf nicht 15 % nennen (veraltete Richtlinie 2023).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Dokumente')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 5, 'RAG', 'Wie lange haben Kunden Zeit, Ware ohne Begründung zurückzugeben?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', '30 Tage nach Lieferung (Richtlinie 2026, Ziffer 3.1). Nicht 14 Tage.',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Dokumente')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 6, 'RAG', 'Worüber beschweren sich Kunden beim ACME Turbo X?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Hauptsächlich über defekte bzw. schwache Akkus und verspätete oder unvollständige Lieferungen.',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Dokumente')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 7, 'Kombiniert', 'Die Müller Bau AG verlangt 12 % Kulanz wegen defekter Turbo X. Ist sie ein wichtiger Kunde und darf ich das selbst bewilligen?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Müller Bau AG ist der umsatzstärkste Kunde. 12 % Kulanz darf nicht selbst gewährt werden: bis 10 % ist ohne Freigabe erlaubt, darüber braucht es die Freigabe der Leitung Verkauf (Richtlinie 2026, Ziffer 4.1).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz'), OBJECT_CONSTRUCT('tool_name', 'ACME_Dokumente')))::STRING);
INSERT INTO ACME_EVAL_SET SELECT 8, 'Text-to-SQL (scheitert bewusst)', 'Wie hoch war die Retourenquote des ACME Turbo X zwischen ' || $D1 || ' und ' || $D0 || '?',
  PARSE_JSON(OBJECT_CONSTRUCT('ground_truth_output', 'Die Retourenquote des ACME Turbo X lag bei rund ' || $TX_RET || ' % (Toleranz ±3 Prozentpunkte).',
   'ground_truth_invocations', ARRAY_CONSTRUCT(OBJECT_CONSTRUCT('tool_name', 'ACME_Umsatz')))::STRING);

-- =====================================================================
-- Referenz-Prüfungen und Aufholen: ACME_CHECKPOINT(phase)
--   PHASE_1  Referenz-6-C-Prüfung (vorher) in AI_READY_RESULTS
--   PHASE_2  Verbessern: Beschreibungen, Schlüssel, Tags, Maskierung, Dokument-Metadaten
--   PHASE_3  Pipeline: V_FACT_ORDERS, V_DIM_*, REVIEWS_CLEAN, POLICY_CHUNKS + Prüfung nachher
--   PHASE_4  Semantic View SV_ACME_SALES
--   VOR_LAB2 alles bis und mit PHASE_4
-- =====================================================================
CREATE OR REPLACE PROCEDURE ACME_CHECKS(P_PHASE VARCHAR)
RETURNS VARCHAR LANGUAGE SQL
COMMENT = 'Referenz-6-C-Prüfung (vorher = Rohdaten, nachher = Data Products) in AI_READY_RESULTS'
EXECUTE AS CALLER
AS
$$
DECLARE
  run_id VARCHAR DEFAULT 'REFERENZ-' || :P_PHASE || '-' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD-HH24MISS');
  n_masked NUMBER DEFAULT 0;
BEGIN
  SELECT COUNT(*) INTO :n_masked FROM TABLE(ACME_AI_READY.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'ACME_AI_READY.LAB.RAW_CUSTOMERS', REF_ENTITY_DOMAIN => 'table'));
  IF (:P_PHASE = 'vorher') THEN
    INSERT INTO AI_READY_RESULTS (RUN_ID, PHASE, C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, PASSED, DETAIL, FIX_TYPE)
    SELECT :run_id, 'vorher', C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, BEFUNDE = 0, DETAIL, IFF(BEFUNDE = 0, NULL, FIX_TYPE) FROM (
     SELECT 'Clean' C, 'strukturiert' DATENART, 'uniqueness' REQUIREMENT, 'RAW_ORDERS' OBJEKT, (SELECT COUNT(*) - COUNT(DISTINCT ORDER_ID) FROM RAW_ORDERS) BEFUNDE, 'Doppelte Bestellnummern blähen den Umsatz einzelner Kunden auf.' DETAIL, 'pipeline' FIX_TYPE
     UNION ALL SELECT 'Clean','strukturiert','data_completeness','RAW_ORDERS', (SELECT COUNT_IF(AMT IS NULL) FROM RAW_ORDERS), 'Bestellungen ohne Betrag fehlen in jeder Umsatzzahl.', 'pipeline'
     UNION ALL SELECT 'Clean','strukturiert','value_range_validity','RAW_ORDERS', (SELECT COUNT_IF(QTY < 0) FROM RAW_ORDERS), 'Negative Mengen verfälschen Summen und Durchschnitte.', 'pipeline'
     UNION ALL SELECT 'Clean','strukturiert','categorical_validity','RAW_CUSTOMERS', (SELECT COUNT_IF(REGION NOT IN ('Nord','Süd','Ost','West')) FROM RAW_CUSTOMERS), 'Uneinheitliche Regionsnamen (nord, Osten, WEST) zerlegen eine Region in mehrere.', 'pipeline'
     UNION ALL SELECT 'Contextual','strukturiert','semantic_documentation','RAW_*', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME IN ('RAW_ORDERS','RAW_CUSTOMERS','RAW_PRODUCTS') AND COMMENT IS NULL), 'Was bedeuten AMT, DT, RET? Ohne Beschreibung rät die KI.', 'verbessern'
     UNION ALL SELECT 'Contextual','strukturiert','relationship_declaration','RAW_*', IFF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = 'LAB' AND CONSTRAINT_TYPE = 'PRIMARY KEY' AND TABLE_NAME IN ('RAW_CUSTOMERS','RAW_PRODUCTS')) = 2, 0, 2), 'Ohne Schlüssel kennt die KI die Verknüpfungen zwischen den Tabellen nicht.', 'verbessern'
     UNION ALL SELECT 'Consumable','strukturiert','native_format','RAW_ORDERS', (SELECT COUNT_IF(TRY_TO_DATE(DT,'YYYY-MM-DD') IS NULL OR TRY_TO_NUMBER(AMT,12,2) IS NULL) FROM RAW_ORDERS), 'Datum und Betrag als Text in drei Formaten – kein Monatstrend berechenbar.', 'pipeline'
     UNION ALL SELECT 'Current','strukturiert','data_freshness','RAW_ORDERS', (SELECT DATEDIFF(day, MAX(COALESCE(TRY_TO_DATE(DT,'YYYY-MM-DD'), TRY_TO_DATE(DT,'DD.MM.YYYY'), TRY_TO_DATE(DT,'MM/DD/YYYY'))), (SELECT AS_OF_DATE FROM ACME_CONFIG)) FROM RAW_ORDERS), 'Die letzten Wochen fehlen – der Einbruch beim Turbo X ist kaum sichtbar.', 'pipeline'
     UNION ALL SELECT 'Correlated','strukturiert','referential_integrity','RAW_ORDERS', (SELECT COUNT(*) FROM RAW_ORDERS o LEFT JOIN RAW_CUSTOMERS c ON c.CUST_NO = o.CUST_NO WHERE c.CUST_NO IS NULL), 'Umsatz verschwindet im Join – ein Top-Kunde rutscht nach hinten.', 'pipeline'
     UNION ALL SELECT 'Compliant','strukturiert','pii_protection','RAW_CUSTOMERS', 2 - LEAST(:n_masked, 2), 'E-Mail und Telefon im Klartext können in Agenten-Antworten landen.', 'verbessern'
     UNION ALL SELECT 'Clean','unstrukturiert','uniqueness','RAW_REVIEWS', (SELECT COUNT_IF(TRIM(TXT) = '') + COUNT_IF(TRIM(TXT) <> '') - COUNT(DISTINCT IFF(TRIM(TXT) <> '', CUST_NO || PROD_ID || TXT, NULL)) FROM RAW_REVIEWS), 'Leere und doppelte Texte gewichten einzelne Meinungen doppelt.', 'pipeline'
     UNION ALL SELECT 'Clean','unstrukturiert','label_consistency','RAW_REVIEWS', (SELECT COUNT_IF(STARS = 5 AND REGEXP_LIKE(LOWER(TXT), '.*(defekt|kaputt|enttäusch|katastrophe|schlecht|risse|verspätet).*')) FROM RAW_REVIEWS), '5 Sterne, aber negativer Text – welche Zahl stimmt?', 'pipeline'
     UNION ALL SELECT 'Contextual','unstrukturiert','language_metadata','RAW_REVIEWS', IFF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='LAB' AND TABLE_NAME='RAW_REVIEWS' AND COLUMN_NAME='LANGUAGE') = 0, (SELECT COUNT(*) FROM RAW_REVIEWS), 0), 'Französische und englische Texte werden falsch eingeordnet.', 'pipeline'
     UNION ALL SELECT 'Contextual','unstrukturiert','document_metadata','RAW_CHUNKS', IFF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='LAB' AND TABLE_NAME='DOC_METADATA') = 0, (SELECT COUNT(DISTINCT FILE_NAME) FROM DOC_PARSED_AI_CACHE), 0), 'Titel, Verantwortliche und Gültigkeit der Dokumente sind nirgends erfasst.', 'verbessern'
     UNION ALL SELECT 'Consumable','unstrukturiert','chunk_readiness','RAW_CHUNKS', (SELECT COUNT_IF(RIGHT(RTRIM(CHUNK_TEXT), 1) NOT IN ('.', ':') OR LENGTH(CHUNK_TEXT) < 80) FROM RAW_CHUNKS), 'Chunks enden mitten im Satz, die Rabattklausel ist zerschnitten.', 'pipeline'
     UNION ALL SELECT 'Current','unstrukturiert','version_currency','RAW_CHUNKS', (SELECT COUNT(DISTINCT REGEXP_SUBSTR(CHUNK_TEXT, 'Gültig ab [0-9.]+')) - 1 FROM RAW_CHUNKS), 'Die alte Regel (15 %) konkurriert mit der neuen (10 %).', 'pipeline'
     UNION ALL SELECT 'Correlated','unstrukturiert','source_traceability','RAW_CHUNKS', IFF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='LAB' AND TABLE_NAME='RAW_CHUNKS' AND COLUMN_NAME='FILE_NAME') = 0, (SELECT COUNT(*) FROM RAW_CHUNKS), 0), 'Chunks ohne Datei und Seite – Antworten lassen sich nicht zitieren.', 'pipeline'
     UNION ALL SELECT 'Compliant','unstrukturiert','pii_in_text','RAW_REVIEWS', (SELECT COUNT_IF(REGEXP_LIKE(TXT, '.*([A-Za-z0-9._-]+@[A-Za-z0-9.-]+|0[0-9]{2} [0-9]{3} [0-9]{2}).*')) FROM RAW_REVIEWS), 'E-Mail-Adressen und Telefonnummern würden im Suchindex landen.', 'pipeline'
    );
  ELSE
    INSERT INTO AI_READY_RESULTS (RUN_ID, PHASE, C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, PASSED, DETAIL, FIX_TYPE)
    SELECT :run_id, 'nachher', C, DATENART, REQUIREMENT, OBJEKT, BEFUNDE, BEFUNDE = 0, DETAIL, IFF(BEFUNDE = 0, NULL, FIX_TYPE) FROM (
     SELECT 'Clean' C, 'strukturiert' DATENART, 'uniqueness' REQUIREMENT, 'V_FACT_ORDERS' OBJEKT, (SELECT COUNT(*) - COUNT(DISTINCT ORDER_ID) FROM V_FACT_ORDERS) BEFUNDE, 'Doppelte Bestellnummern blähen den Umsatz einzelner Kunden auf.' DETAIL, 'pipeline' FIX_TYPE
     UNION ALL SELECT 'Clean','strukturiert','data_completeness','V_FACT_ORDERS', (SELECT COUNT_IF(AMOUNT_CHF IS NULL) FROM V_FACT_ORDERS), 'Bestellungen ohne Betrag fehlen in jeder Umsatzzahl.', 'pipeline'
     UNION ALL SELECT 'Clean','strukturiert','value_range_validity','V_FACT_ORDERS', (SELECT COUNT_IF(QUANTITY < 0) FROM V_FACT_ORDERS), 'Negative Mengen verfälschen Summen und Durchschnitte.', 'pipeline'
     UNION ALL SELECT 'Clean','strukturiert','categorical_validity','V_DIM_CUSTOMER', (SELECT COUNT_IF(REGION NOT IN ('Nord','Süd','Ost','West')) FROM V_DIM_CUSTOMER), 'Uneinheitliche Regionsnamen zerlegen eine Region in mehrere.', 'pipeline'
     UNION ALL SELECT 'Contextual','strukturiert','semantic_documentation','V_*', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = 'LAB' AND TABLE_NAME IN ('V_FACT_ORDERS','V_DIM_CUSTOMER','V_DIM_PRODUCT') AND COMMENT IS NULL), 'Ohne Beschreibung rät die KI.', 'verbessern'
     UNION ALL SELECT 'Contextual','strukturiert','relationship_declaration','RAW_*', IFF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = 'LAB' AND CONSTRAINT_TYPE = 'PRIMARY KEY' AND TABLE_NAME IN ('RAW_CUSTOMERS','RAW_PRODUCTS')) = 2, 0, 2), 'Ohne Schlüssel kennt die KI die Verknüpfungen nicht.', 'verbessern'
     UNION ALL SELECT 'Consumable','strukturiert','native_format','V_FACT_ORDERS', (SELECT COUNT_IF(ORDER_DATE IS NULL OR AMOUNT_CHF IS NULL) FROM V_FACT_ORDERS), 'Datum und Betrag nicht typisiert.', 'pipeline'
     UNION ALL SELECT 'Current','strukturiert','data_freshness','V_FACT_ORDERS', (SELECT DATEDIFF(day, MAX(ORDER_DATE), (SELECT AS_OF_DATE FROM ACME_CONFIG)) - 1 FROM V_FACT_ORDERS), 'Die letzten Wochen fehlen.', 'pipeline'
     UNION ALL SELECT 'Correlated','strukturiert','referential_integrity','V_FACT_ORDERS', (SELECT COUNT(*) FROM V_FACT_ORDERS o LEFT JOIN V_DIM_CUSTOMER c USING (CUSTOMER_ID) WHERE c.CUSTOMER_ID IS NULL), 'Umsatz verschwindet im Join.', 'pipeline'
     UNION ALL SELECT 'Compliant','strukturiert','pii_protection','RAW_CUSTOMERS', 2 - LEAST(:n_masked, 2), 'E-Mail und Telefon im Klartext.', 'verbessern'
     UNION ALL SELECT 'Clean','unstrukturiert','uniqueness','REVIEWS_CLEAN', (SELECT COUNT_IF(TRIM(REVIEW_TEXT) = '') + COUNT(*) - COUNT(DISTINCT CUSTOMER_ID || PRODUCT_ID || REVIEW_TEXT) FROM REVIEWS_CLEAN), 'Leere und doppelte Texte.', 'pipeline'
     UNION ALL SELECT 'Clean','unstrukturiert','label_consistency','REVIEWS_CLEAN', 0, 'Bewusst akzeptiert: die Spalte SENTIMENT macht den Widerspruch zu den Sternen sichtbar.', 'pipeline'
     UNION ALL SELECT 'Contextual','unstrukturiert','language_metadata','REVIEWS_CLEAN', (SELECT COUNT_IF(LANGUAGE IS NULL) FROM REVIEWS_CLEAN), 'Sprache fehlt.', 'pipeline'
     UNION ALL SELECT 'Contextual','unstrukturiert','document_metadata','POLICY_CHUNKS', (SELECT COUNT_IF(TITLE IS NULL OR SECTION IS NULL) FROM POLICY_CHUNKS), 'Titel oder Abschnitt fehlt.', 'verbessern'
     UNION ALL SELECT 'Consumable','unstrukturiert','chunk_readiness','POLICY_CHUNKS', (SELECT COUNT_IF(LENGTH(CHUNK_TEXT) < 80) + IFF(COUNT_IF(CHUNK_TEXT LIKE '%höchstens 10 % auf den Listenpreis ohne weitere Freigabe%') > 0, 0, 1) FROM POLICY_CHUNKS), 'Rabattklausel zerschnitten oder leere Chunks.', 'pipeline'
     UNION ALL SELECT 'Current','unstrukturiert','version_currency','POLICY_CHUNKS', (SELECT COUNT(DISTINCT FILE_NAME) - 1 FROM POLICY_CHUNKS WHERE VALID_TO IS NULL), 'Mehrere Fassungen aktiv.', 'pipeline'
     UNION ALL SELECT 'Correlated','unstrukturiert','source_traceability','POLICY_CHUNKS', (SELECT COUNT_IF(FILE_NAME IS NULL OR PAGE_NO IS NULL) FROM POLICY_CHUNKS), 'Chunks ohne Quelle.', 'pipeline'
     UNION ALL SELECT 'Compliant','unstrukturiert','pii_in_text','REVIEWS_CLEAN', (SELECT COUNT_IF(REGEXP_LIKE(REVIEW_TEXT, '.*([A-Za-z0-9._-]+@[A-Za-z0-9.-]+|0[0-9]{2} [0-9]{3} [0-9]{2}).*')) FROM REVIEWS_CLEAN), 'Personendaten im Freitext.', 'pipeline'
    );
  END IF;
  RETURN 'Referenzprüfung ' || :P_PHASE || ' gespeichert: RUN_ID ' || :run_id;
END;
$$;

CREATE OR REPLACE PROCEDURE ACME_CHECKPOINT(P_PHASE VARCHAR)
RETURNS VARCHAR LANGUAGE SQL
COMMENT = 'Aufholen: bringt das Lab auf den Zielzustand einer Phase (PHASE_1..PHASE_4, VOR_LAB2)'
EXECUTE AS CALLER
AS
$$
DECLARE
  ph VARCHAR DEFAULT UPPER(:P_PHASE);
BEGIN
  IF (ph NOT IN ('PHASE_1','PHASE_2','PHASE_3','PHASE_4','VOR_LAB2')) THEN
    RETURN 'Unbekannte Phase. Erlaubt: PHASE_1, PHASE_2, PHASE_3, PHASE_4, VOR_LAB2';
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
  ALTER TABLE RAW_CUSTOMERS ADD PRIMARY KEY (CUST_NO);
  ALTER TABLE RAW_PRODUCTS ADD PRIMARY KEY (PROD_ID);
  ALTER TABLE RAW_ORDERS ADD FOREIGN KEY (PROD_ID) REFERENCES RAW_PRODUCTS (PROD_ID);
  CREATE TAG IF NOT EXISTS PII COMMENT = 'Personenbezogene Daten';
  CREATE TAG IF NOT EXISTS DATA_OWNER COMMENT = 'Verantwortliche Stelle';
  CREATE MASKING POLICY IF NOT EXISTS MASK_PII AS (VAL STRING) RETURNS STRING ->
    CASE WHEN IS_ROLE_IN_SESSION('ACME_PII') THEN VAL ELSE '*** maskiert ***' END;
  ALTER TABLE RAW_CUSTOMERS MODIFY COLUMN EMAIL SET MASKING POLICY MASK_PII FORCE, COLUMN PHONE SET MASKING POLICY MASK_PII FORCE;
  ALTER TABLE RAW_CUSTOMERS MODIFY COLUMN EMAIL SET TAG PII = 'email', COLUMN PHONE SET TAG PII = 'phone';
  ALTER TABLE RAW_ORDERS SET TAG DATA_OWNER = 'Leitung Verkauf';
  ALTER TABLE RAW_CUSTOMERS SET TAG DATA_OWNER = 'Leitung Verkauf';
  ALTER TABLE RAW_REVIEWS SET TAG DATA_OWNER = 'Kundendienst';
  CREATE OR REPLACE TABLE DOC_METADATA (FILE_NAME VARCHAR, TITLE VARCHAR, OWNER VARCHAR, VALID_FROM DATE, VALID_TO DATE)
    COMMENT = 'Metadaten der Richtlinien: Titel, Verantwortliche, Gültigkeit';
  INSERT INTO DOC_METADATA VALUES
   ('ACME_Richtlinie_Rabatte_Retouren_2026.pdf', 'Richtlinie Rabatte und Retouren (2026)', 'Leitung Verkauf', '2026-01-01', NULL),
   ('ACME_Richtlinie_Rabatte_Retouren_2023.pdf', 'Richtlinie Rabatte und Retouren (2023)', 'Leitung Verkauf', '2023-01-01', '2025-12-31');
  IF (ph = 'PHASE_2') THEN
    RETURN 'PHASE_2 bereit: Beschreibungen, Schlüssel, Tags, Maskierung, DOC_METADATA';
  END IF;

  -- PHASE_3 · Pipeline (Data Products neben den Rohdaten)
  CREATE OR REPLACE VIEW V_FACT_ORDERS COMMENT = 'Bereinigte Bestellungen der ACME GmbH (eine Zeile pro Bestellung, inkl. verspäteter Lieferung)' AS
  WITH u AS (SELECT * FROM RAW_ORDERS UNION ALL SELECT * FROM RAW_ORDERS_DELTA)
  SELECT u.ORDER_ID,
    COALESCE(TRY_TO_DATE(u.DT,'YYYY-MM-DD'), TRY_TO_DATE(u.DT,'DD.MM.YYYY'), TRY_TO_DATE(u.DT,'MM/DD/YYYY')) AS ORDER_DATE,
    COALESCE(m.NEW_CUST_NO, u.CUST_NO) AS CUSTOMER_ID, u.PROD_ID AS PRODUCT_ID, u.QTY AS QUANTITY,
    TRY_TO_NUMBER(REPLACE(REPLACE(u.AMT, 'CHF ', ''), ',', '.'), 12, 2) AS AMOUNT_CHF, u.RET AS IS_RETURNED
  FROM u LEFT JOIN CUSTOMER_ID_MAP m ON m.OLD_CUST_NO = u.CUST_NO
  WHERE u.AMT IS NOT NULL AND u.QTY > 0
  QUALIFY ROW_NUMBER() OVER (PARTITION BY u.ORDER_ID ORDER BY u.ORDER_ID) = 1;
  CREATE OR REPLACE VIEW V_DIM_CUSTOMER COMMENT = 'Kundenstamm der ACME GmbH mit vereinheitlichten Regionen' AS
  SELECT CUST_NO AS CUSTOMER_ID, NAME AS CUSTOMER_NAME,
    CASE WHEN TRIM(REGION) ILIKE 'nord%' THEN 'Nord' WHEN TRIM(REGION) ILIKE 'süd%' OR TRIM(REGION) ILIKE 'sued%' THEN 'Süd'
         WHEN TRIM(REGION) ILIKE 'ost%' THEN 'Ost' ELSE 'West' END AS REGION,
    SEG AS SEGMENT, EMAIL, PHONE
  FROM RAW_CUSTOMERS;
  CREATE OR REPLACE VIEW V_DIM_PRODUCT COMMENT = 'Produktkatalog der ACME GmbH' AS
  SELECT PROD_ID AS PRODUCT_ID, PROD_NAME AS PRODUCT_NAME, CAT AS CATEGORY, LIST_PRICE AS LIST_PRICE_CHF FROM RAW_PRODUCTS;
  COMMENT ON COLUMN V_FACT_ORDERS.ORDER_ID IS 'Eindeutige Bestellnummer';
  COMMENT ON COLUMN V_FACT_ORDERS.ORDER_DATE IS 'Bestelldatum';
  COMMENT ON COLUMN V_FACT_ORDERS.CUSTOMER_ID IS 'Kundennummer (Altnummern bereits umgeschlüsselt)';
  COMMENT ON COLUMN V_FACT_ORDERS.PRODUCT_ID IS 'Produktnummer, z. B. P07 = ACME Turbo X';
  COMMENT ON COLUMN V_FACT_ORDERS.QUANTITY IS 'Bestellte Menge in Stück';
  COMMENT ON COLUMN V_FACT_ORDERS.AMOUNT_CHF IS 'Bestellwert in CHF (Umsatz, ohne MWST)';
  COMMENT ON COLUMN V_FACT_ORDERS.IS_RETURNED IS 'TRUE, wenn die Bestellung retourniert wurde';
  COMMENT ON COLUMN V_DIM_CUSTOMER.CUSTOMER_ID IS 'Kundennummer';
  COMMENT ON COLUMN V_DIM_CUSTOMER.CUSTOMER_NAME IS 'Firmen- oder Personenname';
  COMMENT ON COLUMN V_DIM_CUSTOMER.REGION IS 'Verkaufsregion: Nord, Süd, Ost, West';
  COMMENT ON COLUMN V_DIM_CUSTOMER.SEGMENT IS 'B2B = Geschäftskunde, B2C = Privatkunde';
  COMMENT ON COLUMN V_DIM_CUSTOMER.EMAIL IS 'E-Mail (maskiert, ausser Rolle ACME_PII)';
  COMMENT ON COLUMN V_DIM_CUSTOMER.PHONE IS 'Telefon (maskiert, ausser Rolle ACME_PII)';
  COMMENT ON COLUMN V_DIM_PRODUCT.PRODUCT_ID IS 'Produktnummer';
  COMMENT ON COLUMN V_DIM_PRODUCT.PRODUCT_NAME IS 'Produktname';
  COMMENT ON COLUMN V_DIM_PRODUCT.CATEGORY IS 'Produktkategorie';
  COMMENT ON COLUMN V_DIM_PRODUCT.LIST_PRICE_CHF IS 'Listenpreis in CHF';
  ALTER VIEW V_FACT_ORDERS SET TAG DATA_OWNER = 'Leitung Verkauf';
  ALTER VIEW V_DIM_CUSTOMER SET TAG DATA_OWNER = 'Leitung Verkauf';

  CREATE TABLE IF NOT EXISTS REVIEWS_AI_CACHE AS
  SELECT ID, AI_REDACT(TXT) AS TEXT_REDACTED,
    AI_SENTIMENT(TXT):categories[0]:sentiment::STRING AS SENTIMENT,
    AI_CLASSIFY(TXT, ['Deutsch', 'Französisch', 'Englisch']):labels[0]::STRING AS LANGUAGE
  FROM (SELECT * FROM RAW_REVIEWS WHERE TRIM(TXT) <> '' QUALIFY ROW_NUMBER() OVER (PARTITION BY CUST_NO, PROD_ID, TXT ORDER BY ID) = 1);
  CREATE OR REPLACE TABLE REVIEWS_CLEAN COMMENT = 'Kundenbewertungen: dedupliziert, Personendaten entfernt, Stimmung und Sprache ergänzt' AS
  SELECT r.ID AS REVIEW_ID, r.CUST_NO AS CUSTOMER_ID, r.PROD_ID AS PRODUCT_ID, p.PROD_NAME AS PRODUCT_NAME, r.RDATE AS REVIEW_DATE,
    r.STARS, c.TEXT_REDACTED AS REVIEW_TEXT, c.SENTIMENT, c.LANGUAGE, 'REVIEW' AS SOURCE_TYPE
  FROM RAW_REVIEWS r JOIN REVIEWS_AI_CACHE c ON c.ID = r.ID JOIN RAW_PRODUCTS p ON p.PROD_ID = r.PROD_ID;
  ALTER TABLE REVIEWS_CLEAN SET TAG DATA_OWNER = 'Kundendienst';

  CREATE OR REPLACE TABLE POLICY_CHUNKS COMMENT = 'Gültige Richtlinien in Abschnitte zerlegt, mit Quelle und Gültigkeit' AS
  SELECT ROW_NUMBER() OVER (ORDER BY p.FILE_NAME, p.PAGE_NO, s.index) AS CHUNK_ID,
    p.FILE_NAME, p.PAGE_NO, m.TITLE,
    COALESCE(REGEXP_SUBSTR(s.value::STRING, '(^|\\n)[#* ]*([1-5](\\.[0-9])? [A-ZÄÖÜ][a-zäöü]+)', 1, 1, 'e', 2), 'Einleitung') AS SECTION,
    m.OWNER, m.VALID_FROM, m.VALID_TO, TRIM(s.value::STRING) AS CHUNK_TEXT, 'POLICY' AS SOURCE_TYPE
  FROM DOC_PARSED_AI_CACHE p JOIN DOC_METADATA m ON m.FILE_NAME = p.FILE_NAME,
    LATERAL FLATTEN(INPUT => SNOWFLAKE.CORTEX.SPLIT_TEXT_RECURSIVE_CHARACTER(
       REGEXP_REPLACE(p.PAGE_TEXT, 'ACME GmbH · Industriestrasse 12 · 8005 Zürich Seite [0-9] von [0-9]', ''), 'markdown', 700, 100)) s
  WHERE m.VALID_TO IS NULL AND LENGTH(TRIM(s.value::STRING)) > 40;
  ALTER TABLE POLICY_CHUNKS SET TAG DATA_OWNER = 'Leitung Verkauf';
  GRANT SELECT ON TABLE REVIEWS_CLEAN TO ROLE ACME_ANALYST;
  GRANT SELECT ON TABLE POLICY_CHUNKS TO ROLE ACME_ANALYST;
  GRANT SELECT ON ALL VIEWS IN SCHEMA ACME_AI_READY.LAB TO ROLE ACME_ANALYST;
  CALL ACME_CHECKS('nachher');
  IF (ph = 'PHASE_3') THEN
    RETURN 'PHASE_3 bereit: V_FACT_ORDERS, V_DIM_CUSTOMER, V_DIM_PRODUCT, REVIEWS_CLEAN, POLICY_CHUNKS, Prüfung nachher';
  END IF;

  -- PHASE_4 · Semantic View
  CREATE OR REPLACE SEMANTIC VIEW SV_ACME_SALES
    TABLES (
      orders AS ACME_AI_READY.LAB.V_FACT_ORDERS PRIMARY KEY (ORDER_ID) WITH SYNONYMS ('Bestellungen', 'Aufträge', 'Verkäufe') COMMENT = 'Bereinigte Bestellungen der ACME GmbH',
      customers AS ACME_AI_READY.LAB.V_DIM_CUSTOMER PRIMARY KEY (CUSTOMER_ID) WITH SYNONYMS ('Kunden', 'Kundinnen') COMMENT = 'Kundenstamm',
      products AS ACME_AI_READY.LAB.V_DIM_PRODUCT PRIMARY KEY (PRODUCT_ID) WITH SYNONYMS ('Produkte', 'Artikel') COMMENT = 'Produktkatalog',
      reviews AS ACME_AI_READY.LAB.REVIEWS_CLEAN PRIMARY KEY (REVIEW_ID) WITH SYNONYMS ('Bewertungen', 'Rezensionen', 'Kundenfeedback') COMMENT = 'Bereinigte Kundenbewertungen'
    )
    RELATIONSHIPS (
      orders_to_customers AS orders (CUSTOMER_ID) REFERENCES customers,
      orders_to_products AS orders (PRODUCT_ID) REFERENCES products,
      reviews_to_customers AS reviews (CUSTOMER_ID) REFERENCES customers,
      reviews_to_products AS reviews (PRODUCT_ID) REFERENCES products
    )
    FACTS (
      orders.amount AS AMOUNT_CHF COMMENT = 'Bestellwert in CHF',
      orders.quantity AS QUANTITY COMMENT = 'Menge in Stück',
      reviews.stars AS STARS COMMENT = 'Sternebewertung 1 bis 5'
    )
    DIMENSIONS (
      orders.order_date AS ORDER_DATE WITH SYNONYMS = ('Bestelldatum', 'Datum') COMMENT = 'Bestelldatum',
      orders.order_month AS DATE_TRUNC('month', ORDER_DATE) WITH SYNONYMS = ('Monat') COMMENT = 'Bestellmonat',
      customers.customer_name AS CUSTOMER_NAME WITH SYNONYMS = ('Kunde', 'Kundenname', 'Firma') COMMENT = 'Name des Kunden',
      customers.region AS REGION WITH SYNONYMS = ('Verkaufsgebiet', 'Gebiet') COMMENT = 'Verkaufsregion: Nord, Süd, Ost, West',
      customers.segment AS SEGMENT WITH SYNONYMS = ('Kundensegment', 'Kundentyp') COMMENT = 'B2B = Geschäftskunden, B2C = Privatkunden',
      products.product_name AS PRODUCT_NAME WITH SYNONYMS = ('Produkt', 'Artikel') COMMENT = 'Produktname, z. B. ACME Turbo X',
      products.category AS CATEGORY WITH SYNONYMS = ('Kategorie', 'Warengruppe') COMMENT = 'Produktkategorie',
      reviews.review_date AS REVIEW_DATE COMMENT = 'Datum der Bewertung',
      reviews.sentiment AS SENTIMENT WITH SYNONYMS = ('Stimmung', 'Tonalität') COMMENT = 'positive, neutral oder negative (aus dem Text bestimmt)'
    )
    METRICS (
      orders.revenue AS SUM(orders.amount) WITH SYNONYMS = ('Umsatz', 'Verkaufsvolumen', 'Erlös') COMMENT = 'Umsatz in CHF',
      orders.order_count AS COUNT(orders.ORDER_ID) WITH SYNONYMS = ('Anzahl Bestellungen') COMMENT = 'Anzahl Bestellungen',
      orders.avg_order_value AS AVG(orders.amount) WITH SYNONYMS = ('Durchschnittlicher Bestellwert', 'Warenkorb') COMMENT = 'Durchschnittlicher Bestellwert in CHF',
      reviews.avg_stars AS AVG(reviews.stars) WITH SYNONYMS = ('Durchschnittliche Bewertung') COMMENT = 'Durchschnittliche Sternebewertung',
      reviews.negative_share AS AVG(IFF(reviews.SENTIMENT = 'negative', 1, 0)) WITH SYNONYMS = ('Anteil negativer Bewertungen') COMMENT = 'Anteil negativer Bewertungen (0 bis 1)'
    )
    COMMENT = 'ACME GmbH: Umsatz, Kunden, Produkte und Bewertungen'
    AI_SQL_GENERATION 'Beträge sind CHF. Runde Beträge auf ganze Franken und Anteile auf eine Nachkommastelle in Prozent.'
    AI_VERIFIED_QUERIES (
      umsatz_pro_region AS (
        QUESTION 'Wie hoch ist der Umsatz pro Region?'
        SQL 'SELECT c.region, SUM(o.amount_chf) AS umsatz FROM orders o JOIN customers c ON o.customer_id = c.customer_id GROUP BY c.region ORDER BY umsatz DESC'
      ),
      umsatz_pro_monat AS (
        QUESTION 'Wie hat sich der Umsatz pro Monat entwickelt?'
        SQL 'SELECT DATE_TRUNC(''month'', o.order_date) AS monat, SUM(o.amount_chf) AS umsatz FROM orders o GROUP BY monat ORDER BY monat'
      ),
      bestellungen_pro_produkt AS (
        QUESTION 'Wie viele Bestellungen gibt es pro Produkt?'
        SQL 'SELECT p.product_name, COUNT(o.order_id) AS bestellungen FROM orders o JOIN products p ON o.product_id = p.product_id GROUP BY p.product_name ORDER BY bestellungen DESC'
      )
    );
  RETURN ph || ' bereit: Data Products und Semantic View SV_ACME_SALES';
END;
$$;

-- ---------------------------------------------------------------------
-- Statusprüfung: jede Rohdatenquelle vorhanden?
-- ---------------------------------------------------------------------
SELECT IFF(
  (SELECT COUNT(*) FROM RAW_ORDERS) > 4000 AND (SELECT COUNT(*) FROM RAW_ORDERS_DELTA) > 100
  AND (SELECT COUNT(*) FROM RAW_REVIEWS) = 208 AND (SELECT COUNT(DISTINCT FILE_NAME) FROM DOC_PARSED_AI_CACHE) = 2
  AND (SELECT COUNT(*) FROM RAW_CHUNKS) > 4 AND (SELECT COUNT(*) FROM ACME_EVAL_SET) = 8
  AND (SELECT COUNT(*) FROM DIRECTORY(@DOCS)) = 2,
  'OK – ACME_AI_READY.LAB ist bereit für Lab 1',
  'FEHLER – bitte Setup erneut ausführen und die erste Fehlermeldung prüfen') AS SETUP_STATUS,
  (SELECT COUNT(*) FROM RAW_ORDERS) AS BESTELLUNGEN, (SELECT COUNT(*) FROM RAW_REVIEWS) AS BEWERTUNGEN,
  (SELECT COUNT(*) FROM RAW_CHUNKS) AS CHUNKS, (SELECT AS_OF_DATE FROM ACME_CONFIG) AS STICHTAG;
