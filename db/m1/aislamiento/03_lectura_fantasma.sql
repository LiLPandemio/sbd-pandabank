# LECTURA FANTASMA: B repite la misma consulta de un CONJUNTO de filas dentro de su transaccion y
# le aparece una fila que antes no estaba, porque A ha insertado y ha hecho COMMIT.
#   db/m1/dos_sesiones.sh db/m1/aislamiento/03_lectura_fantasma.sql
# Caso: B (un auditor) cuenta y suma las transferencias emitidas por la cuenta 5 para un informe, y
# a mitad A hace una transferencia nueva desde la 5.
# OJITO: cambia datos, deja 3 transferencias externas hechas desde la 5 (cuadran con comprobaciones.sql)

#[A] A se presenta
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;

#[B] B se presenta, se pone en READ COMMITTED y empieza el informe
SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
START TRANSACTION;
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;

#[A] A hace una transferencia nueva desde la 5
CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
SELECT @r;

#[B] B repite la MISMA consulta y le sale una fila mas (LECTURA FANTASMA)
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
COMMIT;

#[B] Ahora lo mismo con B en REPEATABLE READ
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
START TRANSACTION;
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;

#[A] A hace otra transferencia desde la 5
CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
SELECT @r;

#[B] En REPEATABLE READ el fantasma no aparece, la foto es la del principio
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;

#[B] OJITO: pero si B LEE CON BLOQUEO (lo que haria antes de decidir algo y escribir) lee lo ultimo confirmado y el fantasma sale
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5 FOR SHARE;
COMMIT;

#[B] Y en SERIALIZABLE la consulta bloquea el rango, la siguiente transferencia de A tiene que esperar a B
SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
START TRANSACTION;
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;

#[A] A intenta otra transferencia desde la 5, se queda esperando
CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);

#[R] (root solo mira) quien espera a quien
SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;

#[B] B repite la consulta, sigue igual, y hace COMMIT. Entonces A sigue
SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
COMMIT;

#[A] A ya ha terminado
SELECT @r;
