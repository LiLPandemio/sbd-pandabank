# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty), Marc Moreno (LiLPandemio)             |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Cuentas de MySQL de PandaBank y a que rol va cada una (M2). Los roles estan en 05_roles.sql.
# En M1 era 04_usuarios_prueba.sh: 3 usuarios con host '%' y GRANT directo de SELECT sobre sus vistas.
# En M2 pasa a ir DESPUES de los roles (por eso el 06), con host 'localhost' y un rol cada uno.
#
# Es un .sh y no un .sql porque las pass salen del .env y en el repo no va ninguna pass. El entrypoint
# de mysql lo ejecuta con source durante el initdb, por eso se puede usar docker_process_sql (root por
# socket, BD = MYSQL_DATABASE).
# OJITO: que NO sea ejecutable (sin chmod +x). Si lo es, el entrypoint lo EJECUTA en vez de hacerle
# source y docker_process_sql no existe (ver docker-entrypoint.sh, el case de los *.sh)
#
# El nombre de la cuenta de MySQL TIENE que ser el de usuarios.usuario, si no las vistas de filas
# no saben quien eres (ver 02_vistas.sql)

if [ -z "${MYSQL_DEMO_PASSWORD:-}" ]; then
    echo "[M2] NO_DEMO_PASSWORD: falta MYSQL_DEMO_PASSWORD en el .env"
    return 1                                            #Con el set -e del entrypoint el initdb se para aqui
fi
if [ -z "${MYSQL_CARGA_PASSWORD:-}" ]; then
    echo "[M2] NO_CARGA_PASSWORD: falta MYSQL_CARGA_PASSWORD en el .env"
    return 1
fi

#-------------------------------------------------------------------------
# CUENTAS TECNICAS (marc)
#-------------------------------------------------------------------------
#Cuenta del seed. SOLO desde 127.0.0.1: el contenedor seed comparte la red del de la BD (network_mode
#service:db en el compose), asi que ese es el unico sitio desde el que llega. Con skip_name_resolve
#'127.0.0.1' es TCP por loopback y NO casa con el socket ('localhost'), ni con nada de fuera.
#Sin REQUIRE SSL: el TLS ya lo obliga require_secure_transport (cnf) a TODAS las conexiones por TCP. Con REQUIRE SSL
#en la cuenta, una conexion sin TLS daba 1045 (acceso denegado a secas) y tapaba el 3159 del control global.
#Sin FAILED_LOGIN_ATTEMPTS: si alguien la revienta a fallos, el seed no arranca (y no aporta nada)
docker_process_sql <<EOSQL
CREATE USER 'pandabank_carga'@'127.0.0.1' IDENTIFIED BY '${MYSQL_CARGA_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 2;
GRANT 'rol_carga'@'localhost' TO 'pandabank_carga'@'127.0.0.1';
SET DEFAULT ROLE ALL TO 'pandabank_carga'@'127.0.0.1';

-- Cuenta de la app (MYSQL_USER). 04_bastionado.sh ya le ha quitado el ALL y la ha pasado a localhost,
-- aqui solo recibe rol_app. TODO M3: el host cuando sepamos desde donde conecta la app
GRANT 'rol_app'@'localhost' TO '${MYSQL_USER}'@'localhost';
SET DEFAULT ROLE ALL TO '${MYSQL_USER}'@'localhost';
ALTER USER '${MYSQL_USER}'@'localhost' WITH MAX_USER_CONNECTIONS 10;
EOSQL

#-------------------------------------------------------------------------
# CUENTAS DE PRUEBA, UNA POR ROL DE NEGOCIO (adria)
#-------------------------------------------------------------------------
#OJITO: la pass va entre comillas simples, que no lleve ninguna comilla simple dentro
#Todas las de prueba igual: host localhost (solo socket, desde dentro del contenedor), caducan a los
#90 dias, se bloquean 1 dia al 5o login fallido y como mucho 5 conexiones a la vez
docker_process_sql <<EOSQL
-- clientes: cliente.demo es el cliente 1 (1 cuenta). anabelen.garcia969 es el cliente 4 (3 cuentas),
-- sale del seed con la semilla 2026 y sirve para comparar. TODO: si cambia la semilla hay que cambiar el nombre
CREATE USER 'cliente.demo'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
CREATE USER 'anabelen.garcia969'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
GRANT 'rol_cliente'@'localhost' TO 'cliente.demo'@'localhost', 'anabelen.garcia969'@'localhost';

-- empleados de la sucursal 1 (Barcelona), uno por puesto. Los nombres tambien salen del seed (semilla 2026)
-- nmateos5 = cajero (empleado 5), empleado.demo = gestor (empleado 2), mledesma1 = director (empleado 1)
CREATE USER 'nmateos5'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
CREATE USER 'empleado.demo'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
CREATE USER 'mledesma1'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
GRANT 'rol_empleado'@'localhost' TO 'nmateos5'@'localhost';
GRANT 'rol_gestor'@'localhost'   TO 'empleado.demo'@'localhost';
GRANT 'rol_director'@'localhost' TO 'mledesma1'@'localhost';

-- servicios centrales: auditor.demo (empleado 49) y admin.demo (sistemas, empleado 51)
CREATE USER 'auditor.demo'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
CREATE USER 'admin.demo'@'localhost' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}'
    WITH MAX_USER_CONNECTIONS 5
    PASSWORD EXPIRE INTERVAL 90 DAY FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
GRANT 'rol_auditor'@'localhost' TO 'auditor.demo'@'localhost';
GRANT 'rol_admin'@'localhost'   TO 'admin.demo'@'localhost';

-- que el rol este activo nada mas entrar, sin tener que hacer SET ROLE
SET DEFAULT ROLE ALL TO 'cliente.demo'@'localhost', 'anabelen.garcia969'@'localhost', 'nmateos5'@'localhost',
    'empleado.demo'@'localhost', 'mledesma1'@'localhost', 'auditor.demo'@'localhost', 'admin.demo'@'localhost';
EOSQL

echo "[M2] cuenta de carga (pandabank_carga) y cuentas de prueba con su rol: cliente.demo, anabelen.garcia969, nmateos5, empleado.demo, mledesma1, auditor.demo, admin.demo"
