<!--
+-----------------------------------------------------------------------+
|  @author     Marc Moreno (LiLPandemio)                                |
|  @email      marc.moreno@estudiant.enti.cat                           |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Evidencias M2: fallos de M1 antes y después

Salida completa de "db/m2/pruebas/fallos_m1.sh", que reproduce los fallos de la revisión de M1 que se arreglan en M2:

- Suplantación del filtro de identidad de las vistas de filas ("CLIENTE.DEMO", "clíente.demo" y "cliente.demo@x").
- IBAN con espacios en "sp_transferencia".
- La cuenta de la app con ALL sobre "pandabank": lee las tablas, borra auditoría y redefine una vista de seguridad.

Es el mismo script en los dos casos. El antes es el código de la etiqueta M1 levantado desde cero el 08/12/2026, justo después del checklist CIS de [cis.md](cis.md). En M1 la última parte redefine "v_mis_cuentas" de verdad, por lo que después se tira el volumen. El después es M2 levantado desde cero el mismo día a las 20:29, en el orden del README (checklist, roles y esto). Por eso los saldos de las cuentas 1 y 4 no son los del seed: "roles.sh" ya ha movido 1 euro en cada sentido.

Volver al informe: [SBD_GrupoX_M2.md](../SBD_GrupoX_M2.md)

## Antes (M1)

```
$ db/m2/pruebas/fallos_m1.sh
########## suplantacion del filtro de las vistas de filas ##########
mysql> CREATE USER 'CLIENTE.DEMO'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> CREATE USER 'clíente.demo'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> CREATE USER 'cliente.demo@x'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.00 sec)

mysql> GRANT SELECT ON pandabank.v_mis_cuentas TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected, 3 warnings (0.01 sec)

mysql> GRANT SELECT ON pandabank.v_mis_movimientos TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected, 3 warnings (0.00 sec)


---------- CLIENTE.DEMO ----------
mysql> SELECT USER(), CURRENT_USER();
+------------------------+------------------------+
| USER()                 | CURRENT_USER()         |
+------------------------+------------------------+
| CLIENTE.DEMO@localhost | CLIENTE.DEMO@localhost |
+------------------------+------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


---------- clíente.demo ----------
mysql> SELECT USER(), CURRENT_USER();
+-------------------------+-------------------------+
| USER()                  | CURRENT_USER()          |
+-------------------------+-------------------------+
| clíente.demo@localhost  | clíente.demo@localhost  |
+-------------------------+-------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


---------- cliente.demo@x ----------
mysql> SELECT USER(), CURRENT_USER();
+--------------------------+--------------------------+
| USER()                   | CURRENT_USER()           |
+--------------------------+--------------------------+
| cliente.demo@x@localhost | cliente.demo@x@localhost |
+--------------------------+--------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


---------- el cliente.demo de verdad, para comparar ----------
mysql> SELECT USER(), CURRENT_USER();
+------------------------+----------------+
| USER()                 | CURRENT_USER() |
+------------------------+----------------+
| cliente.demo@localhost | cliente.demo@% |
+------------------------+----------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


mysql> DROP USER 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS grants_que_quedan FROM mysql.tables_priv WHERE User IN ('CLIENTE.DEMO', 'clíente.demo', 'cliente.demo@x');
+-------------------+
| grants_que_quedan |
+-------------------+
|                 0 |
+-------------------+
1 row in set (0.00 sec)


########## IBAN con espacios en sp_transferencia ##########
mysql> SELECT id_cuentas, saldo FROM cuentas WHERE id_cuentas IN (1, 4);
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          1 |     4.47 |
|          4 | 12795.47 |
+------------+----------+
2 rows in set (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES50 9026 0475 2051 3954 7211', 'Salomé Álvarez Viñas', 10, 'IBAN con espacios', @r);
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT @r;
+---------+
| @r      |
+---------+
| SUCCESS |
+---------+
1 row in set (0.00 sec)

mysql> SELECT id_transferencias, iban_destino, importe, estado FROM transferencias ORDER BY id_transferencias DESC LIMIT 1;
+-------------------+-------------------------------+---------+------------+
| id_transferencias | iban_destino                  | importe | estado     |
+-------------------+-------------------------------+---------+------------+
|               601 | ES50 9026 0475 2051 3954 7211 |   10.00 | completada |
+-------------------+-------------------------------+---------+------------+
1 row in set (0.00 sec)

#movimientos de esa transferencia: si es interna tiene que haber 2 (cargo y abono)
mysql> SELECT id_cuentas, tipo, importe FROM movimientos WHERE id_transferencias = (SELECT MAX(id_transferencias) FROM transferencias);
+------------+-----------------------+---------+
| id_cuentas | tipo                  | importe |
+------------+-----------------------+---------+
|          4 | transferencia_emitida |  -10.00 |
+------------+-----------------------+---------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, saldo FROM cuentas WHERE id_cuentas IN (1, 4);
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          1 |     4.47 |
|          4 | 12785.47 |
+------------+----------+
2 rows in set (0.00 sec)


########## la cuenta de la app hace lo que quiere con la BD (va la ultima) ##########
mysql> SELECT CURRENT_USER();
+-----------------+
| CURRENT_USER()  |
+-----------------+
| pandabank_app@% |
+-----------------+
1 row in set (0.00 sec)

mysql> SHOW GRANTS;
+--------------------------------------------------------------+
| Grants for pandabank_app@%                                   |
+--------------------------------------------------------------+
| GRANT USAGE ON *.* TO `pandabank_app`@`%`                    |
| GRANT ALL PRIVILEGES ON `pandabank`.* TO `pandabank_app`@`%` |
+--------------------------------------------------------------+
2 rows in set (0.00 sec)

#Leer las tablas sin pasar por ninguna vista
mysql> SELECT COUNT(*) AS cuentas, SUM(saldo) AS saldo_total FROM cuentas;
+---------+-------------+
| cuentas | saldo_total |
+---------+-------------+
|     406 |  4252745.04 |
+---------+-------------+
1 row in set (0.00 sec)

#Tapar el rastro (T12 de M0)
mysql> DELETE FROM auditoria WHERE id_auditoria = 1;
Query OK, 1 row affected (0.01 sec)

#Y el gordo: redefinir una vista de seguridad. Los GRANT de los clientes van por NOMBRE, asi que siguen valiendo con la vista nueva
mysql> CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT id_cuentas, iban, tipo, saldo, estado, fecha_apertura, 'da igual' AS sucursal FROM cuentas;
Query OK, 0 rows affected (0.01 sec)


---------- y ahora cliente.demo consulta SU vista ----------
mysql> SELECT COUNT(*) AS cuentas_que_ve, SUM(saldo) AS saldo_que_ve FROM v_mis_cuentas;
+----------------+--------------+
| cuentas_que_ve | saldo_que_ve |
+----------------+--------------+
|            406 |   4252745.04 |
+----------------+--------------+
1 row in set (0.00 sec)

```

## Después (M2)

```
$ db/m2/pruebas/fallos_m1.sh
########## suplantacion del filtro de las vistas de filas ##########
mysql> CREATE USER 'CLIENTE.DEMO'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> CREATE USER 'clíente.demo'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.00 sec)

mysql> CREATE USER 'cliente.demo@x'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> GRANT SELECT ON pandabank.v_mis_cuentas TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected, 3 warnings (0.01 sec)

mysql> GRANT SELECT ON pandabank.v_mis_movimientos TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected, 3 warnings (0.00 sec)


---------- CLIENTE.DEMO ----------
mysql> SELECT USER(), CURRENT_USER();
+------------------------+------------------------+
| USER()                 | CURRENT_USER()         |
+------------------------+------------------------+
| CLIENTE.DEMO@localhost | CLIENTE.DEMO@localhost |
+------------------------+------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
Empty set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  0 |
+--------------------+
1 row in set (0.02 sec)


---------- clíente.demo ----------
mysql> SELECT USER(), CURRENT_USER();
+-------------------------+-------------------------+
| USER()                  | CURRENT_USER()          |
+-------------------------+-------------------------+
| clíente.demo@localhost  | clíente.demo@localhost  |
+-------------------------+-------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
Empty set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  0 |
+--------------------+
1 row in set (0.02 sec)


---------- cliente.demo@x ----------
mysql> SELECT USER(), CURRENT_USER();
+--------------------------+--------------------------+
| USER()                   | CURRENT_USER()           |
+--------------------------+--------------------------+
| cliente.demo@x@localhost | cliente.demo@x@localhost |
+--------------------------+--------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
Empty set (0.01 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  0 |
+--------------------+
1 row in set (0.02 sec)


---------- el cliente.demo de verdad, para comparar ----------
mysql> SELECT USER(), CURRENT_USER();
+------------------------+------------------------+
| USER()                 | CURRENT_USER()         |
+------------------------+------------------------+
| cliente.demo@localhost | cliente.demo@localhost |
+------------------------+------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  8 |
+--------------------+
1 row in set (0.02 sec)


mysql> DROP USER 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected (0.02 sec)

mysql> SELECT COUNT(*) AS grants_que_quedan FROM mysql.tables_priv WHERE User IN ('CLIENTE.DEMO', 'clíente.demo', 'cliente.demo@x');
+-------------------+
| grants_que_quedan |
+-------------------+
|                 0 |
+-------------------+
1 row in set (0.00 sec)


########## IBAN con espacios en sp_transferencia ##########
mysql> SELECT id_cuentas, saldo FROM cuentas WHERE id_cuentas IN (1, 4);
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          1 |     4.47 |
|          4 | 12795.47 |
+------------+----------+
2 rows in set (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES50 9026 0475 2051 3954 7211', 'Salomé Álvarez Viñas', 10, 'IBAN con espacios', @r);
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT @r;
+---------+
| @r      |
+---------+
| SUCCESS |
+---------+
1 row in set (0.00 sec)

mysql> SELECT id_transferencias, iban_destino, importe, estado FROM transferencias ORDER BY id_transferencias DESC LIMIT 1;
+-------------------+--------------------------+---------+------------+
| id_transferencias | iban_destino             | importe | estado     |
+-------------------+--------------------------+---------+------------+
|               603 | ES5090260475205139547211 |   10.00 | completada |
+-------------------+--------------------------+---------+------------+
1 row in set (0.00 sec)

#movimientos de esa transferencia: si es interna tiene que haber 2 (cargo y abono)
mysql> SELECT id_cuentas, tipo, importe FROM movimientos WHERE id_transferencias = (SELECT MAX(id_transferencias) FROM transferencias);
+------------+------------------------+---------+
| id_cuentas | tipo                   | importe |
+------------+------------------------+---------+
|          4 | transferencia_emitida  |  -10.00 |
|          1 | transferencia_recibida |   10.00 |
+------------+------------------------+---------+
2 rows in set (0.00 sec)

mysql> SELECT id_cuentas, saldo FROM cuentas WHERE id_cuentas IN (1, 4);
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          1 |    14.47 |
|          4 | 12785.47 |
+------------+----------+
2 rows in set (0.00 sec)


########## la cuenta de la app hace lo que quiere con la BD (va la ultima) ##########
mysql> SELECT CURRENT_USER();
+-------------------------+
| CURRENT_USER()          |
+-------------------------+
| pandabank_app@localhost |
+-------------------------+
1 row in set (0.00 sec)

mysql> SHOW GRANTS;
+------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------+
| Grants for pandabank_app@localhost                                                                                                                                                                                                 |
+------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `pandabank_app`@`localhost`                                                                                                                                                                                  |
| GRANT INSERT ON `pandabank`.`auditoria` TO `pandabank_app`@`localhost`                                                                                                                                                             |
| GRANT SELECT (`activo`, `contraseña`, `id_clientes`, `id_empleados`, `id_usuarios`, `intentos_fallidos`, `rol`, `usuario`), UPDATE (`intentos_fallidos`, `ultimo_login`) ON `pandabank`.`usuarios` TO `pandabank_app`@`localhost`  |
| GRANT `rol_app`@`localhost` TO `pandabank_app`@`localhost`                                                                                                                                                                         |
+------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------+
4 rows in set (0.00 sec)

#Leer las tablas sin pasar por ninguna vista
mysql> SELECT COUNT(*) AS cuentas, SUM(saldo) AS saldo_total FROM cuentas;
ERROR 1142 (42000) at line 4: SELECT command denied to user 'pandabank_app'@'localhost' for table 'cuentas'

#Tapar el rastro (T12 de M0)
mysql> DELETE FROM auditoria WHERE id_auditoria = 1;
ERROR 1142 (42000) at line 6: DELETE command denied to user 'pandabank_app'@'localhost' for table 'auditoria'

#Y el gordo: redefinir una vista de seguridad. Los GRANT de los clientes van por NOMBRE, asi que siguen valiendo con la vista nueva
mysql> CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT id_cuentas, iban, tipo, saldo, estado, fecha_apertura, 'da igual' AS sucursal FROM cuentas;
ERROR 1142 (42000) at line 8: CREATE VIEW command denied to user 'pandabank_app'@'localhost' for table 'v_mis_cuentas'

---------- y ahora cliente.demo consulta SU vista ----------
mysql> SELECT COUNT(*) AS cuentas_que_ve, SUM(saldo) AS saldo_que_ve FROM v_mis_cuentas;
+----------------+--------------+
| cuentas_que_ve | saldo_que_ve |
+----------------+--------------+
|              1 |        14.47 |
+----------------+--------------+
1 row in set (0.00 sec)

```

Justo después, el último paso del README: las comprobaciones de los datos siguen todas a 0 después de los roles y de esto.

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
| transferencias |   603 |
| movimientos    | 10106 |
| prestamos      |    82 |
| auditoria      |  1457 |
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
1 row in set (0.50 sec)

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
|                515 |                515 |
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
