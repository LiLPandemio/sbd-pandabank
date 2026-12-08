<!--
+-----------------------------------------------------------------------+
|  @author     Adria Vidosa (Aty)                                       |
|  @email      adria.vidosa@estudiant.enti.cat                          |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Evidencias M2: pruebas de los roles

Salida completa de "db/m2/pruebas/roles.sh" sobre M2 levantado desde cero el 08/12/2026 a las 20:29, lanzado justo después del checklist CIS de [cis.md](cis.md), en el orden del README.

Cada bloque se ejecuta con la cuenta de MySQL que figura en su título, conectada de verdad con su contraseña (sale de "MYSQL_DEMO_PASSWORD", "MYSQL_PASSWORD" o "MYSQL_CARGA_PASSWORD" dentro del contenedor). Primero se saca como root lo que tiene cada rol en la BD.

Códigos de error que tienen que salir en lo que falla:

- 1142: sin privilegio sobre la tabla o la vista.
- 1143: sin privilegio sobre esa columna.
- 1370: sin EXECUTE sobre el procedimiento.
- 1227: falta un privilegio global (CREATE USER, FILE).
- 3530: el rol no está concedido a esa cuenta.
- 1045: la cuenta no puede entrar desde ese host o con esa contraseña.

"CUENTA_NO_AUTORIZADA" y "CLIENTE_NO_ASIGNADO" no son errores de MySQL, son la respuesta de los procedimientos cuando la cuenta o el cliente no es de quien llama. Los 1054 son de columnas que la vista no tiene (filtro de columnas de M1), no de privilegios, y van marcados como tal en los propios ficheros.

Volver al informe: [SBD_GrupoX_M2.md](../SBD_GrupoX_M2.md)

```
$ db/m2/pruebas/roles.sh
########## la matriz en la BD (root) ##########
#Privilegios de cada rol, sin contar lo heredado (lo heredado sale como GRANT de un rol a otro)
mysql> SHOW GRANTS FOR 'rol_cliente'@'localhost';
+------------------------------------------------------------------------------------------------+
| Grants for rol_cliente@localhost                                                               |
+------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_cliente`@`localhost`                                                |
| GRANT SELECT ON `pandabank`.`v_mis_cuentas` TO `rol_cliente`@`localhost`                       |
| GRANT SELECT ON `pandabank`.`v_mis_movimientos` TO `rol_cliente`@`localhost`                   |
| GRANT EXECUTE ON PROCEDURE `pandabank`.`sp_cliente_transferencia` TO `rol_cliente`@`localhost` |
+------------------------------------------------------------------------------------------------+
4 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_empleado'@'localhost';
+------------------------------------------------------------------------------------+
| Grants for rol_empleado@localhost                                                  |
+------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_empleado`@`localhost`                                   |
| GRANT SELECT ON `pandabank`.`v_clientes_publico` TO `rol_empleado`@`localhost`     |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `rol_empleado`@`localhost` |
+------------------------------------------------------------------------------------+
3 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_gestor'@'localhost';
+--------------------------------------------------------------------------------------------------+
| Grants for rol_gestor@localhost                                                                  |
+--------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_gestor`@`localhost`                                                   |
| GRANT SELECT ON `pandabank`.`v_mis_clientes` TO `rol_gestor`@`localhost`                         |
| GRANT EXECUTE ON PROCEDURE `pandabank`.`sp_gestor_conceder_prestamo` TO `rol_gestor`@`localhost` |
| GRANT `rol_empleado`@`localhost` TO `rol_gestor`@`localhost`                                     |
+--------------------------------------------------------------------------------------------------+
4 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_director'@'localhost';
+---------------------------------------------------------------------------------+
| Grants for rol_director@localhost                                               |
+---------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_director`@`localhost`                                |
| GRANT SELECT ON `pandabank`.`v_clientes_sucursal` TO `rol_director`@`localhost` |
| GRANT `rol_gestor`@`localhost` TO `rol_director`@`localhost`                    |
+---------------------------------------------------------------------------------+
3 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_auditor'@'localhost';
+-----------------------------------------------------------------------------------+
| Grants for rol_auditor@localhost                                                  |
+-----------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_auditor`@`localhost`                                   |
| GRANT SELECT ON `pandabank`.`v_auditoria` TO `rol_auditor`@`localhost`            |
| GRANT SELECT ON `pandabank`.`v_control_integridad` TO `rol_auditor`@`localhost`   |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `rol_auditor`@`localhost` |
+-----------------------------------------------------------------------------------+
4 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_admin'@'localhost';
+-----------------------------------------------------------------------------------------------------------------+
| Grants for rol_admin@localhost                                                                                  |
+-----------------------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_admin`@`localhost`                                                                   |
| GRANT SELECT ON `pandabank`.`v_auditoria` TO `rol_admin`@`localhost`                                            |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `rol_admin`@`localhost`                                 |
| GRANT SELECT, UPDATE (`activo`, `intentos_fallidos`) ON `pandabank`.`v_usuarios_app` TO `rol_admin`@`localhost` |
+-----------------------------------------------------------------------------------------------------------------+
4 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_app'@'localhost';
+------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------+
| Grants for rol_app@localhost                                                                                                                                                                                                 |
+------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_app`@`localhost`                                                                                                                                                                                  |
| GRANT INSERT ON `pandabank`.`auditoria` TO `rol_app`@`localhost`                                                                                                                                                             |
| GRANT SELECT (`activo`, `contraseña`, `id_clientes`, `id_empleados`, `id_usuarios`, `intentos_fallidos`, `rol`, `usuario`), UPDATE (`intentos_fallidos`, `ultimo_login`) ON `pandabank`.`usuarios` TO `rol_app`@`localhost`  |
+------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------+
3 rows in set (0.00 sec)

mysql> SHOW GRANTS FOR 'rol_carga'@'localhost';
+-----------------------------------------------------------------------------------------+
| Grants for rol_carga@localhost                                                          |
+-----------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `rol_carga`@`localhost`                                           |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`auditoria` TO `rol_carga`@`localhost`      |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`clientes` TO `rol_carga`@`localhost`       |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`cuentas` TO `rol_carga`@`localhost`        |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`empleados` TO `rol_carga`@`localhost`      |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`movimientos` TO `rol_carga`@`localhost`    |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`prestamos` TO `rol_carga`@`localhost`      |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`sucursales` TO `rol_carga`@`localhost`     |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`tarjetas` TO `rol_carga`@`localhost`       |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`transferencias` TO `rol_carga`@`localhost` |
| GRANT SELECT, INSERT, DELETE ON `pandabank`.`usuarios` TO `rol_carga`@`localhost`       |
+-----------------------------------------------------------------------------------------+
11 rows in set (0.00 sec)

#Que cuenta tiene que rol y si lo tiene activo al entrar
mysql> SELECT e.TO_USER AS cuenta, e.TO_HOST AS host, e.FROM_USER AS rol,
    ->        IF(d.USER IS NULL, 'no', 'si') AS por_defecto
    -> FROM mysql.role_edges e
    -> LEFT JOIN mysql.default_roles d ON d.USER = e.TO_USER AND d.HOST = e.TO_HOST AND d.DEFAULT_ROLE_USER = e.FROM_USER
    -> ORDER BY e.FROM_USER, e.TO_USER;
+--------------------+-----------+--------------+-------------+
| cuenta             | host      | rol          | por_defecto |
+--------------------+-----------+--------------+-------------+
| admin.demo         | localhost | rol_admin    | si          |
| pandabank_app      | localhost | rol_app      | si          |
| auditor.demo       | localhost | rol_auditor  | si          |
| pandabank_carga    | 127.0.0.1 | rol_carga    | si          |
| anabelen.garcia969 | localhost | rol_cliente  | si          |
| cliente.demo       | localhost | rol_cliente  | si          |
| pandabank_definer  | localhost | rol_definer  | si          |
| mledesma1          | localhost | rol_director | si          |
| nmateos5           | localhost | rol_empleado | si          |
| rol_gestor         | localhost | rol_empleado | no          |
| empleado.demo      | localhost | rol_gestor   | si          |
| rol_director       | localhost | rol_gestor   | no          |
+--------------------+-----------+--------------+-------------+
12 rows in set (0.00 sec)


########## rol_cliente: cliente.demo ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_cliente. el MISMO fichero para cliente.demo (cliente 1, cuenta 1) y anabelen.garcia969
# (cliente 4, cuentas 4, 5 y 6), como en M1, y cada uno tiene que ver y poder hacer solo lo suyo.
# lo lanza db/m2/pruebas/roles.sh
# errores que tienen que salir: 1142 sin privilegio sobre la tabla o vista, 1370 sin EXECUTE,
# 1227 privilegio global, 3530 rol que no tiene. CUENTA_NO_AUTORIZADA es la comprobacion del procedimiento
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+------------------------+---------------------------+
| CURRENT_USER()         | CURRENT_ROLE()            |
+------------------------+---------------------------+
| cliente.demo@localhost | `rol_cliente`@`localhost` |
+------------------------+---------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#sus cuentas y su extracto
mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.01 sec)

mysql> SELECT COUNT(*) AS movimientos FROM v_mis_movimientos;
+-------------+
| movimientos |
+-------------+
|           6 |
+-------------+
1 row in set (0.03 sec)

#1 euro desde la cuenta 1 (de cliente.demo) a la 4 y otro desde la 4 (de anabelen) a la 1.
#a cada uno solo le sale la suya, la otra CUENTA_NO_AUTORIZADA (no es un error de mysql, es el procedimiento)
mysql> CALL sp_cliente_transferencia(1, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 1, 'Prueba rol_cliente', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT @r AS desde_la_1;
+------------+
| desde_la_1 |
+------------+
| SUCCESS    |
+------------+
1 row in set (0.00 sec)

mysql> CALL sp_cliente_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Prueba rol_cliente', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT @r AS desde_la_4;
+----------------------+
| desde_la_4           |
+----------------------+
| CUENTA_NO_AUTORIZADA |
+----------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, saldo FROM v_mis_cuentas;
+------------+-------+
| id_cuentas | saldo |
+------------+-------+
|          1 |  3.47 |
+------------+-------+
1 row in set (0.01 sec)

#---------- lo que TIENE que fallar ----------
#las tablas (1142)
mysql> SELECT COUNT(*) FROM cuentas;
ERROR 1142 (42000) at line 29: SELECT command denied to user 'cliente.demo'@'localhost' for table 'cuentas'
mysql> SELECT COUNT(*) FROM movimientos;
ERROR 1142 (42000) at line 30: SELECT command denied to user 'cliente.demo'@'localhost' for table 'movimientos'

#vistas de otros roles (1142)
mysql> SELECT COUNT(*) FROM v_mis_clientes;
ERROR 1142 (42000) at line 32: SELECT command denied to user 'cliente.demo'@'localhost' for table 'v_mis_clientes'
mysql> SELECT COUNT(*) FROM v_clientes_publico;
ERROR 1142 (42000) at line 33: SELECT command denied to user 'cliente.demo'@'localhost' for table 'v_clientes_publico'
mysql> SELECT COUNT(*) FROM v_auditoria;
ERROR 1142 (42000) at line 34: SELECT command denied to user 'cliente.demo'@'localhost' for table 'v_auditoria'

#la transferencia de M1, que no mira de quien es la cuenta (1370)
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Por la de M1', @r);
ERROR 1370 (42000) at line 36: execute command denied to user 'cliente.demo'@'localhost' for routine 'pandabank.sp_transferencia'

#tocar el saldo por su vista (1142)
mysql> UPDATE v_mis_cuentas SET saldo = 1000000;
ERROR 1142 (42000) at line 38: UPDATE command denied to user 'cliente.demo'@'localhost' for table 'v_mis_cuentas'

#subir de privilegios: ponerse otro rol (3530), crear cuentas (1227), darse permisos (1142),
#sacar datos a un fichero (1227, hace falta FILE) y mirar las cuentas de mysql (1142)
mysql> SET ROLE 'rol_admin'@'localhost';
ERROR 3530 (HY000) at line 41: `rol_admin`@`localhost` is not granted to `cliente.demo`@`localhost`
mysql> CREATE USER 'colado'@'localhost' IDENTIFIED BY 'Colado_Prueba_2026x';
ERROR 1227 (42000) at line 42: Access denied; you need (at least one of) the CREATE USER privilege(s) for this operation
mysql> GRANT SELECT ON pandabank.cuentas TO CURRENT_USER();
ERROR 1142 (42000) at line 43: SELECT, GRANT command denied to user 'cliente.demo'@'localhost' for table 'cuentas'
mysql> SELECT * FROM v_mis_cuentas INTO OUTFILE '/var/lib/mysql-files/mis_cuentas.csv';
ERROR 1227 (42000) at line 44: Access denied; you need (at least one of) the FILE privilege(s) for this operation
mysql> SELECT user, host FROM mysql.user;
ERROR 1142 (42000) at line 45: SELECT command denied to user 'cliente.demo'@'localhost' for table 'user'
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


########## rol_cliente: anabelen.garcia969 (mismo fichero) ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_cliente. el MISMO fichero para cliente.demo (cliente 1, cuenta 1) y anabelen.garcia969
# (cliente 4, cuentas 4, 5 y 6), como en M1, y cada uno tiene que ver y poder hacer solo lo suyo.
# lo lanza db/m2/pruebas/roles.sh
# errores que tienen que salir: 1142 sin privilegio sobre la tabla o vista, 1370 sin EXECUTE,
# 1227 privilegio global, 3530 rol que no tiene. CUENTA_NO_AUTORIZADA es la comprobacion del procedimiento
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+------------------------------+---------------------------+
| CURRENT_USER()               | CURRENT_ROLE()            |
+------------------------------+---------------------------+
| anabelen.garcia969@localhost | `rol_cliente`@`localhost` |
+------------------------------+---------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#sus cuentas y su extracto
mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+----------+
| id_cuentas | iban                     | saldo    |
+------------+--------------------------+----------+
|          4 | ES4690260623475643707312 | 12796.47 |
|          5 | ES1790260738811416377562 | 17186.74 |
|          6 | ES5090260374477789061900 |  6008.53 |
+------------+--------------------------+----------+
3 rows in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos FROM v_mis_movimientos;
+-------------+
| movimientos |
+-------------+
|          81 |
+-------------+
1 row in set (0.02 sec)

#1 euro desde la cuenta 1 (de cliente.demo) a la 4 y otro desde la 4 (de anabelen) a la 1.
#a cada uno solo le sale la suya, la otra CUENTA_NO_AUTORIZADA (no es un error de mysql, es el procedimiento)
mysql> CALL sp_cliente_transferencia(1, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 1, 'Prueba rol_cliente', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT @r AS desde_la_1;
+----------------------+
| desde_la_1           |
+----------------------+
| CUENTA_NO_AUTORIZADA |
+----------------------+
1 row in set (0.00 sec)

mysql> CALL sp_cliente_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Prueba rol_cliente', @r);
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT @r AS desde_la_4;
+------------+
| desde_la_4 |
+------------+
| SUCCESS    |
+------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, saldo FROM v_mis_cuentas;
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          4 | 12795.47 |
|          5 | 17186.74 |
|          6 |  6008.53 |
+------------+----------+
3 rows in set (0.00 sec)

#---------- lo que TIENE que fallar ----------
#las tablas (1142)
mysql> SELECT COUNT(*) FROM cuentas;
ERROR 1142 (42000) at line 29: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'cuentas'
mysql> SELECT COUNT(*) FROM movimientos;
ERROR 1142 (42000) at line 30: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'movimientos'

#vistas de otros roles (1142)
mysql> SELECT COUNT(*) FROM v_mis_clientes;
ERROR 1142 (42000) at line 32: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'v_mis_clientes'
mysql> SELECT COUNT(*) FROM v_clientes_publico;
ERROR 1142 (42000) at line 33: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'v_clientes_publico'
mysql> SELECT COUNT(*) FROM v_auditoria;
ERROR 1142 (42000) at line 34: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'v_auditoria'

#la transferencia de M1, que no mira de quien es la cuenta (1370)
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Por la de M1', @r);
ERROR 1370 (42000) at line 36: execute command denied to user 'anabelen.garcia969'@'localhost' for routine 'pandabank.sp_transferencia'

#tocar el saldo por su vista (1142)
mysql> UPDATE v_mis_cuentas SET saldo = 1000000;
ERROR 1142 (42000) at line 38: UPDATE command denied to user 'anabelen.garcia969'@'localhost' for table 'v_mis_cuentas'

#subir de privilegios: ponerse otro rol (3530), crear cuentas (1227), darse permisos (1142),
#sacar datos a un fichero (1227, hace falta FILE) y mirar las cuentas de mysql (1142)
mysql> SET ROLE 'rol_admin'@'localhost';
ERROR 3530 (HY000) at line 41: `rol_admin`@`localhost` is not granted to `anabelen.garcia969`@`localhost`
mysql> CREATE USER 'colado'@'localhost' IDENTIFIED BY 'Colado_Prueba_2026x';
ERROR 1227 (42000) at line 42: Access denied; you need (at least one of) the CREATE USER privilege(s) for this operation
mysql> GRANT SELECT ON pandabank.cuentas TO CURRENT_USER();
ERROR 1142 (42000) at line 43: SELECT, GRANT command denied to user 'anabelen.garcia969'@'localhost' for table 'cuentas'
mysql> SELECT * FROM v_mis_cuentas INTO OUTFILE '/var/lib/mysql-files/mis_cuentas.csv';
ERROR 1227 (42000) at line 44: Access denied; you need (at least one of) the FILE privilege(s) for this operation
mysql> SELECT user, host FROM mysql.user;
ERROR 1142 (42000) at line 45: SELECT command denied to user 'anabelen.garcia969'@'localhost' for table 'user'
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


########## rol_empleado: nmateos5 (cajero) ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_empleado (ventanilla) con nmateos5, cajero de la sucursal 1 (empleado 5).
# lo lanza db/m2/pruebas/roles.sh
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+--------------------+----------------------------+
| CURRENT_USER()     | CURRENT_ROLE()             |
+--------------------+----------------------------+
| nmateos5@localhost | `rol_empleado`@`localhost` |
+--------------------+----------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#ficha minima de los clientes (sin DNI ni contacto) y el directorio de la plantilla
mysql> SELECT * FROM v_clientes_publico WHERE id_clientes IN (1, 4, 39);
+-------------+------------+-----------------+------------+-------------------------+----------------------------+
| id_clientes | nombre     | apellidos       | fecha_alta | gestor                  | sucursal_gestor            |
+-------------+------------+-----------------+------------+-------------------------+----------------------------+
|           1 | Salomé     | Álvarez Viñas   | 2026-02-28 | Aránzazu Abril Perera   | PandaBank Zaragoza Centro  |
|           4 | Ana Belén  | Garcia Perales  | 2021-04-27 | Curro Porras Beltrán    | PandaBank Barcelona Centro |
|          39 | Venceslás  | Bolaños Rosa    | 2014-10-22 | Caridad Gisbert Suárez  | PandaBank Barcelona Centro |
+-------------+------------+-----------------+------------+-------------------------+----------------------------+
3 rows in set (0.00 sec)

mysql> SELECT * FROM v_empleados_directorio WHERE id_empleados IN (1, 2, 5);
+--------------+----------+-----------------+----------+----------------------------+-------------------------------------+--------+
| id_empleados | nombre   | apellidos       | puesto   | sucursal                   | correo                              | activo |
+--------------+----------+-----------------+----------+----------------------------+-------------------------------------+--------+
|            1 | Maricruz | Ledesma Palau   | director | PandaBank Barcelona Centro | maricruz.ledesma1@pandabank.example |      1 |
|            2 | Caridad  | Gisbert Suárez  | gestor   | PandaBank Barcelona Centro | caridad.gisbert2@pandabank.example  |      1 |
|            5 | Nacio    | Mateos Sandoval | cajero   | PandaBank Barcelona Centro | nacio.mateos5@pandabank.example     |      1 |
+--------------+----------+-----------------+----------+----------------------------+-------------------------------------+--------+
3 rows in set (0.00 sec)

#---------- lo que TIENE que fallar ----------
#lo del gestor: sus clientes y conceder prestamos (1142 y 1370)
mysql> SELECT COUNT(*) FROM v_mis_clientes;
ERROR 1142 (42000) at line 18: SELECT command denied to user 'nmateos5'@'localhost' for table 'v_mis_clientes'
mysql> CALL sp_gestor_conceder_prestamo(47, 6000, 6.5, 48, @r);
ERROR 1370 (42000) at line 19: execute command denied to user 'nmateos5'@'localhost' for routine 'pandabank.sp_gestor_conceder_prestamo'

#lo de los clientes y las tablas (1142)
mysql> SELECT COUNT(*) FROM v_mis_cuentas;
ERROR 1142 (42000) at line 21: SELECT command denied to user 'nmateos5'@'localhost' for table 'v_mis_cuentas'
mysql> SELECT COUNT(*) FROM clientes;
ERROR 1142 (42000) at line 22: SELECT command denied to user 'nmateos5'@'localhost' for table 'clientes'

#el DNI no esta en la vista (1054). no es un tema de privilegios, es el filtro de columnas de M1
mysql> SELECT dni FROM v_clientes_publico LIMIT 1;
ERROR 1054 (42S22) at line 24: Unknown column 'dni' in 'field list'
mysql> SHOW GRANTS;
+--------------------------------------------------------------------------------+
| Grants for nmateos5@localhost                                                  |
+--------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `nmateos5`@`localhost`                                   |
| GRANT SELECT ON `pandabank`.`v_clientes_publico` TO `nmateos5`@`localhost`     |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `nmateos5`@`localhost` |
| GRANT `rol_empleado`@`localhost` TO `nmateos5`@`localhost`                     |
+--------------------------------------------------------------------------------+
4 rows in set (0.00 sec)


########## rol_gestor: empleado.demo ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_gestor con empleado.demo, gestor de la sucursal 1 (empleado 2).
# rol_gestor hereda rol_empleado. lo lanza db/m2/pruebas/roles.sh
# cuentas que se usan (seed, semilla 2026): la 47 es del cliente 39, que lleva empleado.demo. la 13 es del
# cliente 10, que lo lleva el gestor 3 (emaza3, misma sucursal)
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+-------------------------+--------------------------+
| CURRENT_USER()          | CURRENT_ROLE()           |
+-------------------------+--------------------------+
| empleado.demo@localhost | `rol_gestor`@`localhost` |
+-------------------------+--------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#lo heredado de ventanilla
mysql> SELECT COUNT(*) AS clientes_ficha_publica FROM v_clientes_publico;
+------------------------+
| clientes_ficha_publica |
+------------------------+
|                    300 |
+------------------------+
1 row in set (0.00 sec)

#sus clientes
mysql> SELECT id_clientes, nombre, apellidos, n_cuentas, saldo_total FROM v_mis_clientes;
+-------------+------------+------------------+-----------+-------------+
| id_clientes | nombre     | apellidos        | n_cuentas | saldo_total |
+-------------+------------+------------------+-----------+-------------+
|          26 | Silvio     | Grande Carnero   |         1 |     1430.32 |
|          39 | Venceslás  | Bolaños Rosa     |         1 |    11355.60 |
|          42 | Maribel    | Ramos Priego     |         1 |     3819.62 |
|          61 | Ildefonso  | Piñeiro Sales    |         2 |     6369.97 |
|          77 | Isabel     | Gelabert Sáenz   |         1 |     2878.17 |
|          92 | Íngrid     | Valera Valera    |         1 |    27188.01 |
|         134 | Pablo      | Lobo Tejedor     |         1 |      462.93 |
|         136 | Román      | Donaire Torres   |         1 |     2202.58 |
|         138 | Belen      | Orozco Bonet     |         1 |     2270.54 |
|         186 | Maximino   | Baños Doménech   |         1 |     4095.31 |
|         271 | Paz        | Casado Palacios  |         1 |      630.63 |
|         288 | Ernesto    | Villegas Tapia   |         2 |    11085.38 |
+-------------+------------+------------------+-----------+-------------+
12 rows in set (0.00 sec)

#prestamo a su cliente 39 en la cuenta 47
mysql> CALL sp_gestor_conceder_prestamo(47, 6000, 6.5, 48, @r);
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT @r AS cliente_suyo;
+--------------+
| cliente_suyo |
+--------------+
| SUCCESS      |
+--------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que fallar ----------
#prestamo a un cliente que no lleva: CLIENTE_NO_ASIGNADO (el procedimiento, no mysql)
mysql> CALL sp_gestor_conceder_prestamo(13, 6000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT @r AS cliente_de_otro_gestor;
+------------------------+
| cliente_de_otro_gestor |
+------------------------+
| CLIENTE_NO_ASIGNADO    |
+------------------------+
1 row in set (0.00 sec)

#la de M1, que deja poner el id de cualquier empleado (1370)
mysql> CALL sp_conceder_prestamo(13, 3, 6000, 6.5, 48, @r);
ERROR 1370 (42000) at line 27: execute command denied to user 'empleado.demo'@'localhost' for routine 'pandabank.sp_conceder_prestamo'

#lo del director, las tablas y lo de los clientes (1142)
mysql> SELECT COUNT(*) FROM v_clientes_sucursal;
ERROR 1142 (42000) at line 29: SELECT command denied to user 'empleado.demo'@'localhost' for table 'v_clientes_sucursal'
mysql> SELECT COUNT(*) FROM prestamos;
ERROR 1142 (42000) at line 30: SELECT command denied to user 'empleado.demo'@'localhost' for table 'prestamos'
mysql> SELECT COUNT(*) FROM v_mis_cuentas;
ERROR 1142 (42000) at line 31: SELECT command denied to user 'empleado.demo'@'localhost' for table 'v_mis_cuentas'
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


########## rol_director: mledesma1 ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_director con mledesma1, director de la sucursal 1 (empleado 1).
# rol_director hereda rol_gestor (y este rol_empleado). lo lanza db/m2/pruebas/roles.sh
# cuentas: la 13 es del cliente 10 (gestor 3, su sucursal). la 1 es de cliente.demo, que lo lleva el gestor 34 (sucursal 6)
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+---------------------+----------------------------+
| CURRENT_USER()      | CURRENT_ROLE()             |
+---------------------+----------------------------+
| mledesma1@localhost | `rol_director`@`localhost` |
+---------------------+----------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#todos los clientes de su sucursal, por gestor
mysql> SELECT gestor, COUNT(*) AS clientes, SUM(saldo_total) AS saldo_total FROM v_clientes_sucursal GROUP BY gestor ORDER BY gestor;
+-------------------------+----------+-------------+
| gestor                  | clientes | saldo_total |
+-------------------------+----------+-------------+
| Caridad Gisbert Suárez  |       12 |    79789.06 |
| Curro Porras Beltrán    |       11 |   167988.80 |
| Elpidio Maza Vera       |       11 |   122630.30 |
+-------------------------+----------+-------------+
3 rows in set (0.00 sec)

#como gestor no lleva a nadie, la vista heredada le sale vacia
mysql> SELECT COUNT(*) AS clientes_propios FROM v_mis_clientes;
+------------------+
| clientes_propios |
+------------------+
|                0 |
+------------------+
1 row in set (0.00 sec)

#prestamo a un cliente de un gestor de su sucursal
mysql> CALL sp_gestor_conceder_prestamo(13, 6000, 6.5, 48, @r);
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT @r AS cliente_de_su_sucursal;
+------------------------+
| cliente_de_su_sucursal |
+------------------------+
| SUCCESS                |
+------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que fallar ----------
#cliente de otra sucursal: CLIENTE_NO_ASIGNADO (el procedimiento)
mysql> CALL sp_gestor_conceder_prestamo(1, 6000, 6.5, 48, @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT @r AS cliente_de_otra_sucursal;
+--------------------------+
| cliente_de_otra_sucursal |
+--------------------------+
| CLIENTE_NO_ASIGNADO      |
+--------------------------+
1 row in set (0.00 sec)

#tablas, registro y gestion de usuarios (1142)
mysql> SELECT COUNT(*) FROM clientes;
ERROR 1142 (42000) at line 26: SELECT command denied to user 'mledesma1'@'localhost' for table 'clientes'
mysql> SELECT COUNT(*) FROM v_auditoria;
ERROR 1142 (42000) at line 27: SELECT command denied to user 'mledesma1'@'localhost' for table 'v_auditoria'
mysql> SELECT COUNT(*) FROM v_usuarios_app;
ERROR 1142 (42000) at line 28: SELECT command denied to user 'mledesma1'@'localhost' for table 'v_usuarios_app'
mysql> SHOW GRANTS;
+-------------------------------------------------------------------------------------------------+
| Grants for mledesma1@localhost                                                                  |
+-------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `mledesma1`@`localhost`                                                   |
| GRANT SELECT ON `pandabank`.`v_clientes_publico` TO `mledesma1`@`localhost`                     |
| GRANT SELECT ON `pandabank`.`v_clientes_sucursal` TO `mledesma1`@`localhost`                    |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `mledesma1`@`localhost`                 |
| GRANT SELECT ON `pandabank`.`v_mis_clientes` TO `mledesma1`@`localhost`                         |
| GRANT EXECUTE ON PROCEDURE `pandabank`.`sp_gestor_conceder_prestamo` TO `mledesma1`@`localhost` |
| GRANT `rol_director`@`localhost` TO `mledesma1`@`localhost`                                     |
+-------------------------------------------------------------------------------------------------+
7 rows in set (0.00 sec)


########## rol_auditor: auditor.demo ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_auditor con auditor.demo (servicios centrales, empleado 49). solo lectura.
# lo lanza db/m2/pruebas/roles.sh
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+------------------------+---------------------------+
| CURRENT_USER()         | CURRENT_ROLE()            |
+------------------------+---------------------------+
| auditor.demo@localhost | `rol_auditor`@`localhost` |
+------------------------+---------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#el registro: que hay, y el intento de fuerza bruta del seed (T08 de M0)
mysql> SELECT accion, COUNT(*) AS veces FROM v_auditoria GROUP BY accion ORDER BY veces DESC;
+-------------------------+-------+
| accion                  | veces |
+-------------------------+-------+
| LOGIN_OK                |   450 |
| CONSULTA_MOVIMIENTOS    |   351 |
| CONSULTA_TRANSFERENCIAS |   145 |
| CONSULTA_TARJETAS       |   136 |
| CONSULTA_SALDO          |   133 |
| LOGIN_FAIL              |   107 |
| CONSULTA_CLIENTE        |    66 |
| ALTA_CUENTA             |    31 |
| MODIFICAR_CLIENTE       |    22 |
| EXPORTAR_AUDITORIA      |     5 |
| CONSULTA_AUDITORIA      |     4 |
| ALTA_USUARIO            |     4 |
| BLOQUEO_USUARIO         |     2 |
+-------------------------+-------+
13 rows in set (0.00 sec)

mysql> SELECT ip, COUNT(*) AS intentos, MIN(fecha) AS desde, MAX(fecha) AS hasta FROM v_auditoria
    -> WHERE accion = 'LOGIN_FAIL' AND usuario IS NULL GROUP BY ip;
+---------------+----------+---------------------+---------------------+
| ip            | intentos | desde               | hasta               |
+---------------+----------+---------------------+---------------------+
| 89.147.54.171 |       25 | 2026-09-26 02:57:54 | 2026-09-26 02:58:56 |
+---------------+----------+---------------------+---------------------+
1 row in set (0.00 sec)

#la integridad de los datos, solo recuentos (todo a 0)
mysql> SELECT * FROM v_control_integridad;
+-------------------------------+-------------+
| control                       | incidencias |
+-------------------------------+-------------+
| cuentas_saldo_negativo        |           0 |
| movimientos_saldo_negativo    |           0 |
| saldo_no_cuadra_con_suma      |           0 |
| pagos_sin_tarjeta             |           0 |
| completadas_sin_cargo         |           0 |
| internas_sin_abono            |           0 |
| no_completadas_con_movimiento |           0 |
| prestamos_antes_de_cuenta     |           0 |
+-------------------------------+-------------+
8 rows in set (0.02 sec)

#---------- lo que TIENE que fallar ----------
#tocar el registro, ni por la vista ni por la tabla (1142)
mysql> DELETE FROM v_auditoria WHERE id_auditoria = 1;
ERROR 1142 (42000) at line 21: DELETE command denied to user 'auditor.demo'@'localhost' for table 'v_auditoria'
mysql> UPDATE v_auditoria SET detalle = 'nada que ver' WHERE id_auditoria = 1;
ERROR 1142 (42000) at line 22: UPDATE command denied to user 'auditor.demo'@'localhost' for table 'v_auditoria'
mysql> SELECT COUNT(*) FROM auditoria;
ERROR 1142 (42000) at line 23: SELECT command denied to user 'auditor.demo'@'localhost' for table 'auditoria'

#datos de clientes y gestion de usuarios (1142)
mysql> SELECT COUNT(*) FROM v_mis_clientes;
ERROR 1142 (42000) at line 25: SELECT command denied to user 'auditor.demo'@'localhost' for table 'v_mis_clientes'
mysql> SELECT COUNT(*) FROM v_usuarios_app;
ERROR 1142 (42000) at line 26: SELECT command denied to user 'auditor.demo'@'localhost' for table 'v_usuarios_app'
mysql> SELECT COUNT(*) FROM cuentas;
ERROR 1142 (42000) at line 27: SELECT command denied to user 'auditor.demo'@'localhost' for table 'cuentas'
mysql> SHOW GRANTS;
+------------------------------------------------------------------------------------+
| Grants for auditor.demo@localhost                                                  |
+------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `auditor.demo`@`localhost`                                   |
| GRANT SELECT ON `pandabank`.`v_auditoria` TO `auditor.demo`@`localhost`            |
| GRANT SELECT ON `pandabank`.`v_control_integridad` TO `auditor.demo`@`localhost`   |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `auditor.demo`@`localhost` |
| GRANT `rol_auditor`@`localhost` TO `auditor.demo`@`localhost`                      |
+------------------------------------------------------------------------------------+
5 rows in set (0.00 sec)


########## rol_admin: admin.demo ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_admin con admin.demo (sistemas, empleado 51). admin de la APP, no de mysql.
# lo lanza db/m2/pruebas/roles.sh (el bloqueo de anabelen y lo que ve ella mientras tanto va en roles.sh)
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+----------------------+-------------------------+
| CURRENT_USER()       | CURRENT_ROLE()          |
+----------------------+-------------------------+
| admin.demo@localhost | `rol_admin`@`localhost` |
+----------------------+-------------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
mysql> SELECT usuario, rol, activo, intentos_fallidos FROM v_usuarios_app WHERE usuario IN ('cliente.demo', 'anabelen.garcia969');
+--------------------+---------+--------+-------------------+
| usuario            | rol     | activo | intentos_fallidos |
+--------------------+---------+--------+-------------------+
| anabelen.garcia969 | cliente |      1 |                 0 |
| cliente.demo       | cliente |      1 |                 0 |
+--------------------+---------+--------+-------------------+
2 rows in set (0.00 sec)

#resetear los intentos fallidos de un usuario (UPDATE de una columna que si tiene)
mysql> UPDATE v_usuarios_app SET intentos_fallidos = 0 WHERE usuario = 'cliente.demo';
Query OK, 0 rows affected (0.00 sec)
Rows matched: 1  Changed: 0  Warnings: 0

mysql> SELECT accion, COUNT(*) AS veces FROM v_auditoria WHERE accion IN ('ALTA_USUARIO', 'BLOQUEO_USUARIO') GROUP BY accion;
+-----------------+-------+
| accion          | veces |
+-----------------+-------+
| ALTA_USUARIO    |     4 |
| BLOQUEO_USUARIO |     2 |
+-----------------+-------+
2 rows in set (0.00 sec)

#---------- lo que TIENE que fallar ----------
#cambiar el rol o el nombre de un usuario (1143, columnas que no tiene)
mysql> UPDATE v_usuarios_app SET rol = 'admin' WHERE usuario = 'cliente.demo';
ERROR 1143 (42000) at line 19: UPDATE command denied to user 'admin.demo'@'localhost' for column 'rol' in table 'v_usuarios_app'
mysql> UPDATE v_usuarios_app SET usuario = 'otro.nombre' WHERE usuario = 'cliente.demo';
ERROR 1143 (42000) at line 20: UPDATE command denied to user 'admin.demo'@'localhost' for column 'usuario' in table 'v_usuarios_app'

#la contraseña no esta en la vista (1054, filtro de columnas) y la tabla no la puede leer (1142)
mysql> SELECT contraseña FROM v_usuarios_app LIMIT 1;
ERROR 1054 (42S22) at line 22: Unknown column 'contraseña' in 'field list'
mysql> SELECT COUNT(*) FROM usuarios;
ERROR 1142 (42000) at line 23: SELECT command denied to user 'admin.demo'@'localhost' for table 'usuarios'

#datos de clientes (1142)
mysql> SELECT COUNT(*) FROM v_clientes_publico;
ERROR 1142 (42000) at line 25: SELECT command denied to user 'admin.demo'@'localhost' for table 'v_clientes_publico'
mysql> SELECT COUNT(*) FROM v_mis_cuentas;
ERROR 1142 (42000) at line 26: SELECT command denied to user 'admin.demo'@'localhost' for table 'v_mis_cuentas'

#es admin de la app y no de mysql: no crea cuentas (1227)
mysql> CREATE USER 'colado'@'localhost' IDENTIFIED BY 'Colado_Prueba_2026x';
ERROR 1227 (42000) at line 28: Access denied; you need (at least one of) the CREATE USER privilege(s) for this operation
mysql> SHOW GRANTS;
+------------------------------------------------------------------------------------------------------------------+
| Grants for admin.demo@localhost                                                                                  |
+------------------------------------------------------------------------------------------------------------------+
| GRANT USAGE ON *.* TO `admin.demo`@`localhost`                                                                   |
| GRANT SELECT ON `pandabank`.`v_auditoria` TO `admin.demo`@`localhost`                                            |
| GRANT SELECT ON `pandabank`.`v_empleados_directorio` TO `admin.demo`@`localhost`                                 |
| GRANT SELECT, UPDATE (`activo`, `intentos_fallidos`) ON `pandabank`.`v_usuarios_app` TO `admin.demo`@`localhost` |
| GRANT `rol_admin`@`localhost` TO `admin.demo`@`localhost`                                                        |
+------------------------------------------------------------------------------------------------------------------+
5 rows in set (0.00 sec)


########## rol_admin bloquea a anabelen en la app y ella deja de ver sus cuentas ##########
mysql> UPDATE v_usuarios_app SET activo = 0 WHERE usuario = 'anabelen.garcia969';
Query OK, 1 row affected (0.00 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;
+----------------+
| cuentas_que_ve |
+----------------+
|              0 |
+----------------+
1 row in set (0.00 sec)

mysql> CALL sp_cliente_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Bloqueada', @r);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT @r;
+----------------------+
| @r                   |
+----------------------+
| CUENTA_NO_AUTORIZADA |
+----------------------+
1 row in set (0.00 sec)

mysql> UPDATE v_usuarios_app SET activo = 1 WHERE usuario = 'anabelen.garcia969';
Query OK, 1 row affected (0.00 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;
+----------------+
| cuentas_que_ve |
+----------------+
|              3 |
+----------------+
1 row in set (0.00 sec)


########## rol_app: la cuenta de la app ##########
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_app con la cuenta de la app (MYSQL_USER, pandabank_app). en M1 tenia ALL sobre pandabank,
# ahora solo lo del login de M3. lo lanza db/m2/pruebas/roles.sh
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+-------------------------+-----------------------+
| CURRENT_USER()          | CURRENT_ROLE()        |
+-------------------------+-----------------------+
| pandabank_app@localhost | `rol_app`@`localhost` |
+-------------------------+-----------------------+
1 row in set (0.00 sec)

#---------- lo que TIENE que funcionar ----------
#login: leer el hash y el estado del usuario, apuntar el login y dejar registro
mysql> SELECT id_usuarios, usuario, LEFT(contraseña, 12) AS hash, rol, activo, intentos_fallidos FROM usuarios WHERE usuario = 'cliente.demo';
+-------------+--------------+--------------+---------+--------+-------------------+
| id_usuarios | usuario      | hash         | rol     | activo | intentos_fallidos |
+-------------+--------------+--------------+---------+--------+-------------------+
|          54 | cliente.demo | 2e09a22fc2ac | cliente |      1 |                 0 |
+-------------+--------------+--------------+---------+--------+-------------------+
1 row in set (0.00 sec)

mysql> UPDATE usuarios SET intentos_fallidos = 0, ultimo_login = NOW() WHERE usuario = 'cliente.demo';
Query OK, 1 row affected (0.00 sec)
Rows matched: 1  Changed: 1  Warnings: 0

mysql> INSERT INTO auditoria (id_usuarios, accion, tabla_afectada, id_registro, ip, detalle)
    -> VALUES (54, 'LOGIN_OK', 'usuarios', 54, '127.0.0.1', 'Prueba de rol_app (M2)');
Query OK, 1 row affected (0.01 sec)

#---------- lo que TIENE que fallar ----------
#columnas de usuarios que no son del login. Con * pide columnas que no tiene y salta a nivel de tabla (1142), con el UPDATE a nivel de columna (1143)
mysql> SELECT * FROM usuarios WHERE usuario = 'cliente.demo';
ERROR 1142 (42000) at line 20: SELECT command denied to user 'pandabank_app'@'localhost' for table 'usuarios'
mysql> UPDATE usuarios SET rol = 'admin' WHERE usuario = 'cliente.demo';
ERROR 1143 (42000) at line 21: UPDATE command denied to user 'pandabank_app'@'localhost' for column 'rol' in table 'usuarios'

#tapar el rastro: borrar o cambiar el registro (1142)
mysql> DELETE FROM auditoria WHERE id_auditoria = 1;
ERROR 1142 (42000) at line 23: DELETE command denied to user 'pandabank_app'@'localhost' for table 'auditoria'
mysql> UPDATE auditoria SET detalle = 'nada que ver' WHERE id_auditoria = 1;
ERROR 1142 (42000) at line 24: UPDATE command denied to user 'pandabank_app'@'localhost' for table 'auditoria'

#datos y procedimientos (1142 y 1370)
mysql> SELECT COUNT(*) FROM cuentas;
ERROR 1142 (42000) at line 26: SELECT command denied to user 'pandabank_app'@'localhost' for table 'cuentas'
mysql> SELECT COUNT(*) FROM v_mis_cuentas;
ERROR 1142 (42000) at line 27: SELECT command denied to user 'pandabank_app'@'localhost' for table 'v_mis_cuentas'
mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Desde la app', @r);
ERROR 1370 (42000) at line 28: execute command denied to user 'pandabank_app'@'localhost' for routine 'pandabank.sp_transferencia'

#y lo de M1: redefinir una vista de seguridad (1142)
mysql> CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT id_usuarios, usuario FROM usuarios;
ERROR 1142 (42000) at line 30: CREATE VIEW command denied to user 'pandabank_app'@'localhost' for table 'v_mis_cuentas'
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


########## rol_carga: pandabank_carga, solo por TCP desde 127.0.0.1 y con TLS ##########
$ MYSQL_PWD="$MYSQL_CARGA_PASSWORD" mysql -h 127.0.0.1 -u pandabank_carga pandabank
mysql> SELECT CURRENT_USER(), CURRENT_ROLE();
+---------------------------+-------------------------+
| CURRENT_USER()            | CURRENT_ROLE()          |
+---------------------------+-------------------------+
| pandabank_carga@127.0.0.1 | `rol_carga`@`localhost` |
+---------------------------+-------------------------+
1 row in set (0.00 sec)

mysql> SHOW SESSION STATUS LIKE 'Ssl_version';
+---------------+---------+
| Variable_name | Value   |
+---------------+---------+
| Ssl_version   | TLSv1.3 |
+---------------+---------+
1 row in set (0.00 sec)

#lo suyo: contar (y meter y borrar, que es lo que hace el seed)
mysql> SELECT COUNT(*) AS clientes FROM clientes;
+----------+
| clientes |
+----------+
|      300 |
+----------+
1 row in set (0.01 sec)

#sin UPDATE (1142) y sin DDL: ni TRUNCATE (pide DROP) ni redefinir vistas (1142)
mysql> UPDATE cuentas SET saldo = 0 WHERE id_cuentas = 1;
ERROR 1142 (42000) at line 6: UPDATE command denied to user 'pandabank_carga'@'127.0.0.1' for table 'cuentas'
mysql> TRUNCATE TABLE auditoria;
ERROR 1142 (42000) at line 7: DROP command denied to user 'pandabank_carga'@'127.0.0.1' for table 'auditoria'
mysql> CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT 1 AS nada;
ERROR 1142 (42000) at line 8: CREATE VIEW command denied to user 'pandabank_carga'@'127.0.0.1' for table 'v_mis_cuentas'

#y ninguna vista de negocio (1142)
mysql> SELECT COUNT(*) FROM v_mis_cuentas;
ERROR 1142 (42000) at line 10: SELECT command denied to user 'pandabank_carga'@'127.0.0.1' for table 'v_mis_cuentas'

--- la misma cuenta por el socket (localhost), que no es su host:
$ MYSQL_PWD="$MYSQL_CARGA_PASSWORD" mysql -upandabank_carga pandabank -e "SELECT CURRENT_USER()"
ERROR 1045 (28000): Access denied for user 'pandabank_carga'@'localhost' (using password: YES)

########## pandabank_definer: no puede ni entrar ##########
$ MYSQL_PWD=da_igual_cual mysql -upandabank_definer pandabank -e "SELECT CURRENT_USER()"
ERROR 1045 (28000): Access denied for user 'pandabank_definer'@'localhost' (using password: YES)

```

Las comprobaciones de los datos después de "roles.sh" y "fallos_m1.sh" están al final de [fallos_m1.md](fallos_m1.md).
