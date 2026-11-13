# NIVEL DE sp_conceder_prestamo: SERIALIZABLE.
#   db/m1/dos_sesiones.sh db/m1/aislamiento/05_nivel_prestamo.sql
# Caso: el cliente 259 tiene 2 cuentas (344 y 345) y 1 prestamo vivo. El maximo son 2.
# Dos gestores le conceden un prestamo a la vez, cada uno en una cuenta.
# Parte 1: los pasos del procedimiento a mano en REPEATABLE READ (el nivel por defecto), sin el abono
#          para no tocar saldos. Los dos cuentan 1, los dos pasan y el cliente acaba con 3.
# Parte 2: A hace los mismos pasos en SERIALIZABLE (a mano, para poder pararlo antes del COMMIT)
#          y B llama a sp_conceder_prestamo. B tiene que esperar y luego decir que no.
# OJITO: cambia datos, deja 1 prestamo de 5000 en la cuenta 344 con su abono (cuadra). Los de la
# parte 1 se borran al final de la parte 1

#[A] A se presenta y se pone en REPEATABLE READ
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

#[B] B se presenta y se pone en REPEATABLE READ
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

#[A] PARTE 1. A empieza un prestamo para el 259 y cuenta los vivos: 1, puede
START TRANSACTION;
SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';

#[B] B empieza otro para el 259 y cuenta: tambien 1, tambien puede
START TRANSACTION;
SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';

#[A] A da de alta el suyo y hace COMMIT
INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
VALUES (259, 344, 45, 5000, 7.0, 24, CURDATE(), 'aprobado');
COMMIT;

#[B] B vuelve a contar (sigue viendo 1, es su foto) y da de alta el suyo
SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
VALUES (259, 345, 45, 7000, 7.0, 24, CURDATE(), 'aprobado');
COMMIT;

#[A] El cliente tiene 3 prestamos vivos y el maximo es 2. Se borran los dos de la prueba (no tienen abono)
SELECT id_prestamos, id_cuentas, importe, fecha_inicio FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
DELETE FROM prestamos WHERE id_clientes = 259 AND fecha_inicio = CURDATE() AND importe IN (5000, 7000);

#[A] PARTE 2. A concede uno en SERIALIZABLE con los pasos de sp_conceder_prestamo (con abono), SIN COMMIT
SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
START TRANSACTION;
SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 344 FOR UPDATE;
SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
VALUES (259, 344, 45, 5000, 7.0, 24, CURDATE(), 'aprobado');
SET @id = LAST_INSERT_ID();
UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 344;
INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
VALUES (344, NOW(), 'ingreso', 5000, @s + 5000, CONCAT('Abono prestamo ', @id));

#[B] B pide otro para la 345 con sp_conceder_prestamo y se queda esperando
CALL sp_conceder_prestamo(345, 45, 7000, 7.0, 24, @r);

#[R] (root solo mira) B espera en el COUNT del procedimiento, en SERIALIZABLE
SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;

#[A] A confirma su prestamo
COMMIT;

#[B] B ha contado DESPUES del COMMIT de A: ve 2 vivos y no concede. El cliente se queda en 2
SELECT @r;
SELECT id_prestamos, id_cuentas, importe, fecha_inicio FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
