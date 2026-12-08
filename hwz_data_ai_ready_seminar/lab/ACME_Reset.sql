-- =====================================================================
-- ACME GmbH · HWZ-Seminar «AI Data Readiness» · Demo komplett zurücksetzen
-- =====================================================================
-- Entfernt alles, was ACME_Setup.sql und die drei Praxisteile anlegen:
--   Agent-Einträge in CoWork, den Agenten ACME_ASSISTENT (auch falls er in
--   SNOWFLAKE_INTELLIGENCE.AGENTS liegt), die Datenbank ACME_AI_READY
--   (Tabellen, Staging-Tabellen, Stream, Task-Graph, Gold-Tabelle, Semantic View, Masking Policy, Tags),
--   das Warehouse ACME_LAB_WH und die Rollen ACME_ANALYST und ACME_PII.
--
-- Funktioniert in jedem Account (Trial, Demo, eigener): der Name des
--   CoWork-Objekts wird nicht vorausgesetzt, fehlende Teile werden übersprungen.
-- Ausführen: Rolle ACCOUNTADMIN, «Run All». Für eine neue Runde danach
--   ACME_Setup.sql mit «Run All».
-- Bleibt bestehen: das CoWork-Objekt selbst und andere Agenten darin,
--   die Account-Einstellung CORTEX_ENABLED_CROSS_REGION, die Skills im Workspace.
-- =====================================================================

USE ROLE ACCOUNTADMIN;

-- 1 · ACME-Agent aus allen CoWork-Objekten lösen und löschen
EXECUTE IMMEDIATE $$
DECLARE
  agents ARRAY DEFAULT ARRAY_CONSTRUCT(
    'ACME_AI_READY.LAB.ACME_ASSISTENT',
    'SNOWFLAKE_INTELLIGENCE.AGENTS.ACME_ASSISTENT');
  si_name VARCHAR;
  default_agent VARCHAR;
  agent VARCHAR;
  log VARCHAR DEFAULT '';
  si_list RESULTSET;
BEGIN
  BEGIN
    si_list := (SHOW SNOWFLAKE INTELLIGENCES);
  EXCEPTION
    WHEN OTHER THEN
      si_list := (SELECT NULL AS "name" WHERE FALSE);
  END;

  LET c CURSOR FOR si_list;
  FOR si IN c DO
    si_name := '"' || REPLACE(si."name", '"', '""') || '"';
    default_agent := '';
    BEGIN
      LET d RESULTSET := (EXECUTE IMMEDIATE 'DESCRIBE SNOWFLAKE INTELLIGENCE ' || si_name);
      LET dc CURSOR FOR d;
      FOR row_d IN dc DO
        default_agent := UPPER(REPLACE(COALESCE(row_d."default_agent", ''), '"', ''));
      END FOR;
    EXCEPTION
      WHEN OTHER THEN default_agent := '';
    END;
    FOR i IN 0 TO ARRAY_SIZE(agents) - 1 DO
      agent := agents[i];
      IF (default_agent = agent) THEN
        BEGIN
          EXECUTE IMMEDIATE 'ALTER SNOWFLAKE INTELLIGENCE ' || si_name || ' UNSET DEFAULT_AGENT';
          log := log || 'Standard-Agent zurückgesetzt in ' || si."name" || '; ';
        EXCEPTION
          WHEN OTHER THEN NULL;
        END;
      END IF;
      BEGIN
        EXECUTE IMMEDIATE 'ALTER SNOWFLAKE INTELLIGENCE ' || si_name || ' DROP AGENT ' || agent;
        log := log || agent || ' aus ' || si."name" || ' entfernt; ';
      EXCEPTION
        WHEN OTHER THEN NULL;
      END;
    END FOR;
  END FOR;

  FOR i IN 0 TO ARRAY_SIZE(agents) - 1 DO
    agent := agents[i];
    BEGIN
      EXECUTE IMMEDIATE 'DROP AGENT IF EXISTS ' || agent;
    EXCEPTION
      WHEN OTHER THEN NULL;
    END;
  END FOR;

  RETURN IFF(log = '', 'CoWork: kein ACME-Agent eingetragen', 'CoWork: ' || log);
END;
$$;

-- 2 · Task-Graph anhalten, dann Lab-Datenbank mit allem Inhalt löschen
EXECUTE IMMEDIATE $$
BEGIN
  ALTER TASK IF EXISTS ACME_AI_READY.LAB.TSK_LOAD_STG_ORDERS SUSPEND;
EXCEPTION
  WHEN OTHER THEN NULL;
END;
$$;
DROP DATABASE IF EXISTS ACME_AI_READY;

-- 3 · Warehouse und Rollen
DROP WAREHOUSE IF EXISTS ACME_LAB_WH;
DROP ROLE IF EXISTS ACME_ANALYST;
DROP ROLE IF EXISTS ACME_PII;

SELECT 'OK – Demo zurückgesetzt. Für eine neue Runde ACME_Setup.sql ausführen.' AS STATUS;
