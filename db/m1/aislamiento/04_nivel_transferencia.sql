# NIVEL DE sp_transferencia: READ COMMITTED + SELECT ... FOR UPDATE de las cuentas.
#   db/m1/dos_sesiones.sh db/m1/aislamiento/04_nivel_transferencia.sql
# Caso: la cuenta 2 tiene 100.95. A esta sacando 90 en un cajero (bloquea la cuenta, resta y apunta
# el movimiento, todavia sin COMMIT). Mientras, B pide una transferencia de 50 desde la 2. Con 100.95
# le llega y con 10.95 no. B tiene la sesion en READ UNCOMMITTED A PROPOSITO: da igual, el
# procedimiento pone su propio nivel. Lo que tiene que pasar: B ESPERA a A y decide con el saldo bueno.
# OJITO: cambia datos, deja un reintegro de 90 en la cuenta 2 (con su movimiento, cuadra)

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

#[A] A confirma el reintegro
COMMIT;

#[B] B ha decidido con el saldo de despues del reintegro, y su sesion sigue en READ UNCOMMITTED
SELECT @r;
SELECT saldo FROM cuentas WHERE id_cuentas = 2;
SELECT @@transaction_isolation AS nivel_de_la_sesion;
