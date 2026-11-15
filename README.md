# PandaBank — Proyecto SBD 2026-27

Grupo: X · Miembros: Adrià Vidosa, Marc Moreno

Banca online (caso 2 del enunciado). BD en MySQL + app en Python, y hito a hito le vamos metiendo capas de seguridad. Ahora mismo estamos en M1: vistas de seguridad, transacciones y niveles de aislamiento (etiqueta `M1`). Lo de M0 (esquema, datos sintéticos y modelo de amenazas) sigue en la etiqueta `M0`.

Informes:
- M1: [docs/M1/SBD_GrupoX_M1.md](docs/M1/SBD_GrupoX_M1.md), con las evidencias completas en [docs/M1/evidencias/](docs/M1/evidencias/) ([vistas](docs/M1/evidencias/vistas.md), [transacciones](docs/M1/evidencias/transacciones.md), [aislamiento](docs/M1/evidencias/aislamiento.md))
- M0: [docs/M0/SBD_GrupoX_M0.md](docs/M0/SBD_GrupoX_M0.md). Clasificación de datos completa: [docs/M0/clasificacion_datos.md](docs/M0/clasificacion_datos.md)

## Requisitos
- Docker y Docker Compose
- Python 3.11+ (solo para lanzar el seed a mano, con Docker no hace falta)
- bash 4.2 o superior, awk y mkfifo para los scripts de pruebas de `db/m1`. Probado solo en Linux (en Windows con WSL). En macOS el bash de serie es el 3.2 y `dos_sesiones.sh` no tira, hace falta uno nuevo

## Puesta en marcha
1. cp .env.example .env   # rellenar valores, en M1 hay uno nuevo: MYSQL_DEMO_PASSWORD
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

Si venís de M0 con el volumen ya creado pasa lo mismo: las vistas, los procedimientos y los usuarios de prueba de M1 están en `db/init` y no se cargan hasta que se tira el volumen. Antes de levantar, añadid `MYSQL_DEMO_PASSWORD` al `.env` (sin comillas simples dentro), que si falta el compose ni arranca.

### Comprobar que los datos cuadran

```
docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/comprobaciones.sql
docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/clasificacion.sql
```

El `--default-character-set=utf8mb4` hace falta: la columna `usuarios.contraseña` lleva ñ y el cliente de mysql del contenedor arranca en latin1, por lo que sin el flag cualquier query que la nombre da error de sintaxis.

Desde M1 es más cómodo con `db/m1/como.sh`, que ya lleva el flag y saca la salida como en la consola (ver abajo):

```
db/m1/como.sh root db/checks/comprobaciones.sql
```

## M1: vistas, transacciones y aislamiento

Todo lo de la BD se carga solo en el primer arranque (volumen vacío), después del esquema:

| Fichero | Qué crea |
|---------|----------|
| `db/init/02_vistas.sql` | 5 vistas: `v_clientes_publico` y `v_empleados_directorio` (filtran columnas), `v_mis_cuentas`, `v_mis_movimientos` y `v_mis_clientes` (filtran filas) |
| `db/init/03_transacciones.sql` | `sp_transferencia` (READ COMMITTED) y `sp_conceder_prestamo` (SERIALIZABLE) |
| `db/init/04_usuarios_prueba.sh` | usuarios de MySQL `cliente.demo`, `anabelen.garcia969` y `empleado.demo`, con SELECT solo sobre sus vistas |

Para ver que se ha cargado: `docker compose logs db | grep initdb.d` tiene que listar los 4 ficheros y la línea `[M1] usuarios de prueba creados`.

### Lanzar las pruebas
Desde la raíz del repo y con los datos recién generados (las pruebas cuentan con el saldo y los préstamos que salen del seed). Las salidas de las evidencias son de lanzar esto tal cual, en este orden:

```
db/m1/pruebas/vistas.sh                                    # vistas, cada prueba con su usuario de MySQL
db/m1/como.sh root db/m1/pruebas/transacciones.sql         # 16 fallos provocados + 3 casos buenos
db/m1/como.sh root db/checks/comprobaciones.sql            # tiene que seguir todo a 0
db/m1/dos_sesiones.sh db/m1/aislamiento/01_lectura_sucia.sql
db/m1/dos_sesiones.sh db/m1/aislamiento/02_lectura_no_repetible.sql
db/m1/dos_sesiones.sh db/m1/aislamiento/03_lectura_fantasma.sql
db/m1/dos_sesiones.sh db/m1/aislamiento/04_nivel_transferencia.sql
db/m1/dos_sesiones.sh db/m1/aislamiento/05_nivel_prestamo.sql
db/m1/como.sh root db/checks/comprobaciones.sql            # y al final otra vez
```

Ojito: las transacciones y los escenarios de aislamiento SÍ cambian datos (transferencias, reintegros y préstamos de prueba, todos con sus movimientos, por lo que las comprobaciones siguen cuadrando). Para repetirlos desde el principio hay que volver a los datos del seed con el `--force` de arriba.

- `db/m1/como.sh <usuario> [fichero.sql]` lanza un `.sql` (o lo que le llegue por la entrada) como ese usuario de MySQL. `root` y `app` (el `MYSQL_USER`) son especiales, para el resto usa `MYSQL_DEMO_PASSWORD`. No para en los errores, que en las pruebas hay errores que tienen que salir.
- `db/m1/dos_sesiones.sh <escenario.sql>` abre dos conexiones a la vez (A y B, con el usuario de la app) y les va mandando los pasos del escenario en orden, con 2 segundos entre paso y paso (`PAUSA=4 db/m1/dos_sesiones.sh ...` para ir más lento). Cada línea sale con la hora y la sesión. Hay una tercera conexión de root (R) que solo mira quién espera a quién.
- Los escenarios también se pueden hacer a mano: dos terminales con `db/m1/como.sh app` y copiar cada paso (`#[A]`, `#[B]`) en la suya.

## Usuarios de prueba
| Rol | Usuario | Dónde está la contraseña |
|-----|---------|---------------------------|
| Administrador (app) | `admin.demo` | `.env`, variable `DEMO_PASSWORD` |
| Empleado, gestor (app) | `empleado.demo` | `.env`, variable `DEMO_PASSWORD` |
| Auditor (app) | `auditor.demo` | `.env`, variable `DEMO_PASSWORD` |
| Cliente (app) | `cliente.demo` | `.env`, variable `DEMO_PASSWORD` |
| root de MySQL | `root` | `.env`, variable `MYSQL_ROOT_PASSWORD` |
| Usuario de MySQL que usa el seed (y la app en M3) | el de `MYSQL_USER` | `.env`, variable `MYSQL_PASSWORD` |
| Cliente (MySQL, pruebas de M1) | `cliente.demo` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Cliente (MySQL, pruebas de M1) | `anabelen.garcia969` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Empleado, gestor (MySQL, pruebas de M1) | `empleado.demo` | `.env`, variable `MYSQL_DEMO_PASSWORD` |

Los usuarios de la app viven en la tabla `usuarios` con la contraseña hasheada. Hasta M3 no hay app donde hacer login con ellos. El resto de usuarios generados tienen contraseñas aleatorias que no se guardan en ningún sitio.

Los usuarios de MySQL de M1 se llaman igual que su usuario de la app, que es como las vistas de filas saben quién eres. `anabelen.garcia969` es el usuario de la app del cliente 4 que sale del seed (semilla 2026), sirve para comparar con `cliente.demo`. No son los roles de verdad, eso es M2.

## Estructura
- db/       esquema, datos, vistas, roles
  - init/     esquema, vistas, procedimientos y usuarios de prueba (se carga solo al crear el volumen)
  - seed/     generador de datos sintéticos con Faker y su Dockerfile
  - checks/   consultas de comprobación y de clasificación de datos
  - m1/       scripts para lanzar las pruebas de M1 (`como.sh`, `dos_sesiones.sh`)
    - pruebas/      pruebas de las vistas y de las transacciones
    - aislamiento/  escenarios de dos sesiones
- app/      aplicación Python (M3)
- backup/   scripts de backup y restauración (M4)
- docs/     informes de hito e informe final
  - M0/       informe M0, diagrama E-R y clasificación de datos
  - M1/       informe M1 y evidencias
