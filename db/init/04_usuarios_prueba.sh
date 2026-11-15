# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty), Marc Moreno (LiLPandemio)             |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Usuarios de MySQL de prueba para M1, para probar las vistas con usuarios de verdad.
# OJITO: esto NO es la matriz RBAC, eso es M2. Aqui va lo MINIMO: GRANT directo
# de SELECT sobre las vistas que toca a cada uno y nada mas (ni tablas ni procedimientos).
#
# Es un .sh y no un .sql porque la pass sale del .env (MYSQL_DEMO_PASSWORD) y en el
# repo no va ninguna pass. El entrypoint de mysql lo ejecuta con source durante el
# initdb, por eso se puede usar docker_process_sql (root por socket, BD = MYSQL_DATABASE).
# OJITO: que NO sea ejecutable (sin chmod +x). Si lo es, el entrypoint lo EJECUTA en vez de hacerle
# source y docker_process_sql no existe (ver docker-entrypoint.sh, el case de los *.sh)
#
# El nombre del usuario de MySQL TIENE que ser el de usuarios.usuario, si no las vistas
# de filas no saben quien eres (ver 02_vistas.sql)

if [ -z "${MYSQL_DEMO_PASSWORD:-}" ]; then
    echo "[M1] NO_DEMO_PASSWORD: falta MYSQL_DEMO_PASSWORD en el .env"
    return 1                                            #Con el set -e del entrypoint el initdb se para aqui
fi

#OJITO: la pass va entre comillas simples, que no lleve ninguna comilla simple dentro
docker_process_sql <<EOSQL
-- cliente.demo es el cliente 1, tiene 1 cuenta
CREATE USER 'cliente.demo'@'%' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}';
GRANT SELECT ON v_mis_cuentas     TO 'cliente.demo'@'%';
GRANT SELECT ON v_mis_movimientos TO 'cliente.demo'@'%';

-- segundo cliente para comparar con cliente.demo. Es el usuario de la app del cliente 4 (3 cuentas),
-- sale del seed con la semilla 2026. TODO: si cambia la semilla hay que cambiar el nombre
CREATE USER 'anabelen.garcia969'@'%' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}';
GRANT SELECT ON v_mis_cuentas     TO 'anabelen.garcia969'@'%';
GRANT SELECT ON v_mis_movimientos TO 'anabelen.garcia969'@'%';

-- empleado.demo es gestor (empleado 2, sucursal de Barcelona)
CREATE USER 'empleado.demo'@'%' IDENTIFIED BY '${MYSQL_DEMO_PASSWORD}';
GRANT SELECT ON v_mis_clientes         TO 'empleado.demo'@'%';
GRANT SELECT ON v_clientes_publico     TO 'empleado.demo'@'%';
GRANT SELECT ON v_empleados_directorio TO 'empleado.demo'@'%';
EOSQL

echo "[M1] usuarios de prueba creados: cliente.demo, anabelen.garcia969, empleado.demo"
