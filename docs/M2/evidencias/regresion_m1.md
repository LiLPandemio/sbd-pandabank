<!--
+-----------------------------------------------------------------------+
|  @author     Marc Moreno (LiLPandemio)                                |
|  @email      marc.moreno@estudiant.enti.cat                           |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Evidencias M2: las pruebas de M1 siguen funcionando en M2

M2 cambia cosas que usan las pruebas de M1: las cuentas de prueba pasan a host "localhost" con roles, vistas y procedimientos tienen otro DEFINER, la transferencia y el préstamo pasan a tener un procedimiento base por dentro y la cuenta de la app ya no puede tocar las tablas (por eso "dos_sesiones.sh" va ahora como root). Aquí se lanzan las pruebas de M1 tal cual dice el README, sobre M2 levantado desde cero el 08/12/2026 a las 20:30 (otro arranque distinto del de las pruebas de M2, para que los datos sean los del seed como en M1).

Salen los mismos resultados que en las evidencias de M1 ([vistas](../../M1/evidencias/vistas.md), [transacciones](../../M1/evidencias/transacciones.md), [aislamiento](../../M1/evidencias/aislamiento.md)). Cambia lo que tiene que cambiar: el host de las cuentas ("localhost" en vez de "%"), que los privilegios llegan por rol, el DEFINER y que A y B son root.

"vistas.sh" va entero. Del resto van extractos de la salida completa, filtrada con `grep -v` para quitar bordes de tabla, líneas "Query OK", "rows in set" y líneas vacías (lo mismo que se hizo en el informe de M1). Los valores no se tocan.

Volver al informe: [SBD_GrupoX_M2.md](../SBD_GrupoX_M2.md)

## Vistas (completo)

```
$ db/m1/pruebas/vistas.sh
########## cliente.demo ##########
# Pruebas de las vistas de cliente. Es el MISMO fichero para cliente.demo y para
# anabelen.garcia969, y cada uno tiene que ver solo lo suyo:
#   db/m1/como.sh cliente.demo db/m1/pruebas/vistas_cliente.sql
#   db/m1/como.sh anabelen.garcia969 db/m1/pruebas/vistas_cliente.sql
mysql> SELECT USER(), CURRENT_USER();
+------------------------+------------------------+
| USER()                 | CURRENT_USER()         |
+------------------------+------------------------+
| cliente.demo@localhost | cliente.demo@localhost |
+------------------------+------------------------+
1 row in set (0.00 sec)

#Sus cuentas
mysql> SELECT id_cuentas, iban, tipo, saldo, estado, sucursal FROM v_mis_cuentas;
+------------+--------------------------+-----------+-------+--------+--------------------------+
| id_cuentas | iban                     | tipo      | saldo | estado | sucursal                 |
+------------+--------------------------+-----------+-------+--------+--------------------------+
|          1 | ES5090260475205139547211 | corriente |  4.47 | activa | PandaBank Sevilla Centro |
+------------+--------------------------+-----------+-------+--------+--------------------------+
1 row in set (0.01 sec)

#Pidiendo cuentas de los dos clientes (1 = cliente.demo, 4-6 = anabelen) solo salen las propias
mysql> SELECT id_cuentas, iban FROM v_mis_cuentas WHERE id_cuentas IN (1, 4, 5, 6);
+------------+--------------------------+
| id_cuentas | iban                     |
+------------+--------------------------+
|          1 | ES5090260475205139547211 |
+------------+--------------------------+
1 row in set (0.00 sec)

#Su extracto, resumido por cuenta y los 3 ultimos movimientos
mysql> SELECT iban, COUNT(*) AS movimientos, MIN(fecha) AS desde, MAX(fecha) AS hasta FROM v_mis_movimientos GROUP BY iban;
+--------------------------+-------------+---------------------+---------------------+
| iban                     | movimientos | desde               | hasta               |
+--------------------------+-------------+---------------------+---------------------+
| ES5090260475205139547211 |           6 | 2026-07-08 14:01:19 | 2026-09-17 07:45:53 |
+--------------------------+-------------+---------------------+---------------------+
1 row in set (0.02 sec)

mysql> SELECT fecha, tipo, importe, saldo_resultante, concepto FROM v_mis_movimientos ORDER BY fecha DESC, id_movimientos DESC LIMIT 3;
+---------------------+-----------+---------+------------------+------------------------+
| fecha               | tipo      | importe | saldo_resultante | concepto               |
+---------------------+-----------+---------+------------------+------------------------+
| 2026-09-17 07:45:53 | comision  |  -11.82 |             4.47 | Comision mantenimiento |
| 2026-08-16 19:12:11 | comision  |   -4.19 |            16.29 | Comision mantenimiento |
| 2026-08-12 07:29:26 | reintegro | -240.56 |            20.48 | Reintegro ventanilla   |
+---------------------+-----------+---------+------------------+------------------------+
3 rows in set (0.01 sec)

#Lo que TIENE que fallar: las tablas, las vistas de otros roles y tocar el saldo por la vista
mysql> SELECT * FROM cuentas LIMIT 1;
ERROR 1142 (42000) at line 19: SELECT command denied to user 'cliente.demo'@'localhost' for table 'cuentas'
mysql> SELECT * FROM movimientos LIMIT 1;
ERROR 1142 (42000) at line 20: SELECT command denied to user 'cliente.demo'@'localhost' for table 'movimientos'
mysql> SELECT * FROM v_mis_clientes;
ERROR 1142 (42000) at line 21: SELECT command denied to user 'cliente.demo'@'localhost' for table 'v_mis_clientes'
mysql> SELECT * FROM v_clientes_publico LIMIT 1;
ERROR 1142 (42000) at line 22: SELECT command denied to user 'cliente.demo'@'localhost' for table 'v_clientes_publico'
mysql> UPDATE v_mis_cuentas SET saldo = 1000000;
ERROR 1142 (42000) at line 23: UPDATE command denied to user 'cliente.demo'@'localhost' for table 'v_mis_cuentas'
mysql> SHOW GRANTS;
+-------------------------------------------------------------------------------------------------+
| Grants for cliente.demo@localhost                                                               |
+-------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `cliente.demo`@`localhost`                                                |
| GRANT SELECT ON `pandabank`.`v_mis_cuentas` TO `cliente.demo`@`localhost`                       |
| GRANT SELECT ON `pandabank`.`v_mis_movimientos` TO `cliente.demo`@`localhost`                   |
| GRANT EXECUTE ON PROCEDURE `pandabank`.`sp_cliente_transferencia` TO `cliente.demo`@`localhost` |
| GRANT `rol_cliente`@`localhost` TO `cliente.demo`@`localhost`                                   |
+-------------------------------------------------------------------------------------------------+
5 rows in set (0.00 sec)


########## anabelen.garcia969 (mismo fichero) ##########
# Pruebas de las vistas de cliente. Es el MISMO fichero para cliente.demo y para
# anabelen.garcia969, y cada uno tiene que ver solo lo suyo:
#   db/m1/como.sh cliente.demo db/m1/pruebas/vistas_cliente.sql
#   db/m1/como.sh anabelen.garcia969 db/m1/pruebas/vistas_cliente.sql
mysql> SELECT USER(), CURRENT_USER();
+------------------------------+------------------------------+
| USER()                       | CURRENT_USER()               |
+------------------------------+------------------------------+
| anabelen.garcia969@localhost | anabelen.garcia969@localhost |
+------------------------------+------------------------------+
1 row in set (0.00 sec)

#Sus cuentas
mysql> SELECT id_cuentas, iban, tipo, saldo, estado, sucursal FROM v_mis_cuentas;
+------------+--------------------------+-----------+----------+--------+---------------------------+
| id_cuentas | iban                     | tipo      | saldo    | estado | sucursal                  |
+------------+--------------------------+-----------+----------+--------+---------------------------+
|          4 | ES4690260623475643707312 | ahorro    | 12795.47 | activa | PandaBank Zaragoza Centro |
|          5 | ES1790260738811416377562 | nomina    | 17186.74 | activa | PandaBank Malaga Centro   |
|          6 | ES5090260374477789061900 | corriente |  6008.53 | activa | PandaBank Valencia Centro |
+------------+--------------------------+-----------+----------+--------+---------------------------+
3 rows in set (0.00 sec)

#Pidiendo cuentas de los dos clientes (1 = cliente.demo, 4-6 = anabelen) solo salen las propias
mysql> SELECT id_cuentas, iban FROM v_mis_cuentas WHERE id_cuentas IN (1, 4, 5, 6);
+------------+--------------------------+
| id_cuentas | iban                     |
+------------+--------------------------+
|          4 | ES4690260623475643707312 |
|          5 | ES1790260738811416377562 |
|          6 | ES5090260374477789061900 |
+------------+--------------------------+
3 rows in set (0.00 sec)

#Su extracto, resumido por cuenta y los 3 ultimos movimientos
mysql> SELECT iban, COUNT(*) AS movimientos, MIN(fecha) AS desde, MAX(fecha) AS hasta FROM v_mis_movimientos GROUP BY iban;
+--------------------------+-------------+---------------------+---------------------+
| iban                     | movimientos | desde               | hasta               |
+--------------------------+-------------+---------------------+---------------------+
| ES4690260623475643707312 |           2 | 2025-10-01 00:05:00 | 2026-08-19 19:35:21 |
| ES1790260738811416377562 |          45 | 2025-10-01 00:05:00 | 2026-10-04 07:30:00 |
| ES5090260374477789061900 |          33 | 2025-10-01 00:05:00 | 2026-10-01 14:44:51 |
+--------------------------+-------------+---------------------+---------------------+
3 rows in set (0.02 sec)

mysql> SELECT fecha, tipo, importe, saldo_resultante, concepto FROM v_mis_movimientos ORDER BY fecha DESC, id_movimientos DESC LIMIT 3;
+---------------------+--------------+---------+------------------+----------------------+
| fecha               | tipo         | importe | saldo_resultante | concepto             |
+---------------------+--------------+---------+------------------+----------------------+
| 2026-10-04 07:30:00 | recibo       | -878.80 |         17186.74 | Recibo alquiler      |
| 2026-10-01 14:44:51 | reintegro    | -245.10 |          6008.53 | Reintegro ventanilla |
| 2026-09-28 22:24:11 | pago_tarjeta | -139.45 |         18065.54 | Amazon               |
+---------------------+--------------+---------+------------------+----------------------+
3 rows in set (0.01 sec)

#Lo que TIENE que fallar: las tablas, las vistas de otros roles y tocar el saldo por la vista
mysql> SELECT * FROM cuentas LIMIT 1;
ERROR 1142 (42000) at line 19: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'cuentas'
mysql> SELECT * FROM movimientos LIMIT 1;
ERROR 1142 (42000) at line 20: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'movimientos'
mysql> SELECT * FROM v_mis_clientes;
ERROR 1142 (42000) at line 21: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'v_mis_clientes'
mysql> SELECT * FROM v_clientes_publico LIMIT 1;
ERROR 1142 (42000) at line 22: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'v_clientes_publico'
mysql> UPDATE v_mis_cuentas SET saldo = 1000000;
ERROR 1142 (42000) at line 23: UPDATE command denied to user 'anabelen.garcia969'@'localhost' for table 'v_mis_cuentas'
mysql> SHOW GRANTS;
+-------------------------------------------------------------------------------------------------------+
| Grants for anabelen.garcia969@localhost                                                               |
+-------------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `anabelen.garcia969`@`localhost`                                                |
| GRANT SELECT ON `pandabank`.`v_mis_cuentas` TO `anabelen.garcia969`@`localhost`                       |
| GRANT SELECT ON `pandabank`.`v_mis_movimientos` TO `anabelen.garcia969`@`localhost`                   |
| GRANT EXECUTE ON PROCEDURE `pandabank`.`sp_cliente_transferencia` TO `anabelen.garcia969`@`localhost` |
| GRANT `rol_cliente`@`localhost` TO `anabelen.garcia969`@`localhost`                                   |
+-------------------------------------------------------------------------------------------------------+
5 rows in set (0.00 sec)


########## empleado.demo (gestor) ##########
# Pruebas de las vistas de empleado con empleado.demo (gestor, empleado 2):
#   db/m1/como.sh empleado.demo db/m1/pruebas/vistas_gestor.sql
mysql> SELECT USER();
+-------------------------+
| USER()                  |
+-------------------------+
| empleado.demo@localhost |
+-------------------------+
1 row in set (0.00 sec)

#Sus clientes, solo los que tiene asignados y sin DNI ni fecha de nacimiento
mysql> SELECT id_clientes, nombre, apellidos, ciudad, n_cuentas, saldo_total FROM v_mis_clientes;
+-------------+------------+------------------+------------------------+-----------+-------------+
| id_clientes | nombre     | apellidos        | ciudad                 | n_cuentas | saldo_total |
+-------------+------------+------------------+------------------------+-----------+-------------+
|          26 | Silvio     | Grande Carnero   | Santa Cruz de Tenerife |         1 |     1430.32 |
|          39 | Venceslás  | Bolaños Rosa     | Pontevedra             |         1 |    11355.60 |
|          42 | Maribel    | Ramos Priego     | Tarragona              |         1 |     3819.62 |
|          61 | Ildefonso  | Piñeiro Sales    | Huesca                 |         2 |     6369.97 |
|          77 | Isabel     | Gelabert Sáenz   | Ourense                |         1 |     2878.17 |
|          92 | Íngrid     | Valera Valera    | Vizcaya                |         1 |    27188.01 |
|         134 | Pablo      | Lobo Tejedor     | Ceuta                  |         1 |      462.93 |
|         136 | Román      | Donaire Torres   | Las Palmas             |         1 |     2202.58 |
|         138 | Belen      | Orozco Bonet     | Guipúzcoa              |         1 |     2270.54 |
|         186 | Maximino   | Baños Doménech   | Segovia                |         1 |     4095.31 |
|         271 | Paz        | Casado Palacios  | Álava                  |         1 |      630.63 |
|         288 | Ernesto    | Villegas Tapia   | Vizcaya                |         2 |    11085.38 |
+-------------+------------+------------------+------------------------+-----------+-------------+
12 rows in set (0.01 sec)

#cliente.demo (cliente 1) y anabelen (cliente 4) los llevan otros gestores, aqui no salen
mysql> SELECT id_clientes, nombre FROM v_mis_clientes WHERE id_clientes IN (1, 4);
Empty set (0.00 sec)

#Por la vista de columnas si los ve, pero sin datos personales
mysql> SELECT * FROM v_clientes_publico WHERE id_clientes IN (1, 4);
+-------------+------------+-----------------+------------+------------------------+----------------------------+
| id_clientes | nombre     | apellidos       | fecha_alta | gestor                 | sucursal_gestor            |
+-------------+------------+-----------------+------------+------------------------+----------------------------+
|           1 | Salomé     | Álvarez Viñas   | 2026-02-28 | Aránzazu Abril Perera  | PandaBank Zaragoza Centro  |
|           4 | Ana Belén  | Garcia Perales  | 2021-04-27 | Curro Porras Beltrán   | PandaBank Barcelona Centro |
+-------------+------------+-----------------+------------+------------------------+----------------------------+
2 rows in set (0.00 sec)

mysql> SELECT * FROM v_empleados_directorio WHERE id_empleados IN (2, 34, 49);
+--------------+-------------+-----------------+---------+----------------------------+---------------------------------------+--------+
| id_empleados | nombre      | apellidos       | puesto  | sucursal                   | correo                                | activo |
+--------------+-------------+-----------------+---------+----------------------------+---------------------------------------+--------+
|            2 | Caridad     | Gisbert Suárez  | gestor  | PandaBank Barcelona Centro | caridad.gisbert2@pandabank.example    |      1 |
|           34 | Aránzazu    | Abril Perera    | gestor  | PandaBank Zaragoza Centro  | aranzazu.abril34@pandabank.example    |      1 |
|           49 | Visitación  | Sotelo Nogueira | auditor | Servicios centrales        | visitacion.sotelo49@pandabank.example |      1 |
+--------------+-------------+-----------------+---------+----------------------------+---------------------------------------+--------+
3 rows in set (0.00 sec)

#Lo que TIENE que fallar: columnas que no estan en la vista y las tablas de verdad
mysql> SELECT dni FROM v_clientes_publico LIMIT 1;
ERROR 1054 (42S22) at line 17: Unknown column 'dni' in 'field list'
mysql> SELECT salario FROM v_empleados_directorio LIMIT 1;
ERROR 1054 (42S22) at line 18: Unknown column 'salario' in 'field list'
mysql> SELECT dni, nombre FROM clientes LIMIT 1;
ERROR 1142 (42000) at line 19: SELECT command denied to user 'empleado.demo'@'localhost' for table 'clientes'
mysql> SELECT dni, salario FROM empleados LIMIT 1;
ERROR 1142 (42000) at line 20: SELECT command denied to user 'empleado.demo'@'localhost' for table 'empleados'
mysql> SELECT * FROM v_mis_cuentas;
ERROR 1142 (42000) at line 21: SELECT command denied to user 'empleado.demo'@'localhost' for table 'v_mis_cuentas'
mysql> SHOW GRANTS;
+-----------------------------------------------------------------------------------------------------+
| Grants for empleado.demo@localhost                                                                  |
+-----------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `empleado.demo`@`localhost`                                                   |
| GRANT SELECT ON `pandabank`.`v_clientes_publico` TO `empleado.demo`@`localhost`                     |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `empleado.demo`@`localhost`                 |
| GRANT SELECT ON `pandabank`.`v_mis_clientes` TO `empleado.demo`@`localhost`                         |
| GRANT EXECUTE ON PROCEDURE `pandabank`.`sp_gestor_conceder_prestamo` TO `empleado.demo`@`localhost` |
| GRANT `rol_gestor`@`localhost` TO `empleado.demo`@`localhost`                                       |
+-----------------------------------------------------------------------------------------------------+
6 rows in set (0.00 sec)


########## root ##########
# Las vistas de filas vistas desde root, para comparar con lo que ven los usuarios de prueba
#   db/m1/como.sh root db/m1/pruebas/vistas_root.sql
#root no es usuario de la app, por lo que las vistas de filas no le devuelven nada (las tablas si)
mysql> SELECT (SELECT COUNT(*) FROM cuentas)           AS tabla_cuentas,
    ->        (SELECT COUNT(*) FROM v_mis_cuentas)     AS v_mis_cuentas,
    ->        (SELECT COUNT(*) FROM v_mis_movimientos) AS v_mis_movimientos,
    ->        (SELECT COUNT(*) FROM v_mis_clientes)    AS v_mis_clientes;
+---------------+---------------+-------------------+----------------+
| tabla_cuentas | v_mis_cuentas | v_mis_movimientos | v_mis_clientes |
+---------------+---------------+-------------------+----------------+
|           406 |             0 |                 0 |              0 |
+---------------+---------------+-------------------+----------------+
1 row in set (0.02 sec)

#Las 5 vistas son DEFINER (se ejecutan con los permisos de root, por eso al usuario le basta con SELECT sobre la vista)
mysql> SELECT table_name, definer, security_type FROM information_schema.views WHERE table_schema = DATABASE();
+------------------------+-----------------------------+---------------+
| TABLE_NAME             | DEFINER                     | SECURITY_TYPE |
+------------------------+-----------------------------+---------------+
| v_auditoria            | pandabank_definer@localhost | DEFINER       |
| v_clientes_publico     | pandabank_definer@localhost | DEFINER       |
| v_clientes_sucursal    | pandabank_definer@localhost | DEFINER       |
| v_control_integridad   | pandabank_definer@localhost | DEFINER       |
| v_empleados_directorio | pandabank_definer@localhost | DEFINER       |
| v_mis_clientes         | pandabank_definer@localhost | DEFINER       |
| v_mis_cuentas          | pandabank_definer@localhost | DEFINER       |
| v_mis_movimientos      | pandabank_definer@localhost | DEFINER       |
| v_usuarios_app         | pandabank_definer@localhost | DEFINER       |
+------------------------+-----------------------------+---------------+
9 rows in set (0.00 sec)

#Usuarios de prueba que hay
mysql> SELECT user, host FROM mysql.user WHERE user IN ('cliente.demo', 'anabelen.garcia969', 'empleado.demo');
+--------------------+-----------+
| user               | host      |
+--------------------+-----------+
| anabelen.garcia969 | localhost |
| cliente.demo       | localhost |
| empleado.demo      | localhost |
+--------------------+-----------+
3 rows in set (0.00 sec)


########## usuario de la app bloqueado = no ve nada ##########
mysql> UPDATE usuarios SET activo = 0 WHERE usuario = 'anabelen.garcia969';
Query OK, 1 row affected (0.00 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;
+----------------+
| cuentas_que_ve |
+----------------+
|              0 |
+----------------+
1 row in set (0.00 sec)

mysql> UPDATE usuarios SET activo = 1 WHERE usuario = 'anabelen.garcia969';
Query OK, 1 row affected (0.01 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;
+----------------+
| cuentas_que_ve |
+----------------+
|              3 |
+----------------+
1 row in set (0.01 sec)


########## por que USER() y no CURRENT_USER() ##########
mysql> CREATE VIEW v_prueba_quien AS SELECT CURRENT_USER() AS current_user_dentro, USER() AS user_dentro;
Query OK, 0 rows affected (0.01 sec)

mysql> GRANT SELECT ON v_prueba_quien TO 'cliente.demo'@'localhost';
Query OK, 0 rows affected, 1 warning (0.00 sec)

mysql> SELECT CURRENT_USER() AS current_user_fuera, v.* FROM v_prueba_quien v;
+------------------------+---------------------+------------------------+
| current_user_fuera     | current_user_dentro | user_dentro            |
+------------------------+---------------------+------------------------+
| cliente.demo@localhost | root@localhost      | cliente.demo@localhost |
+------------------------+---------------------+------------------------+
1 row in set (0.00 sec)

mysql> REVOKE SELECT ON v_prueba_quien FROM 'cliente.demo'@'localhost';
Query OK, 0 rows affected, 1 warning (0.00 sec)

mysql> DROP VIEW v_prueba_quien;
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT COUNT(*) AS grants_huerfanos FROM mysql.tables_priv WHERE Table_name = 'v_prueba_quien';
+------------------+
| grants_huerfanos |
+------------------+
|                0 |
+------------------+
1 row in set (0.00 sec)

```

## Transacciones con fallos provocados (desde la foto de después de los 16 fallos hasta el resumen)

```
$ db/m1/como.sh root db/m1/pruebas/transacciones.sql
[...]
# DESPUES DE LOS FALLOS: TODO TIENE QUE ESTAR COMO EN LA FOTO
#-------------------------------------------------------------------------
mysql> SELECT COUNT(*) AS cuentas_con_saldo_cambiado
    -> FROM cuentas c JOIN foto_cuentas f ON f.id_cuentas = c.id_cuentas
    -> WHERE c.saldo <> f.saldo;
| cuentas_con_saldo_cambiado |
|                          0 |

mysql> SELECT 'antes' AS momento, f.* FROM foto_filas f
    -> UNION ALL
    -> SELECT 'despues', (SELECT COUNT(*) FROM transferencias), (SELECT COUNT(*) FROM movimientos),
    ->        (SELECT COUNT(*) FROM prestamos), (SELECT SUM(saldo) FROM cuentas);
| momento | transferencias | movimientos | prestamos | saldo_total |
| antes   |            600 |       10098 |        80 |  4252755.04 |
| despues |            600 |       10098 |        80 |  4252755.04 |

#-------------------------------------------------------------------------
# CASOS QUE VAN BIEN
#-------------------------------------------------------------------------
#Interna: de anabelen (4) a cliente.demo (1)
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 150, 'Devolucion cena', @r);

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T interna', 'SUCCESS', @r);

#Externa: a otro banco, solo hay cargo
mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 80, 'Factura', @r);

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('T externa', 'SUCCESS', @r);

#Prestamo de 10000 a anabelen en su corriente (6), lo concede su gestor (4)
mysql> CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 48, @r);

mysql> INSERT INTO resultados (caso, esperado, resultado) VALUES ('P concedido', 'SUCCESS', @r);

mysql> SELECT f.id_cuentas, f.saldo AS antes, c.saldo AS despues, c.saldo - f.saldo AS diferencia
    -> FROM foto_cuentas f JOIN cuentas c ON c.id_cuentas = f.id_cuentas
    -> WHERE c.saldo <> f.saldo;
| id_cuentas | antes    | despues  | diferencia |
|          1 |     4.47 |   154.47 |     150.00 |
|          4 | 12795.47 | 12645.47 |    -150.00 |
|          5 | 17186.74 | 17106.74 |     -80.00 |
|          6 |  6008.53 | 16008.53 |   10000.00 |

#Lo que han dejado escrito (los ids que gastaron los ROLLBACK no se recuperan, por eso hay huecos)
mysql> SELECT id_transferencias, id_cuentas_origen, iban_destino, importe, concepto, estado
    -> FROM transferencias ORDER BY id_transferencias DESC LIMIT 2;
| id_transferencias | id_cuentas_origen | iban_destino             | importe | concepto        | estado     |
|               603 |                 5 | ES3379451697775893713618 |   80.00 | Factura         | completada |
|               602 |                 4 | ES5090260475205139547211 |  150.00 | Devolucion cena | completada |

mysql> SELECT id_movimientos, id_cuentas, id_transferencias, tipo, importe, saldo_resultante, concepto
    -> FROM movimientos ORDER BY id_movimientos DESC LIMIT 4;
| id_movimientos | id_cuentas | id_transferencias | tipo                   | importe  | saldo_resultante | concepto                                |
|          10103 |          6 |              NULL | ingreso                | 10000.00 |         16008.53 | Abono prestamo 82                       |
|          10102 |          5 |               603 | transferencia_emitida  |   -80.00 |         17106.74 | Transferencia: Factura                  |
|          10101 |          1 |               602 | transferencia_recibida |   150.00 |           154.47 | Transferencia recibida: Devolucion cena |
|          10100 |          4 |               602 | transferencia_emitida  |  -150.00 |         12645.47 | Transferencia: Devolucion cena          |

mysql> SELECT id_prestamos, id_clientes, id_cuentas, id_empleados, importe, plazo_meses, fecha_inicio, estado
    -> FROM prestamos ORDER BY id_prestamos DESC LIMIT 1;
| id_prestamos | id_clientes | id_cuentas | id_empleados | importe  | plazo_meses | fecha_inicio | estado   |
|           82 |           4 |          6 |            4 | 10000.00 |          48 | 2026-12-08   | aprobado |

#-------------------------------------------------------------------------
# RESUMEN
#-------------------------------------------------------------------------
mysql> SELECT n, caso, esperado, resultado, IF(resultado = esperado, 'OK', 'MAL') AS ok FROM resultados ORDER BY n;
| n  | caso                          | esperado                    | resultado                   | ok |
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

```

## Comprobaciones después de las transacciones (filtrado con grep -E "^\| ", solo nombre y valor)

```
$ db/m1/como.sh root db/checks/comprobaciones.sql
| tabla          | filas |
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
| cuentas_saldo_negativo |
|                      0 |
| movimientos_saldo_negativo |
|                          0 |
| saldo_no_cuadra_con_suma |
|                        0 |
| saldo_no_cuadra_con_ultimo |
|                          0 |
| pagos_sin_tarjeta |
|                 0 |
| transf_completadas | mov_transf_emitida |
|                514 |                514 |
| completadas_sin_cargo |
|                     0 |
| internas_sin_abono |
|                  0 |
| no_completadas_con_movimiento |
|                             0 |
| pagos_tarjeta_raros |
|                   0 |
| entidades_distintas |
|                   1 |
| prestamos_antes_de_cuenta |
|                         0 |
| amortizados_imposibles |
|                      0 |
```

## Escenario 01_lectura_sucia

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/01_lectura_sucia.sql

20:30:20 A | ---- A se presenta
20:30:20 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:30:20 A | | conexion | usuario        |
20:30:20 A | |       25 | root@localhost |

20:30:22 B | ---- B se presenta y se pone en READ UNCOMMITTED
20:30:22 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:30:22 B | | conexion | usuario        |
20:30:22 B | |       26 | root@localhost |
20:30:22 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
20:30:22 B | mysql> SELECT @@transaction_isolation;
20:30:22 B | | @@transaction_isolation |
20:30:22 B | | READ-UNCOMMITTED        |

20:30:24 A | ---- A empieza a ingresar el cheque de 5000 en la cuenta 6, SIN COMMIT
20:30:24 A | mysql> START TRANSACTION;
20:30:24 A | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
20:30:24 A | | saldo    |
20:30:24 A | | 16008.53 |
20:30:24 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;

20:30:26 B | ---- B mira el saldo de la 6 y ve los 5000 que A todavia no ha confirmado (LECTURA SUCIA)
20:30:26 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
20:30:26 B | | saldo    |
20:30:26 B | | 21008.53 |

20:30:28 A | ---- El cheque no tiene fondos, A hace ROLLBACK
20:30:28 A | mysql> ROLLBACK;

20:30:30 B | ---- B vuelve a mirar: esos 5000 no han existido nunca
20:30:30 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
20:30:30 B | | saldo    |
20:30:30 B | | 16008.53 |

20:30:32 B | ---- Ahora lo mismo con B en READ COMMITTED
20:30:32 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
20:30:32 B | mysql> SELECT @@transaction_isolation;
20:30:32 B | | @@transaction_isolation |
20:30:32 B | | READ-COMMITTED          |

20:30:34 A | ---- A repite el ingreso, SIN COMMIT
20:30:34 A | mysql> START TRANSACTION;
20:30:34 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;

20:30:36 B | ---- B solo ve lo confirmado, y tampoco se queda esperando a A
20:30:36 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
20:30:36 B | | saldo    |
20:30:36 B | | 16008.53 |

20:30:38 A | ---- A se echa atras otra vez
20:30:38 A | mysql> ROLLBACK;
20:30:38 A | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
20:30:38 A | | saldo    |
20:30:38 A | | 16008.53 |
```

## Escenario 02_lectura_no_repetible

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/02_lectura_no_repetible.sql

20:30:40 A | ---- A se presenta
20:30:40 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:30:40 A | | conexion | usuario        |
20:30:40 A | |       33 | root@localhost |

20:30:42 B | ---- B se presenta, se pone en READ COMMITTED y empieza el extracto
20:30:42 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:30:42 B | | conexion | usuario        |
20:30:42 B | |       31 | root@localhost |
20:30:42 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
20:30:42 B | mysql> START TRANSACTION;
20:30:42 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
20:30:42 B | | saldo    |
20:30:42 B | | 12645.47 |

20:30:44 A | ---- A transfiere 300 de la 4 a la 1 (sp_transferencia hace su propio COMMIT)
20:30:44 A | mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
20:30:44 A | mysql> SELECT @r;
20:30:44 A | | @r      |
20:30:44 A | | SUCCESS |

20:30:46 B | ---- B vuelve a leer el saldo en la MISMA transaccion y le sale otro (LECTURA NO REPETIBLE)
20:30:46 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
20:30:46 B | | saldo    |
20:30:46 B | | 12345.47 |
20:30:46 B | mysql> COMMIT;

20:30:48 B | ---- Ahora lo mismo con B en REPEATABLE READ
20:30:48 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
20:30:48 B | mysql> START TRANSACTION;
20:30:48 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
20:30:48 B | | saldo    |
20:30:48 B | | 12345.47 |

20:30:50 A | ---- A hace otra transferencia de 300 desde la 4
20:30:50 A | mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
20:30:50 A | mysql> SELECT @r;
20:30:50 A | | @r      |
20:30:50 A | | SUCCESS |

20:30:52 B | ---- B lee lo mismo que al principio: trabaja sobre la foto del inicio de su transaccion
20:30:52 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
20:30:52 B | | saldo    |
20:30:52 B | | 12345.47 |
20:30:52 B | mysql> COMMIT;

20:30:54 B | ---- Al acabar la transaccion ya ve el saldo de verdad
20:30:54 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
20:30:54 B | | saldo    |
20:30:54 B | | 12045.47 |
```

## Escenario 03_lectura_fantasma

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/03_lectura_fantasma.sql

20:30:56 A | ---- A se presenta
20:30:56 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:30:56 A | | conexion | usuario        |
20:30:56 A | |       37 | root@localhost |

20:30:58 B | ---- B se presenta, se pone en READ COMMITTED y empieza el informe
20:30:58 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:30:58 B | | conexion | usuario        |
20:30:58 B | |       39 | root@localhost |
20:30:58 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
20:30:58 B | mysql> START TRANSACTION;
20:30:58 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
20:30:58 B | | transferencias | total  |
20:30:58 B | |              3 | 817.15 |

20:31:00 A | ---- A hace una transferencia nueva desde la 5
20:31:00 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
20:31:00 A | mysql> SELECT @r;
20:31:00 A | | @r      |
20:31:00 A | | SUCCESS |

20:31:02 B | ---- B repite la MISMA consulta y le sale una fila mas (LECTURA FANTASMA)
20:31:02 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
20:31:02 B | | transferencias | total  |
20:31:02 B | |              4 | 937.15 |
20:31:02 B | mysql> COMMIT;

20:31:04 B | ---- Ahora lo mismo con B en REPEATABLE READ
20:31:04 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
20:31:04 B | mysql> START TRANSACTION;
20:31:04 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
20:31:04 B | | transferencias | total  |
20:31:04 B | |              4 | 937.15 |

20:31:06 A | ---- A hace otra transferencia desde la 5
20:31:06 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
20:31:06 A | mysql> SELECT @r;
20:31:06 A | | @r      |
20:31:06 A | | SUCCESS |

20:31:08 B | ---- En REPEATABLE READ el fantasma no aparece, la foto es la del principio
20:31:08 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
20:31:08 B | | transferencias | total  |
20:31:08 B | |              4 | 937.15 |

20:31:10 B | ---- OJITO: pero si B LEE CON BLOQUEO (lo que haria antes de decidir algo y escribir) lee lo ultimo confirmado y el fantasma sale
20:31:10 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5 FOR SHARE;
20:31:10 B | | transferencias | total   |
20:31:10 B | |              5 | 1057.15 |
20:31:10 B | mysql> COMMIT;

20:31:12 B | ---- Y en SERIALIZABLE la consulta bloquea el rango, la siguiente transferencia de A tiene que esperar a B
20:31:12 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
20:31:12 B | mysql> START TRANSACTION;
20:31:12 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
20:31:12 B | | transferencias | total   |
20:31:12 B | |              5 | 1057.15 |

20:31:14 A | ---- A intenta otra transferencia desde la 5, se queda esperando
20:31:14 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);

20:31:16 R | ---- (root solo mira) quien espera a quien
20:31:16 R | mysql> SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
20:31:16 R | | conexion | trx_state | trx_isolation_level | query                                                        |
20:31:16 R | |       37 | LOCK WAIT | READ COMMITTED      | INSERT INTO transferencias (id_cuentas_origen, iban_destino, |
20:31:16 R | |       39 | RUNNING   | SERIALIZABLE        | NULL                                                         |

20:31:18 B | ---- B repite la consulta, sigue igual, y hace COMMIT. Entonces A sigue
20:31:18 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
20:31:18 B | | transferencias | total   |
20:31:18 B | |              5 | 1057.15 |
20:31:18 B | mysql> COMMIT;

20:31:20 A | ---- A ya ha terminado
20:31:20 A | mysql> SELECT @r;
20:31:20 A | | @r      |
20:31:20 A | | SUCCESS |
```

## Escenario 04_nivel_transferencia

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/04_nivel_transferencia.sql

20:31:22 A | ---- A se presenta
20:31:22 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:31:22 A | | conexion | usuario        |
20:31:22 A | |       46 | root@localhost |

20:31:24 B | ---- B se presenta y se pone en READ UNCOMMITTED, lo peor con lo que se puede llamar al procedimiento
20:31:24 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:31:24 B | | conexion | usuario        |
20:31:24 B | |       47 | root@localhost |
20:31:24 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
20:31:24 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
20:31:24 B | | saldo  |
20:31:24 B | | 100.95 |

20:31:26 A | ---- A saca 90 en el cajero: bloquea la cuenta, resta y apunta el movimiento, SIN COMMIT
20:31:26 A | mysql> START TRANSACTION;
20:31:26 A | mysql> SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
20:31:26 A | mysql> UPDATE cuentas SET saldo = saldo - 90 WHERE id_cuentas = 2;
20:31:26 A | mysql> INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
20:31:26 A |     -> VALUES (2, NOW(), 'reintegro', -90, @s - 90, 'Reintegro cajero');
20:31:26 A | mysql> SELECT @s AS saldo_antes, saldo AS saldo_ahora FROM cuentas WHERE id_cuentas = 2;
20:31:26 A | | saldo_antes | saldo_ahora |
20:31:26 A | |      100.95 |       10.95 |

20:31:28 B | ---- B pide una transferencia de 50 desde la 2 y se queda esperando al bloqueo de A
20:31:28 B | mysql> CALL sp_transferencia(2, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Regalo', @r);

20:31:30 R | ---- (root solo mira) B esta en LOCK WAIT y su transaccion va en READ COMMITTED, aunque su sesion diga otra cosa
20:31:30 R | mysql> SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
20:31:30 R | | conexion | trx_state | trx_isolation_level | query                                                        |
20:31:30 R | |       46 | RUNNING   | REPEATABLE READ     | NULL                                                         |
20:31:30 R | |       47 | LOCK WAIT | READ COMMITTED      | SELECT COUNT(*) INTO v_bloqueadas FROM cuentas     WHERE id_ |
20:31:30 R | mysql> SELECT t.PROCESSLIST_ID AS conexion, l.INDEX_NAME, l.LOCK_MODE, l.LOCK_STATUS, l.LOCK_DATA
20:31:30 R |     -> FROM performance_schema.data_locks l JOIN performance_schema.threads t ON t.THREAD_ID = l.THREAD_ID
20:31:30 R |     -> WHERE l.OBJECT_NAME = 'cuentas' AND l.LOCK_TYPE = 'RECORD' ORDER BY conexion, l.INDEX_NAME, l.LOCK_DATA;
20:31:30 R | | conexion | INDEX_NAME | LOCK_MODE     | LOCK_STATUS | LOCK_DATA |
20:31:30 R | |       46 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 2         |
20:31:30 R | |       47 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 1         |
20:31:30 R | |       47 | PRIMARY    | X,REC_NOT_GAP | WAITING     | 2         |

20:31:32 A | ---- A confirma el reintegro
20:31:32 A | mysql> COMMIT;

20:31:34 B | ---- B ha decidido con el saldo de despues del reintegro, y su sesion sigue en READ UNCOMMITTED
20:31:34 B | mysql> SELECT @r;
20:31:34 B | | @r                 |
20:31:34 B | | SALDO_INSUFICIENTE |
20:31:34 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
20:31:34 B | | saldo |
20:31:34 B | | 10.95 |
20:31:34 B | mysql> SELECT @@transaction_isolation AS nivel_de_la_sesion;
20:31:34 B | | nivel_de_la_sesion |
20:31:34 B | | READ-UNCOMMITTED   |

20:31:36 A | ---- POR QUE NO REPEATABLE READ. A saca otros 5 de la 2 en el cajero, SIN COMMIT
20:31:36 A | mysql> START TRANSACTION;
20:31:36 A | mysql> SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
20:31:36 A | mysql> UPDATE cuentas SET saldo = saldo - 5 WHERE id_cuentas = 2;
20:31:36 A | mysql> INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
20:31:36 A |     -> VALUES (2, NOW(), 'reintegro', -5, @s - 5, 'Reintegro cajero');

20:31:38 B | ---- B hace a mano los pasos de sp_transferencia en REPEATABLE READ: busca el destino por IBAN (aqui saca la foto) y bloquea las cuentas, espera a A
20:31:38 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
20:31:38 B | mysql> START TRANSACTION;
20:31:38 B | mysql> SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
20:31:38 B | | id_cuentas |
20:31:38 B | |          1 |
20:31:38 B | mysql> SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (2, 1) FOR UPDATE;

20:31:40 A | ---- A confirma el reintegro
20:31:40 A | mysql> COMMIT;
20:31:40 B | | COUNT(*) |
20:31:40 B | |        2 |

20:31:42 B | ---- B ya tiene el bloqueo, pero la lectura normal del saldo (la que usa el procedimiento para decidir) le da la foto de ANTES del reintegro
20:31:42 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
20:31:42 B | | saldo |
20:31:42 B | | 10.95 |
20:31:42 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
20:31:42 B | | saldo |
20:31:42 B | |  5.95 |
20:31:42 B | mysql> ROLLBACK;

20:31:44 A | ---- POR QUE NO SERIALIZABLE. A (de la 4 a la 1) busca el destino por IBAN en SERIALIZABLE
20:31:44 A | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
20:31:44 A | mysql> START TRANSACTION;
20:31:44 A | mysql> SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
20:31:44 A | | id_cuentas |
20:31:44 A | |          1 |

20:31:46 B | ---- B (de la 5 a la 1) hace lo mismo, a la misma cuenta destino
20:31:46 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
20:31:46 B | mysql> START TRANSACTION;
20:31:46 B | mysql> SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
20:31:46 B | | id_cuentas |
20:31:46 B | |          1 |

20:31:48 A | ---- A bloquea sus dos cuentas a la primera
20:31:48 A | mysql> SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (4, 1) FOR UPDATE;
20:31:48 A | | COUNT(*) |
20:31:48 A | |        2 |

20:31:50 B | ---- B espera a A, igual que en READ COMMITTED
20:31:50 B | mysql> SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (5, 1) FOR UPDATE;

20:31:52 R | ---- (root solo mira) los mismos bloqueos que en READ COMMITTED y ademas uno COMPARTIDO de cada sesion en el indice del IBAN
20:31:52 R | mysql> SELECT t.PROCESSLIST_ID AS conexion, l.INDEX_NAME, l.LOCK_MODE, l.LOCK_STATUS, l.LOCK_DATA
20:31:52 R |     -> FROM performance_schema.data_locks l JOIN performance_schema.threads t ON t.THREAD_ID = l.THREAD_ID
20:31:52 R |     -> WHERE l.OBJECT_NAME = 'cuentas' AND l.LOCK_TYPE = 'RECORD' ORDER BY conexion, l.INDEX_NAME, l.LOCK_DATA;
20:31:52 R | | conexion | INDEX_NAME | LOCK_MODE     | LOCK_STATUS | LOCK_DATA                     |
20:31:52 R | |       46 | iban       | S,REC_NOT_GAP | GRANTED     | 'ES5090260475205139547211', 1 |
20:31:52 R | |       46 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 1                             |
20:31:52 R | |       46 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 4                             |
20:31:52 R | |       47 | iban       | S,REC_NOT_GAP | GRANTED     | 'ES5090260475205139547211', 1 |
20:31:52 R | |       47 | PRIMARY    | X,REC_NOT_GAP | WAITING     | 1                             |

20:31:54 A | ---- A acaba (no ha escrito nada) y B sigue
20:31:54 A | mysql> ROLLBACK;
20:31:54 B | | COUNT(*) |
20:31:54 B | |        2 |

20:31:56 B | ---- B tambien deshace
20:31:56 B | mysql> ROLLBACK;
```

## Escenario 05_nivel_prestamo

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/05_nivel_prestamo.sql

20:31:58 A | ---- A se presenta y se pone en REPEATABLE READ
20:31:58 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:31:58 A | | conexion | usuario        |
20:31:58 A | |       56 | root@localhost |
20:31:58 A | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

20:32:00 B | ---- B se presenta y se pone en REPEATABLE READ
20:32:00 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
20:32:00 B | | conexion | usuario        |
20:32:00 B | |       55 | root@localhost |
20:32:00 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

20:32:02 A | ---- PARTE 1. A empieza un prestamo para el 259 y cuenta los vivos: 1, puede
20:32:02 A | mysql> START TRANSACTION;
20:32:02 A | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
20:32:02 A | | vivos |
20:32:02 A | |     1 |

20:32:04 B | ---- B empieza otro para el 259 y cuenta: tambien 1, tambien puede
20:32:04 B | mysql> START TRANSACTION;
20:32:04 B | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
20:32:04 B | | vivos |
20:32:04 B | |     1 |

20:32:06 A | ---- A da de alta el suyo y hace COMMIT
20:32:06 A | mysql> INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
20:32:06 A |     -> VALUES (259, 344, 45, 5000, 7.0, 24, CURDATE(), 'aprobado');
20:32:06 A | mysql> COMMIT;

20:32:08 B | ---- B vuelve a contar (sigue viendo 1, es su foto) y da de alta el suyo
20:32:08 B | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
20:32:08 B | | vivos |
20:32:08 B | |     1 |
20:32:08 B | mysql> INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
20:32:08 B |     -> VALUES (259, 345, 45, 7000, 7.0, 24, CURDATE(), 'aprobado');
20:32:08 B | mysql> COMMIT;

20:32:10 A | ---- El cliente tiene 3 prestamos vivos y el maximo es 2. Se borran los dos de la prueba (no tienen abono)
20:32:10 A | mysql> SELECT id_prestamos, id_cuentas, importe, fecha_inicio FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
20:32:10 A | | id_prestamos | id_cuentas | importe  | fecha_inicio |
20:32:10 A | |           53 |        344 | 15000.00 | 2026-09-06   |
20:32:10 A | |           83 |        344 |  5000.00 | 2026-12-08   |
20:32:10 A | |           84 |        345 |  7000.00 | 2026-12-08   |
20:32:10 A | mysql> DELETE FROM prestamos WHERE id_clientes = 259 AND fecha_inicio = CURDATE() AND importe IN (5000, 7000);

20:32:12 A | ---- PARTE 2. A concede uno en SERIALIZABLE con los pasos de sp_conceder_prestamo (con abono), SIN COMMIT
20:32:12 A | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
20:32:12 A | mysql> START TRANSACTION;
20:32:12 A | mysql> SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 344 FOR UPDATE;
20:32:12 A | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
20:32:12 A | | vivos |
20:32:12 A | |     1 |
20:32:12 A | mysql> INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
20:32:12 A |     -> VALUES (259, 344, 45, 5000, 7.0, 24, CURDATE(), 'aprobado');
20:32:12 A | mysql> SET @id = LAST_INSERT_ID();
20:32:12 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 344;
20:32:12 A | mysql> INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
20:32:12 A |     -> VALUES (344, NOW(), 'ingreso', 5000, @s + 5000, CONCAT('Abono prestamo ', @id));

20:32:14 B | ---- B pide otro para la 345 con sp_conceder_prestamo y se queda esperando
20:32:14 B | mysql> CALL sp_conceder_prestamo(345, 45, 7000, 7.0, 24, @r);

20:32:16 R | ---- (root solo mira) B espera en el COUNT del procedimiento, en SERIALIZABLE
20:32:16 R | mysql> SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
20:32:16 R | | conexion | trx_state | trx_isolation_level | query                                                        |
20:32:16 R | |       55 | LOCK WAIT | SERIALIZABLE        | SELECT COUNT(*) INTO v_vivos FROM prestamos WHERE id_cliente |
20:32:16 R | |       56 | RUNNING   | SERIALIZABLE        | NULL                                                         |

20:32:18 A | ---- A confirma su prestamo
20:32:18 A | mysql> COMMIT;

20:32:20 B | ---- B ha contado DESPUES del COMMIT de A: ve 2 vivos y no concede. El cliente se queda en 2
20:32:20 B | mysql> SELECT @r;
20:32:20 B | | @r               |
20:32:20 B | | LIMITE_PRESTAMOS |
20:32:20 B | mysql> SELECT id_prestamos, id_cuentas, importe, fecha_inicio FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
20:32:20 B | | id_prestamos | id_cuentas | importe  | fecha_inicio |
20:32:20 B | |           53 |        344 | 15000.00 | 2026-09-06   |
20:32:20 B | |           85 |        344 |  5000.00 | 2026-12-08   |
```

## Comprobaciones al final (filtrado con grep -E "^\| ")

```
$ db/m1/como.sh root db/checks/comprobaciones.sql
| tabla          | filas |
| sucursales     |     8 |
| empleados      |    53 |
| clientes       |   300 |
| usuarios       |   305 |
| cuentas        |   406 |
| tarjetas       |   340 |
| transferencias |   607 |
| movimientos    | 10112 |
| prestamos      |    82 |
| auditoria      |  1456 |
| cuentas_saldo_negativo |
|                      0 |
| movimientos_saldo_negativo |
|                          0 |
| saldo_no_cuadra_con_suma |
|                        0 |
| saldo_no_cuadra_con_ultimo |
|                          0 |
| pagos_sin_tarjeta |
|                 0 |
| transf_completadas | mov_transf_emitida |
|                519 |                519 |
| completadas_sin_cargo |
|                     0 |
| internas_sin_abono |
|                  0 |
| no_completadas_con_movimiento |
|                             0 |
| pagos_tarjeta_raros |
|                   0 |
| entidades_distintas |
|                   1 |
| prestamos_antes_de_cuenta |
|                         0 |
| amortizados_imposibles |
|                      0 |
```
