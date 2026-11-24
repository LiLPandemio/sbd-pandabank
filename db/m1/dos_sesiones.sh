#!/usr/bin/env bash
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Lanza un escenario con DOS sesiones de mysql de verdad abiertas a la vez (dos conexiones
# distintas, A y B) y les va mandando los pasos en el orden del fichero, con una pausa entre
# paso y paso. Es lo mismo que tener dos terminales abiertas e ir copiando, pero repetible.
#
#   db/m1/dos_sesiones.sh db/m1/aislamiento/01_lectura_sucia.sql
#   PAUSA=4 db/m1/dos_sesiones.sh ...                    -> mas tiempo entre pasos (por defecto 2 s)
#
# El escenario es un .sql partido en pasos con una linea "#[A] lo que hace" o "#[B] lo que hace".
# Lo de debajo de cada marca se manda a esa sesion. Sale todo junto, con la hora y la sesion:
#   17:20:01 A | mysql> SELECT ...
# A y B entraban con el usuario de la app (MYSQL_USER). M2: ahora entran como ROOT. Los escenarios hacen
# operaciones a pelo (UPDATE de saldos, INSERT de movimientos, DELETE de prestamos) y desde M2 eso solo lo
# puede hacer root, la app tampoco (rol_app). Son pruebas del motor (bloqueos y aislamiento), no de permisos.
# Hay una tercera sesion "R" (root) que SOLO mira (information_schema.innodb_trx) quien espera a quien.
#
# Si un paso se queda esperando un bloqueo no pasa nada: el script sigue con el siguiente paso
# y el resultado del que esperaba sale mas tarde, con su hora y lo que ha tardado.
# Para hacerlo a mano: dos terminales con "db/m1/como.sh root" y copiar cada paso en la suya.

set -euo pipefail

if [ $# -ne 1 ]; then
    echo "uso: $0 <escenario.sql>" >&2
    exit 1
fi
escenario=$(realpath "$1")                              #Ruta absoluta ANTES del cd
PAUSA=${PAUSA:-2}
cd "$(dirname "$0")/../.."                              #Raiz del repo

tmp=$(mktemp -d "${TMPDIR:-/tmp}/dos_sesiones.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkfifo "$tmp/A" "$tmp/B" "$tmp/R"

#Hora con el printf de bash y no con date: date abre un proceso por linea y la sesion con mas salida
#se quedaba atras, por lo que lineas del mismo segundo salian descolocadas entre A y B
ahora() { printf '%(%T)T' -1; }

sesion() {
    #Una conexion de mysql que lee de su fifo. --force para que un ERROR (deadlock, timeout...)
    #no cierre la sesion, que en una consola de verdad tampoco se cierra.
    #stdbuf -oL: sin el, mysql en batch suelta la sentencia cuando ACABA y una que se queda esperando
    #un bloqueo salia con la hora del final, como si se hubiera mandado tarde
    local s=$1 user pass
    #if [ "$s" = R ]; then user='root'; pass='MYSQL_ROOT_PASSWORD'; else user='$MYSQL_USER'; pass='MYSQL_PASSWORD'; fi
    user='root'; pass='MYSQL_ROOT_PASSWORD'                #M2: las tres como root, ver arriba
    docker compose exec -T db sh -c "MYSQL_PWD=\"\$$pass\" stdbuf -oL mysql -u\"$user\" --default-character-set=utf8mb4 -t -vvv --force --unbuffered pandabank 2>&1" \
        < "$tmp/$s" | awk -f db/m1/consola.awk | while IFS= read -r l; do printf '%(%T)T %s |%s\n' -1 "$s" "${l:+ $l}"; done
}

sesion A &
sesion B &
sesion R &
exec 3>"$tmp/A" 4>"$tmp/B" 5>"$tmp/R"                   #Abrir para escribir desbloquea a los mysql

paso=""
s=""
mandar() {
    [ -z "$s" ] && return 0
    case "$s" in
        A) printf '%s' "$paso" >&3 ;;
        B) printf '%s' "$paso" >&4 ;;
        R) printf '%s' "$paso" >&5 ;;
    esac
    sleep "$PAUSA"
}

while IFS= read -r linea || [ -n "$linea" ]; do
    if [[ $linea =~ ^#\[([ABR])\][[:space:]]*(.*)$ ]]; then
        mandar
        s=${BASH_REMATCH[1]}
        paso=""
        echo
        echo "$(ahora) $s | ---- ${BASH_REMATCH[2]}"
    elif [[ -n "$s" && ! $linea =~ ^[[:space:]]*# ]]; then
        paso+="$linea"$'\n'                             #Los comentarios normales no se mandan
    fi
done < "$escenario"
mandar

exec 3>&- 4>&- 5>&-                                     #EOF a las tres sesiones, mysql sale solo
wait
