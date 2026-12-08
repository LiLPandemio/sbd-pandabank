<!--
+-----------------------------------------------------------------------+
|  @author     Marc Moreno (LiLPandemio)                                |
|  @email      marc.moreno@estudiant.enti.cat                           |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Evidencias M2: checklist CIS antes y después

Salida completa de "db/m2/cis/checklist.sh" (CIS Oracle MySQL Community Server 8.4 Benchmark v1.0.0). Es el mismo script en los dos casos:

- Antes: código de la etiqueta M1 ("db/init", "docker-compose.yml" y ".env.example" sin ningún cambio respecto a M1), levantado desde cero con "docker compose down -v" y "docker compose up -d" el 08/12/2026 a las 19:53.
- Después: M2 (todo el código de M2 ya terminado) levantado desde cero siguiendo el README el 08/12/2026 a las 20:29. Es lo primero que se lanza, antes de las pruebas de roles.

El resumen control a control está en el apartado 3.1 del informe.

Volver al informe: [SBD_GrupoX_M2.md](../SBD_GrupoX_M2.md)

## Antes (M1)

```
$ db/m2/cis/checklist.sh
########## SQL (checklist.sql como root) ##########
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Checklist CIS de M2, la parte que se mira con SQL. La lanza checklist.sh como root:
#   db/m1/como.sh root db/m2/cis/checklist.sql
# Numeracion del CIS Oracle MySQL Community Server 8.4 Benchmark v1.0.0 (el server es 8.4.11)
#
# OJITO: es el MISMO fichero para el antes (M1) y el despues (M2), asi que nada de
# @@validate_password.xxx (en M1 el componente no existe y la variable peta). Todo con
# SHOW VARIABLES y tablas de mysql, que si no hay nada salen vacias y ya
# Crea y borra dos usuarios de usar y tirar (prueba_debil y prueba_historial)
mysql> SELECT VERSION();
+-----------+
| VERSION() |
+-----------+
| 8.4.11    |
+-----------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 4.2 BASES DE DATOS DE EJEMPLO O DE PRUEBA
#-------------------------------------------------------------------------
#Ni test, ni world, ni sakila. sys es del propio server (vistas de diagnostico), no de ejemplo
mysql> SHOW DATABASES;
+--------------------+
| Database           |
+--------------------+
| information_schema |
| mysql              |
| pandabank          |
| performance_schema |
| sys                |
+--------------------+
5 rows in set (0.00 sec)

mysql> SELECT COUNT(*) AS permisos_sobre_bd_test FROM mysql.db WHERE Db LIKE 'test%';
+------------------------+
| permisos_sobre_bd_test |
+------------------------+
|                      0 |
+------------------------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 4.4 local_infile Y 4.8 secure_file_priv
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('local_infile', 'secure_file_priv');
+------------------+-----------------------+
| Variable_name    | Value                 |
+------------------+-----------------------+
| local_infile     | OFF                   |
| secure_file_priv | /var/lib/mysql-files/ |
+------------------+-----------------------+
2 rows in set (0.00 sec)

#Exportar a un fichero como root. Con secure_file_priv = NULL no se puede ni con root (error 1290).
#El nombre lleva la hora para poder lanzar el checklist dos veces sin que pete por fichero repetido
mysql> SET @exportar = CONCAT('SELECT id_sucursales, nombre FROM sucursales INTO OUTFILE ''/var/lib/mysql-files/sucursales_', UNIX_TIMESTAMP(), '.csv''');
Query OK, 0 rows affected (0.00 sec)

mysql> PREPARE st FROM @exportar;
Query OK, 0 rows affected (0.00 sec)
Statement prepared

mysql> EXECUTE st;
Query OK, 8 rows affected (0.00 sec)

mysql> DEALLOCATE PREPARE st;
Query OK, 0 rows affected (0.00 sec)

#-------------------------------------------------------------------------
# 5.1 A 5.8 PRIVILEGIOS DE ADMINISTRACION SOLO PARA ADMINISTRADORES
#-------------------------------------------------------------------------
#Cuentas con algun privilegio global peligroso (FILE, PROCESS, SUPER, SHUTDOWN, CREATE USER,
#GRANT OPTION, REPLICATION SLAVE). Solo tiene que salir root (y mysql.session, que es del sistema)
mysql> SELECT user, host, File_priv AS file, Process_priv AS process, Super_priv AS super,
    ->        Shutdown_priv AS shutdown, Create_user_priv AS create_user, Grant_priv AS grant_opt,
    ->        Repl_slave_priv AS repl_slave
    -> FROM mysql.user
    -> WHERE 'Y' IN (File_priv, Process_priv, Super_priv, Shutdown_priv, Create_user_priv, Grant_priv, Repl_slave_priv)
    -> ORDER BY user, host;
+---------------+-----------+------+---------+-------+----------+-------------+-----------+------------+
| user          | host      | file | process | super | shutdown | create_user | grant_opt | repl_slave |
+---------------+-----------+------+---------+-------+----------+-------------+-----------+------------+
| mysql.session | localhost | N    | N       | Y     | Y        | N           | N         | N          |
| root          | %         | Y    | Y       | Y     | Y        | Y           | Y         | Y          |
| root          | localhost | Y    | Y       | Y     | Y        | Y           | Y         | Y          |
+---------------+-----------+------+---------+-------+----------+-------------+-----------+------------+
3 rows in set (0.00 sec)

#Privilegios sobre el esquema mysql (5.1, acceso completo a la BD de sistema)
mysql> SELECT user, host, db FROM mysql.db WHERE db = 'mysql';
Empty set (0.00 sec)

#-------------------------------------------------------------------------
# 5.9 DML/DDL LIMITADOS A BD Y USUARIOS CONCRETOS
#-------------------------------------------------------------------------
#Privilegios a nivel de BD entera sobre pandabank. Aqui es donde estaba el ALL de la cuenta de la app
mysql> SELECT user, host, Select_priv AS sel, Insert_priv AS ins, Update_priv AS upd, Delete_priv AS del,
    ->        Create_priv AS crear, Drop_priv AS borrar, Alter_priv AS alterar, Create_view_priv AS crear_vista,
    ->        Create_routine_priv AS crear_rutina, Trigger_priv AS disparador, Execute_priv AS ejecutar
    -> FROM mysql.db WHERE db = 'pandabank' ORDER BY user, host;
+---------------+------+-----+-----+-----+-----+-------+--------+---------+-------------+--------------+------------+----------+
| user          | host | sel | ins | upd | del | crear | borrar | alterar | crear_vista | crear_rutina | disparador | ejecutar |
+---------------+------+-----+-----+-----+-----+-------+--------+---------+-------------+--------------+------------+----------+
| pandabank_app | %    | Y   | Y   | Y   | Y   | Y     | Y      | Y       | Y           | Y            | Y          | Y        |
+---------------+------+-----+-----+-----+-----+-------+--------+---------+-------------+--------------+------------+----------+
1 row in set (0.00 sec)

#DDL concedido objeto a objeto (DROP, ALTER, CREATE VIEW, TRIGGER, INDEX...), tiene que salir vacio
mysql> SELECT User, Host, Table_name, Table_priv FROM mysql.tables_priv
    -> WHERE Db = 'pandabank'
    ->   AND (FIND_IN_SET('Drop', Table_priv) OR FIND_IN_SET('Alter', Table_priv) OR FIND_IN_SET('Create', Table_priv)
    ->        OR FIND_IN_SET('Create View', Table_priv) OR FIND_IN_SET('Trigger', Table_priv) OR FIND_IN_SET('Index', Table_priv)
    ->        OR FIND_IN_SET('References', Table_priv) OR FIND_IN_SET('Grant', Table_priv));
Empty set (0.00 sec)

#Resumen de quien tiene algo concedido objeto a objeto (tablas y vistas, columnas, rutinas)
mysql> SELECT 'tabla/vista' AS nivel, User, Host, COUNT(*) AS objetos FROM mysql.tables_priv WHERE Db = 'pandabank' GROUP BY User, Host
    -> UNION ALL
    -> SELECT 'columna', User, Host, COUNT(DISTINCT Table_name) FROM mysql.columns_priv WHERE Db = 'pandabank' GROUP BY User, Host
    -> UNION ALL
    -> SELECT 'rutina', User, Host, COUNT(*) FROM mysql.procs_priv WHERE Db = 'pandabank' GROUP BY User, Host
    -> ORDER BY nivel, User;
+-------------+--------------------+------+---------+
| nivel       | User               | Host | objetos |
+-------------+--------------------+------+---------+
| tabla/vista | anabelen.garcia969 | %    |       2 |
| tabla/vista | cliente.demo       | %    |       2 |
| tabla/vista | empleado.demo      | %    |       3 |
+-------------+--------------------+------+---------+
3 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 5.10 DEFINER E INVOKER DE VISTAS Y RUTINAS
#-------------------------------------------------------------------------
mysql> SELECT 'VIEW' AS tipo, TABLE_NAME AS objeto, DEFINER, SECURITY_TYPE
    -> FROM information_schema.VIEWS WHERE TABLE_SCHEMA = 'pandabank'
    -> UNION ALL
    -> SELECT ROUTINE_TYPE, ROUTINE_NAME, DEFINER, SECURITY_TYPE
    -> FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'pandabank'
    -> ORDER BY tipo, objeto;
+-----------+------------------------+----------------+---------------+
| tipo      | objeto                 | DEFINER        | SECURITY_TYPE |
+-----------+------------------------+----------------+---------------+
| PROCEDURE | sp_conceder_prestamo   | root@localhost | DEFINER       |
| PROCEDURE | sp_transferencia       | root@localhost | DEFINER       |
| VIEW      | v_clientes_publico     | root@localhost | DEFINER       |
| VIEW      | v_empleados_directorio | root@localhost | DEFINER       |
| VIEW      | v_mis_clientes         | root@localhost | DEFINER       |
| VIEW      | v_mis_cuentas          | root@localhost | DEFINER       |
| VIEW      | v_mis_movimientos      | root@localhost | DEFINER       |
+-----------+------------------------+----------------+---------------+
7 rows in set (0.00 sec)

#Y como esta la cuenta que hace de DEFINER (bloqueada o no, privilegios globales)
mysql> SELECT u.user, u.host, u.account_locked, u.Super_priv AS super, u.Select_priv AS select_global
    -> FROM mysql.user u
    -> WHERE CONCAT(u.user, '@', u.host) IN (SELECT DEFINER FROM information_schema.VIEWS WHERE TABLE_SCHEMA = 'pandabank'
    ->                                       UNION SELECT DEFINER FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'pandabank');
+------+-----------+----------------+-------+---------------+
| user | host      | account_locked | super | select_global |
+------+-----------+----------------+-------+---------------+
| root | localhost | N              | Y     | Y             |
+------+-----------+----------------+-------+---------------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 7.3 CONTRASEÑA EN TODAS LAS CUENTAS
#-------------------------------------------------------------------------
#Sin contraseña solo pueden quedar cuentas bloqueadas (en MySQL los roles son eso, cuentas bloqueadas)
mysql> SELECT user, host, account_locked FROM mysql.user
    -> WHERE authentication_string = '' OR authentication_string IS NULL
    -> ORDER BY user;
Empty set (0.00 sec)

#-------------------------------------------------------------------------
# 7.4 Y 2.7 CADUCIDAD DE CONTRASEÑAS
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES LIKE 'default_password_lifetime';
+---------------------------+-------+
| Variable_name             | Value |
+---------------------------+-------+
| default_password_lifetime | 0     |
+---------------------------+-------+
1 row in set (0.00 sec)

#NULL = usa la global, N = la suya. Solo cuentas que pueden entrar
mysql> SELECT user, host, password_lifetime FROM mysql.user WHERE account_locked = 'N' ORDER BY user, host;
+--------------------+-----------+-------------------+
| user               | host      | password_lifetime |
+--------------------+-----------+-------------------+
| anabelen.garcia969 | %         |              NULL |
| cliente.demo       | %         |              NULL |
| empleado.demo      | %         |              NULL |
| pandabank_app      | %         |              NULL |
| root               | %         |              NULL |
| root               | localhost |              NULL |
+--------------------+-----------+-------------------+
6 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 7.5 COMPLEJIDAD DE CONTRASEÑAS
#-------------------------------------------------------------------------
mysql> SELECT * FROM mysql.component;
Empty set (0.00 sec)

mysql> SHOW GLOBAL VARIABLES LIKE 'validate_password%';
Empty set (0.00 sec)

#Una contraseña de risa. Con la politica puesta, error 1819
mysql> CREATE USER 'prueba_debil'@'localhost' IDENTIFIED BY 'pandabank';
Query OK, 0 rows affected (0.01 sec)

mysql> DROP USER IF EXISTS 'prueba_debil'@'localhost';
Query OK, 0 rows affected (0.01 sec)

#-------------------------------------------------------------------------
# 2.8 REUTILIZACION DE CONTRASEÑAS (Y 2.9, PEDIR LA ACTUAL)
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('password_history', 'password_reuse_interval', 'password_require_current');
+--------------------------+-------+
| Variable_name            | Value |
+--------------------------+-------+
| password_history         | 0     |
| password_require_current | OFF   |
| password_reuse_interval  | 0     |
+--------------------------+-------+
3 rows in set (0.00 sec)

#Se crea con una contraseña y se le vuelve a poner LA MISMA. Con historial, error 3638
mysql> CREATE USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
Query OK, 0 rows affected (0.00 sec)

mysql> ALTER USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> DROP USER IF EXISTS 'prueba_historial'@'localhost';
Query OK, 0 rows affected (0.00 sec)

#-------------------------------------------------------------------------
# BLOQUEO POR LOGINS FALLIDOS (FAILED_LOGIN_ATTEMPTS / PASSWORD_LOCK_TIME)
#-------------------------------------------------------------------------
#No es un control con numero del CIS (el 2.18 es el plugin connection_control, ver informe), pero va con la
#politica de contraseñas. La prueba de verdad (5 logins fallidos) esta en checklist.sh
mysql> SELECT user, host, JSON_EXTRACT(User_attributes, '$.Password_locking') AS bloqueo
    -> FROM mysql.user WHERE JSON_EXTRACT(User_attributes, '$.Password_locking') IS NOT NULL ORDER BY user;
Empty set (0.00 sec)

#-------------------------------------------------------------------------
# 7.6 CUENTAS CON COMODIN EN EL HOST Y 7.7 CUENTAS ANONIMAS
#-------------------------------------------------------------------------
mysql> SELECT user, host, account_locked FROM mysql.user WHERE host LIKE '%\%%' OR host LIKE '%\_%' ORDER BY user;
+--------------------+------+----------------+
| user               | host | account_locked |
+--------------------+------+----------------+
| anabelen.garcia969 | %    | N              |
| cliente.demo       | %    | N              |
| empleado.demo      | %    | N              |
| pandabank_app      | %    | N              |
| root               | %    | N              |
+--------------------+------+----------------+
5 rows in set (0.00 sec)

mysql> SELECT user, host FROM mysql.user WHERE user = '';
Empty set (0.00 sec)

#Todas las cuentas que hay, para tenerlas a la vista
mysql> SELECT user, host, account_locked FROM mysql.user ORDER BY user, host;
+--------------------+-----------+----------------+
| user               | host      | account_locked |
+--------------------+-----------+----------------+
| anabelen.garcia969 | %         | N              |
| cliente.demo       | %         | N              |
| empleado.demo      | %         | N              |
| mysql.infoschema   | localhost | Y              |
| mysql.session      | localhost | Y              |
| mysql.sys          | localhost | Y              |
| pandabank_app      | %         | N              |
| root               | %         | N              |
| root               | localhost | N              |
+--------------------+-----------+----------------+
9 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# ROOT SOLO EN LOCAL (punto 2 del enunciado, va con el 7.6)
#-------------------------------------------------------------------------
mysql> SELECT user, host FROM mysql.user WHERE user = 'root';
+------+-----------+
| user | host      |
+------+-----------+
| root | %         |
| root | localhost |
+------+-----------+
2 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 8.1 CONEXIONES CIFRADAS OBLIGATORIAS
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('require_secure_transport', 'tls_version');
+--------------------------+-----------------+
| Variable_name            | Value           |
+--------------------------+-----------------+
| require_secure_transport | OFF             |
| tls_version              | TLSv1.2,TLSv1.3 |
+--------------------------+-----------------+
2 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 8.3 LIMITE DE CONEXIONES DEL SERVER Y POR USUARIO
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('max_connections', 'max_user_connections');
+----------------------+-------+
| Variable_name        | Value |
+----------------------+-------+
| max_connections      | 151   |
| max_user_connections | 0     |
+----------------------+-------+
2 rows in set (0.00 sec)

mysql> SELECT user, host, max_user_connections FROM mysql.user WHERE account_locked = 'N' ORDER BY user, host;
+--------------------+-----------+----------------------+
| user               | host      | max_user_connections |
+--------------------+-----------+----------------------+
| anabelen.garcia969 | %         |                    0 |
| cliente.demo       | %         |                    0 |
| empleado.demo      | %         |                    0 |
| pandabank_app      | %         |                    0 |
| root               | %         |                    0 |
| root               | localhost |                    0 |
+--------------------+-----------+----------------------+
6 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# EXTRA (fuera del CIS): X PROTOCOL, QUE NO USA NADIE
#-------------------------------------------------------------------------
mysql> SELECT PLUGIN_NAME, PLUGIN_STATUS FROM information_schema.PLUGINS WHERE PLUGIN_NAME = 'mysqlx';
+-------------+---------------+
| PLUGIN_NAME | PLUGIN_STATUS |
+-------------+---------------+
| mysqlx      | ACTIVE        |
+-------------+---------------+
1 row in set (0.00 sec)


########## 3.1 permisos del datadir ##########
$ stat -c "%A %a %U:%G %n" /var/lib/mysql
drwxrwxrwt 1777 mysql:mysql /var/lib/mysql

########## extra (docker): puerto de mysql publicado en el host ##########
$ docker compose ps db --format '{{.Ports}}'
33060/tcp, 0.0.0.0:3401->3306/tcp, [::]:3401->3306/tcp

########## root desde otra maquina (7.6 y punto 2 del enunciado) ##########
$ MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h db -uroot -e "SELECT USER(), CURRENT_USER()"
USER()	CURRENT_USER()
root@172.20.0.2	root@%

########## 8.1 conexion por TCP sin TLS ##########
$ if [ -n "${MYSQL_CARGA_PASSWORD:-}" ]; then u=pandabank_carga; p=$MYSQL_CARGA_PASSWORD; else u=$MYSQL_USER; p=$MYSQL_PASSWORD; fi
MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" --ssl-mode=DISABLED -e "SELECT CURRENT_USER(), @@require_secure_transport"
echo "--- y la misma cuenta con TLS (lo normal):"
MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" -e "SELECT CURRENT_USER(); SHOW SESSION STATUS WHERE Variable_name IN (\"Ssl_version\", \"Ssl_cipher\")"
CURRENT_USER()	@@require_secure_transport
pandabank_app@%	0
--- y la misma cuenta con TLS (lo normal):
CURRENT_USER()
pandabank_app@%
Variable_name	Value
Ssl_cipher	TLS_AES_128_GCM_SHA256
Ssl_version	TLSv1.3

########## bloqueo por logins fallidos (anabelen.garcia969) ##########
$ (5 veces) MYSQL_PWD=no_es_la_buena mysql -u anabelen.garcia969 -e "SELECT 1"
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)

--- 6o intento, AHORA con la contraseña buena:
mysql> SELECT CURRENT_USER();
+----------------------+
| CURRENT_USER()       |
+----------------------+
| anabelen.garcia969@% |
+----------------------+
1 row in set (0.00 sec)


--- root la desbloquea (el host se saca de mysql.user, que en M1 es '%' y en M2 'localhost'):
mysql> SELECT CONCAT('ALTER USER ', QUOTE(user), '@', QUOTE(host), ' ACCOUNT UNLOCK') INTO @desbloquear FROM mysql.user WHERE user = 'anabelen.garcia969';
Query OK, 1 row affected (0.00 sec)

mysql> PREPARE st FROM @desbloquear;
Query OK, 0 rows affected (0.00 sec)
Statement prepared

mysql> EXECUTE st;
Query OK, 0 rows affected (0.00 sec)

mysql> DEALLOCATE PREPARE st;
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT CURRENT_USER();
+----------------------+
| CURRENT_USER()       |
+----------------------+
| anabelen.garcia969@% |
+----------------------+
1 row in set (0.00 sec)

```

## Después (M2)

Arranque:

```
$ docker compose logs db | grep M2
db-1  | [M2] bastionado: datadir en 750, fuera root@'%', pandabank_app sin privilegios y en localhost, validate_password instalado
db-1  | [M2] cuenta de carga (pandabank_carga) y cuentas de prueba con su rol: cliente.demo, anabelen.garcia969, nmateos5, empleado.demo, mledesma1, auditor.demo, admin.demo
db-1  | [M2] initdb completo, marca .pandabank_init_ok creada
```

Checklist:

```
$ db/m2/cis/checklist.sh
########## SQL (checklist.sql como root) ##########
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Checklist CIS de M2, la parte que se mira con SQL. La lanza checklist.sh como root:
#   db/m1/como.sh root db/m2/cis/checklist.sql
# Numeracion del CIS Oracle MySQL Community Server 8.4 Benchmark v1.0.0 (el server es 8.4.11)
#
# OJITO: es el MISMO fichero para el antes (M1) y el despues (M2), asi que nada de
# @@validate_password.xxx (en M1 el componente no existe y la variable peta). Todo con
# SHOW VARIABLES y tablas de mysql, que si no hay nada salen vacias y ya
# Crea y borra dos usuarios de usar y tirar (prueba_debil y prueba_historial)
mysql> SELECT VERSION();
+-----------+
| VERSION() |
+-----------+
| 8.4.11    |
+-----------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 4.2 BASES DE DATOS DE EJEMPLO O DE PRUEBA
#-------------------------------------------------------------------------
#Ni test, ni world, ni sakila. sys es del propio server (vistas de diagnostico), no de ejemplo
mysql> SHOW DATABASES;
+--------------------+
| Database           |
+--------------------+
| information_schema |
| mysql              |
| pandabank          |
| performance_schema |
| sys                |
+--------------------+
5 rows in set (0.00 sec)

mysql> SELECT COUNT(*) AS permisos_sobre_bd_test FROM mysql.db WHERE Db LIKE 'test%';
+------------------------+
| permisos_sobre_bd_test |
+------------------------+
|                      0 |
+------------------------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 4.4 local_infile Y 4.8 secure_file_priv
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('local_infile', 'secure_file_priv');
+------------------+-------+
| Variable_name    | Value |
+------------------+-------+
| local_infile     | OFF   |
| secure_file_priv | NULL  |
+------------------+-------+
2 rows in set (0.00 sec)

#Exportar a un fichero como root. Con secure_file_priv = NULL no se puede ni con root (error 1290).
#El nombre lleva la hora para poder lanzar el checklist dos veces sin que pete por fichero repetido
mysql> SET @exportar = CONCAT('SELECT id_sucursales, nombre FROM sucursales INTO OUTFILE ''/var/lib/mysql-files/sucursales_', UNIX_TIMESTAMP(), '.csv''');
Query OK, 0 rows affected (0.00 sec)

mysql> PREPARE st FROM @exportar;
Query OK, 0 rows affected (0.00 sec)
Statement prepared

mysql> EXECUTE st;
ERROR 1290 (HY000) at line 32: The MySQL server is running with the --secure-file-priv option so it cannot execute this statement
mysql> DEALLOCATE PREPARE st;
Query OK, 0 rows affected (0.00 sec)

#-------------------------------------------------------------------------
# 5.1 A 5.8 PRIVILEGIOS DE ADMINISTRACION SOLO PARA ADMINISTRADORES
#-------------------------------------------------------------------------
#Cuentas con algun privilegio global peligroso (FILE, PROCESS, SUPER, SHUTDOWN, CREATE USER,
#GRANT OPTION, REPLICATION SLAVE). Solo tiene que salir root (y mysql.session, que es del sistema)
mysql> SELECT user, host, File_priv AS file, Process_priv AS process, Super_priv AS super,
    ->        Shutdown_priv AS shutdown, Create_user_priv AS create_user, Grant_priv AS grant_opt,
    ->        Repl_slave_priv AS repl_slave
    -> FROM mysql.user
    -> WHERE 'Y' IN (File_priv, Process_priv, Super_priv, Shutdown_priv, Create_user_priv, Grant_priv, Repl_slave_priv)
    -> ORDER BY user, host;
+---------------+-----------+------+---------+-------+----------+-------------+-----------+------------+
| user          | host      | file | process | super | shutdown | create_user | grant_opt | repl_slave |
+---------------+-----------+------+---------+-------+----------+-------------+-----------+------------+
| mysql.session | localhost | N    | N       | Y     | Y        | N           | N         | N          |
| root          | localhost | Y    | Y       | Y     | Y        | Y           | Y         | Y          |
+---------------+-----------+------+---------+-------+----------+-------------+-----------+------------+
2 rows in set (0.00 sec)

#Privilegios sobre el esquema mysql (5.1, acceso completo a la BD de sistema)
mysql> SELECT user, host, db FROM mysql.db WHERE db = 'mysql';
Empty set (0.00 sec)

#-------------------------------------------------------------------------
# 5.9 DML/DDL LIMITADOS A BD Y USUARIOS CONCRETOS
#-------------------------------------------------------------------------
#Privilegios a nivel de BD entera sobre pandabank. Aqui es donde estaba el ALL de la cuenta de la app
mysql> SELECT user, host, Select_priv AS sel, Insert_priv AS ins, Update_priv AS upd, Delete_priv AS del,
    ->        Create_priv AS crear, Drop_priv AS borrar, Alter_priv AS alterar, Create_view_priv AS crear_vista,
    ->        Create_routine_priv AS crear_rutina, Trigger_priv AS disparador, Execute_priv AS ejecutar
    -> FROM mysql.db WHERE db = 'pandabank' ORDER BY user, host;
Empty set (0.00 sec)

#DDL concedido objeto a objeto (DROP, ALTER, CREATE VIEW, TRIGGER, INDEX...), tiene que salir vacio
mysql> SELECT User, Host, Table_name, Table_priv FROM mysql.tables_priv
    -> WHERE Db = 'pandabank'
    ->   AND (FIND_IN_SET('Drop', Table_priv) OR FIND_IN_SET('Alter', Table_priv) OR FIND_IN_SET('Create', Table_priv)
    ->        OR FIND_IN_SET('Create View', Table_priv) OR FIND_IN_SET('Trigger', Table_priv) OR FIND_IN_SET('Index', Table_priv)
    ->        OR FIND_IN_SET('References', Table_priv) OR FIND_IN_SET('Grant', Table_priv));
Empty set (0.00 sec)

#Resumen de quien tiene algo concedido objeto a objeto (tablas y vistas, columnas, rutinas)
mysql> SELECT 'tabla/vista' AS nivel, User, Host, COUNT(*) AS objetos FROM mysql.tables_priv WHERE Db = 'pandabank' GROUP BY User, Host
    -> UNION ALL
    -> SELECT 'columna', User, Host, COUNT(DISTINCT Table_name) FROM mysql.columns_priv WHERE Db = 'pandabank' GROUP BY User, Host
    -> UNION ALL
    -> SELECT 'rutina', User, Host, COUNT(*) FROM mysql.procs_priv WHERE Db = 'pandabank' GROUP BY User, Host
    -> ORDER BY nivel, User;
+-------------+-------------------+-----------+---------+
| nivel       | User              | Host      | objetos |
+-------------+-------------------+-----------+---------+
| columna     | rol_admin         | localhost |       1 |
| columna     | rol_app           | localhost |       1 |
| columna     | rol_definer       | localhost |       3 |
| rutina      | pandabank_definer | localhost |       1 |
| rutina      | rol_cliente       | localhost |       1 |
| rutina      | rol_definer       | localhost |       6 |
| rutina      | rol_gestor        | localhost |       1 |
| tabla/vista | rol_admin         | localhost |       3 |
| tabla/vista | rol_app           | localhost |       2 |
| tabla/vista | rol_auditor       | localhost |       3 |
| tabla/vista | rol_carga         | localhost |      10 |
| tabla/vista | rol_cliente       | localhost |       2 |
| tabla/vista | rol_definer       | localhost |       9 |
| tabla/vista | rol_director      | localhost |       1 |
| tabla/vista | rol_empleado      | localhost |       2 |
| tabla/vista | rol_gestor        | localhost |       1 |
+-------------+-------------------+-----------+---------+
16 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 5.10 DEFINER E INVOKER DE VISTAS Y RUTINAS
#-------------------------------------------------------------------------
mysql> SELECT 'VIEW' AS tipo, TABLE_NAME AS objeto, DEFINER, SECURITY_TYPE
    -> FROM information_schema.VIEWS WHERE TABLE_SCHEMA = 'pandabank'
    -> UNION ALL
    -> SELECT ROUTINE_TYPE, ROUTINE_NAME, DEFINER, SECURITY_TYPE
    -> FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'pandabank'
    -> ORDER BY tipo, objeto;
+-----------+-----------------------------+-----------------------------+---------------+
| tipo      | objeto                      | DEFINER                     | SECURITY_TYPE |
+-----------+-----------------------------+-----------------------------+---------------+
| FUNCTION  | fn_usuario_conectado        | pandabank_definer@localhost | DEFINER       |
| PROCEDURE | sp_cliente_transferencia    | pandabank_definer@localhost | DEFINER       |
| PROCEDURE | sp_conceder_prestamo        | pandabank_definer@localhost | DEFINER       |
| PROCEDURE | sp_conceder_prestamo_base   | pandabank_definer@localhost | DEFINER       |
| PROCEDURE | sp_gestor_conceder_prestamo | pandabank_definer@localhost | DEFINER       |
| PROCEDURE | sp_transferencia            | pandabank_definer@localhost | DEFINER       |
| PROCEDURE | sp_transferencia_base       | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_auditoria                 | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_clientes_publico          | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_clientes_sucursal         | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_control_integridad        | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_empleados_directorio      | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_mis_clientes              | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_mis_cuentas               | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_mis_movimientos           | pandabank_definer@localhost | DEFINER       |
| VIEW      | v_usuarios_app              | pandabank_definer@localhost | DEFINER       |
+-----------+-----------------------------+-----------------------------+---------------+
16 rows in set (0.00 sec)

#Y como esta la cuenta que hace de DEFINER (bloqueada o no, privilegios globales)
mysql> SELECT u.user, u.host, u.account_locked, u.Super_priv AS super, u.Select_priv AS select_global
    -> FROM mysql.user u
    -> WHERE CONCAT(u.user, '@', u.host) IN (SELECT DEFINER FROM information_schema.VIEWS WHERE TABLE_SCHEMA = 'pandabank'
    ->                                       UNION SELECT DEFINER FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'pandabank');
+-------------------+-----------+----------------+-------+---------------+
| user              | host      | account_locked | super | select_global |
+-------------------+-----------+----------------+-------+---------------+
| pandabank_definer | localhost | Y              | N     | N             |
+-------------------+-----------+----------------+-------+---------------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 7.3 CONTRASEÑA EN TODAS LAS CUENTAS
#-------------------------------------------------------------------------
#Sin contraseña solo pueden quedar cuentas bloqueadas (en MySQL los roles son eso, cuentas bloqueadas)
mysql> SELECT user, host, account_locked FROM mysql.user
    -> WHERE authentication_string = '' OR authentication_string IS NULL
    -> ORDER BY user;
+--------------+-----------+----------------+
| user         | host      | account_locked |
+--------------+-----------+----------------+
| rol_admin    | localhost | Y              |
| rol_app      | localhost | Y              |
| rol_auditor  | localhost | Y              |
| rol_carga    | localhost | Y              |
| rol_cliente  | localhost | Y              |
| rol_definer  | localhost | Y              |
| rol_director | localhost | Y              |
| rol_empleado | localhost | Y              |
| rol_gestor   | localhost | Y              |
+--------------+-----------+----------------+
9 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 7.4 Y 2.7 CADUCIDAD DE CONTRASEÑAS
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES LIKE 'default_password_lifetime';
+---------------------------+-------+
| Variable_name             | Value |
+---------------------------+-------+
| default_password_lifetime | 365   |
+---------------------------+-------+
1 row in set (0.00 sec)

#NULL = usa la global, N = la suya. Solo cuentas que pueden entrar
mysql> SELECT user, host, password_lifetime FROM mysql.user WHERE account_locked = 'N' ORDER BY user, host;
+--------------------+-----------+-------------------+
| user               | host      | password_lifetime |
+--------------------+-----------+-------------------+
| admin.demo         | localhost |                90 |
| anabelen.garcia969 | localhost |                90 |
| auditor.demo       | localhost |                90 |
| cliente.demo       | localhost |                90 |
| empleado.demo      | localhost |                90 |
| mledesma1          | localhost |                90 |
| nmateos5           | localhost |                90 |
| pandabank_app      | localhost |              NULL |
| pandabank_carga    | 127.0.0.1 |              NULL |
| root               | localhost |              NULL |
+--------------------+-----------+-------------------+
10 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 7.5 COMPLEJIDAD DE CONTRASEÑAS
#-------------------------------------------------------------------------
mysql> SELECT * FROM mysql.component;
+--------------+--------------------+------------------------------------+
| component_id | component_group_id | component_urn                      |
+--------------+--------------------+------------------------------------+
|            1 |                  1 | file://component_validate_password |
+--------------+--------------------+------------------------------------+
1 row in set (0.00 sec)

mysql> SHOW GLOBAL VARIABLES LIKE 'validate_password%';
+-------------------------------------------------+--------+
| Variable_name                                   | Value  |
+-------------------------------------------------+--------+
| validate_password.changed_characters_percentage | 0      |
| validate_password.check_user_name               | ON     |
| validate_password.dictionary_file               |        |
| validate_password.length                        | 14     |
| validate_password.mixed_case_count              | 1      |
| validate_password.number_count                  | 1      |
| validate_password.policy                        | MEDIUM |
| validate_password.special_char_count            | 1      |
+-------------------------------------------------+--------+
8 rows in set (0.00 sec)

#Una contraseña de risa. Con la politica puesta, error 1819
mysql> CREATE USER 'prueba_debil'@'localhost' IDENTIFIED BY 'pandabank';
ERROR 1819 (HY000) at line 107: Your password does not satisfy the current policy requirements
mysql> DROP USER IF EXISTS 'prueba_debil'@'localhost';
Query OK, 0 rows affected, 1 warning (0.00 sec)

#-------------------------------------------------------------------------
# 2.8 REUTILIZACION DE CONTRASEÑAS (Y 2.9, PEDIR LA ACTUAL)
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('password_history', 'password_reuse_interval', 'password_require_current');
+--------------------------+-------+
| Variable_name            | Value |
+--------------------------+-------+
| password_history         | 5     |
| password_require_current | ON    |
| password_reuse_interval  | 365   |
+--------------------------+-------+
3 rows in set (0.00 sec)

#Se crea con una contraseña y se le vuelve a poner LA MISMA. Con historial, error 3638
mysql> CREATE USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> ALTER USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
ERROR 3638 (HY000) at line 116: Cannot use these credentials for 'prueba_historial@localhost' because they contradict the password history policy
mysql> DROP USER IF EXISTS 'prueba_historial'@'localhost';
Query OK, 0 rows affected (0.01 sec)

#-------------------------------------------------------------------------
# BLOQUEO POR LOGINS FALLIDOS (FAILED_LOGIN_ATTEMPTS / PASSWORD_LOCK_TIME)
#-------------------------------------------------------------------------
#No es un control con numero del CIS (el 2.18 es el plugin connection_control, ver informe), pero va con la
#politica de contraseñas. La prueba de verdad (5 logins fallidos) esta en checklist.sh
mysql> SELECT user, host, JSON_EXTRACT(User_attributes, '$.Password_locking') AS bloqueo
    -> FROM mysql.user WHERE JSON_EXTRACT(User_attributes, '$.Password_locking') IS NOT NULL ORDER BY user;
+--------------------+-----------+------------------------------------------------------------+
| user               | host      | bloqueo                                                    |
+--------------------+-----------+------------------------------------------------------------+
| admin.demo         | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
| anabelen.garcia969 | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
| auditor.demo       | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
| cliente.demo       | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
| empleado.demo      | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
| mledesma1          | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
| nmateos5           | localhost | {"failed_login_attempts": 5, "password_lock_time_days": 1} |
+--------------------+-----------+------------------------------------------------------------+
7 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 7.6 CUENTAS CON COMODIN EN EL HOST Y 7.7 CUENTAS ANONIMAS
#-------------------------------------------------------------------------
mysql> SELECT user, host, account_locked FROM mysql.user WHERE host LIKE '%\%%' OR host LIKE '%\_%' ORDER BY user;
Empty set (0.00 sec)

mysql> SELECT user, host FROM mysql.user WHERE user = '';
Empty set (0.00 sec)

#Todas las cuentas que hay, para tenerlas a la vista
mysql> SELECT user, host, account_locked FROM mysql.user ORDER BY user, host;
+--------------------+-----------+----------------+
| user               | host      | account_locked |
+--------------------+-----------+----------------+
| admin.demo         | localhost | N              |
| anabelen.garcia969 | localhost | N              |
| auditor.demo       | localhost | N              |
| cliente.demo       | localhost | N              |
| empleado.demo      | localhost | N              |
| mledesma1          | localhost | N              |
| mysql.infoschema   | localhost | Y              |
| mysql.session      | localhost | Y              |
| mysql.sys          | localhost | Y              |
| nmateos5           | localhost | N              |
| pandabank_app      | localhost | N              |
| pandabank_carga    | 127.0.0.1 | N              |
| pandabank_definer  | localhost | Y              |
| rol_admin          | localhost | Y              |
| rol_app            | localhost | Y              |
| rol_auditor        | localhost | Y              |
| rol_carga          | localhost | Y              |
| rol_cliente        | localhost | Y              |
| rol_definer        | localhost | Y              |
| rol_director       | localhost | Y              |
| rol_empleado       | localhost | Y              |
| rol_gestor         | localhost | Y              |
| root               | localhost | N              |
+--------------------+-----------+----------------+
23 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# ROOT SOLO EN LOCAL (punto 2 del enunciado, va con el 7.6)
#-------------------------------------------------------------------------
mysql> SELECT user, host FROM mysql.user WHERE user = 'root';
+------+-----------+
| user | host      |
+------+-----------+
| root | localhost |
+------+-----------+
1 row in set (0.00 sec)

#-------------------------------------------------------------------------
# 8.1 CONEXIONES CIFRADAS OBLIGATORIAS
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('require_secure_transport', 'tls_version');
+--------------------------+-----------------+
| Variable_name            | Value           |
+--------------------------+-----------------+
| require_secure_transport | ON              |
| tls_version              | TLSv1.2,TLSv1.3 |
+--------------------------+-----------------+
2 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# 8.3 LIMITE DE CONEXIONES DEL SERVER Y POR USUARIO
#-------------------------------------------------------------------------
mysql> SHOW GLOBAL VARIABLES WHERE Variable_name IN ('max_connections', 'max_user_connections');
+----------------------+-------+
| Variable_name        | Value |
+----------------------+-------+
| max_connections      | 151   |
| max_user_connections | 30    |
+----------------------+-------+
2 rows in set (0.00 sec)

mysql> SELECT user, host, max_user_connections FROM mysql.user WHERE account_locked = 'N' ORDER BY user, host;
+--------------------+-----------+----------------------+
| user               | host      | max_user_connections |
+--------------------+-----------+----------------------+
| admin.demo         | localhost |                    5 |
| anabelen.garcia969 | localhost |                    5 |
| auditor.demo       | localhost |                    5 |
| cliente.demo       | localhost |                    5 |
| empleado.demo      | localhost |                    5 |
| mledesma1          | localhost |                    5 |
| nmateos5           | localhost |                    5 |
| pandabank_app      | localhost |                   10 |
| pandabank_carga    | 127.0.0.1 |                    2 |
| root               | localhost |                    0 |
+--------------------+-----------+----------------------+
10 rows in set (0.00 sec)

#-------------------------------------------------------------------------
# EXTRA (fuera del CIS): X PROTOCOL, QUE NO USA NADIE
#-------------------------------------------------------------------------
mysql> SELECT PLUGIN_NAME, PLUGIN_STATUS FROM information_schema.PLUGINS WHERE PLUGIN_NAME = 'mysqlx';
+-------------+---------------+
| PLUGIN_NAME | PLUGIN_STATUS |
+-------------+---------------+
| mysqlx      | DISABLED      |
+-------------+---------------+
1 row in set (0.00 sec)


########## 3.1 permisos del datadir ##########
$ stat -c "%A %a %U:%G %n" /var/lib/mysql
drwxr-x--- 750 mysql:mysql /var/lib/mysql

########## extra (docker): puerto de mysql publicado en el host ##########
$ docker compose ps db --format '{{.Ports}}'
33060/tcp, 127.0.0.1:3401->3306/tcp

########## root desde otra maquina (7.6 y punto 2 del enunciado) ##########
$ MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h db -uroot -e "SELECT USER(), CURRENT_USER()"
ERROR 1130 (HY000): Host '172.22.0.2' is not allowed to connect to this MySQL server

########## 8.1 conexion por TCP sin TLS ##########
$ if [ -n "${MYSQL_CARGA_PASSWORD:-}" ]; then u=pandabank_carga; p=$MYSQL_CARGA_PASSWORD; else u=$MYSQL_USER; p=$MYSQL_PASSWORD; fi
MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" --ssl-mode=DISABLED -e "SELECT CURRENT_USER(), @@require_secure_transport"
echo "--- y la misma cuenta con TLS (lo normal):"
MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" -e "SELECT CURRENT_USER(); SHOW SESSION STATUS WHERE Variable_name IN (\"Ssl_version\", \"Ssl_cipher\")"
ERROR 3159 (HY000): Connections using insecure transport are prohibited while --require_secure_transport=ON.
--- y la misma cuenta con TLS (lo normal):
CURRENT_USER()
pandabank_carga@127.0.0.1
Variable_name	Value
Ssl_cipher	TLS_AES_128_GCM_SHA256
Ssl_version	TLSv1.3

########## bloqueo por logins fallidos (anabelen.garcia969) ##########
$ (5 veces) MYSQL_PWD=no_es_la_buena mysql -u anabelen.garcia969 -e "SELECT 1"
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 1045 (28000): Access denied for user 'anabelen.garcia969'@'localhost' (using password: YES)
ERROR 3955 (HY000): Access denied for user 'anabelen.garcia969'@'localhost'. Account is blocked for 1 day(s) (1 day(s) remaining) due to 5 consecutive failed logins.

--- 6o intento, AHORA con la contraseña buena:
ERROR 3955 (HY000): Access denied for user 'anabelen.garcia969'@'localhost'. Account is blocked for 1 day(s) (1 day(s) remaining) due to 5 consecutive failed logins.

--- root la desbloquea (el host se saca de mysql.user, que en M1 es '%' y en M2 'localhost'):
mysql> SELECT CONCAT('ALTER USER ', QUOTE(user), '@', QUOTE(host), ' ACCOUNT UNLOCK') INTO @desbloquear FROM mysql.user WHERE user = 'anabelen.garcia969';
Query OK, 1 row affected (0.00 sec)

mysql> PREPARE st FROM @desbloquear;
Query OK, 0 rows affected (0.00 sec)
Statement prepared

mysql> EXECUTE st;
Query OK, 0 rows affected (0.00 sec)

mysql> DEALLOCATE PREPARE st;
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT CURRENT_USER();
+------------------------------+
| CURRENT_USER()               |
+------------------------------+
| anabelen.garcia969@localhost |
+------------------------------+
1 row in set (0.00 sec)

```
