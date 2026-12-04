# PandaBank — Proyecto SBD 2026-27

Grupo: X · Miembros: Adrià Vidosa, Marc Moreno

Banca online (caso 2 del enunciado). BD en MySQL + app en Python, y hito a hito le vamos metiendo capas de seguridad. Ahora mismo estamos en M2: bastionado de MySQL con el CIS Benchmark y control de acceso con roles (etiqueta `M2`). Lo de M1 (vistas, transacciones y aislamiento) sigue en la etiqueta `M1` y lo de M0 (esquema, datos sintéticos y modelo de amenazas) en `M0`.

Informes:
- M2: [docs/M2/SBD_GrupoX_M2.md](docs/M2/SBD_GrupoX_M2.md), con la [matriz RBAC](docs/M2/matriz_rbac.md) y las evidencias completas en [docs/M2/evidencias/](docs/M2/evidencias/) ([checklist CIS](docs/M2/evidencias/cis.md), [fallos de M1](docs/M2/evidencias/fallos_m1.md), [roles](docs/M2/evidencias/roles.md), [pruebas de M1 en M2](docs/M2/evidencias/regresion_m1.md))
- M1: [docs/M1/SBD_GrupoX_M1.md](docs/M1/SBD_GrupoX_M1.md), con las evidencias completas en [docs/M1/evidencias/](docs/M1/evidencias/) ([vistas](docs/M1/evidencias/vistas.md), [transacciones](docs/M1/evidencias/transacciones.md), [aislamiento](docs/M1/evidencias/aislamiento.md))
- M0: [docs/M0/SBD_GrupoX_M0.md](docs/M0/SBD_GrupoX_M0.md). Clasificación de datos completa: [docs/M0/clasificacion_datos.md](docs/M0/clasificacion_datos.md)

## Requisitos
- Docker y Docker Compose
- Python 3.11+ (para la app de M3). Desde M2 el seed solo se lanza con Docker, ver "Regenerar los datos"
- bash 4.2 o superior, awk y mkfifo para los scripts de pruebas de `db/m1` y `db/m2`. Probado solo en Linux (en Windows con WSL). En macOS el bash de serie es el 3.2 y `dos_sesiones.sh` no tira, hace falta uno nuevo

## Puesta en marcha
1. cp .env.example .env   # rellenar valores, en M2 hay uno nuevo: MYSQL_CARGA_PASSWORD (ver abajo la política de contraseñas)
2. docker compose up -d
3. pip install -r requirements.txt
4. python app/main.py   # M3, la app todavía no existe

El `docker compose up -d` levanta MySQL 8.4 y, cuando está healthy, arranca el contenedor `seed`, que mete los datos sintéticos y se muere. Es normal que salga como `Exited (0)`. Para ver lo que ha hecho:

```
docker compose logs seed
```

Si ya tenéis algo en el 3306, cambiad `MYSQL_PORT` en el `.env`. Desde M2 el puerto solo se publica en el `127.0.0.1` del host, desde otra máquina de la red no se llega.

### Política de contraseñas (M2)
Las cuatro contraseñas del `.env` que van a cuentas de MySQL (`MYSQL_ROOT_PASSWORD`, `MYSQL_PASSWORD`, `MYSQL_DEMO_PASSWORD` y `MYSQL_CARGA_PASSWORD`) tienen que cumplir la política de `validate_password`: 14 caracteres como mínimo, con mayúscula, minúscula, número y un símbolo (por ejemplo `_` o `.`). Además, sin comillas simples, que van entre comillas simples en los scripts. Los valores de `.env.example` NO la cumplen a propósito.

Si alguna no la cumple, el initdb se para y `docker compose up -d` acaba con `dependency failed to start: container ...-db-1 is unhealthy`. El motivo está en el log:

```
docker compose logs db | grep M2
```

Sale `[M2] WEAK_PASSWORD: <variable> no cumple la politica...`. Se corrige el `.env` y se vuelve a levantar desde cero (`docker compose down -v` y `docker compose up -d`).

### Regenerar los datos
El seed no toca nada si ya hay datos. Para borrar y generar de cero:

```
docker compose run --rm seed python generar_datos.py --force
```

Desde M2 el seed entra con su propia cuenta (`pandabank_carga`), que solo existe para `127.0.0.1`: el contenedor `seed` comparte la red del de la BD. Lanzarlo con Python desde el host ya no funciona. El `--force` ahora borra con `DELETE` y no con `TRUNCATE`, por lo que los AUTO_INCREMENT no vuelven a empezar (después de las pruebas, la siguiente transferencia ya no es la 601).

### Ojito con el volumen
Los `.sql` y `.sh` de `db/init` solo se ejecutan la primera vez, cuando el volumen de MySQL está vacío. Si tocáis el esquema (o el arranque falla a medias) hay que tirar el volumen y volver a levantar:

```
docker compose down -v
docker compose up -d
```

Si no, MySQL arranca con la BD vacía y sin decir nada (me ha costado media hora darme cuenta). Desde M2 un initdb a medias deja el contenedor `unhealthy` en vez de arrancar como si nada (ver `db/init/99_init_ok.sh`).

Si venís de M1 con el volumen ya creado pasa lo mismo: la configuración, las cuentas y los roles de M2 no se cargan hasta que se tira el volumen. Antes de levantar, añadid `MYSQL_CARGA_PASSWORD` al `.env` y revisad que las cuatro contraseñas cumplen la política.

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

El auditor tiene lo mismo en recuentos con la vista `v_control_integridad` (M2), sin tener que ser root.

## M2: bastionado y control de acceso

Lo de M2 también se carga solo en el primer arranque (volumen vacío). El orden de `db/init` importa:

| Fichero | Qué hace |
|---------|----------|
| `db/conf/pandabank.cnf` | Configuración de MySQL montada en `/etc/mysql/conf.d/`: `secure_file_priv`, TLS obligatorio por TCP, sin X Protocol, límite de conexiones, caducidad, historial y complejidad de contraseñas (CIS) |
| `db/init/02_vistas.sql` | Vistas de M1 y de M2, la cuenta `pandabank_definer` (dueña de vistas y procedimientos, bloqueada) y `fn_usuario_conectado()` |
| `db/init/03_transacciones.sql` | Procedimientos de M1 (iguales por fuera) y los de negocio de M2: `sp_cliente_transferencia` y `sp_gestor_conceder_prestamo` |
| `db/init/04_bastionado.sh` | Datadir en 750, fuera `root@'%'`, la cuenta de la app sin el ALL que le da la imagen, `validate_password` y privilegios del definer |
| `db/init/05_roles.sql` | Los roles de la matriz RBAC con sus privilegios |
| `db/init/06_usuarios.sh` | La cuenta de carga del seed, el rol de la app y las cuentas de prueba (en M1 era `04_usuarios_prueba.sh`) |
| `db/init/99_init_ok.sh` | Marca de que el initdb ha acabado, la mira el healthcheck |

Para ver que se ha cargado: `docker compose logs db | grep M2` tiene que sacar tres líneas `[M2]` (bastionado, cuentas e initdb completo) y ningún `WEAK_PASSWORD`.

### Lanzar las pruebas
Desde la raíz del repo y con un arranque desde cero. Las salidas de las evidencias de M2 son de lanzar esto tal cual y en este orden:

```
db/m2/cis/checklist.sh                                    # checklist CIS (el mismo script vale para M1)
db/m2/pruebas/roles.sh                                    # cada rol con su cuenta: lo que puede y lo que tiene que fallar
db/m2/pruebas/fallos_m1.sh                                # los fallos de la revision de M1, ya arreglados
db/m1/como.sh root db/checks/comprobaciones.sql           # tiene que seguir todo a 0
```

Ojito: `roles.sh` y `fallos_m1.sh` cambian datos (transferencias de 1 y 10 euros y dos préstamos, todos con sus movimientos, por lo que las comprobaciones siguen cuadrando). `checklist.sh` bloquea y desbloquea a `anabelen.garcia969` con 5 logins fallidos y crea y borra dos cuentas de usar y tirar.

`fallos_m1.sh` también se puede lanzar sobre M1 (`git checkout M1` y arranque desde cero) para ver los fallos. En M1 redefine `v_mis_cuentas` de verdad, después hay que tirar el volumen.

## M1: vistas, transacciones y aislamiento

Todo lo de la BD se carga solo en el primer arranque (volumen vacío), después del esquema:

| Fichero | Qué crea |
|---------|----------|
| `db/init/02_vistas.sql` | 5 vistas: `v_clientes_publico` y `v_empleados_directorio` (filtran columnas), `v_mis_cuentas`, `v_mis_movimientos` y `v_mis_clientes` (filtran filas) |
| `db/init/03_transacciones.sql` | `sp_transferencia` (READ COMMITTED) y `sp_conceder_prestamo` (SERIALIZABLE) |
| `db/init/06_usuarios.sh` | En M1 era `04_usuarios_prueba.sh`: usuarios de MySQL `cliente.demo`, `anabelen.garcia969` y `empleado.demo`. En M2 tienen host `localhost` y un rol (ver arriba) |

### Lanzar las pruebas
Desde la raíz del repo y con los datos recién generados (las pruebas cuentan con el saldo y los préstamos que salen del seed). En M2 siguen saliendo igual que en las evidencias de M1, lanzadas en este orden:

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

Ojito: las transacciones y los escenarios de aislamiento SÍ cambian datos (transferencias, reintegros y préstamos de prueba, todos con sus movimientos, por lo que las comprobaciones siguen cuadrando). Para repetirlos desde el principio lo más limpio es un arranque desde cero (`docker compose down -v` y `docker compose up -d`). Con el `--force` de arriba también se vuelve a los datos del seed, pero con otros ids.

- `db/m1/como.sh <usuario> [fichero.sql]` lanza un `.sql` (o lo que le llegue por la entrada) como ese usuario de MySQL. `root` y `app` (el `MYSQL_USER`) son especiales, para el resto usa `MYSQL_DEMO_PASSWORD`. No para en los errores, que en las pruebas hay errores que tienen que salir.
- `db/m1/dos_sesiones.sh <escenario.sql>` abre dos conexiones a la vez (A y B) y les va mandando los pasos del escenario en orden, con 2 segundos entre paso y paso (`PAUSA=4 db/m1/dos_sesiones.sh ...` para ir más lento). Cada línea sale con la hora y la sesión. Hay una tercera conexión (R) que solo mira quién espera a quién. Desde M2 las tres van como root: los escenarios hacen UPDATE e INSERT a pelo sobre las tablas y la cuenta de la app ya no puede.
- Los escenarios también se pueden hacer a mano: dos terminales con `db/m1/como.sh root` y copiar cada paso (`#[A]`, `#[B]`) en la suya.

## Usuarios de prueba
| Rol | Usuario | Dónde está la contraseña |
|-----|---------|---------------------------|
| Administrador (app) | `admin.demo` | `.env`, variable `DEMO_PASSWORD` |
| Empleado, gestor (app) | `empleado.demo` | `.env`, variable `DEMO_PASSWORD` |
| Auditor (app) | `auditor.demo` | `.env`, variable `DEMO_PASSWORD` |
| Cliente (app) | `cliente.demo` | `.env`, variable `DEMO_PASSWORD` |
| root de MySQL (solo por socket, dentro del contenedor) | `root` | `.env`, variable `MYSQL_ROOT_PASSWORD` |
| Cuenta de MySQL de la app (M3), con `rol_app` | el de `MYSQL_USER` | `.env`, variable `MYSQL_PASSWORD` |
| Cuenta de MySQL del seed, con `rol_carga` (solo desde `127.0.0.1`) | `pandabank_carga` | `.env`, variable `MYSQL_CARGA_PASSWORD` |
| Cliente (MySQL), `rol_cliente` | `cliente.demo` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Cliente (MySQL), `rol_cliente` | `anabelen.garcia969` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Empleado de ventanilla (MySQL), `rol_empleado` | `nmateos5` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Empleado gestor (MySQL), `rol_gestor` | `empleado.demo` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Empleado director (MySQL), `rol_director` | `mledesma1` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Auditor (MySQL), `rol_auditor` | `auditor.demo` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Administrador de la app (MySQL), `rol_admin` | `admin.demo` | `.env`, variable `MYSQL_DEMO_PASSWORD` |
| Dueño de vistas y procedimientos | `pandabank_definer` | Ninguna, cuenta bloqueada y sin contraseña válida |

Los usuarios de la app viven en la tabla `usuarios` con la contraseña hasheada. Hasta M3 no hay app donde hacer login con ellos. El resto de usuarios generados tienen contraseñas aleatorias que no se guardan en ningún sitio.

Las cuentas de MySQL de prueba se llaman igual que su usuario de la app, que es como las vistas de filas saben quién eres. Todas tienen host `localhost` (solo por socket, desde dentro del contenedor, que es lo que hace `como.sh`), caducan a los 90 días y se bloquean un día al quinto login fallido. `anabelen.garcia969`, `nmateos5` y `mledesma1` salen del seed con la semilla 2026: si cambia la semilla hay que cambiar los nombres en `06_usuarios.sh`. Qué puede hacer cada rol está en la [matriz RBAC](docs/M2/matriz_rbac.md).

## Estructura
- db/       esquema, datos, vistas, roles
  - init/     esquema, vistas, procedimientos, bastionado, roles y cuentas (se carga solo al crear el volumen)
  - conf/     configuración de MySQL (M2), la monta el compose
  - seed/     generador de datos sintéticos con Faker y su Dockerfile
  - checks/   consultas de comprobación y de clasificación de datos
  - m1/       scripts para lanzar las pruebas de M1 (`como.sh`, `dos_sesiones.sh`)
    - pruebas/      pruebas de las vistas y de las transacciones
    - aislamiento/  escenarios de dos sesiones
  - m2/       pruebas de M2
    - cis/          checklist CIS
    - pruebas/      pruebas de los roles y de los fallos de M1
- app/      aplicación Python (M3)
- backup/   scripts de backup y restauración (M4)
- docs/     informes de hito e informe final
  - M0/       informe M0, diagrama E-R y clasificación de datos
  - M1/       informe M1 y evidencias
  - M2/       informe M2, matriz RBAC y evidencias
