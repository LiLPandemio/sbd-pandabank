# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Marca de que el initdb ha llegado hasta el final (M2). TIENE que ser el ultimo fichero de db/init.
#
# Si un script de antes falla (ej: una pass del .env que no cumple la politica, ver 04_bastionado.sh)
# el entrypoint se para, PERO el restart: unless-stopped lo vuelve a levantar, ve que el datadir ya
# existe, se salta el initdb y arranca mysql con la BD a medias. Y el healthcheck daba healthy. Muy bonito.
# Ahora el healthcheck del compose mira esta marca: sin ella el contenedor se queda unhealthy y el seed
# ni arranca. Para arreglarlo: corregir el .env, docker compose down -v y volver a levantar.
# OJITO: que NO sea ejecutable (sin chmod +x), igual que los otros .sh de aqui

touch "${DATADIR:-/var/lib/mysql}/.pandabank_init_ok"
echo "[M2] initdb completo, marca .pandabank_init_ok creada"
