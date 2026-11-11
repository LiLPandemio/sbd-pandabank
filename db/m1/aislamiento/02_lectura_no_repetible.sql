# LECTURA NO REPETIBLE: B lee la misma fila dos veces DENTRO de la misma transaccion y le sale
# distinto, porque entre medias A ha cambiado esa fila y ha hecho COMMIT.
#   db/m1/dos_sesiones.sh db/m1/aislamiento/02_lectura_no_repetible.sql
# Caso: B saca el extracto de la cuenta 4 (saldo al principio y saldo al final del informe) y a
# mitad A hace una transferencia de verdad desde la 4 con sp_transferencia.
# OJITO: cambia datos, deja 2 transferencias hechas (de la 4 a la 1, cuadran con comprobaciones.sql)

#[A] A se presenta
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;

#[B] B se presenta, se pone en READ COMMITTED y empieza el extracto
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
START TRANSACTION;
SELECT saldo FROM cuentas WHERE id_cuentas = 4;

#[A] A transfiere 300 de la 4 a la 1 (sp_transferencia hace su propio COMMIT)
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
SELECT @r;

#[B] B vuelve a leer el saldo en la MISMA transaccion y le sale otro (LECTURA NO REPETIBLE)
SELECT saldo FROM cuentas WHERE id_cuentas = 4;
COMMIT;

#[B] Ahora lo mismo con B en REPEATABLE READ
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
START TRANSACTION;
SELECT saldo FROM cuentas WHERE id_cuentas = 4;

#[A] A hace otra transferencia de 300 desde la 4
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
SELECT @r;

#[B] B lee lo mismo que al principio: trabaja sobre la foto del inicio de su transaccion
SELECT saldo FROM cuentas WHERE id_cuentas = 4;
COMMIT;

#[B] Al acabar la transaccion ya ve el saldo de verdad
SELECT saldo FROM cuentas WHERE id_cuentas = 4;
