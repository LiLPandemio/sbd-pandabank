# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Filtro para la salida de "mysql -vvv" en modo batch. mysql saca cada sentencia
# entre dos lineas de guiones, esto la pone como en la consola de toda la vida:
#   mysql> SELECT ...
#       -> FROM ...;
# El resto (tablas, Query OK, ERROR...) pasa tal cual. Lo usan como.sh y dos_sesiones.sh
#
# OJITO: mysql manda los comentarios "#..." del .sql como si fueran una sentencia vacia
# (y contesta "Query OK, 0 rows affected"). Aqui se pintan como comentario y fuera el Query OK

function out(s) { print s; ult = s; fflush() }

/^--------------$/ {
    if (!dentro) { dentro = 1; n = 0; next }            #Empieza una sentencia
    dentro = 0                                          #Acaba: se pinta con el prompt
    comentario = 1
    for (i = 1; i <= n; i++)
        if (buf[i] !~ /^[ \t]*#/) comentario = 0
    if (comentario) {
        if (ult != "" && ult !~ /^[ \t]*#/) out("")     #Una linea en blanco antes del bloque de comentarios
        for (i = 1; i <= n; i++) out(buf[i])
    } else {
        for (i = 1; i <= n; i++)
            out((i == 1 ? "mysql> " : "    -> ") buf[i] (i == n ? ";" : ""))
    }
    saltar = 1                                          #mysql mete una linea en blanco detras
    next
}
dentro                       { buf[++n] = $0; next }
saltar && /^$/               { saltar = 0; next }
comentario && /^Query OK, 0 rows affected/ { comentario = 0; saltar = 1; next }
/^Bye$/                      { next }
{ saltar = 0; comentario = 0; out($0) }
