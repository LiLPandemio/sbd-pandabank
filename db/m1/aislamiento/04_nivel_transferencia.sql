# NIVEL DE sp_transferencia: READ COMMITTED + SELECT ... FOR UPDATE de las cuentas.
#   db/m1/dos_sesiones.sh db/m1/aislamiento/04_nivel_transferencia.sql
# Caso: la cuenta 2 tiene 100.95. A esta sacando 90 en un cajero (bloquea la cuenta, resta y apunta
# el movimiento, todavia sin COMMIT). Mientras, B pide una transferencia de 50 desde la 2. Con 100.95
# le llega y con 10.95 no. B tiene la sesion en READ UNCOMMITTED A PROPOSITO: da igual, el
# procedimiento pone su propio nivel. Lo que tiene que pasar: B ESPERA a A y decide con el saldo bueno.
# OJITO: cambia datos, deja un reintegro de 90 en la cuenta 2 (con su movimiento, cuadra)
# Despues, los primeros pasos del procedimiento a mano en los otros niveles:
#   REPEATABLE READ: la busqueda por IBAN saca la foto y el saldo que se lee despues del bloqueo es el VIEJO
#   SERIALIZABLE: funciona como READ COMMITTED pero cada lectura normal deja un bloqueo compartido mas
# OJITO: la parte de REPEATABLE READ deja otro reintegro de 5 en la cuenta 2 (con su movimiento)

#[A] A se presenta
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;

#[B] B se presenta y se pone en READ UNCOMMITTED, lo peor con lo que se puede llamar al procedimiento
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT saldo FROM cuentas WHERE id_cuentas = 2;

#[A] A saca 90 en el cajero: bloquea la cuenta, resta y apunta el movimiento, SIN COMMIT
START TRANSACTION;
SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
UPDATE cuentas SET saldo = saldo - 90 WHERE id_cuentas = 2;
INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
VALUES (2, NOW(), 'reintegro', -90, @s - 90, 'Reintegro cajero');
SELECT @s AS saldo_antes, saldo AS saldo_ahora FROM cuentas WHERE id_cuentas = 2;

#[B] B pide una transferencia de 50 desde la 2 y se queda esperando al bloqueo de A
CALL sp_transferencia(2, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Regalo', @r);

#[R] (root solo mira) B esta en LOCK WAIT y su transaccion va en READ COMMITTED, aunque su sesion diga otra cosa
SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
SELECT t.PROCESSLIST_ID AS conexion, l.INDEX_NAME, l.LOCK_MODE, l.LOCK_STATUS, l.LOCK_DATA
FROM performance_schema.data_locks l JOIN performance_schema.threads t ON t.THREAD_ID = l.THREAD_ID
WHERE l.OBJECT_NAME = 'cuentas' AND l.LOCK_TYPE = 'RECORD' ORDER BY conexion, l.INDEX_NAME, l.LOCK_DATA;

#[A] A confirma el reintegro
COMMIT;

#[B] B ha decidido con el saldo de despues del reintegro, y su sesion sigue en READ UNCOMMITTED
SELECT @r;
SELECT saldo FROM cuentas WHERE id_cuentas = 2;
SELECT @@transaction_isolation AS nivel_de_la_sesion;

#[A] POR QUE NO REPEATABLE READ. A saca otros 5 de la 2 en el cajero, SIN COMMIT
START TRANSACTION;
SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
UPDATE cuentas SET saldo = saldo - 5 WHERE id_cuentas = 2;
INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
VALUES (2, NOW(), 'reintegro', -5, @s - 5, 'Reintegro cajero');

#[B] B hace a mano los pasos de sp_transferencia en REPEATABLE READ: busca el destino por IBAN (aqui saca la foto) y bloquea las cuentas, espera a A
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
START TRANSACTION;
SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (2, 1) FOR UPDATE;

#[A] A confirma el reintegro
COMMIT;

#[B] B ya tiene el bloqueo, pero la lectura normal del saldo (la que usa el procedimiento para decidir) le da la foto de ANTES del reintegro
SELECT saldo FROM cuentas WHERE id_cuentas = 2;
SELECT saldo FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
ROLLBACK;

#[A] POR QUE NO SERIALIZABLE. A (de la 4 a la 1) busca el destino por IBAN en SERIALIZABLE
SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
START TRANSACTION;
SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';

#[B] B (de la 5 a la 1) hace lo mismo, a la misma cuenta destino
SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
START TRANSACTION;
SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';

#[A] A bloquea sus dos cuentas a la primera
SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (4, 1) FOR UPDATE;

#[B] B espera a A, igual que en READ COMMITTED
SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (5, 1) FOR UPDATE;

#[R] (root solo mira) los mismos bloqueos que en READ COMMITTED y ademas uno COMPARTIDO de cada sesion en el indice del IBAN
SELECT t.PROCESSLIST_ID AS conexion, l.INDEX_NAME, l.LOCK_MODE, l.LOCK_STATUS, l.LOCK_DATA
FROM performance_schema.data_locks l JOIN performance_schema.threads t ON t.THREAD_ID = l.THREAD_ID
WHERE l.OBJECT_NAME = 'cuentas' AND l.LOCK_TYPE = 'RECORD' ORDER BY conexion, l.INDEX_NAME, l.LOCK_DATA;

#[A] A acaba (no ha escrito nada) y B sigue
ROLLBACK;

#[B] B tambien deshace
ROLLBACK;
