#!/usr/bin/env bash
# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Pruebas de la matriz RBAC (M2): cada rol con su cuenta de MySQL de verdad, lo que tiene que poder hacer
# y lo que tiene que fallar.
#   db/m2/pruebas/roles.sh
# Primero saca como root los privilegios de cada rol (la matriz tal cual esta en la BD) y despues lanza
# db/m2/pruebas/rol_*.sql con la cuenta de cada rol (db/m1/como.sh, la pass sale del .env del contenedor).
#
# OJITO: cambia datos. 2 transferencias de 1 euro (cliente.demo y anabelen), 2 prestamos de 6000 (gestor y
# director, con su abono), el ultimo login de cliente.demo y una fila en auditoria. Todo cuadra con
# comprobaciones.sql. El bloqueo de anabelen por el admin se deshace en el momento

set -euo pipefail
cd "$(dirname "$0")/../../.."                           #Raiz del repo
como=db/m1/como.sh

#Algo dentro del contenedor de la BD, como en la consola: "$ comando" y debajo la salida (errores incluidos)
en_db() {
    echo "\$ $1"
    docker compose exec -T db sh -c "{ $1
} 2>&1" || true
    echo
}

echo "########## la matriz en la BD (root) ##########"
$como root <<'SQL'
#Privilegios de cada rol, sin contar lo heredado (lo heredado sale como GRANT de un rol a otro)
SHOW GRANTS FOR 'rol_cliente'@'localhost';
SHOW GRANTS FOR 'rol_empleado'@'localhost';
SHOW GRANTS FOR 'rol_gestor'@'localhost';
SHOW GRANTS FOR 'rol_director'@'localhost';
SHOW GRANTS FOR 'rol_auditor'@'localhost';
SHOW GRANTS FOR 'rol_admin'@'localhost';
SHOW GRANTS FOR 'rol_app'@'localhost';
SHOW GRANTS FOR 'rol_carga'@'localhost';
#Que cuenta tiene que rol y si lo tiene activo al entrar
SELECT e.TO_USER AS cuenta, e.TO_HOST AS host, e.FROM_USER AS rol,
       IF(d.USER IS NULL, 'no', 'si') AS por_defecto
FROM mysql.role_edges e
LEFT JOIN mysql.default_roles d ON d.USER = e.TO_USER AND d.HOST = e.TO_HOST AND d.DEFAULT_ROLE_USER = e.FROM_USER
ORDER BY e.FROM_USER, e.TO_USER;
SQL

echo
echo "########## rol_cliente: cliente.demo ##########"
$como cliente.demo db/m2/pruebas/rol_cliente.sql

echo
echo "########## rol_cliente: anabelen.garcia969 (mismo fichero) ##########"
$como anabelen.garcia969 db/m2/pruebas/rol_cliente.sql

echo
echo "########## rol_empleado: nmateos5 (cajero) ##########"
$como nmateos5 db/m2/pruebas/rol_empleado.sql

echo
echo "########## rol_gestor: empleado.demo ##########"
$como empleado.demo db/m2/pruebas/rol_gestor.sql

echo
echo "########## rol_director: mledesma1 ##########"
$como mledesma1 db/m2/pruebas/rol_director.sql

echo
echo "########## rol_auditor: auditor.demo ##########"
$como auditor.demo db/m2/pruebas/rol_auditor.sql

echo
echo "########## rol_admin: admin.demo ##########"
$como admin.demo db/m2/pruebas/rol_admin.sql

echo
echo "########## rol_admin bloquea a anabelen en la app y ella deja de ver sus cuentas ##########"
echo "UPDATE v_usuarios_app SET activo = 0 WHERE usuario = 'anabelen.garcia969';" | $como admin.demo
echo "SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;" | $como anabelen.garcia969
echo "CALL sp_cliente_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Bloqueada', @r); SELECT @r;" | $como anabelen.garcia969
echo "UPDATE v_usuarios_app SET activo = 1 WHERE usuario = 'anabelen.garcia969';" | $como admin.demo
echo "SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;" | $como anabelen.garcia969

echo
echo "########## rol_app: la cuenta de la app ##########"
$como app db/m2/pruebas/rol_app.sql

echo
echo "########## rol_carga: pandabank_carga, solo por TCP desde 127.0.0.1 y con TLS ##########"
#como.sh va por el socket, asi que esta va a mano por TCP. Misma salida que como.sh (-vvv, --force y consola.awk)
#OJITO: con -e el --force no sigue despues del primer error, por eso va por la entrada
echo "\$ MYSQL_PWD=\"\$MYSQL_CARGA_PASSWORD\" mysql -h 127.0.0.1 -u pandabank_carga pandabank"
docker compose exec -T db sh -c 'MYSQL_PWD="$MYSQL_CARGA_PASSWORD" mysql -h 127.0.0.1 -upandabank_carga --default-character-set=utf8mb4 -t -vvv --force --unbuffered pandabank 2>&1' <<'SQL' \
    | awk -f db/m1/consola.awk
SELECT CURRENT_USER(), CURRENT_ROLE();
SHOW SESSION STATUS LIKE 'Ssl_version';
#lo suyo: contar (y meter y borrar, que es lo que hace el seed)
SELECT COUNT(*) AS clientes FROM clientes;
#sin UPDATE (1142) y sin DDL: ni TRUNCATE (pide DROP) ni redefinir vistas (1142)
UPDATE cuentas SET saldo = 0 WHERE id_cuentas = 1;
TRUNCATE TABLE auditoria;
CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT 1 AS nada;
#y ninguna vista de negocio (1142)
SELECT COUNT(*) FROM v_mis_cuentas;
SQL
echo
echo "--- la misma cuenta por el socket (localhost), que no es su host:"
en_db 'MYSQL_PWD="$MYSQL_CARGA_PASSWORD" mysql -upandabank_carga pandabank -e "SELECT CURRENT_USER()"'

echo "########## pandabank_definer: no puede ni entrar ##########"
#su hash no sale de ninguna contraseña, asi que da igual la que se ponga (1045). Y encima esta bloqueada
en_db 'MYSQL_PWD=da_igual_cual mysql -upandabank_definer pandabank -e "SELECT CURRENT_USER()"'
