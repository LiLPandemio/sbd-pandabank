<!--
+-----------------------------------------------------------------------+
|  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
|  @email      marc.moreno@estudiant.enti.cat                           |
|              adria.vidosa@estudiant.enti.cat                          |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Informe M2 — Bastionado y control de acceso

PandaBank (banca online) · Grupo X · Adrià Vidosa, Marc Moreno · repositorio "sbd-pandabank", etiqueta M2

## 1. Resumen

Se revisa MySQL 8.4.11 con el CIS Oracle MySQL Community Server 8.4 Benchmark v1.0.0. El checklist tiene 19 controles (15 con número del CIS y 4 más: acceso remoto de root, bloqueo por intentos fallidos, puerto publicado y X Protocol). El antes (etiqueta M1) y el después salen del mismo script. 13 de los 19 no se cumplían en M1 y ahora sí.

La configuración va en un fichero montado en el compose. Se elimina "root"@"%", la cuenta de la app pierde el ALL que le daba la imagen y hay política de contraseñas, que también se exige a las del ".env".

El acceso pasa a 6 roles de negocio que solo tienen vistas y procedimientos, más los roles técnicos, probados con 7 cuentas reales. Se corrigen los fallos de la revisión de M1: suplantación del filtro de las vistas, app con ALL, procedimientos que no miraban quién llama, hosts "%" e IBAN con espacios.

## 2. Reparto de trabajo

| Miembro | Tareas | Commits principales |
|---------|--------|---------------------|
| Adrià Vidosa | Diseño de la matriz RBAC, roles y privilegios ("05_roles.sql"), cuentas de prueba con su rol ("06_usuarios.sh"), FIX del IBAN con espacios, "sp_cliente_transferencia", vistas del auditor y del admin, pruebas de los roles y sus evidencias, caso del IBAN en "fallos_m1.sh", README, apartados 2, 3.3, 3.4, 3.5, 4.2 y 6 | d849e10, 2c9a12f, 86c0216, 207112c, 7bfbbdb, 0ceef3d, c35945c, c0bbe33, 896973d |
| Marc Moreno | Checklist CIS con sus evidencias, fichero de configuración y compose, "04_bastionado.sh", cuenta propia del seed, marca del initdb, DEFINER "pandabank_definer" y "fn_usuario_conectado()", "sp_gestor_conceder_prestamo" y "v_clientes_sucursal", "fallos_m1.sh", "dos_sesiones.sh" como root, pruebas de M1 en M2, apartados 1, 3.1, 3.2, 4.1, 4.3, 4.4 y 5 | 9708056, 8826d98, 174d897, 2a388a3, 610ed44, ca9afea, ac0e4e5, 24a9425, d00f100, 1c16d16, d277d44, f0c7de3 |

Marc lleva el bastionado (tareas 1 y 2 del enunciado) y Adrià el control de acceso (tareas 3, 4 y 5). Los procedimientos que comprueban quién llama se reparten como en M1: la transferencia es de Adrià y el préstamo de Marc.

## 3. Desarrollo

Lo nuevo de la BD está en "db/init" ("04_bastionado.sh", "05_roles.sql", "06_usuarios.sh" y "99_init_ok.sh", más cambios en "02_vistas.sql" y "03_transacciones.sql") y la configuración en "db/conf/pandabank.cnf". Las pruebas están en "db/m2". Todo se carga solo al crear el volumen.

### 3.1 Checklist CIS

Numeración del CIS Oracle MySQL Community Server 8.4 Benchmark v1.0.0, que es el de la versión que se usa (8.4.11). "db/m2/cis/checklist.sh" saca el estado de todos los controles y no da nada por hecho: si una variable o una cuenta no existe, sale el error. El antes es la etiqueta M1 levantada desde cero.

| ID | Control | Antes (M1) | Después (M2) | Dónde |
|----|---------|------------|--------------|-------|
| 3.1 | Permisos del datadir | 1777 (drwxrwxrwt, escribe cualquiera) | 750, dueño mysql | "04_bastionado.sh" |
| 4.2 | Sin BD de ejemplo | Cumple: no hay "test" ni permisos sobre "test%" | Igual | (imagen) |
| 4.4 | local_infile | Cumple: OFF por defecto | OFF fijado en el cnf | cnf |
| 4.8 | secure_file_priv | Cumple: "/var/lib/mysql-files/", root exporta 8 filas | NULL, ni root exporta (1290) | cnf |
| 5.1 a 5.8 | FILE, PROCESS, SUPER, SHUTDOWN, CREATE USER, GRANT OPTION y REPLICATION solo para administradores | Cumple: root@% y root@localhost | Solo root@localhost | "04_bastionado.sh" |
| 5.9 | DML y DDL limitados | "pandabank_app"@"%" con ALL sobre "pandabank.*" (CREATE, DROP, ALTER, CREATE VIEW, TRIGGER...) | Nadie a nivel de BD. Ningún DDL concedido. Todo por roles, tabla a tabla, columna a columna o rutina a rutina | "04_bastionado.sh", "05_roles.sql" |
| 5.10 | DEFINER de vistas y rutinas | root@localhost en 5 vistas y 2 procedimientos | "pandabank_definer" (bloqueada, sin privilegios globales) en 9 vistas, 1 función y 6 procedimientos | "02_vistas.sql", "03_transacciones.sql" |
| 7.3 | Contraseña en todas las cuentas | Cumple | Cumple. Sin contraseña solo quedan los 9 roles, que están bloqueados | |
| 7.4 y 2.7 | Caducidad de contraseñas | default_password_lifetime 0 (nunca) | 365, y 90 días en las cuentas personales | cnf, "06_usuarios.sh" |
| 7.5 | Complejidad de contraseñas | Sin componente, se acepta "pandabank" | validate_password MEDIUM, 14 caracteres. "pandabank" da 1819 | cnf, "04_bastionado.sh" |
| 2.8 y 2.9 | Reutilización y contraseña actual | password_history 0, reuse_interval 0, require_current OFF. Repetir la misma se acepta | 5, 365 y ON. Repetir la misma da 3638 | cnf |
| 7.6 | Sin comodín en el host | 5 cuentas con "%" (root, app y las 3 de prueba) | Ninguna (los roles también con "localhost") | "04_bastionado.sh", "05_roles.sql", "06_usuarios.sh" |
| 7.7 | Sin cuentas anónimas | Cumple | Cumple | |
| (enunciado) | root solo en local | root@% entra desde la red de Docker con su contraseña | Solo root@localhost (socket). Desde la red, 1130 | "04_bastionado.sh" |
| (con 7.5) | Bloqueo por intentos fallidos | Ninguna cuenta. El 6º intento, con la contraseña buena, entra | Cuentas personales bloqueadas un día al 5º fallo (3955) | "06_usuarios.sh" |
| 8.1 | require_secure_transport | OFF, se entra por TCP sin TLS | ON, sin TLS da 3159 | cnf |
| 8.3 | Límite de conexiones | max_user_connections 0 | 30 global, 5 por cuenta de prueba, 10 la app y 2 la carga | cnf, "06_usuarios.sh" |
| (Docker) | Puerto publicado | 0.0.0.0:3401 y [::]:3401 | 127.0.0.1:3401 | "docker-compose.yml" |
| (extra) | X Protocol (33060) | ACTIVE | DISABLED | cnf |

El fichero de configuración se monta en "/etc/mysql/conf.d/", que la imagen incluye al final de su "my.cnf". Las variables de "validate_password" llevan el prefijo "loose-" porque no existen hasta que el componente está instalado. "04_bastionado.sh" lo instala durante el initdb y coge esos valores al cargarse.

No se aplican tres controles. El 2.18 ("connection_control") añade retardo a cada login fallido, y el healthcheck hace "mysqladmin ping" sin credenciales cada 5 segundos, que cuenta como fallido. En su lugar se usa el bloqueo por cuenta (FAILED_LOGIN_ATTEMPTS). El 6.1 pide "log_error" a fichero, y en Docker lo normal es la salida de error, que recoge "docker compose logs". El cifrado del binlog va con el cifrado en reposo de M3.

La BD "sys" se queda. No es una BD de ejemplo (el 4.2 habla de "test", "world" o "sakila"), son vistas de diagnóstico del propio servidor y solo root tiene acceso.

### 3.2 Cuentas, root remoto y política de contraseñas

La imagen crea "root"@"localhost", "root"@"%" (MYSQL_ROOT_HOST vale "%" por defecto), las cuentas de sistema "mysql.*" (bloqueadas) y "MYSQL_USER"@"%" con ALL sobre la BD. No crea cuentas anónimas ni la BD "test". "04_bastionado.sh" borra "root"@"%" y a la cuenta de la app le hace REVOKE ALL y la pasa a "localhost". Lo que necesita le llega por "rol_app".

Con "skip_name_resolve" (ya activo en la imagen), "localhost" solo casa con el socket y "127.0.0.1" solo con TCP por loopback, por lo que root solo entra con "docker compose exec". El puerto se publica solo en el 127.0.0.1 del host (amenaza T03 de M0).

El seed tiene su propia cuenta, "pandabank_carga"@"127.0.0.1" con "rol_carga" (SELECT, INSERT y DELETE). El contenedor "seed" comparte la red del de la BD ("network_mode: service:db"), que es el único sitio desde el que llega. El "--force" pasa de TRUNCATE (pide DROP) a DELETE.

Política de contraseñas:

- "validate_password" MEDIUM: 14 caracteres con mayúscula, minúscula, número y símbolo, y distinta del nombre de la cuenta. STRONG solo añade el diccionario y no hay fichero de diccionario.
- Caducidad a 365 días, 90 en las cuentas personales. No se pueden repetir las 5 últimas ni ninguna del último año, y para cambiar la propia hay que dar la actual.
- Las cuentas personales se bloquean un día al quinto fallo.
- Las contraseñas de root y de la app las pone el entrypoint antes de que exista el componente, por lo que "04_bastionado.sh" comprueba las cuatro del ".env" con VALIDATE_PASSWORD_STRENGTH. Por debajo de 75 (MEDIUM) el initdb se para con "[M2] WEAK_PASSWORD" y el contenedor queda "unhealthy" (apartado 5).

El dueño de vistas, función y procedimientos pasa de root a "pandabank_definer"@"localhost": bloqueada, con un hash que no corresponde a ninguna contraseña (como "mysql.sys") y con lo justo. En "clientes", "empleados" y "usuarios" solo tiene las columnas que usan las vistas, por lo que ninguna vista ni procedimiento puede sacar DNI, salario ni contraseñas.

El filtro de identidad de las vistas de filas se corrige en una sola función:

```sql
CREATE DEFINER = 'pandabank_definer'@'localhost' FUNCTION fn_usuario_conectado()
    RETURNS VARCHAR(255) CHARSET utf8mb4
    NOT DETERMINISTIC NO SQL SQL SECURITY DEFINER
    RETURN LEFT(USER(), CHAR_LENGTH(USER()) - CHAR_LENGTH(SUBSTRING_INDEX(USER(), '@', -1)) - 1) //

-- en las vistas, en vez de u.usuario = SUBSTRING_INDEX(USER(), '@', 1)
WHERE u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
```
-- empleado.demo (gestor), cuentas 47 y 13
| cliente_suyo |
| SUCCESS      |
| cliente_de_otro_gestor |
| CLIENTE_NO_ASIGNADO    |
-- mledesma1 (director), cuentas 13 y 1
| cliente_de_su_sucursal |
| SUCCESS                |
| cliente_de_otra_sucursal |
| CLIENTE_NO_ASIGNADO      |
-- nmateos5 (cajero)

El nombre es todo lo anterior a la última "@" (el host no puede llevar "@", el nombre sí) y se compara en binario, no con "utf8mb4_0900_ai_ci", que ignoraba mayúsculas y tildes. "USER()" es el nombre que manda el cliente y coincide con el de la cuenta mientras no haya cuentas anónimas (control 7.7).

### 3.3 Matriz RBAC

La matriz completa, con las cuentas técnicas y de prueba, está en "docs/M2/matriz_rbac.md". Se definen 6 roles de negocio, uno por perfil de "usuarios.rol" y, en los empleados, uno por puesto. Ningún rol de negocio tiene privilegios sobre tablas.

| Rol | Justificación | `v_clientes_publico` | `v_empleados_directorio` | `v_mis_cuentas` | `v_mis_movimientos` | `v_mis_clientes` | `v_clientes_sucursal` | `v_usuarios_app` | `v_auditoria` | `v_control_integridad` | `sp_cliente_transferencia` | `sp_gestor_conceder_prestamo` | Tablas |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Administrador (`rol_admin`) | Usuarios de la app y registro. No ve clientes | — | S | — | — | — | — | S, U (`activo`, `intentos_fallidos`) | S | — | — | — | — |
| Empleado ventanilla (`rol_empleado`) | Identificar clientes y compañeros | S | S | — | — | — | — | — | — | — | — | — | — |
| Empleado gestor (`rol_gestor`) | Sus clientes y sus préstamos | S (h) | S (h) | — | — | S | — | — | — | — | — | E | — |
| Empleado director (`rol_director`) | Toda su sucursal | S (h) | S (h) | — | — | S (h) | S | — | — | — | — | E (h) | — |
| Auditor (`rol_auditor`) | Registro e integridad, solo lectura | — | S | — | — | — | — | — | S | S | — | — | — |
| Cliente (`rol_cliente`) | Lo suyo y transferir desde sus cuentas | — | — | S | S | — | — | — | — | — | E | — | — |

"(h)" es heredado: "rol_gestor" incluye "rol_empleado" y "rol_director" incluye "rol_gestor".

Roles técnicos, con privilegios tabla a tabla o columna a columna y nunca sobre la BD entera:

- "rol_app" (cuenta de la app): de "usuarios", lectura de las columnas del login y UPDATE de "intentos_fallidos" y "ultimo_login". En "auditoria", solo INSERT.
- "rol_carga" (cuenta del seed): SELECT, INSERT y DELETE sobre las 10 tablas, sin UPDATE ni DDL.
- "rol_definer" (cuenta "pandabank_definer"): lo que usan vistas y procedimientos, sin DNI, salario ni contraseña.

Criterios: mínimo privilegio, escrituras de negocio solo por procedimientos que comprueban quién llama, separación de funciones (el admin no ve clientes y el auditor no modifica nada) y ningún DDL fuera de root.

### 3.4 Implementación de los roles

Los roles se crean en "05_roles.sql" con host "localhost" y no con el "%" por defecto. En MySQL un rol es una cuenta bloqueada sin contraseña, y con "%" sale en el control 7.6. La herencia va con GRANT de rol a rol. "06_usuarios.sh" crea las cuentas, les concede su rol y lo deja activo al entrar con SET DEFAULT ROLE.

Dos privilegios van por columna. "rol_admin" tiene UPDATE solo de "activo" e "intentos_fallidos" sobre "v_usuarios_app", que es una vista de una tabla sin la contraseña y por eso admite UPDATE. "rol_app" lee de "usuarios" solo las columnas del login.

Las escrituras de negocio comprueban quién llama. El cuerpo de "sp_transferencia" y de "sp_conceder_prestamo" pasa a un procedimiento base con un parámetro más. Los de M1 lo llaman sin comprobación (para root y las pruebas de M1, ningún rol de negocio los tiene) y los nuevos con ella:

```sql
IF p_solo_titular = 1 THEN
    SELECT COUNT(*) INTO v_es_suya
    FROM cuentas c JOIN usuarios u ON u.id_clientes = c.id_clientes
    WHERE c.id_cuentas = p_id_origen
      AND u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
      AND u.rol = 'cliente' AND u.activo = 1;
    IF v_es_suya = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'CUENTA_NO_AUTORIZADA';
    END IF;
END IF;
```

Va justo después de START TRANSACTION y antes de mirar importe o saldo, por lo que de una cuenta ajena no se devuelve nada, ni siquiera si existe. En "sp_gestor_conceder_prestamo" el empleado es el de la cuenta conectada y no el de un parámetro, y el cliente tiene que ser suyo o, si es director, de un gestor de su sucursal ("CLIENTE_NO_ASIGNADO").

El FIX del IBAN también va en la base: se quitan espacios y guiones, se pasa a mayúsculas y se comprueba la forma antes de buscar la cuenta ("IBAN_INVALIDO" si no la tiene).

### 3.5 Pruebas de los roles

"db/m2/pruebas/roles.sh" saca como root los privilegios de cada rol y lanza un fichero por rol con su cuenta de MySQL ("rol_cliente.sql" es el mismo para los dos clientes, como en M1). Cada fichero separa lo que tiene que funcionar de lo que tiene que fallar, con el código esperado en el comentario. También prueba el bloqueo de un usuario por el admin, la cuenta de la app, la de carga y el definer.

Cada denegación se revisa en la salida para que sea por privilegio (1142, 1143, 1370, 1227 o 3530) y no por una tabla que no existe, un error de sintaxis o una cuenta que no puede entrar. Las que no son de privilegio se marcan: "CUENTA_NO_AUTORIZADA" y "CLIENTE_NO_ASIGNADO" vienen de los procedimientos y los 1054 son columnas que la vista no tiene.

## 4. Evidencias

Todas las salidas son de arranques desde cero el 08/12/2026, lanzando las pruebas en el orden del README. Las salidas completas están en [evidencias/cis.md](evidencias/cis.md), [evidencias/roles.md](evidencias/roles.md), [evidencias/fallos_m1.md](evidencias/fallos_m1.md) y [evidencias/regresion_m1.md](evidencias/regresion_m1.md). Aquí van extractos sin bordes de tabla ni líneas "Query OK".

### 4.1 Checklist CIS

Antes (M1):

```
$ stat -c "%A %a %U:%G %n" /var/lib/mysql
drwxrwxrwt 1777 mysql:mysql /var/lib/mysql
$ docker compose ps db --format '{{.Ports}}'
33060/tcp, 0.0.0.0:3401->3306/tcp, [::]:3401->3306/tcp
$ MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h db -uroot -e "SELECT USER(), CURRENT_USER()"
root@172.20.0.2	root@%
mysql> CREATE USER 'prueba_debil'@'localhost' IDENTIFIED BY 'pandabank';
Query OK, 0 rows affected (0.01 sec)
```

Después (M2), los mismos comandos y alguno más del checklist:

```
$ stat -c "%A %a %U:%G %n" /var/lib/mysql
drwxr-x--- 750 mysql:mysql /var/lib/mysql
$ docker compose ps db --format '{{.Ports}}'
33060/tcp, 127.0.0.1:3401->3306/tcp
$ MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -h db -uroot -e "SELECT USER(), CURRENT_USER()"
ERROR 1130 (HY000): Host '172.22.0.2' is not allowed to connect to this MySQL server
mysql> CREATE USER 'prueba_debil'@'localhost' IDENTIFIED BY 'pandabank';
ERROR 1819 (HY000) at line 107: Your password does not satisfy the current policy requirements
mysql> ALTER USER 'prueba_historial'@'localhost' IDENTIFIED BY 'Historial_Prueba_2026x';
ERROR 3638 (HY000) at line 116: Cannot use these credentials for 'prueba_historial@localhost' because they contradict the password history policy
mysql> EXECUTE st;    (SELECT ... INTO OUTFILE como root)
ERROR 1290 (HY000) at line 32: The MySQL server is running with the --secure-file-priv option so it cannot execute this statement
$ MYSQL_PWD="$p" mysql -h 127.0.0.1 -u"$u" --ssl-mode=DISABLED ...    (u = pandabank_carga)
ERROR 3159 (HY000): Connections using insecure transport are prohibited while --require_secure_transport=ON.
--- 6o intento, AHORA con la contraseña buena:    (después de 5 con la contraseña mal)
ERROR 3955 (HY000): Access denied for user 'anabelen.garcia969'@'localhost'. Account is blocked for 1 day(s) (1 day(s) remaining) due to 5 consecutive failed logins.
```

Las 5 vistas y 2 procedimientos de M1 tenían DEFINER "root@localhost". En M2 las 16 rutinas y vistas tienen "pandabank_definer@localhost", con "account_locked" Y y sin SUPER.

### 4.2 Roles

El mismo fichero con los dos clientes. A cada uno solo le sale la transferencia desde su cuenta:

```
-- cliente.demo (cuenta 1)
| desde_la_1 |
| SUCCESS    |
| desde_la_4           |
| CUENTA_NO_AUTORIZADA |
-- anabelen.garcia969 (cuentas 4, 5 y 6)
| desde_la_1           |
| CUENTA_NO_AUTORIZADA |
| desde_la_4 |
| SUCCESS    |
```

Escalada de privilegios con "cliente.demo":

```
ERROR 1370 (42000) at line 36: execute command denied to user 'cliente.demo'@'localhost' for routine 'pandabank.sp_transferencia'
ERROR 3530 (HY000) at line 41: `rol_admin`@`localhost` is not granted to `cliente.demo`@`localhost`
ERROR 1227 (42000) at line 42: Access denied; you need (at least one of) the CREATE USER privilege(s) for this operation
```

Préstamos:

```
-- empleado.demo (gestor), cuentas 47 y 13
| cliente_suyo |
| SUCCESS      |
| cliente_de_otro_gestor |
| CLIENTE_NO_ASIGNADO    |
-- mledesma1 (director), cuentas 13 y 1
| cliente_de_su_sucursal |
| SUCCESS                |
| cliente_de_otra_sucursal |
| CLIENTE_NO_ASIGNADO      |
-- nmateos5 (cajero)
ERROR 1370 (42000) at line 19: execute command denied to user 'nmateos5'@'localhost' for routine 'pandabank.sp_gestor_conceder_prestamo'
```

Admin, app y carga:

```
ERROR 1143 (42000) at line 19: UPDATE command denied to user 'admin.demo'@'localhost' for column 'rol' in table 'v_usuarios_app'
ERROR 1143 (42000) at line 21: UPDATE command denied to user 'pandabank_app'@'localhost' for column 'rol' in table 'usuarios'
ERROR 1142 (42000) at line 7: DROP command denied to user 'pandabank_carga'@'127.0.0.1' for table 'auditoria'
```

Con "anabelen.garcia969" bloqueada en la app por el admin, "v_mis_cuentas" le devuelve 0 filas y su transferencia "CUENTA_NO_AUTORIZADA". Al desbloquearla vuelven sus 3 cuentas.

### 4.3 Fallos de la revisión de M1, antes y después

Las tres cuentas trampa con SELECT sobre "v_mis_cuentas". En M1 ven la cuenta de "cliente.demo" y en M2 nada:

```
-- M1, igual para CLIENTE.DEMO, clíente.demo y cliente.demo@x
| cliente.demo@x@localhost | cliente.demo@x@localhost |
|          1 | ES5090260475205139547211 |  4.47 |
-- M2
mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
Empty set (0.00 sec)
```

La cuenta de la app. En M1 lee las tablas, borra auditoría y redefine "v_mis_cuentas", y después "cliente.demo" ve las 406 cuentas. En M2:

```
ERROR 1142 (42000) at line 4: SELECT command denied to user 'pandabank_app'@'localhost' for table 'cuentas'
ERROR 1142 (42000) at line 6: DELETE command denied to user 'pandabank_app'@'localhost' for table 'auditoria'
ERROR 1142 (42000) at line 8: CREATE VIEW command denied to user 'pandabank_app'@'localhost' for table 'v_mis_cuentas'
| cuentas_que_ve | saldo_que_ve |
|              1 |        14.47 |
```

IBAN con espacios ("ES50 9026 0475 2051 3954 7211"). En M1 da SUCCESS con un solo movimiento (el cargo) y la cuenta 1 no recibe nada. En M2 se guarda normalizado y hay cargo y abono:

```
|          4 | transferencia_emitida  |  -10.00 |
|          1 | transferencia_recibida |   10.00 |
```

### 4.4 Pruebas de M1 en M2

Sobre otro arranque desde cero se lanzan todas las pruebas de M1 como dice el README ([regresion_m1.md](evidencias/regresion_m1.md)). Las vistas dan los mismos 15 errores que en M1, las 19 pruebas de transacciones salen OK, los cinco escenarios de dos sesiones dan lo mismo (incluido "SALDO_INSUFICIENTE" en el 04 y "LIMITE_PRESTAMOS" en el 05) y "comprobaciones.sql" queda a 0. Cambia lo esperado: hosts "localhost", privilegios por rol, otro DEFINER y A y B como root.

## 5. Problemas encontrados y cómo se resolvieron

El primero, la marca del initdb. Para probar la política levanté con `MYSQL_DEMO_PASSWORD=cambiame_mysql_demo docker compose up -d`. Salió el `[M2] WEAK_PASSWORD` y el contenedor... `Up (healthy)`. El entrypoint sí se para, pero el `restart: unless-stopped` lo vuelve a levantar, ve el datadir creado, se salta el initdb y arranca con la BD a medias como si nada. Ahora `99_init_ok.sh` deja `.pandabank_init_ok` en el datadir y el healthcheck la pide.

Esa marca me salvó al minuto. Al pasar las vistas a `pandabank_definer` el initdb murió con `ERROR 1370`: al crear una vista DEFINER que llama a una función, MySQL ya mira que el definer pueda ejecutarla (con las tablas no lo mira hasta usarlas). Ese GRANT va en `02_vistas.sql`, justo después de la función.

Y el gordo. Las vistas iban como root y con GRANT directo, pero si quien consultaba tenía un rol activo (todas las cuentas de negocio) petaban con `ERROR 1143 ... to user 'pandabank_definer'@'localhost' for column 'id_sucursales' in table 'cuentas'`, con SELECT sobre `cuentas` entera. Privilegios de tabla en vez de columna, no cuajó. Por un rol por defecto en el definer, sabroso: con un rol por defecto cuentan todos sus privilegios y sin ninguno se queda sin ellos en cuanto el que consulta trae roles. Más duro que una sopa de tornillos. Todo lo del definer va por `rol_definer`, que además necesita EXECUTE sobre sus propios procedimientos (si no, ni root los llama: 1370).

La primera idea para que el cliente solo transfiriera desde sus cuentas era un procedimiento que comprobara antes de llamar a `sp_transferencia` y no hiciera nada con una transacción abierta (`@@in_transaction`). Esa variable es de MariaDB, en MySQL da `ERROR 1193`. Y con `autocommit=0` (`mysql-connector` en M3) esa lectura ya abre transacción y el `SET TRANSACTION` de dentro peta con 1568. La comprobación va dentro de la transacción de `sp_transferencia_base`.

La prueba del 8.1 fallaba por el motivo equivocado: sin TLS, `pandabank_carga` daba 1045 y no el 3159, porque el `REQUIRE SSL` de la cuenta salta antes. Fuera, que el TLS ya lo obliga el cnf. Más pequeñas: con `mysql -e` el `--force` para en el primer error (la prueba de la carga va por la entrada) y los avisos `unknown variable 'loose-validate_password...'` del log son del servidor temporal del initdb, antes de instalar el componente.

## 6. Riesgos pendientes

Amenazas de M0 que tocaban en M2:

| ID | Estado tras M2 | Qué falta |
|----|----------------|-----------|
| T02 | Corregida. La app solo tiene "rol_app" (login y registro) | Lo que necesite la app de M3 y el host desde el que conecta |
| T03 | Corregida. Sin "root"@"%" y con el puerto en 127.0.0.1 | Nada en este hito |
| T04 | Corregida. Los roles de negocio solo leen vistas y el filtro de identidad compara en binario | Identificar al usuario cuando la app use una sola cuenta (M3) |
| T10 | Mitigada. Solo root puede hacer UPDATE directo de "cuentas.saldo" | Nada en este hito |
| T12 | Mitigada. La app solo inserta en "auditoria" y el auditor solo lee | Root y "rol_carga" pueden borrar. Copia del registro fuera de la BD (M4) |

Lo que sigue sin proteger:

- Un KILL QUERY (error 1317) dentro de un procedimiento no pasa por el EXIT HANDLER y deja la transacción abierta con la mitad escrita. Una llamada con una transacción ya abierta da 1568 y el ROLLBACK se lleva también el trabajo del llamante. "mysql-connector" trabaja con "autocommit=0", por lo que en M3 la app tiene que hacer ROLLBACK ante cualquier error y llamar a los procedimientos sin transacción abierta.
- Las vistas de filas y los procedimientos identifican a quien llama por su cuenta de MySQL. Con una sola cuenta para la app, "USER()" ya no dice qué cliente es. Se decide en M3.
- La contraseña de root está en el entorno del contenedor (se ve con "docker inspect") y los scripts usan "MYSQL_PWD" (CIS 1.4). Se revisa en M3 con las credenciales de la app.
- MySQL Community no tiene plugin de auditoría y "connection_control" no se aplica (apartado 3.1). El registro de actividad lo dejará la app en M3.
- Sin cifrado en reposo ni del binlog, y el certificado TLS es autofirmado. Se aborda en M3.
- "rol_carga" puede borrar todas las tablas, incluida "auditoria". Solo existe porque hay datos sintéticos, en producción no habría seed.
- Las cuentas de prueba comparten "MYSQL_DEMO_PASSWORD", y "anabelen.garcia969", "nmateos5" y "mledesma1" dependen de la semilla del seed.
- El DNI enmascarado en "v_clientes_publico" es de M3, y el definer necesitará leer esa columna.
