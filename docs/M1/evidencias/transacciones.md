# Evidencias M1: transacciones

Salida completa de "db/m1/pruebas/transacciones.sql" lanzado como root con "db/m1/como.sh", sobre un arranque desde cero (15/11/2026). Justo después se lanza "db/checks/comprobaciones.sql" para ver que lo que han dejado escrito los casos buenos sigue cuadrando.

Volver al informe: [SBD_GrupoX_M1.md](../SBD_GrupoX_M1.md)

## Pruebas con fallos provocados

```
$ db/m1/como.sh root db/m1/pruebas/transacciones.sql
# Pruebas de sp_transferencia y sp_conceder_prestamo con fallos provocados. Como root:
#   db/m1/como.sh root db/m1/pruebas/transacciones.sql
#   db/m1/como.sh root db/checks/comprobaciones.sql          -> y despues, que todo siga cuadrando
# root porque el trigger del fallo a mitad necesita SUPER (con el binlog activo el usuario de la
# app no puede crear triggers, error 1419)
#
# OJITO: los 3 casos que van bien SI cambian datos (2 transferencias y 1 prestamo de prueba).
# Para volver a los datos del seed: docker compose run --rm seed python generar_datos.py --force
#
# Cuentas que se usan (datos del seed, semilla 2026):
#   1   cliente.demo, corriente, casi sin saldo        4, 5, 6   anabelen.garcia969
#   395 bloqueada                                      60        cliente 49, que ya tiene 2 prestamos vivos
#-------------------------------------------------------------------------
# FOTO DE ANTES
#-------------------------------------------------------------------------
mysql> CREATE TEMPORARY TABLE foto_cuentas AS SELECT id_cuentas, saldo FROM cuentas;
Query OK, 406 rows affected (0.00 sec)
Records: 406  Duplicates: 0  Warnings: 0

mysql> CREATE TEMPORARY TABLE foto_filas AS
    -> SELECT (SELECT COUNT(*) FROM transferencias) AS transferencias,
    ->        (SELECT COUNT(*) FROM movimientos)    AS movimientos,
    ->        (SELECT COUNT(*) FROM prestamos)      AS prestamos,
    ->        (SELECT SUM(saldo) FROM cuentas)      AS saldo_total;
Query OK, 1 row affected (0.00 sec)
Records: 1  Duplicates: 0  Warnings: 0

mysql> SELECT * FROM foto_filas;
+----------------+-------------+-----------+-------------+
| transferencias | movimientos | prestamos | saldo_total |
+----------------+-------------+-----------+-------------+
|            600 |       10098 |        80 |  4252755.04 |
+----------------+-------------+-----------+-------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, saldo, estado FROM cuentas WHERE id_cuentas IN (1, 4, 5, 6, 60, 395);
+------------+----------+-----------+
| id_cuentas | saldo    | estado    |
+------------+----------+-----------+
|          1 |     4.47 | activa    |
|          4 | 12795.47 | activa    |
|          5 | 17186.74 | activa    |
|          6 |  6008.53 | activa    |
|         60 |  2046.34 | activa    |
|        395 | 13059.23 | bloqueada |
+------------+----------+-----------+
6 rows in set (0.00 sec)

mysql> CREATE TEMPORARY TABLE resultados (n INT AUTO_INCREMENT PRIMARY KEY, caso VARCHAR(60), esperado VARCHAR(64), resultado VARCHAR(64));
Query OK, 0 rows affected (0.00 sec)

#Trigger SOLO para las pruebas: si la sesion pone @fallo_provocado = 1 peta el INSERT del abono
#(movimiento con importe > 0). El cargo (importe < 0) pasa, por lo que el fallo es A MITAD
mysql> CREATE TRIGGER trg_prueba_fallo_abono BEFORE INSERT ON movimientos FOR EACH ROW
    -> BEGIN
    ->     IF @fallo_provocado = 1 AND NEW.importe > 0 THEN
    ->         SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FALLO_PROVOCADO_EN_EL_ABONO';
    ->     END IF;
    -> END;
Query OK, 0 rows affected (0.01 sec)

#-------------------------------------------------------------------------
# TRANSFERENCIAS QUE TIENEN QUE FALLAR
#-------------------------------------------------------------------------
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', -50, 'Importe negativo', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T importe negativo', 'IMPORTE_INVALIDO', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_transferencia(99999, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Origen que no existe', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T origen no existe', 'CUENTA_NO_EXISTE', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_transferencia(395, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Origen bloqueada', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T origen bloqueada', 'CUENTA_NO_ACTIVA', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_transferencia(1, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 100, 'Sin saldo', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T sin saldo', 'SALDO_INSUFICIENTE', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 50, 'A si misma', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T misma cuenta', 'MISMA_CUENTA', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES8990260623447698179489', 'Titular cuenta 395', 50, 'Destino bloqueado', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T destino bloqueado', 'CUENTA_DESTINO_NO_ACTIVA', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES0090260000000000000000', 'Nadie', 50, 'IBAN nuestro que no existe', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T destino PandaBank no existe', 'CUENTA_DESTINO_NO_EXISTE', @r);
Query OK, 1 row affected (0.00 sec)

#Error de MySQL de verdad (no un SIGNAL nuestro): beneficiario NULL en una columna NOT NULL
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', NULL, 50, 'Sin beneficiario', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T error de MySQL (NOT NULL)', 'SOMETHING_WENT_WRONG 1048', @r);
Query OK, 1 row affected (0.00 sec)

#Fallo A MITAD: el cargo en la 4 y la transferencia ya estan hechos cuando peta el abono en la 1
mysql> SET @fallo_provocado = 1;
Query OK, 0 rows affected (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Peta el abono', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SET @fallo_provocado = 0;
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T fallo a mitad (abono)', 'FALLO_PROVOCADO_EN_EL_ABONO', @r);
Query OK, 1 row affected (0.00 sec)

#Llamada con una transaccion abierta que ha tocado un saldo SIN su movimiento. Se rechaza y ese
#cambio a medias tambien se va con el ROLLBACK (la 6 tiene que seguir igual en la foto de despues)
mysql> START TRANSACTION;
Query OK, 0 rows affected (0.00 sec)

mysql> UPDATE cuentas SET saldo = saldo + 1000 WHERE id_cuentas = 6;
Query OK, 1 row affected (0.00 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Con transaccion abierta', @r);
Query OK, 0 rows affected (0.01 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T con transaccion abierta', 'TRANSACCION_YA_ABIERTA', @r);
Query OK, 1 row affected (0.00 sec)

#-------------------------------------------------------------------------
# PRESTAMOS QUE TIENEN QUE FALLAR
#-------------------------------------------------------------------------
mysql> CALL sp_conceder_prestamo(6, 4, 500000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P importe fuera de rango', 'IMPORTE_INVALIDO', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 6, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P plazo de 6 meses', 'PLAZO_INVALIDO', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_conceder_prestamo(6, 5, 10000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P lo concede un cajero', 'EMPLEADO_NO_AUTORIZADO', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_conceder_prestamo(395, 4, 10000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P cuenta bloqueada', 'CUENTA_NO_ACTIVA', @r);
Query OK, 1 row affected (0.00 sec)

mysql> CALL sp_conceder_prestamo(60, 4, 10000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P cliente con 2 vivos', 'LIMITE_PRESTAMOS', @r);
Query OK, 1 row affected (0.00 sec)

#Fallo A MITAD: el prestamo y la suma al saldo ya estan hechos cuando peta el movimiento del abono
mysql> SET @fallo_provocado = 1;
Query OK, 0 rows affected (0.00 sec)

mysql> CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SET @fallo_provocado = 0;
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P fallo a mitad (abono)', 'FALLO_PROVOCADO_EN_EL_ABONO', @r);
Query OK, 1 row affected (0.00 sec)

mysql> DROP TRIGGER trg_prueba_fallo_abono;
Query OK, 0 rows affected (0.00 sec)

#-------------------------------------------------------------------------
# DESPUES DE LOS FALLOS: TODO TIENE QUE ESTAR COMO EN LA FOTO
#-------------------------------------------------------------------------
mysql> SELECT COUNT(*) AS cuentas_con_saldo_cambiado
    -> FROM cuentas c JOIN foto_cuentas f ON f.id_cuentas = c.id_cuentas
    -> WHERE c.saldo <> f.saldo;
+----------------------------+
| cuentas_con_saldo_cambiado |
+----------------------------+
|                          0 |
+----------------------------+
1 row in set (0.01 sec)

mysql> SELECT 'antes' AS momento, f.* FROM foto_filas f
    -> UNION ALL
    -> SELECT 'despues', (SELECT COUNT(*) FROM transferencias), (SELECT COUNT(*) FROM movimientos),
    ->        (SELECT COUNT(*) FROM prestamos), (SELECT SUM(saldo) FROM cuentas);
+---------+----------------+-------------+-----------+-------------+
| momento | transferencias | movimientos | prestamos | saldo_total |
+---------+----------------+-------------+-----------+-------------+
| antes   |            600 |       10098 |        80 |  4252755.04 |
| despues |            600 |       10098 |        80 |  4252755.04 |
+---------+----------------+-------------+-----------+-------------+
2 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# CASOS QUE VAN BIEN
#-------------------------------------------------------------------------
#Interna: de anabelen (4) a cliente.demo (1)
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 150, 'Devolucion cena', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T interna', 'SUCCESS', @r);
Query OK, 1 row affected (0.00 sec)

#Externa: a otro banco, solo hay cargo
mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 80, 'Factura', @r);
Query OK, 0 rows affected (0.01 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T externa', 'SUCCESS', @r);
Query OK, 1 row affected (0.00 sec)

#Prestamo de 10000 a anabelen en su corriente (6), lo concede su gestor (4)
mysql> CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P concedido', 'SUCCESS', @r);
Query OK, 1 row affected (0.00 sec)

mysql> SELECT f.id_cuentas, f.saldo AS antes, c.saldo AS despues, c.saldo - f.saldo AS diferencia
    -> FROM foto_cuentas f JOIN cuentas c ON c.id_cuentas = f.id_cuentas
    -> WHERE c.saldo <> f.saldo;
+------------+----------+----------+------------+
| id_cuentas | antes    | despues  | diferencia |
+------------+----------+----------+------------+
|          1 |     4.47 |   154.47 |     150.00 |
|          4 | 12795.47 | 12645.47 |    -150.00 |
|          5 | 17186.74 | 17106.74 |     -80.00 |
|          6 |  6008.53 | 16008.53 |   10000.00 |
+------------+----------+----------+------------+
4 rows in set (0.00 sec)

#Lo que han dejado escrito (los ids que gastaron los ROLLBACK no se recuperan, por eso hay huecos)
mysql> SELECT id_transferencias, id_cuentas_origen, iban_destino, importe, concepto, estado
    -> FROM transferencias ORDER BY id_transferencias DESC LIMIT 2;
+-------------------+-------------------+--------------------------+---------+-----------------+------------+
| id_transferencias | id_cuentas_origen | iban_destino             | importe | concepto        | estado     |
+-------------------+-------------------+--------------------------+---------+-----------------+------------+
|               603 |                 5 | ES3379451697775893713618 |   80.00 | Factura         | completada |
|               602 |                 4 | ES5090260475205139547211 |  150.00 | Devolucion cena | completada |
+-------------------+-------------------+--------------------------+---------+-----------------+------------+
2 rows in set (0.00 sec)

mysql> SELECT id_movimientos, id_cuentas, id_transferencias, tipo, importe, saldo_resultante, concepto
    -> FROM movimientos ORDER BY id_movimientos DESC LIMIT 4;
+----------------+------------+-------------------+------------------------+----------+------------------+-----------------------------------------+
| id_movimientos | id_cuentas | id_transferencias | tipo                   | importe  | saldo_resultante | concepto                                |
+----------------+------------+-------------------+------------------------+----------+------------------+-----------------------------------------+
|          10103 |          6 |              NULL | ingreso                | 10000.00 |         16008.53 | Abono prestamo 82                       |
|          10102 |          5 |               603 | transferencia_emitida  |   -80.00 |         17106.74 | Transferencia: Factura                  |
|          10101 |          1 |               602 | transferencia_recibida |   150.00 |           154.47 | Transferencia recibida: Devolucion cena |
|          10100 |          4 |               602 | transferencia_emitida  |  -150.00 |         12645.47 | Transferencia: Devolucion cena          |
+----------------+------------+-------------------+------------------------+----------+------------------+-----------------------------------------+
4 rows in set (0.00 sec)

mysql> SELECT id_prestamos, id_clientes, id_cuentas, id_empleados, importe, plazo_meses, fecha_inicio, estado
    -> FROM prestamos ORDER BY id_prestamos DESC LIMIT 1;
+--------------+-------------+------------+--------------+----------+-------------+--------------+----------+
| id_prestamos | id_clientes | id_cuentas | id_empleados | importe  | plazo_meses | fecha_inicio | estado   |
+--------------+-------------+------------+--------------+----------+-------------+--------------+----------+
|           82 |           4 |          6 |            4 | 10000.00 |          48 | 2026-11-15   | aprobado |
+--------------+-------------+------------+--------------+----------+-------------+--------------+----------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# RESUMEN
#-------------------------------------------------------------------------
mysql> SELECT n, caso, esperado, resultado, IF(resultado = esperado, 'OK', 'MAL') AS ok FROM resultados ORDER BY n;
+----+-------------------------------+-----------------------------+-----------------------------+----+
| n  | caso                          | esperado                    | resultado                   | ok |
+----+-------------------------------+-----------------------------+-----------------------------+----+
|  1 | T importe negativo            | IMPORTE_INVALIDO            | IMPORTE_INVALIDO            | OK |
|  2 | T origen no existe            | CUENTA_NO_EXISTE            | CUENTA_NO_EXISTE            | OK |
|  3 | T origen bloqueada            | CUENTA_NO_ACTIVA            | CUENTA_NO_ACTIVA            | OK |
|  4 | T sin saldo                   | SALDO_INSUFICIENTE          | SALDO_INSUFICIENTE          | OK |
|  5 | T misma cuenta                | MISMA_CUENTA                | MISMA_CUENTA                | OK |
|  6 | T destino bloqueado           | CUENTA_DESTINO_NO_ACTIVA    | CUENTA_DESTINO_NO_ACTIVA    | OK |
|  7 | T destino PandaBank no existe | CUENTA_DESTINO_NO_EXISTE    | CUENTA_DESTINO_NO_EXISTE    | OK |
|  8 | T error de MySQL (NOT NULL)   | SOMETHING_WENT_WRONG 1048   | SOMETHING_WENT_WRONG 1048   | OK |
|  9 | T fallo a mitad (abono)       | FALLO_PROVOCADO_EN_EL_ABONO | FALLO_PROVOCADO_EN_EL_ABONO | OK |
| 10 | T con transaccion abierta     | TRANSACCION_YA_ABIERTA      | TRANSACCION_YA_ABIERTA      | OK |
| 11 | P importe fuera de rango      | IMPORTE_INVALIDO            | IMPORTE_INVALIDO            | OK |
| 12 | P plazo de 6 meses            | PLAZO_INVALIDO              | PLAZO_INVALIDO              | OK |
| 13 | P lo concede un cajero        | EMPLEADO_NO_AUTORIZADO      | EMPLEADO_NO_AUTORIZADO      | OK |
| 14 | P cuenta bloqueada            | CUENTA_NO_ACTIVA            | CUENTA_NO_ACTIVA            | OK |
| 15 | P cliente con 2 vivos         | LIMITE_PRESTAMOS            | LIMITE_PRESTAMOS            | OK |
| 16 | P fallo a mitad (abono)       | FALLO_PROVOCADO_EN_EL_ABONO | FALLO_PROVOCADO_EN_EL_ABONO | OK |
| 17 | T interna                     | SUCCESS                     | SUCCESS                     | OK |
| 18 | T externa                     | SUCCESS                     | SUCCESS                     | OK |
| 19 | P concedido                   | SUCCESS                     | SUCCESS                     | OK |
+----+-------------------------------+-----------------------------+-----------------------------+----+
19 rows in set (0.00 sec)
```

## Comprobaciones de M0 después de las pruebas

```
$ db/m1/como.sh root db/checks/comprobaciones.sql
mysql> -- comprobaciones de que los datos del seed tienen sentido;
Query OK, 0 rows affected (0.00 sec)

mysql> -- lanzar con:;
Query OK, 0 rows affected (0.00 sec)

mysql> --   docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/comprobaciones.sql;
Query OK, 0 rows affected (0.00 sec)

mysql> -- todo lo que pone "tiene que dar 0" si da otra cosa hay algo mal en el seed;
Query OK, 0 rows affected (0.00 sec)

mysql> -- 15/10: con el seed de ahora sale casi todo mal (saldos negativos, iban de 400 bancos distintos etc), avisado a marc;
Query OK, 0 rows affected (0.00 sec)

mysql> -- 16/10: con lo que ha cambiado marc ya sale todo bien;
Query OK, 0 rows affected (0.00 sec)

mysql> -- filas por tabla;
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT 'sucursales' AS tabla, COUNT(*) AS filas FROM sucursales
    -> UNION ALL SELECT 'empleados', COUNT(*) FROM empleados
    -> UNION ALL SELECT 'clientes', COUNT(*) FROM clientes
    -> UNION ALL SELECT 'usuarios', COUNT(*) FROM usuarios
    -> UNION ALL SELECT 'cuentas', COUNT(*) FROM cuentas
    -> UNION ALL SELECT 'tarjetas', COUNT(*) FROM tarjetas
    -> UNION ALL SELECT 'transferencias', COUNT(*) FROM transferencias
    -> UNION ALL SELECT 'movimientos', COUNT(*) FROM movimientos
    -> UNION ALL SELECT 'prestamos', COUNT(*) FROM prestamos
    -> UNION ALL SELECT 'auditoria', COUNT(*) FROM auditoria;
+----------------+-------+
| tabla          | filas |
+----------------+-------+
| sucursales     |     8 |
| empleados      |    53 |
| clientes       |   300 |
| usuarios       |   305 |
| cuentas        |   406 |
| tarjetas       |   340 |
| transferencias |   602 |
| movimientos    | 10102 |
| prestamos      |    81 |
| auditoria      |  1456 |
+----------------+-------+
10 rows in set (0.00 sec)

mysql> -- cuentas con saldo negativo (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS cuentas_saldo_negativo FROM cuentas WHERE saldo < 0;
+------------------------+
| cuentas_saldo_negativo |
+------------------------+
|                      0 |
+------------------------+
1 row in set (0.00 sec)

mysql> -- movimientos que dejan la cuenta en negativo (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_saldo_negativo FROM movimientos WHERE saldo_resultante < 0;
+----------------------------+
| movimientos_saldo_negativo |
+----------------------------+
|                          0 |
+----------------------------+
1 row in set (0.00 sec)

mysql> -- el saldo de la cuenta tiene que ser la suma de sus movimientos (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS saldo_no_cuadra_con_suma
    -> FROM cuentas c
    -> LEFT JOIN (SELECT id_cuentas, SUM(importe) AS total FROM movimientos GROUP BY id_cuentas) m
    ->        ON m.id_cuentas = c.id_cuentas
    -> WHERE c.saldo <> IFNULL(m.total, 0);
+--------------------------+
| saldo_no_cuadra_con_suma |
+--------------------------+
|                        0 |
+--------------------------+
1 row in set (0.01 sec)

mysql> -- y tambien el saldo_resultante del ultimo movimiento (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS saldo_no_cuadra_con_ultimo
    -> FROM cuentas c
    -> WHERE c.saldo <> IFNULL((SELECT m.saldo_resultante FROM movimientos m
    ->                          WHERE m.id_cuentas = c.id_cuentas
    ->                          ORDER BY m.fecha DESC, m.id_movimientos DESC LIMIT 1), 0);
+----------------------------+
| saldo_no_cuadra_con_ultimo |
+----------------------------+
|                          0 |
+----------------------------+
1 row in set (0.01 sec)

mysql> -- pagos con tarjeta sin tarjeta (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS pagos_sin_tarjeta FROM movimientos WHERE tipo = 'pago_tarjeta' AND id_tarjetas IS NULL;
+-------------------+
| pagos_sin_tarjeta |
+-------------------+
|                 0 |
+-------------------+
1 row in set (0.01 sec)

mysql> -- transferencias completadas vs movimientos de transferencia emitida (tienen que ser iguales);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT (SELECT COUNT(*) FROM transferencias WHERE estado = 'completada') AS transf_completadas,
    ->        (SELECT COUNT(*) FROM movimientos WHERE tipo = 'transferencia_emitida') AS mov_transf_emitida;
+--------------------+--------------------+
| transf_completadas | mov_transf_emitida |
+--------------------+--------------------+
|                514 |                514 |
+--------------------+--------------------+
1 row in set (0.00 sec)

mysql> -- transferencias completadas sin su movimiento de cargo en la cuenta origen (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS completadas_sin_cargo
    -> FROM transferencias t
    -> WHERE t.estado = 'completada'
    ->   AND NOT EXISTS (SELECT 1 FROM movimientos m
    ->                   WHERE m.id_transferencias = t.id_transferencias
    ->                     AND m.id_cuentas = t.id_cuentas_origen
    ->                     AND m.importe = -t.importe);
+-----------------------+
| completadas_sin_cargo |
+-----------------------+
|                     0 |
+-----------------------+
1 row in set (0.00 sec)

mysql> -- transferencias internas completadas (destino es un iban nuestro) sin el abono en destino (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS internas_sin_abono
    -> FROM transferencias t
    -> JOIN cuentas d ON d.iban = t.iban_destino
    -> WHERE t.estado = 'completada'
    ->   AND NOT EXISTS (SELECT 1 FROM movimientos m
    ->                   WHERE m.id_transferencias = t.id_transferencias
    ->                     AND m.id_cuentas = d.id_cuentas
    ->                     AND m.importe = t.importe);
+--------------------+
| internas_sin_abono |
+--------------------+
|                  0 |
+--------------------+
1 row in set (0.00 sec)

mysql> -- rechazadas o pendientes que han movido dinero (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS no_completadas_con_movimiento
    -> FROM transferencias t
    -> JOIN movimientos m ON m.id_transferencias = t.id_transferencias
    -> WHERE t.estado <> 'completada';
+-------------------------------+
| no_completadas_con_movimiento |
+-------------------------------+
|                             0 |
+-------------------------------+
1 row in set (0.00 sec)

mysql> -- pagos con tarjeta caducada o con tarjeta de otra cuenta (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> -- ojo con el DATE(), la tarjeta vale todo el dia de la caducidad. sin el DATE salia 1 falso positivo (pago el mismo dia a las 17h);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS pagos_tarjeta_raros
    -> FROM movimientos m
    -> JOIN tarjetas t ON t.id_tarjetas = m.id_tarjetas
    -> WHERE DATE(m.fecha) > t.caducidad OR t.id_cuentas <> m.id_cuentas;
+---------------------+
| pagos_tarjeta_raros |
+---------------------+
|                   0 |
+---------------------+
1 row in set (0.00 sec)

mysql> -- todas las cuentas tendrian que ser del mismo banco (codigo de entidad, posiciones 5-8 del iban);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(DISTINCT SUBSTRING(iban, 5, 4)) AS entidades_distintas FROM cuentas;
+---------------------+
| entidades_distintas |
+---------------------+
|                   1 |
+---------------------+
1 row in set (0.00 sec)

mysql> -- prestamos que empiezan antes de abrir la cuenta (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS prestamos_antes_de_cuenta
    -> FROM prestamos p JOIN cuentas c ON c.id_cuentas = p.id_cuentas
    -> WHERE p.fecha_inicio < c.fecha_apertura;
+---------------------------+
| prestamos_antes_de_cuenta |
+---------------------------+
|                         0 |
+---------------------------+
1 row in set (0.00 sec)

mysql> -- prestamos amortizados que no les ha dado tiempo a pagarse (tiene que dar 0)  [marc];
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS amortizados_imposibles
    -> FROM prestamos
    -> WHERE estado = 'amortizado' AND DATE_ADD(fecha_inicio, INTERVAL plazo_meses MONTH) > '2026-10-12';
+------------------------+
| amortizados_imposibles |
+------------------------+
|                      0 |
+------------------------+
1 row in set (0.00 sec)
```
