# PandaBank — Proyecto SBD 2026-27

Grupo: X · Miembros: Adrià Vidosa, Marc Moreno

Banca online (caso 2 del enunciado). BD en MySQL + app en Python, y hito a hito le vamos metiendo capas de seguridad. Ahora mismo estamos en M0: esquema, datos sintéticos y modelo de amenazas (etiqueta `M0`).

Informe del hito: [docs/M0/SBD_GrupoX_M0.md](docs/M0/SBD_GrupoX_M0.md). Clasificación de datos completa: [docs/M0/clasificacion_datos.md](docs/M0/clasificacion_datos.md).

## Requisitos
- Docker y Docker Compose
- Python 3.11+ (solo para lanzar el seed a mano, con Docker no hace falta)

## Puesta en marcha
1. cp .env.example .env   # rellenar valores
2. docker compose up -d
3. pip install -r requirements.txt
4. python app/main.py   # M3, la app todavía no existe

El `docker compose up -d` levanta MySQL 8.4 y, cuando está healthy, arranca el contenedor `seed`, que mete los datos sintéticos y se muere. Es normal que salga como `Exited (0)`. Para ver lo que ha hecho:

```
docker compose logs seed
```

Si ya tenéis algo en el 3306, cambiad `MYSQL_PORT` en el `.env`.

### Regenerar los datos
El seed no toca nada si ya hay datos. Para borrar y generar de cero:

```
docker compose run --rm seed python generar_datos.py --force
```

### Ojito con el volumen
Los `.sql` de `db/init` solo se ejecutan la primera vez, cuando el volumen de MySQL está vacío. Si tocáis el esquema (o el arranque falla a medias) hay que tirar el volumen y volver a levantar:

```
docker compose down -v
docker compose up -d
```

Si no, MySQL arranca con la BD vacía y sin decir nada (me ha costado media hora darme cuenta).

### Comprobar que los datos cuadran

```
docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/comprobaciones.sql
docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/clasificacion.sql
```

El `--default-character-set=utf8mb4` hace falta: la columna `usuarios.contraseña` lleva ñ y el cliente de mysql del contenedor arranca en latin1, por lo que sin el flag cualquier query que la nombre da error de sintaxis.

## Usuarios de prueba
| Rol | Usuario | Dónde está la contraseña |
|-----|---------|---------------------------|
| Administrador (app) | `admin.demo` | `.env`, variable `DEMO_PASSWORD` |
| Empleado, gestor (app) | `empleado.demo` | `.env`, variable `DEMO_PASSWORD` |
| Auditor (app) | `auditor.demo` | `.env`, variable `DEMO_PASSWORD` |
| Cliente (app) | `cliente.demo` | `.env`, variable `DEMO_PASSWORD` |
| root de MySQL | `root` | `.env`, variable `MYSQL_ROOT_PASSWORD` |
| Usuario de MySQL que usa el seed (y la app en M3) | el de `MYSQL_USER` | `.env`, variable `MYSQL_PASSWORD` |

Los usuarios de la app viven en la tabla `usuarios` con la contraseña hasheada. Hasta M3 no hay app donde hacer login con ellos. El resto de usuarios generados tienen contraseñas aleatorias que no se guardan en ningún sitio.

## Estructura
- db/       esquema, datos, vistas, roles
  - init/     esquema SQL (se carga solo al crear el volumen)
  - seed/     generador de datos sintéticos con Faker y su Dockerfile
  - checks/   consultas de comprobación y de clasificación de datos
- app/      aplicación Python (M3)
- backup/   scripts de backup y restauración (M4)
- docs/     informes de hito e informe final
