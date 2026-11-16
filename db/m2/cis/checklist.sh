#!/usr/bin/env bash
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Checklist CIS de M2 (CIS Oracle MySQL Community Server 8.4 Benchmark v1.0.0).
# Lo que se mira con SQL esta en checklist.sql. Aqui va lo que se mira desde FUERA de mysql:
# el puerto publicado, los permisos del datadir y conexiones de verdad (por TCP, sin TLS, con
# la contraseña mal...)
#   db/m2/cis/checklist.sh
# Es el MISMO script para el antes (etiqueta M1 levantada desde cero) y el despues (M2), por eso
# no da nada por hecho: si una cuenta o una variable no existe, sale el error y ya.
#
# OJITO: mete 5 logins fallidos a anabelen.garcia969. En M2 eso la bloquea, al final se desbloquea
# como root y vuelve a entrar. No cambia ningun dato de pandabank

set -euo pipefail
cd "$(dirname "$0")/../../.."                           #Raiz del repo
como=db/m1/como.sh

#Ejecuta algo DENTRO del contenedor de la BD (las pass salen de su entorno, no del host)
#y lo pinta como si fuera la consola: "$ comando" y debajo la salida
en_db() {
    echo "\$ $1"
    #El 2>&1 DENTRO y para todo el bloque (como en como.sh), si no los ERROR salen antes de tiempo
    docker compose exec -T db sh -c "{ $1
} 2>&1" || true                                         #Los errores TIENEN que salir, no se para
    echo
}

echo "########## SQL (checklist.sql como root) ##########"
$como root db/m2/cis/checklist.sql

echo
echo "########## 3.1 permisos del datadir ##########"
en_db 'stat -c "%A %a %U:%G %n" /var/lib/mysql'

echo "########## extra (docker): puerto de mysql publicado en el host ##########"
echo "\$ docker compose ps db --format '{{.Ports}}'"
docker compose ps db --format '{{.Ports}}'
echo

echo "########## root desde otra maquina (7.6 y punto 2 del enunciado) ##########"
#"-h db" es la IP del contenedor en la red de docker, NO 127.0.0.1. Es como llega cualquier otro
#contenedor o, con el puerto abierto, cualquier maquina. Con la contraseña buena de root
en_db 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h db -uroot -e "SELECT USER(), CURRENT_USER()"'

echo "########## 8.1 conexion por TCP sin TLS ##########"
#Hace falta una cuenta que pueda entrar por TCP. En M2 es la del seed (pandabank_carga, solo desde
#127.0.0.1). En M1 no existe y se usa la de la app, que entonces tenia host '%'
en_db 'if [ -n "${MYSQL_CARGA_PASSWORD:-}" ]; then u=pandabank_carga; p=$MYSQL_CARGA_PASSWORD; else u=$MYSQL_USER; p=$MYSQL_PASSWORD; fi
MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" --ssl-mode=DISABLED -e "SELECT CURRENT_USER(), @@require_secure_transport"
echo "--- y la misma cuenta con TLS (lo normal):"
MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" -e "SELECT CURRENT_USER(); SHOW SESSION STATUS WHERE Variable_name IN (\"Ssl_version\", \"Ssl_cipher\")"'

echo "########## bloqueo por logins fallidos (anabelen.garcia969) ##########"
echo "\$ (5 veces) MYSQL_PWD=no_es_la_buena mysql -u anabelen.garcia969 -e \"SELECT 1\""
for i in 1 2 3 4 5; do
    docker compose exec -T db sh -c 'MYSQL_PWD=no_es_la_buena mysql -u"anabelen.garcia969" -e "SELECT 1" 2>&1' || true
done
echo
echo "--- 6o intento, AHORA con la contraseña buena:"
echo "SELECT CURRENT_USER();" | $como anabelen.garcia969 || true
echo
echo "--- root la desbloquea (el host se saca de mysql.user, que en M1 es '%' y en M2 'localhost'):"
$como root <<'SQL'
SELECT CONCAT('ALTER USER ', QUOTE(user), '@', QUOTE(host), ' ACCOUNT UNLOCK') INTO @desbloquear FROM mysql.user WHERE user = 'anabelen.garcia969';
PREPARE st FROM @desbloquear;
EXECUTE st;
DEALLOCATE PREPARE st;
SQL
echo "SELECT CURRENT_USER();" | $como anabelen.garcia969
