# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |              adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Contenedor de usar y tirar que mete los datos sinteticos en la BD.
# Se construye desde la raiz del repo (context: .) para pillar el requirements.txt

FROM python:3.12-slim

WORKDIR /seed
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY db/seed/generar_datos.py .

CMD ["python", "generar_datos.py"]
