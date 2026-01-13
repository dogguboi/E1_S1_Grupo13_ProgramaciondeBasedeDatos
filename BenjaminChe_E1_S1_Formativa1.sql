-- ============================================================================
-- PROGRAMA DE PESOS TODOSUMA
-- ===========================================================================

-- Declaración de variables BIND para parámetros de entrada
VAR numrun_cliente NUMBER;
VAR dvrun_cliente VARCHAR2(1);
VAR tramo1 NUMBER;
VAR tramo2 NUMBER;
VAR pesos_normales NUMBER;
VAR pesos_extra1 NUMBER;
VAR pesos_extra2 NUMBER;
VAR pesos_extra3 NUMBER;

-- Asignación de valores a variables BIND
-- Cambiamos el RUN para procesar cada cliente

BEGIN
    :numrun_cliente :=  17613770;      -- *** CAMBIAR: número del RUN (sin dígito verificador) ***
    :dvrun_cliente := '3';            -- *** CAMBIAR: dígito verificador ***
    :tramo1 := 3000000;               -- Tramo 1: hasta $3.000.000
    :tramo2 := 6000000;               -- Tramo 2: desde $3.000.001 hasta $6.000.000
    :pesos_normales := 1200;          -- $1.200 por cada $100.000
    :pesos_extra1 := 100;             -- $100 extras para tramo 1
    :pesos_extra2 := 300;             -- $300 extras para tramo 2
    :pesos_extra3 := 550;             -- $550 extras para tramo 3 (sobre $6.000.000)
END;
/

SET SERVEROUTPUT ON;

DECLARE
    -- Variables para datos del cliente
    v_nro_cliente           CLIENTE.nro_cliente%TYPE;
    v_numrun                CLIENTE.numrun%TYPE;
    v_dvrun                 CLIENTE.dvrun%TYPE;
    v_run_completo          VARCHAR2(15);           
    v_nombre_completo       VARCHAR2(100);
    v_tipo_cliente          TIPO_CLIENTE.nombre_tipo_cliente%TYPE;
    
    -- Variables para cálculos de créditos
    v_suma_creditos         NUMBER := 0;
    v_cantidad_creditos     NUMBER := 0;          
    v_anio_anterior         NUMBER;                
    
    -- Variables para cálculo de pesos
    v_pesos_base            NUMBER := 0;           
    v_pesos_extras          NUMBER := 0;           
    v_monto_pesos           NUMBER := 0;            -- Total de pesos a asignar
    
BEGIN
    -- Obtener el año anterior a la fecha actual para filtrar créditos
    v_anio_anterior := EXTRACT(YEAR FROM SYSDATE) - 1;
    
    -- Obtener datos básicos del cliente usando numrun y dvrun
    SELECT nro_cliente
        ,numrun
        ,dvrun
        ,pnombre || CASE WHEN snombre IS NOT NULL THEN ' ' || snombre ELSE '' END || ' ' || appaterno || CASE WHEN apmaterno IS NOT NULL THEN ' ' || apmaterno ELSE '' END
        ,tc.nombre_tipo_cliente
    INTO
        v_nro_cliente
        ,v_numrun
        ,v_dvrun
        ,v_nombre_completo
        ,v_tipo_cliente
    FROM CLIENTE c
    INNER JOIN TIPO_CLIENTE tc ON c.cod_tipo_cliente = tc.cod_tipo_cliente
    WHERE c.numrun = :numrun_cliente
        AND c.dvrun = :dvrun_cliente;
    
    -- Formatear RUN completo para mostrar
    v_run_completo := TO_CHAR(v_numrun, '99,999,999') || '-' || v_dvrun;
    
    DBMS_OUTPUT.PUT_LINE('=========================================================');
    DBMS_OUTPUT.PUT_LINE('Procesando cliente: ' || v_nombre_completo);
    DBMS_OUTPUT.PUT_LINE('RUN: ' || TRIM(v_run_completo));
    DBMS_OUTPUT.PUT_LINE('Tipo de cliente: ' || v_tipo_cliente);
    DBMS_OUTPUT.PUT_LINE('=========================================================');
    
    -- Obtener la suma de montos solicitados y cantidad de créditos del año anterior
    SELECT NVL(SUM(monto_solicitado), 0)
        ,NVL(COUNT(*), 0)
    INTO
        v_suma_creditos
        ,v_cantidad_creditos
    FROM CREDITO_CLIENTE
    WHERE nro_cliente = v_nro_cliente
        AND EXTRACT(YEAR FROM fecha_solic_cred) = v_anio_anterior;
    
    DBMS_OUTPUT.PUT_LINE('Créditos solicitados en ' || v_anio_anterior || ': ' || v_cantidad_creditos);
    DBMS_OUTPUT.PUT_LINE('Suma total de montos solicitados: $' || TO_CHAR(v_suma_creditos, '999,999,999'));
    
    -- Calcular pesos base: $1.200 por cada $100.000 solicitados
    v_pesos_base := TRUNC(v_suma_creditos / 100000) * :pesos_normales;
    
    DBMS_OUTPUT.PUT_LINE('Pesos base ($' || :pesos_normales || ' por cada $100.000): $' || TO_CHAR(v_pesos_base, '999,999,999'));
    
    -- Calcular pesos extras solo si el cliente es Trabajador Independiente
    IF v_tipo_cliente = 'Trabajador Independiente' THEN
        DBMS_OUTPUT.PUT_LINE('Cliente es Trabajador Independiente - Aplicando bonificación extra');
        
        -- Determinar pesos extras según tramo de monto total
        IF v_suma_creditos <= :tramo1 THEN
            -- Tramo 1: hasta $3.000.000 - $100 extras
            v_pesos_extras := :pesos_extra1;
            DBMS_OUTPUT.PUT_LINE('Monto en Tramo 1 (hasta $' || TO_CHAR(:tramo1, '999,999,999') || '): +$' || v_pesos_extras);
        ELSIF v_suma_creditos <= :tramo2 THEN
            -- Tramo 2: desde $3.000.001 hasta $6.000.000 - $300 extras
            v_pesos_extras := :pesos_extra2;
            DBMS_OUTPUT.PUT_LINE('Monto en Tramo 2 ($' || TO_CHAR(:tramo1 + 1, '999,999,999') || ' - $' || TO_CHAR(:tramo2, '999,999,999') || '): +$' || v_pesos_extras);
        ELSE
            -- Tramo 3: sobre $6.000.000 - $550 extras
            v_pesos_extras := :pesos_extra3;
            DBMS_OUTPUT.PUT_LINE('Monto en Tramo 3 (sobre $' || TO_CHAR(:tramo2, '999,999,999') || '): +$' || v_pesos_extras);
        END IF;
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cliente NO es Trabajador Independiente - Sin bonificación extra');
    END IF;
    
    -- Calcular el monto total de pesos TODOSUMA
    v_monto_pesos := v_pesos_base + v_pesos_extras;
    
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('TOTAL PESOS TODOSUMA: $' || TO_CHAR(v_monto_pesos, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------');
    
    -- Insertar el registro en la tabla CLIENTE_TODOSUMA
    INSERT INTO CLIENTE_TODOSUMA (
        NRO_CLIENTE
        ,RUN_CLIENTE
        ,NOMBRE_CLIENTE
        ,TIPO_CLIENTE
        ,MONTO_SOLIC_CREDITOS
        ,MONTO_PESOS_TODOSUMA
    ) VALUES (
        v_nro_cliente
        ,TRIM(v_run_completo)
        ,v_nombre_completo
        ,v_tipo_cliente
        ,v_suma_creditos
        ,v_monto_pesos
    );
    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('*** Registro insertado exitosamente en CLIENTE_TODOSUMA ***');
    DBMS_OUTPUT.PUT_LINE('');
    
    -- Confirmar la transacción
    COMMIT;
    
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: Cliente con RUN ' || :numrun_cliente || '-' || :dvrun_cliente || ' no encontrado');
    WHEN DUP_VAL_ON_INDEX THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: El cliente ya fue procesado. Elimínelo de CLIENTE_TODOSUMA antes de volver a ejecutar');
        DBMS_OUTPUT.PUT_LINE('DELETE FROM CLIENTE_TODOSUMA WHERE NRO_CLIENTE = ' || v_nro_cliente || ';');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM);
        ROLLBACK;
END;
/

