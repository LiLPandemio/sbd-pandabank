# Modelo de amenazas M0 (borrador)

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

## Amenazas por dimensión

### Confidencialidad

- Inyección SQL en el login o en las búsquedas de la app para volcar clientes, IBAN y saldos.
- Un gestor consulta cuentas y movimientos de clientes que no tiene asignados.
- El número de tarjeta y el DNI están en claro. Cualquiera con SELECT sobre la tabla o con acceso al volumen los lee.
- Las contraseñas de "usuarios" se guardan con hash sin salt, por lo que si se filtra la tabla se pueden sacar con tablas precalculadas.
- El ".env" acaba subido al repositorio por error.
- La app enseña al usuario errores de MySQL con la query dentro.

### Integridad

- Una transferencia se queda a medias si falla algo entre el cargo y el abono.
- Dos operaciones a la vez sobre la misma cuenta dejan el saldo mal (lectura sucia o no repetible).
- El usuario de la app tiene todos los privilegios sobre la BD, por lo que una inyección puede cambiar saldos o borrar tablas.
- Un UPDATE directo sobre "cuentas.saldo" sin su movimiento descuadra la cuenta.
- Alguien con privilegios borra o modifica filas de "auditoria" para tapar lo que ha hecho.

### Disponibilidad

- Se pierde el volumen "db_data" (un "down -v" de más o un fallo de disco). Hoy no hay copias.
- Borrado malicioso de tablas ("DROP TABLE movimientos") o ransomware.
- Fuerza bruta contra el login, que bloquea a clientes legítimos o satura la BD.
- Root accesible desde fuera, con el puerto de MySQL publicado en todas las interfaces del host.

Pendiente: probabilidad e impacto de cada una y ordenarlas.
