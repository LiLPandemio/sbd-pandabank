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
--
-- M2: el DEFINER es pandabank_definer (cuenta bloqueada, ver 02_vistas.sql y 04_bastionado.sh) y no root

SET NAMES utf8mb4;

DELIMITER //

#-------------------------------------------------------------------------
# TRANSFERENCIA
#-------------------------------------------------------------------------
#Cargo en la cuenta origen + la transferencia + su movimiento. Si el IBAN destino es de PandaBank
#tambien el abono en la cuenta destino con su movimiento (T05 de M0: o se hace todo o nada).
#Nivel: READ COMMITTED + SELECT ... FOR UPDATE de las cuentas (la justificacion esta en el informe M1)
#
#M2 (adria): el cuerpo de M1 pasa a sp_transferencia_base con un parametro mas, p_solo_titular. Por fuera hay dos:
#  - sp_transferencia (la de M1, mismos parametros): no mira quien llama. Para root y lo tecnico, ningun rol de negocio la tiene
#  - sp_cliente_transferencia: la del cliente, solo desde SUS cuentas. Es la unica que tiene rol_cliente
#La comprobacion va DENTRO de la transaccion de la base y no en un procedimiento que lea antes de llamar:
#con autocommit=0 (mysql-connector en M3) esa lectura ya abriria transaccion y el SET TRANSACTION peta (1568)
DROP PROCEDURE IF EXISTS sp_transferencia_base //
CREATE DEFINER = 'pandabank_definer'@'localhost' PROCEDURE sp_transferencia_base(
    IN  p_id_origen     INT UNSIGNED,
    IN  p_iban_destino  VARCHAR(42),                    #34 del IBAN mas largo + los espacios entre grupos de 4
    IN  p_beneficiario  VARCHAR(120),
    IN  p_importe       DECIMAL(12,2),
    IN  p_concepto      VARCHAR(140),
    IN  p_solo_titular  TINYINT,                        #1 = la cuenta origen tiene que ser del cliente conectado
    OUT p_resultado     VARCHAR(64))
    SQL SECURITY DEFINER                                #M2: con los privilegios de pandabank_definer, no de root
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
    DECLARE v_iban        VARCHAR(42);                  #El IBAN destino normalizado (M2)
    DECLARE v_es_suya     INT DEFAULT 0;                #M2: la cuenta origen es del cliente conectado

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

    #M2: si llama un cliente, la cuenta origen TIENE que ser suya (por la cuenta de MySQL conectada, igual que las
    #vistas). Lo primero de todo, antes de mirar importe, saldo o estado: de una cuenta que no es suya no se le
    #cuenta nada, ni siquiera si existe. Usuario de la app bloqueado (activo = 0) = no puede
    IF p_solo_titular = 1 THEN
        SELECT COUNT(*) INTO v_es_suya
        FROM cuentas c
        JOIN usuarios u ON u.id_clientes = c.id_clientes
        WHERE c.id_cuentas = p_id_origen
          AND u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
          AND u.rol = 'cliente'
          AND u.activo = 1;
        IF v_es_suya = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_NO_AUTORIZADA';
        END IF;
    END IF;

    IF p_importe IS NULL OR p_importe <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'IMPORTE_INVALIDO';
    END IF;

    #FIX M2: el IBAN se normaliza antes de usarlo. Con espacios (ES50 9026 0475..., como sale en la libreta) la
    #busqueda no lo encontraba y SUBSTRING(iban, 5, 4) daba ' 902' y no '9026', asi que iba como transferencia
    #a OTRO banco: cargo en origen y a la cuenta de PandaBank no le llegaba nada. Ahora sin espacios ni guiones,
    #en mayusculas y con forma de IBAN (2 letras, 2 digitos y el resto alfanumerico). Es lo que se guarda
    SET v_iban = UPPER(REPLACE(REPLACE(TRIM(p_iban_destino), ' ', ''), '-', ''));
    IF v_iban IS NULL OR CHAR_LENGTH(v_iban) NOT BETWEEN 15 AND 34 OR v_iban NOT REGEXP '^[A-Z]{2}[0-9]{2}[A-Z0-9]+$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'IBAN_INVALIDO';
    END IF;

    #Si el IBAN es nuestro es interna. Lectura normal, solo para saber el id (el IBAN no cambia nunca)
    SELECT id_cuentas INTO v_id_destino FROM cuentas WHERE iban = v_iban;
    IF v_id_destino IS NULL AND SUBSTRING(v_iban, 5, 4) = '9026' THEN     #9026 = entidad de PandaBank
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

    #Con la fila bloqueada nadie puede cambiar el saldo hasta nuestro COMMIT.
    #OJITO: esta es una lectura NORMAL. En REPEATABLE READ daria la foto que se saco en la busqueda por
    #IBAN de arriba, o sea el saldo de ANTES de esperar al bloqueo (aislamiento/04_nivel_transferencia.sql).
    #Por eso el procedimiento va en READ COMMITTED, donde cada lectura ve lo ultimo confirmado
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
    VALUES (p_id_origen, v_iban, p_beneficiario, p_importe, p_concepto, v_ahora, 'completada');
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

#La de M1, con los mismos parametros (la usan las pruebas de M1 y los escenarios de dos sesiones). NO mira
#quien llama, por eso ningun rol de negocio la tiene
DROP PROCEDURE IF EXISTS sp_transferencia //
CREATE DEFINER = 'pandabank_definer'@'localhost' PROCEDURE sp_transferencia(
    IN  p_id_origen     INT UNSIGNED,
    IN  p_iban_destino  VARCHAR(42),
    IN  p_beneficiario  VARCHAR(120),
    IN  p_importe       DECIMAL(12,2),
    IN  p_concepto      VARCHAR(140),
    OUT p_resultado     VARCHAR(64))
    SQL SECURITY DEFINER
BEGIN
    CALL sp_transferencia_base(p_id_origen, p_iban_destino, p_beneficiario, p_importe, p_concepto, 0, p_resultado);
END //

#La del cliente (rol_cliente): la misma transferencia pero solo desde una cuenta suya
DROP PROCEDURE IF EXISTS sp_cliente_transferencia //
CREATE DEFINER = 'pandabank_definer'@'localhost' PROCEDURE sp_cliente_transferencia(
    IN  p_id_origen     INT UNSIGNED,
    IN  p_iban_destino  VARCHAR(42),
    IN  p_beneficiario  VARCHAR(120),
    IN  p_importe       DECIMAL(12,2),
    IN  p_concepto      VARCHAR(140),
    OUT p_resultado     VARCHAR(64))
    SQL SECURITY DEFINER
BEGIN
    CALL sp_transferencia_base(p_id_origen, p_iban_destino, p_beneficiario, p_importe, p_concepto, 1, p_resultado);
END //

#-------------------------------------------------------------------------
# CONCESION DE PRESTAMO
#-------------------------------------------------------------------------
#Alta del prestamo ya aprobado + abono del importe en la cuenta + su movimiento (igual que hace el seed).
#Regla de negocio: como mucho 2 prestamos vivos (aprobados) por cliente.
#Nivel: SERIALIZABLE. El limite se decide CONTANDO filas, y eso es justo donde aparece la lectura
#fantasma: dos altas a la vez para el mismo cliente cuentan 1, las dos pasan y el cliente acaba con 3.
#En SERIALIZABLE el COUNT bloquea el rango de prestamos del cliente y la segunda alta tiene que esperar
#TODO M2: que solo lo pueda conceder SU gestor o el director de su sucursal -> HECHO, ver abajo
#
#M2 (marc): igual que la transferencia. El cuerpo de M1 pasa a sp_conceder_prestamo_base con p_comprobar_llamante:
#  - sp_conceder_prestamo (la de M1): el empleado es el que llega en p_id_empleados. Ningun rol de negocio la tiene
#  - sp_gestor_conceder_prestamo (rol_gestor y rol_director): el empleado es EL CONECTADO, y el cliente de la
#    cuenta tiene que ser suyo o, si es director, de cualquier gestor de su sucursal
DROP PROCEDURE IF EXISTS sp_conceder_prestamo_base //
CREATE DEFINER = 'pandabank_definer'@'localhost' PROCEDURE sp_conceder_prestamo_base(
    IN  p_id_cuentas    INT UNSIGNED,
    IN  p_id_empleados  INT UNSIGNED,
    IN  p_importe       DECIMAL(12,2),
    IN  p_tipo_interes  DECIMAL(5,3),
    IN  p_plazo_meses   SMALLINT UNSIGNED,
    IN  p_comprobar_llamante TINYINT,                   #1 = el empleado es el conectado y el cliente tiene que ser suyo
    OUT p_resultado     VARCHAR(64))
    SQL SECURITY DEFINER                                #M2: con los privilegios de pandabank_definer, no de root
BEGIN
    DECLARE v_max_vivos   INT DEFAULT 2;                #Prestamos aprobados a la vez por cliente
    DECLARE v_errno       INT;
    DECLARE v_msg         VARCHAR(255);
    DECLARE v_ahora       DATETIME DEFAULT NOW();
    DECLARE v_puesto      VARCHAR(10) DEFAULT NULL;
    DECLARE v_activo      TINYINT DEFAULT NULL;
    DECLARE v_id_clientes INT UNSIGNED DEFAULT NULL;
    DECLARE v_saldo       DECIMAL(12,2) DEFAULT NULL;
    DECLARE v_estado      VARCHAR(10) DEFAULT NULL;
    DECLARE v_vivos       INT;
    DECLARE v_id_prestamo INT UNSIGNED;
    DECLARE v_asignado    INT DEFAULT 0;                #M2: el cliente es del empleado conectado (o de su sucursal)

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
        ROLLBACK;                                       #PASE LO QUE PASE, ROLLBACK
        SET p_resultado = CASE v_errno
            WHEN 1644 THEN v_msg
            WHEN 1568 THEN 'TRANSACCION_YA_ABIERTA'
            WHEN 1213 THEN 'DEADLOCK'                   #En SERIALIZABLE es mas facil que pase, se reintenta
            WHEN 1205 THEN 'LOCK_TIMEOUT'
            ELSE CONCAT('SOMETHING_WENT_WRONG ', v_errno)
        END;
    END;
    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;

    SET p_resultado = NULL;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    START TRANSACTION;

    #Limites sacados de lo que hay en el seed (3000-60000, 12-120 meses, 3.5-9.5 %), con algo de margen
    IF p_importe IS NULL OR p_importe < 3000 OR p_importe > 60000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'IMPORTE_INVALIDO';
    END IF;
    IF p_plazo_meses IS NULL OR p_plazo_meses < 12 OR p_plazo_meses > 120 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'PLAZO_INVALIDO';
    END IF;
    IF p_tipo_interes IS NULL OR p_tipo_interes <= 0 OR p_tipo_interes > 20 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'INTERES_INVALIDO';
    END IF;

    #M2: con p_comprobar_llamante el empleado es el de la cuenta de MySQL conectada, NO el que venga por
    #parametro (cualquiera podria poner el id de otro). Si no es un empleado activo, NULL y no pasa de aqui
    IF p_comprobar_llamante = 1 THEN
        SET p_id_empleados = NULL;
        SELECT id_empleados INTO p_id_empleados FROM usuarios
        WHERE usuario = fn_usuario_conectado() COLLATE utf8mb4_bin AND rol = 'empleado' AND activo = 1;
    END IF;

    #Solo gestores y directores en activo conceden prestamos
    SELECT puesto, activo INTO v_puesto, v_activo FROM empleados WHERE id_empleados = p_id_empleados;
    IF v_puesto IS NULL OR v_activo = 0 OR v_puesto NOT IN ('gestor', 'director') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'EMPLEADO_NO_AUTORIZADO';
    END IF;

    #La cuenta donde se abona, bloqueada porque se le va a sumar el importe
    SELECT id_clientes, saldo, estado INTO v_id_clientes, v_saldo, v_estado
    FROM cuentas WHERE id_cuentas = p_id_cuentas
    FOR UPDATE;
    #M2: el cliente de la cuenta tiene que ser suyo, o de un gestor de su sucursal si es director. Antes de mirar
    #si existe o si esta activa: de un cliente que no lleva no se le cuenta nada
    IF p_comprobar_llamante = 1 THEN
        SELECT COUNT(*) INTO v_asignado
        FROM clientes cl
        JOIN empleados g  ON g.id_empleados = cl.id_empleados             #Su gestor
        JOIN empleados yo ON yo.id_empleados = p_id_empleados             #El conectado
        WHERE cl.id_clientes = v_id_clientes
          AND (g.id_empleados = yo.id_empleados
               OR (yo.puesto = 'director' AND g.id_sucursales = yo.id_sucursales));
        IF v_asignado = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CLIENTE_NO_ASIGNADO';
        END IF;
    END IF;
    IF v_id_clientes IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_NO_EXISTE';
    END IF;
    IF v_estado <> 'activa' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_NO_ACTIVA';
    END IF;

    #OJITO: aqui esta la gracia del SERIALIZABLE. Este SELECT normal pasa a ser un SELECT ... FOR SHARE
    #y bloquea los prestamos del cliente Y EL HUECO de detras en el indice, por lo que nadie puede
    #meter un prestamo nuevo de este cliente hasta que acabemos
    SELECT COUNT(*) INTO v_vivos FROM prestamos WHERE id_clientes = v_id_clientes AND estado = 'aprobado';
    IF v_vivos >= v_max_vivos THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'LIMITE_PRESTAMOS';
    END IF;

    INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
    VALUES (v_id_clientes, p_id_cuentas, p_id_empleados, p_importe, p_tipo_interes, p_plazo_meses, DATE(v_ahora), 'aprobado');
    SET v_id_prestamo = LAST_INSERT_ID();

    UPDATE cuentas SET saldo = saldo + p_importe WHERE id_cuentas = p_id_cuentas;
    INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
    VALUES (p_id_cuentas, v_ahora, 'ingreso', p_importe, v_saldo + p_importe, CONCAT('Abono prestamo ', v_id_prestamo));
    #TODO: las cuotas mensuales siguen sin existir (igual que en el seed)

    COMMIT;
    SET p_resultado = 'SUCCESS';
END //

#La de M1, mismos parametros (pruebas de M1 y escenarios de dos sesiones). El empleado es el que llega por
#parametro, por eso ningun rol de negocio la tiene
DROP PROCEDURE IF EXISTS sp_conceder_prestamo //
CREATE DEFINER = 'pandabank_definer'@'localhost' PROCEDURE sp_conceder_prestamo(
    IN  p_id_cuentas    INT UNSIGNED,
    IN  p_id_empleados  INT UNSIGNED,
    IN  p_importe       DECIMAL(12,2),
    IN  p_tipo_interes  DECIMAL(5,3),
    IN  p_plazo_meses   SMALLINT UNSIGNED,
    OUT p_resultado     VARCHAR(64))
    SQL SECURITY DEFINER
BEGIN
    CALL sp_conceder_prestamo_base(p_id_cuentas, p_id_empleados, p_importe, p_tipo_interes, p_plazo_meses, 0, p_resultado);
END //

#La del gestor y el director (rol_gestor, y rol_director por herencia). Sin p_id_empleados: es el conectado
DROP PROCEDURE IF EXISTS sp_gestor_conceder_prestamo //
CREATE DEFINER = 'pandabank_definer'@'localhost' PROCEDURE sp_gestor_conceder_prestamo(
    IN  p_id_cuentas    INT UNSIGNED,
    IN  p_importe       DECIMAL(12,2),
    IN  p_tipo_interes  DECIMAL(5,3),
    IN  p_plazo_meses   SMALLINT UNSIGNED,
    OUT p_resultado     VARCHAR(64))
    SQL SECURITY DEFINER
BEGIN
    CALL sp_conceder_prestamo_base(p_id_cuentas, NULL, p_importe, p_tipo_interes, p_plazo_meses, 1, p_resultado);
END //

DELIMITER ;
