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

(pendiente)

## 5. Problemas encontrados y cómo se resolvieron

(pendiente, marc)

## 6. Riesgos pendientes

(pendiente)
