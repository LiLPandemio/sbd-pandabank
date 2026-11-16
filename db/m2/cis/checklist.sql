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

SELECT VERSION();

#-------------------------------------------------------------------------
# 4.2 BASES DE DATOS DE EJEMPLO O DE PRUEBA
#-------------------------------------------------------------------------
#Ni test, ni world, ni sakila. sys es del propio server (vistas de diagnostico), no de ejemplo
SHOW DATABASES;
SELECT COUNT(*) AS permisos_sobre_bd_test FROM mysql.db WHERE Db LIKE 'test%';

#-------------------------------------------------------------------------
# 4.4 local_infile Y 4.8 secure_file_priv
#-------------------------------------------------------------------------
SHOW GLOBAL VARIABLES WHERE Variable_name IN ('local_infile', 'secure_file_priv');
#Exportar a un fichero como root. Con secure_file_priv = NULL no se puede ni con root (error 1290).
#El nombre lleva la hora para poder lanzar el checklist dos veces sin que pete por fichero repetido
SET @exportar = CONCAT('SELECT id_sucursales, nombre FROM sucursales INTO OUTFILE ''/var/lib/mysql-files/sucursales_', UNIX_TIMESTAMP(), '.csv''');
PREPARE st FROM @exportar;
EXECUTE st;
DEALLOCATE PREPARE st;

#-------------------------------------------------------------------------
# 5.1 A 5.8 PRIVILEGIOS DE ADMINISTRACION SOLO PARA ADMINISTRADORES
#-------------------------------------------------------------------------
#Cuentas con algun privilegio global peligroso (FILE, PROCESS, SUPER, SHUTDOWN, CREATE USER,
#GRANT OPTION, REPLICATION SLAVE). Solo tiene que salir root (y mysql.session, que es del sistema)
SELECT user, host, File_priv AS file, Process_priv AS process, Super_priv AS super,
       Shutdown_priv AS shutdown, Create_user_priv AS create_user, Grant_priv AS grant_opt,
       Repl_slave_priv AS repl_slave
FROM mysql.user
WHERE 'Y' IN (File_priv, Process_priv, Super_priv, Shutdown_priv, Create_user_priv, Grant_priv, Repl_slave_priv)
ORDER BY user, host;
#Privilegios sobre el esquema mysql (5.1, acceso completo a la BD de sistema)
SELECT user, host, db FROM mysql.db WHERE db = 'mysql';

#-------------------------------------------------------------------------
# 5.9 DML/DDL LIMITADOS A BD Y USUARIOS CONCRETOS
#-------------------------------------------------------------------------
#Privilegios a nivel de BD entera sobre pandabank. Aqui es donde estaba el ALL de la cuenta de la app
SELECT user, host, Select_priv AS sel, Insert_priv AS ins, Update_priv AS upd, Delete_priv AS del,
       Create_priv AS crear, Drop_priv AS borrar, Alter_priv AS alterar, Create_view_priv AS crear_vista,
       Create_routine_priv AS crear_rutina, Trigger_priv AS disparador, Execute_priv AS ejecutar
FROM mysql.db WHERE db = 'pandabank' ORDER BY user, host;
#DDL concedido objeto a objeto (DROP, ALTER, CREATE VIEW, TRIGGER, INDEX...), tiene que salir vacio
SELECT User, Host, Table_name, Table_priv FROM mysql.tables_priv
WHERE Db = 'pandabank'
  AND (FIND_IN_SET('Drop', Table_priv) OR FIND_IN_SET('Alter', Table_priv) OR FIND_IN_SET('Create', Table_priv)
       OR FIND_IN_SET('Create View', Table_priv) OR FIND_IN_SET('Trigger', Table_priv) OR FIND_IN_SET('Index', Table_priv)
       OR FIND_IN_SET('References', Table_priv) OR FIND_IN_SET('Grant', Table_priv));
#Resumen de quien tiene algo concedido objeto a objeto (tablas y vistas, columnas, rutinas)
SELECT 'tabla/vista' AS nivel, User, Host, COUNT(*) AS objetos FROM mysql.tables_priv WHERE Db = 'pandabank' GROUP BY User, Host
UNION ALL
SELECT 'columna', User, Host, COUNT(DISTINCT Table_name) FROM mysql.columns_priv WHERE Db = 'pandabank' GROUP BY User, Host
UNION ALL
SELECT 'rutina', User, Host, COUNT(*) FROM mysql.procs_priv WHERE Db = 'pandabank' GROUP BY User, Host
ORDER BY nivel, User;

#-------------------------------------------------------------------------
# 5.10 DEFINER E INVOKER DE VISTAS Y RUTINAS
#-------------------------------------------------------------------------
SELECT 'VIEW' AS tipo, TABLE_NAME AS objeto, DEFINER, SECURITY_TYPE
FROM information_schema.VIEWS WHERE TABLE_SCHEMA = 'pandabank'
UNION ALL
SELECT ROUTINE_TYPE, ROUTINE_NAME, DEFINER, SECURITY_TYPE
FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'pandabank'
ORDER BY tipo, objeto;
#Y como esta la cuenta que hace de DEFINER (bloqueada o no, privilegios globales)
SELECT u.user, u.host, u.account_locked, u.Super_priv AS super, u.Select_priv AS select_global
FROM mysql.user u
WHERE CONCAT(u.user, '@', u.host) IN (SELECT DEFINER FROM information_schema.VIEWS WHERE TABLE_SCHEMA = 'pandabank'
                                      UNION SELECT DEFINER FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'pandabank');

#-------------------------------------------------------------------------
# 7.3 CONTRASEÑA EN TODAS LAS CUENTAS
#-------------------------------------------------------------------------
#Sin contraseña solo pueden quedar cuentas bloqueadas (en MySQL los roles son eso, cuentas bloqueadas)
SELECT user, host, account_locked FROM mysql.user
WHERE authentication_string = '' OR authentication_string IS NULL
ORDER BY user;

#-------------------------------------------------------------------------
# 7.4 Y 2.7 CADUCIDAD DE CONTRASEÑAS
#-------------------------------------------------------------------------
SHOW GLOBAL VARIABLES LIKE 'default_password_lifetime';
#NULL = usa la global, N = la suya. Solo cuentas que pueden entrar
SELECT user, host, password_lifetime FROM mysql.user WHERE account_locked = 'N' ORDER BY user, host;

#-------------------------------------------------------------------------
# 7.5 COMPLEJIDAD DE CONTRASEÑAS
#-------------------------------------------------------------------------
SELECT * FROM mysql.component;
SHOW GLOBAL VARIABLES LIKE 'validate_password%';
#Una contraseña de risa. Con la politica puesta, error 1819
CREATE USER 'prueba_debil'@'localhost' IDENTIFIED BY 'pandabank';
DROP USER IF EXISTS 'prueba_debil'@'localhost';

#-------------------------------------------------------------------------
# 2.8 REUTILIZACION DE CONTRASEÑAS (Y 2.9, PEDIR LA ACTUAL)
#-------------------------------------------------------------------------
SHOW GLOBAL VARIABLES WHERE Variable_name IN ('password_history', 'password_reuse_interval', 'password_require_current');
#Se crea con una contraseña y se le vuelve a poner LA MISMA. Con historial, error 3638
CREATE USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
ALTER USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
DROP USER IF EXISTS 'prueba_historial'@'localhost';

#-------------------------------------------------------------------------
# BLOQUEO POR LOGINS FALLIDOS (FAILED_LOGIN_ATTEMPTS / PASSWORD_LOCK_TIME)
#-------------------------------------------------------------------------
#No es un control con numero del CIS (el 2.18 es el plugin connection_control, ver informe), pero va con la
#politica de contraseñas. La prueba de verdad (5 logins fallidos) esta en checklist.sh
SELECT user, host, JSON_EXTRACT(User_attributes, '$.Password_locking') AS bloqueo
FROM mysql.user WHERE JSON_EXTRACT(User_attributes, '$.Password_locking') IS NOT NULL ORDER BY user;

#-------------------------------------------------------------------------
# 7.6 CUENTAS CON COMODIN EN EL HOST Y 7.7 CUENTAS ANONIMAS
#-------------------------------------------------------------------------
SELECT user, host, account_locked FROM mysql.user WHERE host LIKE '%\%%' OR host LIKE '%\_%' ORDER BY user;
SELECT user, host FROM mysql.user WHERE user = '';
#Todas las cuentas que hay, para tenerlas a la vista
SELECT user, host, account_locked FROM mysql.user ORDER BY user, host;

#-------------------------------------------------------------------------
# ROOT SOLO EN LOCAL (punto 2 del enunciado, va con el 7.6)
#-------------------------------------------------------------------------
SELECT user, host FROM mysql.user WHERE user = 'root';

#-------------------------------------------------------------------------
# 8.1 CONEXIONES CIFRADAS OBLIGATORIAS
#-------------------------------------------------------------------------
SHOW GLOBAL VARIABLES WHERE Variable_name IN ('require_secure_transport', 'tls_version');

#-------------------------------------------------------------------------
# 8.3 LIMITE DE CONEXIONES DEL SERVER Y POR USUARIO
#-------------------------------------------------------------------------
SHOW GLOBAL VARIABLES WHERE Variable_name IN ('max_connections', 'max_user_connections');
SELECT user, host, max_user_connections FROM mysql.user WHERE account_locked = 'N' ORDER BY user, host;

#-------------------------------------------------------------------------
# EXTRA (fuera del CIS): X PROTOCOL, QUE NO USA NADIE
#-------------------------------------------------------------------------
SELECT PLUGIN_NAME, PLUGIN_STATUS FROM information_schema.PLUGINS WHERE PLUGIN_NAME = 'mysqlx';
