#!/usr/bin/env bash
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Lanza un .sql contra la BD del compose COMO el usuario de MySQL que le digas.
# Sale cada sentencia con su resultado (como si lo tecleases) y NO para en los
# errores (--force), que en las pruebas hay errores que TIENEN que salir.
#
#   db/m1/como.sh cliente.demo db/m1/pruebas/vistas_cliente.sql
#   db/m1/como.sh root db/checks/comprobaciones.sql
#   db/m1/como.sh app db/m1/pruebas/transacciones.sql        -> app = el MYSQL_USER del .env
#   echo "SELECT USER();" | db/m1/como.sh cliente.demo        -> sin fichero lee de la entrada
#
# La pass no se escribe en ningun lado, se coge del entorno del contenedor de la BD
# (MYSQL_ROOT_PASSWORD, MYSQL_PASSWORD o MYSQL_DEMO_PASSWORD, que salen del .env)

set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
    echo "uso: $0 <usuario|root|app> [fichero.sql]" >&2
    exit 1
fi
usuario=$1
if [ $# -eq 2 ]; then
    exec < "$2"                                        #El fichero pasa a ser la entrada, ANTES del cd por las rutas relativas
fi
cd "$(dirname "$0")/../.."                              #Raiz del repo, donde esta el docker-compose.yml

case "$usuario" in
    root) login='root';          pass='MYSQL_ROOT_PASSWORD' ;;
    app)  login='$MYSQL_USER';   pass='MYSQL_PASSWORD' ;;   #Se expande DENTRO del contenedor
    *)    login="$usuario";      pass='MYSQL_DEMO_PASSWORD' ;;
esac

#MYSQL_PWD y no -p, asi mysql no suelta el warning de "password on the command line"
#El 2>&1 va DENTRO del contenedor, si se junta fuera los ERROR salen antes que su sentencia
docker compose exec -T db sh -c "MYSQL_PWD=\"\$$pass\" mysql -u\"$login\" --default-character-set=utf8mb4 -t -vvv --force --unbuffered pandabank 2>&1" \
    | awk -f db/m1/consola.awk
