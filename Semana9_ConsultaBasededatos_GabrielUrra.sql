

SHOW USER;

BEGIN EXECUTE IMMEDIATE 'DROP USER PRY2205_EFT_CON CASCADE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP USER PRY2205_EFT_DES CASCADE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP USER PRY2205_EFT CASCADE';     EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP ROLE PRY2205_ROL_D';           EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP ROLE PRY2205_ROL_C';           EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE USER PRY2205_EFT
IDENTIFIED BY "PangoPlin_Own25"
DEFAULT TABLESPACE DATA
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON DATA;

CREATE USER PRY2205_EFT_DES
IDENTIFIED BY "PangoPlin_Dev25"
DEFAULT TABLESPACE DATA
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON DATA;

CREATE USER PRY2205_EFT_CON
IDENTIFIED BY "PangoPlin_Con25"
DEFAULT TABLESPACE DATA
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON DATA;

GRANT CREATE SESSION,
      CREATE TABLE,
      CREATE VIEW,
      CREATE SEQUENCE,
      CREATE SYNONYM,
      CREATE PUBLIC SYNONYM
TO PRY2205_EFT;

GRANT CREATE SESSION,
      CREATE SEQUENCE,
      CREATE TRIGGER,
      CREATE TABLE
TO PRY2205_EFT_DES;

CREATE ROLE PRY2205_ROL_D;   -- Perfil desarrollo -> PRY2205_EFT_DES
CREATE ROLE PRY2205_ROL_C;   -- Perfil consulta   -> PRY2205_EFT_CON

GRANT CREATE SESSION TO PRY2205_ROL_C;

GRANT PRY2205_ROL_D TO PRY2205_EFT_DES;
GRANT PRY2205_ROL_C TO PRY2205_EFT_CON;

-- Verificación de privilegios de sistema y roles
SELECT grantee, privilege
  FROM dba_sys_privs
 WHERE grantee IN ('PRY2205_EFT', 'PRY2205_EFT_DES', 'PRY2205_EFT_CON',
                   'PRY2205_ROL_D', 'PRY2205_ROL_C')
 ORDER BY grantee, privilege;

SELECT grantee, granted_role
  FROM dba_role_privs
 WHERE grantee IN ('PRY2205_EFT_DES', 'PRY2205_EFT_CON')
 ORDER BY grantee;

SELECT username, default_tablespace, temporary_tablespace
  FROM dba_users
 WHERE username LIKE 'PRY2205_EFT%'
 ORDER BY username;

SHOW USER;

CREATE OR REPLACE PUBLIC SYNONYM SYN_CLIENTE        FOR PRY2205_EFT.CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_TARJETA        FOR PRY2205_EFT.TARJETA_CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_CUOTA          FOR PRY2205_EFT.CUOTA_TRANSAC_TARJETA_CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_PAGO_MENSUAL   FOR PRY2205_EFT.PAGO_MENSUAL_TARJETA_CLIENTE;
CREATE OR REPLACE PUBLIC SYNONYM SYN_COBRO_MENSUAL  FOR PRY2205_EFT.COBRO_MENSUAL_TARJETA;

CREATE OR REPLACE SYNONYM SYN_TIPO_CLIENTE FOR PRY2205_EFT.TIPO_CLIENTE;
CREATE OR REPLACE SYNONYM SYN_PROFESION    FOR PRY2205_EFT.PROFESION_OFICIO;
CREATE OR REPLACE SYNONYM SYN_COMUNA       FOR PRY2205_EFT.COMUNA;
CREATE OR REPLACE SYNONYM SYN_REGION       FOR PRY2205_EFT.REGION;

GRANT SELECT         ON CLIENTE                       TO PRY2205_ROL_D;
GRANT SELECT         ON TARJETA_CLIENTE               TO PRY2205_ROL_D;
GRANT SELECT         ON CUOTA_TRANSAC_TARJETA_CLIENTE TO PRY2205_ROL_D;
GRANT SELECT         ON PAGO_MENSUAL_TARJETA_CLIENTE  TO PRY2205_ROL_D;
GRANT INSERT, DELETE ON COBRO_MENSUAL_TARJETA         TO PRY2205_ROL_D;

GRANT SELECT ON COBRO_MENSUAL_TARJETA TO PRY2205_EFT_DES WITH GRANT OPTION;

SELECT grantee, table_name, privilege
  FROM user_tab_privs_made
 ORDER BY grantee, table_name, privilege;



SHOW USER;
UNDEFINE periodo_proceso

DELETE FROM SYN_COBRO_MENSUAL
 WHERE fecha_proceso = TO_NUMBER(TO_CHAR(TO_DATE('&&periodo_proceso', 'MMYYYY'), 'YYYYMM'));

INSERT INTO SYN_COBRO_MENSUAL
       (fecha_proceso, nro_tarjeta, run_cliente, nombre_cliente,
        direccion_cliente, cupo_total_asignado, cupo_disponible_antes_pago,
        valor_pago_mes, saldo_pago_mes_ant, dias_atraso_pago_mes_ant,
        monto_pagar_por_atraso, valor_total_pagar_mes,
        cupo_disponible_dp_pago, fecha_ultimo_pago)
SELECT TO_NUMBER(TO_CHAR(TO_DATE('&&periodo_proceso', 'MMYYYY'), 'YYYYMM'))
                                                                   AS fecha_proceso,
       tc.nro_tarjeta                                              AS nro_tarjeta,
       TO_CHAR(c.numrun) || '-' || UPPER(c.dvrun)                  AS run_cliente,
       SUBSTR(UPPER(TRIM(c.pnombre) || ' ' || TRIM(c.appaterno)), 1, 50)
                                                                   AS nombre_cliente,
       SUBSTR(INITCAP(c.direccion), 1, 50)                         AS direccion_cliente,
       ROUND(NVL(tc.cupo_compra, 0) + NVL(tc.cupo_super_avance, 0))
                                                                   AS cupo_total_asignado,
       ROUND(NVL(tc.cupo_disp_compra, 0) + NVL(tc.cupo_disp_sp_avance, 0))
                                                                   AS cupo_disponible_antes_pago,
       ROUND(cm.valor_pago_mes)                                    AS valor_pago_mes,
       ROUND(NVL(sa.saldo_anterior, 0))                            AS saldo_pago_mes_ant,
       0                                                           AS dias_atraso_pago_mes_ant,
       0                                                           AS monto_pagar_por_atraso,
       ROUND(cm.valor_pago_mes + NVL(sa.saldo_anterior, 0))        AS valor_total_pagar_mes,
       ROUND(NVL(tc.cupo_disp_compra, 0) + NVL(tc.cupo_disp_sp_avance, 0)
             + cm.valor_pago_mes)                                  AS cupo_disponible_dp_pago,
       -- subconsulta escalar: fecha del último pago realizado por la tarjeta
       NVL((SELECT MAX(pm.fecha_pago)
              FROM SYN_PAGO_MENSUAL pm
             WHERE pm.nro_tarjeta   = tc.nro_tarjeta
               AND pm.anno_mes_pago < TO_NUMBER(TO_CHAR(TO_DATE('&&periodo_proceso', 'MMYYYY'), 'YYYYMM'))),
           tc.fecha_solic_tarjeta)                                 AS fecha_ultimo_pago
  FROM SYN_CLIENTE c
  JOIN SYN_TARJETA tc
    ON tc.numrun = c.numrun

  JOIN (SELECT ct.nro_tarjeta          AS nro_tarjeta,
               SUM(ct.valor_cuota)     AS valor_pago_mes
          FROM SYN_CUOTA ct
         WHERE ct.fecha_venc_cuota >= TO_DATE('&&periodo_proceso', 'MMYYYY')
           AND ct.fecha_venc_cuota <  ADD_MONTHS(TO_DATE('&&periodo_proceso', 'MMYYYY'), 1)
         GROUP BY ct.nro_tarjeta
        HAVING SUM(ct.valor_cuota) > 0) cm
    ON cm.nro_tarjeta = tc.nro_tarjeta
  -- subconsulta 2: saldo pendiente del pago mensual del mes anterior
  LEFT JOIN (SELECT pa.nro_tarjeta                   AS nro_tarjeta,
                    SUM(NVL(pa.saldo_por_pagar, 0))  AS saldo_anterior
               FROM SYN_PAGO_MENSUAL pa
              WHERE pa.anno_mes_pago = TO_NUMBER(TO_CHAR(ADD_MONTHS(
                                       TO_DATE('&&periodo_proceso', 'MMYYYY'), -1), 'YYYYMM'))
              GROUP BY pa.nro_tarjeta) sa
    ON sa.nro_tarjeta = tc.nro_tarjeta
 ORDER BY fecha_proceso, run_cliente;

COMMIT;

SELECT COUNT(*) AS "FILAS CARGADAS"
  FROM SYN_COBRO_MENSUAL
 WHERE fecha_proceso = TO_NUMBER(TO_CHAR(TO_DATE('&&periodo_proceso', 'MMYYYY'), 'YYYYMM'));

GRANT SELECT ON SYN_COBRO_MENSUAL TO PRY2205_EFT_CON;

UNDEFINE periodo_proceso

SHOW USER;
SELECT fecha_proceso               AS "FECHA_PROCESO",
       nro_tarjeta                 AS "NRO_TARJETA",
       run_cliente                 AS "RUN_CLIENTE",
       nombre_cliente              AS "NOMBRE_CLIENTE",
       cupo_total_asignado         AS "CUPO_TOTAL_ASIGNADO",
       cupo_disponible_antes_pago  AS "CUPO_DISPONIBLE_ANTES_PAGO",
       valor_pago_mes              AS "VALOR_PAGO_MES",
       saldo_pago_mes_ant          AS "SALDO_PAGO_MES_ANT",
       valor_total_pagar_mes       AS "VALOR_TOTAL_PAGAR_MES",
       cupo_disponible_dp_pago     AS "CUPO_DISPONIBLE_DP_PAGO",
       TO_CHAR(fecha_ultimo_pago, 'DD/MM/YY') AS "FECHA_ULTIMO_PAGO"
  FROM SYN_COBRO_MENSUAL
 ORDER BY fecha_proceso, run_cliente;

SHOW USER;
CREATE OR REPLACE VIEW VW_INFO_CLIENTE_COMPLETA
    (NRO, RUN_CLIENTE, NOMBRE_CLIENTE, NOMBRE_TIPO_CLIENTE, PROFESION,
     NOMBRE_COMUNA, NOMBRE_REGION, SEGMENTO_INGRESO, NUMERO_TARJETA)
AS
SELECT ROW_NUMBER() OVER (ORDER BY c.numrun ASC)                    AS nro,
       TO_CHAR(c.numrun, 'FM99G999G999',
               'NLS_NUMERIC_CHARACTERS='',.''')
       || '-' || UPPER(c.dvrun)                                     AS run_cliente,
       INITCAP(c.pnombre || ' ' || c.appaterno)                     AS nombre_cliente,
       tcl.nombre_tipo_cliente                                      AS nombre_tipo_cliente,
       NVL(po.nombre_prof_ofic, 'Sin profesión')                    AS profesion,
       co.nombre_comuna                                             AS nombre_comuna,
       r.nombre_region                                              AS nombre_region,
       CASE
          WHEN c.cod_tipo_cliente BETWEEN 10 AND 20 THEN 'ALTO INGRESO'
          WHEN c.cod_tipo_cliente = 30              THEN 'MEDIO INGRESO'
          ELSE 'BAJO INGRESO'
       END                                                          AS segmento_ingreso,
       NVL(t.nro_tarjeta, 0)                                        AS numero_tarjeta
  FROM SYN_CLIENTE c
  JOIN SYN_TIPO_CLIENTE tcl
    ON tcl.cod_tipo_cliente = c.cod_tipo_cliente
  LEFT JOIN SYN_PROFESION po
    ON po.cod_prof_ofic = c.cod_prof_ofic
  JOIN SYN_COMUNA co
    ON co.cod_region    = c.cod_region
   AND co.cod_provincia = c.cod_provincia
   AND co.cod_comuna    = c.cod_comuna
  JOIN SYN_REGION r
    ON r.cod_region = c.cod_region
  LEFT JOIN (
        SELECT tj.numrun            AS numrun,
               MIN(tj.nro_tarjeta)  AS nro_tarjeta
          FROM SYN_TARJETA tj
         GROUP BY tj.numrun
        HAVING COUNT(tj.nro_tarjeta) >= 1
       ) t
    ON t.numrun = c.numrun
 ORDER BY nro ASC
WITH READ ONLY;

CREATE OR REPLACE PUBLIC SYNONYM SYN_VW_INFO_CLIENTE FOR PRY2205_EFT.VW_INFO_CLIENTE_COMPLETA;

GRANT SELECT ON VW_INFO_CLIENTE_COMPLETA TO PRY2205_EFT_CON;

SELECT * FROM VW_INFO_CLIENTE_COMPLETA ORDER BY nro;

EXPLAIN PLAN FOR SELECT * FROM VW_INFO_CLIENTE_COMPLETA;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- 2) Limpieza de índices (re-ejecución)
BEGIN EXECUTE IMMEDIATE 'DROP INDEX IDX_TARJETA_NUMRUN';    EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP INDEX IDX_CLIENTE_COMUNA';    EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP INDEX IDX_CLIENTE_TIPO';      EXCEPTION WHEN OTHERS THEN NULL; END;
/
BEGIN EXECUTE IMMEDIATE 'DROP INDEX IDX_CLIENTE_PROFESION'; EXCEPTION WHEN OTHERS THEN NULL; END;
/

CREATE INDEX IDX_TARJETA_NUMRUN
    ON TARJETA_CLIENTE (numrun, nro_tarjeta);

CREATE INDEX IDX_CLIENTE_COMUNA
    ON CLIENTE (cod_region, cod_provincia, cod_comuna);

CREATE INDEX IDX_CLIENTE_TIPO
    ON CLIENTE (cod_tipo_cliente);

-- FK de CLIENTE hacia PROFESION_OFICIO
CREATE INDEX IDX_CLIENTE_PROFESION
    ON CLIENTE (cod_prof_ofic);

BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'CLIENTE',         cascade => TRUE);
    DBMS_STATS.GATHER_TABLE_STATS(USER, 'TARJETA_CLIENTE', cascade => TRUE);
END;
/

EXPLAIN PLAN FOR SELECT * FROM VW_INFO_CLIENTE_COMPLETA;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

SELECT index_name, table_name, column_name, column_position
  FROM user_ind_columns
 WHERE index_name IN ('IDX_TARJETA_NUMRUN', 'IDX_CLIENTE_COMUNA',
                      'IDX_CLIENTE_TIPO', 'IDX_CLIENTE_PROFESION')
 ORDER BY index_name, column_position;

SHOW USER;

SELECT *
  FROM SYN_VW_INFO_CLIENTE
 ORDER BY nro ASC;
