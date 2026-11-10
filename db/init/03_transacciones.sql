-- +-----------------------------------------------------------------------+
-- |  @author     Adria Vidosa (Aty), Marc Moreno (LiLPandemio)             |
-- |  @email      adria.vidosa@estudiant.enti.cat                          |
-- |  @project    sbd-pandabank                                            |
-- +-----------------------------------------------------------------------+
-- Operaciones de negocio criticas como transacciones (M1). Todas van igual:
--   1. SET TRANSACTION ISOLATION LEVEL, el nivel lo elige la operacion y no quien la llama
--   2. START TRANSACTION
--   3. comprobar parametros, BLOQUEAR lo que se va a tocar y comprobar las reglas de negocio
--   4. escribir
--   5. COMMIT
-- CUALQUIER error, de negocio (SIGNAL) o de MySQL, cae en el EXIT HANDLER, que hace ROLLBACK
-- y deja el motivo en p_resultado. Si todo va bien p_resultado = 'SUCCESS'.
--
-- OJITO: se llaman FUERA de una transaccion. Con una abierta el SET TRANSACTION peta (error 1568),
-- el handler hace ROLLBACK de lo que hubiera abierto y devuelve TRANSACCION_YA_ABIERTA

SET NAMES utf8mb4;

DELIMITER //

#-------------------------------------------------------------------------
# TRANSFERENCIA
#-------------------------------------------------------------------------
#Cargo en la cuenta origen + la transferencia + su movimiento. Si el IBAN destino es de PandaBank
#tambien el abono en la cuenta destino con su movimiento (T05 de M0: o se hace todo o nada).
#Nivel: READ COMMITTED + SELECT ... FOR UPDATE de las cuentas (la justificacion esta en el informe M1)
DROP PROCEDURE IF EXISTS sp_transferencia //
CREATE PROCEDURE sp_transferencia(
    IN  p_id_origen     INT UNSIGNED,
    IN  p_iban_destino  VARCHAR(34),
    IN  p_beneficiario  VARCHAR(120),
    IN  p_importe       DECIMAL(12,2),
    IN  p_concepto      VARCHAR(140),
    OUT p_resultado     VARCHAR(64))
BEGIN
    DECLARE v_errno       INT;
    DECLARE v_msg         VARCHAR(255);
    DECLARE v_ahora       DATETIME DEFAULT NOW();       #Misma fecha para la transferencia y sus movimientos
    DECLARE v_id_destino  INT UNSIGNED DEFAULT NULL;    #NULL = va a otro banco
    DECLARE v_saldo       DECIMAL(12,2) DEFAULT NULL;
    DECLARE v_estado      VARCHAR(10) DEFAULT NULL;
    DECLARE v_saldo_dest  DECIMAL(12,2) DEFAULT NULL;
    DECLARE v_estado_dest VARCHAR(10) DEFAULT NULL;
    DECLARE v_id_transf   INT UNSIGNED;
    DECLARE v_bloqueadas  INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
        ROLLBACK;                                       #PASE LO QUE PASE, ROLLBACK
        SET p_resultado = CASE v_errno
            WHEN 1644 THEN v_msg                        #SIGNAL nuestro, el mensaje ya es el estado
            WHEN 1568 THEN 'TRANSACCION_YA_ABIERTA'
            WHEN 1213 THEN 'DEADLOCK'                   #Se puede reintentar
            WHEN 1205 THEN 'LOCK_TIMEOUT'               #Idem
            ELSE CONCAT('SOMETHING_WENT_WRONG ', v_errno)
        END;
    END;
    #Si un SELECT ... INTO no encuentra nada que deje la variable a NULL y siga, se mira luego con IF
    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

    SET p_resultado = NULL;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;     #Solo para la SIGUIENTE transaccion, la sesion se queda como estaba
    START TRANSACTION;

    IF p_importe IS NULL OR p_importe <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'IMPORTE_INVALIDO';
    END IF;

    #Si el IBAN es nuestro es interna. Lectura normal, solo para saber el id (el IBAN no cambia nunca)
    SELECT id_cuentas INTO v_id_destino FROM cuentas WHERE iban = p_iban_destino;
    IF v_id_destino IS NULL AND SUBSTRING(p_iban_destino, 5, 4) = '9026' THEN     #9026 = entidad de PandaBank
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_DESTINO_NO_EXISTE';    #Es nuestro y no existe, el dinero se iria a ninguna parte
    END IF;
    IF v_id_destino = p_id_origen THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'MISMA_CUENTA';
    END IF;

    #Bloqueo de las DOS cuentas de golpe y en orden de id (el IN va por la PK de menor a mayor).
    #Asi dos transferencias cruzadas (A->B y B->A) piden los bloqueos en el mismo orden y no se cruzan
    SELECT COUNT(*) INTO v_bloqueadas FROM cuentas
    WHERE id_cuentas IN (p_id_origen, v_id_destino)
    FOR UPDATE;

    #Con la fila bloqueada nadie puede cambiar el saldo hasta nuestro COMMIT
    SELECT saldo, estado INTO v_saldo, v_estado FROM cuentas WHERE id_cuentas = p_id_origen;
    IF v_saldo IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_NO_EXISTE';
    END IF;
    IF v_estado <> 'activa' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_NO_ACTIVA';
    END IF;
    IF v_saldo < p_importe THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'SALDO_INSUFICIENTE';
    END IF;
    IF v_id_destino IS NOT NULL THEN
        SELECT saldo, estado INTO v_saldo_dest, v_estado_dest FROM cuentas WHERE id_cuentas = v_id_destino;
        IF v_estado_dest <> 'activa' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_DESTINO_NO_ACTIVA';
        END IF;
    END IF;

    #A partir de aqui se escribe. Si algo peta a mitad, el handler deshace TODO lo de arriba
    INSERT INTO transferencias (id_cuentas_origen, iban_destino, beneficiario, importe, concepto, fecha, estado)
    VALUES (p_id_origen, p_iban_destino, p_beneficiario, p_importe, p_concepto, v_ahora, 'completada');
    SET v_id_transf = LAST_INSERT_ID();

    UPDATE cuentas SET saldo = saldo - p_importe WHERE id_cuentas = p_id_origen;
    INSERT INTO movimientos (id_cuentas, id_transferencias, fecha, tipo, importe, saldo_resultante, concepto)
    VALUES (p_id_origen, v_id_transf, v_ahora, 'transferencia_emitida', -p_importe, v_saldo - p_importe,
            LEFT(CONCAT('Transferencia: ', p_concepto), 140));              #Como en el seed, recortado a lo que cabe

    IF v_id_destino IS NOT NULL THEN
        UPDATE cuentas SET saldo = saldo + p_importe WHERE id_cuentas = v_id_destino;
        INSERT INTO movimientos (id_cuentas, id_transferencias, fecha, tipo, importe, saldo_resultante, concepto)
        VALUES (v_id_destino, v_id_transf, v_ahora, 'transferencia_recibida', p_importe, v_saldo_dest + p_importe,
                LEFT(CONCAT('Transferencia recibida: ', p_concepto), 140));
    END IF;

    COMMIT;
    SET p_resultado = 'SUCCESS';
END //

DELIMITER ;
