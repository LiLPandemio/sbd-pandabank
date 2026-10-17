# Modelo de amenazas M0

Se trata del modelo de amenazas inicial de PandaBank. Se parte del esquema actual (10 tablas) y de cómo se despliega hoy (MySQL 8.4 en Docker y datos cargados con el contenedor "seed").

La app en Python todavía no existe, pero se tiene en cuenta porque va a ser la entrada de clientes y empleados.

## Activos

- A1 Datos personales de clientes ("clientes"): DNI, nombre, dirección, teléfono, correo y fecha de nacimiento.
- A2 Cuentas y saldos ("cuentas", "movimientos"): IBAN, saldo y todo el histórico de movimientos.
- A3 Tarjetas ("tarjetas"): número completo (PAN) y caducidad. El CVV no se guarda.
- A4 Transferencias ("transferencias"): IBAN de destino y nombre del beneficiario, también de otros bancos.
- A5 Préstamos ("prestamos"): importe, interés y estado.
- A6 Credenciales de la app ("usuarios"): usuario, hash de la contraseña y rol.
- A7 Registro de auditoría ("auditoria"): quién hace qué y desde qué IP.
- A8 Datos de empleados ("empleados"): DNI y salario.
- A9 Infraestructura: contenedor de MySQL, volumen "db_data" y puerto publicado en el host.
- A10 Secretos: fichero ".env" con la contraseña de root y la del usuario de la app.

## Escala

Probabilidad (P):

- 1 baja: hace falta acceso previo o que fallen varias cosas a la vez.
- 2 media: es posible con lo que hay montado hoy.
- 3 alta: hay una vía directa o es de lo primero que se prueba contra un banco.

Impacto (I):

- 1 bajo: molestia, sin datos sensibles.
- 2 medio: datos confidenciales de pocos clientes o un descuadre puntual.
- 3 alto: fuga masiva, pérdida de dinero o el banco parado.

Riesgo = P x I. De 6 a 9 alto, de 3 a 4 medio, de 1 a 2 bajo.

## Amenazas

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

## Por dimensión

- Confidencialidad: T01, T03, T04, T07, T08, T11, T14, T15, T16
- Integridad: T02, T03, T05, T06, T10, T12, T13
- Disponibilidad: T03, T08, T09, T13

La mayor parte del riesgo alto está en confidencialidad e integridad, por lo que M1, M2 y M3 son los hitos que más lo bajan. Disponibilidad depende casi todo de M4.

## Lo que ya queda cubierto en M0

- T14: ".env" en el ".gitignore" y en el ".dockerignore", y en el repo solo hay un ".env.example" sin valores reales.
- T16: todo sale de Faker, los correos son de dominios "example", y el código de entidad del IBAN y el BIN de las tarjetas son inventados.
- Parte de T10: CHECK de saldo >= 0 en "cuentas" y en "movimientos". No evita el descuadre pero sí los saldos negativos.
