# LECTURA SUCIA: B lee un cambio de A que todavia no tiene COMMIT, y A al final se echa atras.
#   db/m1/dos_sesiones.sh db/m1/aislamiento/01_lectura_sucia.sql
# Caso: A esta ingresando un cheque de 5000 en la cuenta 6 y B (por ejemplo una transferencia
# que mira si hay saldo) consulta la cuenta en ese momento. El cheque sale sin fondos.
# No cambia ningun dato, las dos veces A acaba en ROLLBACK.

#[A] A se presenta
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;

#[B] B se presenta y se pone en READ UNCOMMITTED
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT @@transaction_isolation;

#[A] A empieza a ingresar el cheque de 5000 en la cuenta 6, SIN COMMIT
START TRANSACTION;
SELECT saldo FROM cuentas WHERE id_cuentas = 6;
UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;

#[B] B mira el saldo de la 6 y ve los 5000 que A todavia no ha confirmado (LECTURA SUCIA)
SELECT saldo FROM cuentas WHERE id_cuentas = 6;

#[A] El cheque no tiene fondos, A hace ROLLBACK
ROLLBACK;

#[B] B vuelve a mirar: esos 5000 no han existido nunca
SELECT saldo FROM cuentas WHERE id_cuentas = 6;

#[B] Ahora lo mismo con B en READ COMMITTED
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT @@transaction_isolation;

#[A] A repite el ingreso, SIN COMMIT
START TRANSACTION;
UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;

#[B] B solo ve lo confirmado, y tampoco se queda esperando a A
SELECT saldo FROM cuentas WHERE id_cuentas = 6;

#[A] A se echa atras otra vez
ROLLBACK;
SELECT saldo FROM cuentas WHERE id_cuentas = 6;
