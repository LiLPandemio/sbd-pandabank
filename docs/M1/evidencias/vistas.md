# Evidencias M1: vistas de seguridad

Salida completa de "db/m1/pruebas/vistas.sh" sobre un arranque desde cero (15/11/2026, volumen vacío, datos del seed con semilla 2026). Cada bloque se ejecuta con el usuario de MySQL que figura en su título, conectado de verdad con su contraseña (sale de "MYSQL_DEMO_PASSWORD").

Volver al informe: [SBD_GrupoX_M1.md](../SBD_GrupoX_M1.md)

## cliente.demo

```
# Pruebas de las vistas de cliente. Es el MISMO fichero para cliente.demo y para
# anabelen.garcia969, y cada uno tiene que ver solo lo suyo:
#   db/m1/como.sh cliente.demo db/m1/pruebas/vistas_cliente.sql
#   db/m1/como.sh anabelen.garcia969 db/m1/pruebas/vistas_cliente.sql
mysql> SELECT USER(), CURRENT_USER();
+------------------------+----------------+
| USER()                 | CURRENT_USER() |
+------------------------+----------------+
| cliente.demo@localhost | cliente.demo@% |
+------------------------+----------------+
1 row in set (0.00 sec)

#Sus cuentas
mysql> SELECT id_cuentas, iban, tipo, saldo, estado, sucursal FROM v_mis_cuentas;
+------------+--------------------------+-----------+-------+--------+--------------------------+
| id_cuentas | iban                     | tipo      | saldo | estado | sucursal                 |
+------------+--------------------------+-----------+-------+--------+--------------------------+
|          1 | ES5090260475205139547211 | corriente |  4.47 | activa | PandaBank Sevilla Centro |
+------------+--------------------------+-----------+-------+--------+--------------------------+
1 row in set (0.00 sec)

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
1 row in set (0.00 sec)

mysql> SELECT fecha, tipo, importe, saldo_resultante, concepto FROM v_mis_movimientos ORDER BY fecha DESC, id_movimientos DESC LIMIT 3;
+---------------------+-----------+---------+------------------+------------------------+
| fecha               | tipo      | importe | saldo_resultante | concepto               |
+---------------------+-----------+---------+------------------+------------------------+
| 2026-09-17 07:45:53 | comision  |  -11.82 |             4.47 | Comision mantenimiento |
| 2026-08-16 19:12:11 | comision  |   -4.19 |            16.29 | Comision mantenimiento |
| 2026-08-12 07:29:26 | reintegro | -240.56 |            20.48 | Reintegro ventanilla   |
+---------------------+-----------+---------+------------------+------------------------+
3 rows in set (0.00 sec)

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
+-----------------------------------------------------------------------+
| Grants for cliente.demo@%                                             |
+-----------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `cliente.demo`@`%`                              |
| GRANT SELECT ON `pandabank`.`v_mis_cuentas` TO `cliente.demo`@`%`     |
| GRANT SELECT ON `pandabank`.`v_mis_movimientos` TO `cliente.demo`@`%` |
+-----------------------------------------------------------------------+
3 rows in set (0.00 sec)
```

## anabelen.garcia969 (mismo fichero)

```
# Pruebas de las vistas de cliente. Es el MISMO fichero para cliente.demo y para
# anabelen.garcia969, y cada uno tiene que ver solo lo suyo:
#   db/m1/como.sh cliente.demo db/m1/pruebas/vistas_cliente.sql
#   db/m1/como.sh anabelen.garcia969 db/m1/pruebas/vistas_cliente.sql
mysql> SELECT USER(), CURRENT_USER();
+------------------------------+----------------------+
| USER()                       | CURRENT_USER()       |
+------------------------------+----------------------+
| anabelen.garcia969@localhost | anabelen.garcia969@% |
+------------------------------+----------------------+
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
3 rows in set (0.00 sec)

mysql> SELECT fecha, tipo, importe, saldo_resultante, concepto FROM v_mis_movimientos ORDER BY fecha DESC, id_movimientos DESC LIMIT 3;
+---------------------+--------------+---------+------------------+----------------------+
| fecha               | tipo         | importe | saldo_resultante | concepto             |
+---------------------+--------------+---------+------------------+----------------------+
| 2026-10-04 07:30:00 | recibo       | -878.80 |         17186.74 | Recibo alquiler      |
| 2026-10-01 14:44:51 | reintegro    | -245.10 |          6008.53 | Reintegro ventanilla |
| 2026-09-28 22:24:11 | pago_tarjeta | -139.45 |         18065.54 | Amazon               |
+---------------------+--------------+---------+------------------+----------------------+
3 rows in set (0.00 sec)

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
+-----------------------------------------------------------------------------+
| Grants for anabelen.garcia969@%                                             |
+-----------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `anabelen.garcia969`@`%`                              |
| GRANT SELECT ON `pandabank`.`v_mis_cuentas` TO `anabelen.garcia969`@`%`     |
| GRANT SELECT ON `pandabank`.`v_mis_movimientos` TO `anabelen.garcia969`@`%` |
+-----------------------------------------------------------------------------+
3 rows in set (0.00 sec)
```

## empleado.demo (gestor)

```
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
12 rows in set (0.00 sec)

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
+-----------------------------------------------------------------------------+
| Grants for empleado.demo@%                                                  |
+-----------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `empleado.demo`@`%`                                   |
| GRANT SELECT ON `pandabank`.`v_clientes_publico` TO `empleado.demo`@`%`     |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `empleado.demo`@`%` |
| GRANT SELECT ON `pandabank`.`v_mis_clientes` TO `empleado.demo`@`%`         |
+-----------------------------------------------------------------------------+
4 rows in set (0.00 sec)
```

## root

```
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
1 row in set (0.00 sec)

#Las 5 vistas son DEFINER (se ejecutan con los permisos de root, por eso al usuario le basta con SELECT sobre la vista)
mysql> SELECT table_name, definer, security_type FROM information_schema.views WHERE table_schema = DATABASE();
+------------------------+----------------+---------------+
| TABLE_NAME             | DEFINER        | SECURITY_TYPE |
+------------------------+----------------+---------------+
| v_clientes_publico     | root@localhost | DEFINER       |
| v_empleados_directorio | root@localhost | DEFINER       |
| v_mis_clientes         | root@localhost | DEFINER       |
| v_mis_cuentas          | root@localhost | DEFINER       |
| v_mis_movimientos      | root@localhost | DEFINER       |
+------------------------+----------------+---------------+
5 rows in set (0.00 sec)

#Usuarios de prueba que hay
mysql> SELECT user, host FROM mysql.user WHERE user IN ('cliente.demo', 'anabelen.garcia969', 'empleado.demo');
+--------------------+------+
| user               | host |
+--------------------+------+
| anabelen.garcia969 | %    |
| cliente.demo       | %    |
| empleado.demo      | %    |
+--------------------+------+
3 rows in set (0.00 sec)
```

## usuario de la app bloqueado = no ve nada

```
mysql> UPDATE usuarios SET activo = 0 WHERE usuario = 'anabelen.garcia969';
Query OK, 1 row affected (0.01 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;
+----------------+
| cuentas_que_ve |
+----------------+
|              0 |
+----------------+
1 row in set (0.00 sec)

mysql> UPDATE usuarios SET activo = 1 WHERE usuario = 'anabelen.garcia969';
Query OK, 1 row affected (0.00 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;
+----------------+
| cuentas_que_ve |
+----------------+
|              3 |
+----------------+
1 row in set (0.00 sec)
```

## por que USER() y no CURRENT_USER()

```
mysql> CREATE VIEW v_prueba_quien AS SELECT CURRENT_USER() AS current_user_dentro, USER() AS user_dentro;
Query OK, 0 rows affected (0.00 sec)

mysql> GRANT SELECT ON v_prueba_quien TO 'cliente.demo'@'%';
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT CURRENT_USER() AS current_user_fuera, v.* FROM v_prueba_quien v;
+--------------------+---------------------+------------------------+
| current_user_fuera | current_user_dentro | user_dentro            |
+--------------------+---------------------+------------------------+
| cliente.demo@%     | root@localhost      | cliente.demo@localhost |
+--------------------+---------------------+------------------------+
1 row in set (0.00 sec)

mysql> REVOKE SELECT ON v_prueba_quien FROM 'cliente.demo'@'%';
Query OK, 0 rows affected (0.00 sec)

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
