# Informe M0 — Arranque y modelo de amenazas

PandaBank (banca online) · Grupo X · Adrià Vidosa, Marc Moreno · repositorio "sbd-pandabank", etiqueta M0

## 1. Resumen

Se monta la base de datos de PandaBank, un banco online ficticio. El esquema tiene 10 tablas relacionadas y se levanta con Docker Compose (MySQL 8.4 + un contenedor que carga los datos sintéticos).

Los datos se generan con Faker y una semilla fija, por lo que siempre salen los mismos. Son coherentes entre sí: el saldo de cada cuenta sale de sus movimientos y se comprueba con consultas.

Todas las columnas están clasificadas en cuatro niveles dentro de la propia BD. El modelo de amenazas tiene 16 amenazas priorizadas por probabilidad e impacto.

## 2. Reparto de trabajo

(pendiente, se rellena al final con los commits)

## 3. Desarrollo

### 3.1 Grupo y caso de negocio

El grupo somos Adrià Vidosa y Marc Moreno. Se elige el caso 2, banca online, con el nombre PandaBank.

Se trata de un banco con 8 sucursales que acaba de pasar toda su gestión a un sistema nuevo. Los clientes operan desde la app (consultas y transferencias) y los empleados de sucursal llevan a los clientes que tienen asignados.

Se elige este caso porque casi todos los datos son estructurados y con reglas claras (IBAN, saldos, movimientos, tarjetas). Hay poco texto libre que venga del usuario, por lo que la coherencia de los datos se puede comprobar con consultas y cualquier error del generador se ve enseguida.

### 3.2 Modelo E-R y esquema

![Diagrama E-R de PandaBank](er_pandabank.png)

El diagrama está en "docs/M0/er_pandabank.mmd" (Mermaid) y el esquema en "db/init/01_schema.sql". Las tablas son:

- "sucursales" y "empleados": la estructura del banco. Los empleados de servicios centrales (auditoría y sistemas) no tienen sucursal.
- "clientes": datos personales y gestor asignado.
- "usuarios": login de la app, tanto de clientes como de empleados. El rol es "admin", "empleado", "auditor" o "cliente".
- "cuentas", "tarjetas", "movimientos", "transferencias" y "prestamos": la parte financiera.
- "auditoria": log de acciones de la app.

Las tablas van en plural y la clave primaria es "id_" + nombre de la tabla. Las FK se llaman igual que la PK a la que apuntan, por lo que se ve a simple vista qué une con qué.

Cada movimiento guarda el importe con signo (negativo es cargo) y el saldo que deja en la cuenta. El saldo de "cuentas" es redundante con los movimientos, pero se deja para no sumar miles de filas en cada consulta. Para que no se descuadre se comprueba con "db/checks/comprobaciones.sql".

Restricciones que se añaden en el propio esquema:

- CHECK de saldo >= 0 en "cuentas" y "movimientos" (no hay descubiertos).
- CHECK de importe > 0 en "transferencias".
- En "usuarios", un CHECK obliga a que un usuario sea o cliente o empleado, nunca las dos cosas ni ninguna, y UNIQUE para que cada persona tenga un solo usuario.
- Ninguna FK tiene ON DELETE CASCADE. En un banco no se borra nada en cadena.
- El CVV de las tarjetas no se guarda.

```sql
CONSTRAINT chk_usuarios_tipo CHECK (
    (rol = 'cliente'  AND id_clientes IS NOT NULL AND id_empleados IS NULL) OR
    (rol <> 'cliente' AND id_empleados IS NOT NULL AND id_clientes IS NULL))
```

### 3.3 Entorno Docker y datos sintéticos

El "docker-compose.yml" tiene dos servicios:

- "db": MySQL 8.4 con utf8mb4, volumen "db_data" y healthcheck. Carga "db/init/01_schema.sql" la primera vez que se crea el volumen.
- "seed": imagen python:3.12-slim con Faker y mysql-connector-python. Espera a que "db" esté healthy, lanza "db/seed/generar_datos.py" y termina.

Todas las credenciales salen del ".env", que no se sube al repositorio. En el repo solo hay un ".env.example". El seed conecta con el usuario de la app, nunca con root.

El generador usa Faker en español y semilla fija (2026). Para que los datos tengan sentido se hace lo siguiente:

- Las cuentas abiertas antes del 01/10/2025 entran con un "Saldo migrado sistema anterior" (es la fecha en la que el banco pasa al sistema nuevo). Desde ahí se generan nóminas mensuales, recibos, pagos con tarjeta, reintegros y transferencias.
- Todos los movimientos se aplican en orden de fecha y en céntimos. Si un cargo deja la cuenta en negativo no se hace, y si es una transferencia queda como "rechazada".
- Las transferencias a otra cuenta de PandaBank generan también el movimiento de entrada en la cuenta destino.
- Los IBAN son válidos: código de entidad inventado (9026), oficina de la sucursal, dígitos de control del CCC y control mod 97. Los números de tarjeta llevan un BIN inventado y dígito Luhn.
- Los pagos con tarjeta solo se hacen con tarjetas de esa cuenta, no bloqueadas y sin caducar.
- El estado de los préstamos depende de las fechas (no hay préstamos amortizados que empezaron hace dos meses).
- El log de auditoría tiene las sesiones del último mes y un intento de fuerza bruta desde una IP externa.

Si ya hay datos el seed no hace nada ("ALREADY_SEEDED"). Con "--force" borra y regenera.

### 3.4 Clasificación de datos

Cada columna lleva en su COMMENT el nivel de sensibilidad y la categoría del dato, por ejemplo "RESTRINGIDO (personal)". La tabla lleva el nivel más alto que tiene dentro. Así la clasificación vive en la BD y se saca con una consulta a information_schema ("db/checks/clasificacion.sql").

Niveles:

- PUBLICO: se puede publicar (datos de sucursales).
- INTERNO: uso dentro del banco (identificadores, estados, tipos).
- CONFIDENCIAL: datos personales y financieros de clientes y empleados.
- RESTRINGIDO: permite suplantar o defraudar directamente.

Las categorías son personal, financiero, laboral, credenciales y actividad, por lo que se cubren de sobra las 3 categorías de datos sensibles que pide el enunciado.

Resultado de la consulta: 87 columnas, 5 públicas, 44 internas, 34 confidenciales y 5 restringidas. Ninguna queda sin clasificar.

Lo restringido es "clientes.dni", "empleados.dni", "tarjetas.numero", "tarjetas.caducidad" y "usuarios.contraseña". El DNI va aquí y no en confidencial porque con el nombre y la fecha de nacimiento basta para suplantar al cliente en muchos trámites. El PAN con la caducidad permite pagar en webs que no piden CVV.

Por tabla quedan como RESTRINGIDO "clientes", "empleados", "tarjetas" y "usuarios", como CONFIDENCIAL "auditoria", "cuentas", "movimientos", "prestamos" y "transferencias", y como PUBLICO "sucursales".

El listado completo por columna está en "docs/M0/clasificacion_datos.md".

### 3.5 Modelo de amenazas

Activos:

- A1 Datos personales de clientes ("clientes"): DNI, nombre, dirección, teléfono, correo y fecha de nacimiento.
- A2 Cuentas y saldos ("cuentas", "movimientos"): IBAN, saldo e histórico de movimientos.
- A3 Tarjetas ("tarjetas"): número completo (PAN) y caducidad.
- A4 Transferencias ("transferencias"): IBAN de destino y beneficiario, también de otros bancos.
- A5 Préstamos ("prestamos"): importe, interés y estado.
- A6 Credenciales de la app ("usuarios"): usuario, hash de la contraseña y rol.
- A7 Registro de auditoría ("auditoria").
- A8 Datos de empleados ("empleados"): DNI y salario.
- A9 Infraestructura: contenedor de MySQL, volumen "db_data" y puerto publicado en el host.
- A10 Secretos: fichero ".env".

Escala. Probabilidad (P): 1 hace falta acceso previo o que fallen varias cosas a la vez, 2 es posible con lo que hay montado hoy, 3 hay una vía directa o es de lo primero que se prueba contra un banco. Impacto (I): 1 molestia sin datos sensibles, 2 datos confidenciales de pocos clientes o un descuadre puntual, 3 fuga masiva, pérdida de dinero o el banco parado. Riesgo = P x I (6-9 alto, 3-4 medio, 1-2 bajo).

| ID | Activo | Amenaza | CIA | P | I | Riesgo | Se trata en |
|----|--------|---------|-----|---|---|--------|-------------|
| T01 | A1, A2 | Inyección SQL en el login o en las búsquedas de la app para volcar clientes, IBAN y saldos | C | 3 | 3 | 9 | M3 |
| T02 | A2, A9 | El usuario de MySQL de la app tiene ALL PRIVILEGES sobre "pandabank", por lo que una inyección puede cambiar saldos o hacer DROP | I | 2 | 3 | 6 | M2 |
| T03 | A9, A10 | Existe "root"@"%" y el puerto de MySQL se publica en 0.0.0.0 del host. Cualquiera de la red puede probar contraseñas contra root | C, I, A | 2 | 3 | 6 | M2 |
| T04 | A1, A2 | Un gestor consulta cuentas y movimientos de clientes que no tiene asignados | C | 3 | 2 | 6 | M1, M2 |
| T05 | A2, A4 | Transferencia a medias, se hace el cargo en origen y falla el abono en destino | I | 2 | 3 | 6 | M1 |
| T06 | A2 | Dos operaciones a la vez sobre la misma cuenta (lectura sucia o no repetible) dejan el saldo mal o permiten gastar dos veces | I | 2 | 3 | 6 | M1 |
| T07 | A1, A3 | PAN, caducidad y DNI en claro. Quien tenga SELECT o acceso al volumen los lee directamente | C | 2 | 3 | 6 | M3 |
| T08 | A6 | Fuerza bruta contra el login. En "auditoria" ya figuran 25 intentos desde una misma IP en un minuto | C, A | 3 | 2 | 6 | M3 |
| T09 | A9 | Se pierde el volumen "db_data" (un "down -v" de más o un fallo de disco) y no hay copias | A | 2 | 3 | 6 | M4 |
| T10 | A2 | UPDATE directo sobre "cuentas.saldo" sin su movimiento, la cuenta descuadra | I | 2 | 2 | 4 | M1, M2 |
| T11 | A6 | Contraseñas en SHA-256 sin salt. Misma contraseña da el mismo hash (los 4 usuarios demo comparten hash) | C | 1 | 3 | 3 | M3 |
| T12 | A7 | Alguien con privilegios borra o modifica filas de "auditoria" para tapar lo que ha hecho | I | 1 | 3 | 3 | M2 |
| T13 | A2, A9 | Borrado malicioso de tablas ("DROP TABLE movimientos") o ransomware en el host | I, A | 1 | 3 | 3 | M2, M4 |
| T14 | A10 | El ".env" acaba subido al repositorio por error | C | 1 | 3 | 3 | M0 |
| T15 | A1 | La app enseña errores de MySQL con la query dentro | C | 2 | 1 | 2 | M3 |
| T16 | A1 | Datos de prueba que coinciden con personas reales | C | 1 | 1 | 1 | M0 |

Por dimensión:

- Confidencialidad: T01, T03, T04, T07, T08, T11, T14, T15, T16
- Integridad: T02, T03, T05, T06, T10, T12, T13
- Disponibilidad: T03, T08, T09, T13

La mayor parte del riesgo alto está en confidencialidad e integridad, por lo que M1, M2 y M3 son los hitos que más lo bajan. Disponibilidad depende casi todo de M4.

Lo que ya queda cubierto en M0:

- T14: ".env" en el ".gitignore" y en el ".dockerignore". En el repo solo hay un ".env.example" sin valores reales.
- T16: todo sale de Faker, los correos son de dominios "example", y el código de entidad del IBAN y el BIN de las tarjetas son inventados.
- Parte de T10: CHECK de saldo >= 0 en "cuentas" y en "movimientos". No evita el descuadre pero sí los saldos negativos.

## 4. Evidencias

Todas las salidas son de un arranque desde cero (18/10) en el PC de Adrià, que tiene "MYSQL_PORT=3307" en el ".env" porque el 3306 lo usa el MySQL de clase.

### 4.1 Arranque

```
$ cp .env.example .env    # y se rellenan los valores
$ docker compose up -d
$ docker compose ps -a
NAME                   IMAGE                COMMAND                  SERVICE   STATUS                     PORTS
sbd-pandabank-db-1     mysql:8.4            "docker-entrypoint.s…"   db        Up 2 minutes (healthy)     33060/tcp, 0.0.0.0:3307->3306/tcp
sbd-pandabank-seed-1   sbd-pandabank-seed   "python generar_dato…"   seed      Exited (0) 2 minutes ago
```

El seed sale con "Exited (0)" porque es de usar y tirar.

### 4.2 Carga de datos

```
$ docker compose logs seed
seed-1  | [SEED] ------------------------------
seed-1  | [SEED]   sucursales               8
seed-1  | [SEED]   empleados               53
seed-1  | [SEED]   clientes               300
seed-1  | [SEED]   usuarios               305
seed-1  | [SEED]   cuentas                406
seed-1  | [SEED]   tarjetas               340
seed-1  | [SEED]   transferencias         600
seed-1  | [SEED]   movimientos          10098
seed-1  | [SEED]   prestamos               80
seed-1  | [SEED]   auditoria             1456
seed-1  | [SEED]   TOTAL                13646
seed-1  | [SEED] SUCCESS
```

Se cargan 13.646 filas, muy por encima de las 500 que pide el enunciado. Con la misma semilla los conteos salen iguales en cada arranque.

### 4.3 Coherencia de los datos

Salida de "db/checks/comprobaciones.sql" (sin el conteo por tabla, que es el de arriba):

```
cuentas_saldo_negativo          0
movimientos_saldo_negativo      0
saldo_no_cuadra_con_suma        0
saldo_no_cuadra_con_ultimo      0
pagos_sin_tarjeta               0
transf_completadas  512   mov_transf_emitida  512
completadas_sin_cargo           0
internas_sin_abono              0
no_completadas_con_movimiento   0
pagos_tarjeta_raros             0
entidades_distintas             1
prestamos_antes_de_cuenta       0
amortizados_imposibles          0
```

El 15/10 la misma consulta daba 1481 movimientos con saldo negativo, 412 cuentas sin cuadrar y 402 entidades bancarias distintas en los IBAN (ver apartado 5).

Ejemplo de una cuenta ("cliente.demo"), donde se ve que cada movimiento parte del saldo que deja el anterior:

```
+---------------------+-----------------------+---------+------------------+----------------------------+
| fecha               | tipo                  | importe | saldo_resultante | concepto                   |
+---------------------+-----------------------+---------+------------------+----------------------------+
| 2026-09-17 07:45:53 | comision              |  -11.82 |             4.47 | Comision mantenimiento     |
| 2026-08-16 19:12:11 | comision              |   -4.19 |            16.29 | Comision mantenimiento     |
| 2026-08-12 07:29:26 | reintegro             | -240.56 |            20.48 | Reintegro ventanilla       |
| 2026-08-02 21:45:15 | transferencia_emitida | -518.12 |           261.04 | Transferencia: Devolucion  |
| 2026-07-09 23:17:14 | transferencia_emitida | -359.74 |           779.16 | Transferencia: Clases      |
| 2026-07-08 14:01:19 | ingreso               | 1138.90 |          1138.90 | Ingreso apertura de cuenta |
+---------------------+-----------------------+---------+------------------+----------------------------+
```

La cuenta es "ES5090260475205139547211" y su saldo en "cuentas" es 4.47, igual que el último "saldo_resultante".

### 4.4 Clasificación

Salida de "db/checks/clasificacion.sql" (resumen y columnas sin clasificar):

```
nivel           columnas
PUBLICO         5
INTERNO         44
CONFIDENCIAL    34
RESTRINGIDO     5

tabla   columna          <- sin clasificar, vacío
```

### 4.5 Lo que tiene que fallar, falla

```
mysql> UPDATE cuentas SET saldo = -50 WHERE id_cuentas = 1;
ERROR 3819 (HY000): Check constraint 'chk_cuentas_saldo' is violated.

mysql> INSERT INTO usuarios (usuario, contraseña, rol, id_clientes, id_empleados)
    -> VALUES ('raro', 'x', 'cliente', 2, 5);
ERROR 3819 (HY000): Check constraint 'chk_usuarios_tipo' is violated.

mysql> INSERT INTO usuarios (usuario, contraseña, rol, id_clientes) VALUES ('otro.user', 'x', 'cliente', 1);
ERROR 1062 (23000): Duplicate entry '1' for key 'usuarios.uq_usuarios_cliente'

mysql> DELETE FROM clientes WHERE id_clientes = 1;
ERROR 1451 (23000): Cannot delete or update a parent row: a foreign key constraint fails
(`pandabank`.`cuentas`, CONSTRAINT `fk_cuentas_clientes` FOREIGN KEY (`id_clientes`) REFERENCES `clientes` (`id_clientes`))

mysql> INSERT INTO transferencias (id_cuentas_origen, iban_destino, beneficiario, importe, concepto, fecha)
    -> VALUES (1, 'ES0000', 'x', -100, 'x', NOW());
ERROR 3819 (HY000): Check constraint 'chk_transf_importe' is violated.
```

El ".env" no está en el repositorio:

```
$ git check-ignore -v .env
.gitignore:2:.env	.env
$ git ls-files | grep -c "^.env$"
0
```

### 4.6 Evidencias para el modelo de amenazas

T02 y T03, privilegios del usuario de la app y root abierto a cualquier host:

```
mysql> SHOW GRANTS FOR 'pandabank_app'@'%';
GRANT USAGE ON *.* TO `pandabank_app`@`%`
GRANT ALL PRIVILEGES ON `pandabank`.* TO `pandabank_app`@`%`

mysql> SELECT user, host FROM mysql.user WHERE user IN ('root', 'pandabank_app');
pandabank_app   %
root            %
root            localhost
```

T08, intento de fuerza bruta en "auditoria":

```
+---------------+----------+---------------------+---------------------+
| ip            | intentos | desde               | hasta               |
+---------------+----------+---------------------+---------------------+
| 89.147.54.171 |       25 | 2026-09-26 02:57:54 | 2026-09-26 02:58:56 |
+---------------+----------+---------------------+---------------------+
```

T11, mismo hash para la misma contraseña:

```
+---------------+----------------------+
| usuario       | hash                 |
+---------------+----------------------+
| empleado.demo | a6a646193108a83ecd03 |
| auditor.demo  | a6a646193108a83ecd03 |
| admin.demo    | a6a646193108a83ecd03 |
| cliente.demo  | a6a646193108a83ecd03 |
+---------------+----------------------+
```

## 5. Problemas encontrados y cómo se resolvieron

(pendiente, marc)

## 6. Riesgos pendientes

(pendiente)
