# Informe M1 — Vistas, transacciones y aislamiento

PandaBank (banca online) · Grupo X · Adrià Vidosa, Marc Moreno · repositorio "sbd-pandabank", etiqueta M1

## 1. Resumen

Se crean 5 vistas de seguridad (2 que filtran columnas y 3 que filtran filas) y se prueban con usuarios reales de MySQL. Cada cliente ve solo sus cuentas y movimientos, y cada gestor solo a sus clientes.

La transferencia y la concesión de préstamo pasan a ser procedimientos almacenados con COMMIT y ROLLBACK ante cualquier error. Se prueban con 16 fallos provocados y los datos quedan intactos en todos.

Se reproducen con dos conexiones simultáneas la lectura sucia, la no repetible y la fantasma. La transferencia va en READ COMMITTED con bloqueo de filas y el préstamo en SERIALIZABLE, y se demuestra con dos sesiones que cada nivel evita su problema.

## 2. Reparto de trabajo

| Miembro | Tareas |
|---------|--------|
| Adrià Vidosa | Procedimiento de transferencia (`sp_transferencia`), usuarios de MySQL de prueba, `como.sh`, pruebas de las vistas, FIX REVOKE antes del DROP en `vistas.sh`, escenarios de lectura no repetible y fantasma, escenarios del nivel elegido, justificación de READ COMMITTED, README de M1 |
| Marc Moreno | Vistas de seguridad (columnas y filas), procedimiento de préstamo (`sp_conceder_prestamo`), pruebas de transacciones con fallos provocados, `dos_sesiones.sh` y FIX, evidencias desde cero, README e informe |

Adrià lleva la transferencia con su justificación de aislamiento, los usuarios de prueba con las vistas y los escenarios de dos sesiones de los tres problemas y del nivel elegido. Marc lleva las vistas, el préstamo, las pruebas con fallos provocados, el script de dos sesiones, las evidencias y el informe.

## 3. Desarrollo

Lo nuevo de la BD está en "db/init" ("02_vistas.sql", "03_transacciones.sql" y "04_usuarios_prueba.sh") y se carga en el primer arranque, después del esquema. Las pruebas están en "db/m1". "db/m1/como.sh" ejecuta un ".sql" como el usuario de MySQL que se le indique, sin escribir la contraseña (la coge del entorno del contenedor).

### 3.1 Vistas de seguridad

| Vista | Filtra | Para quién | Qué deja ver | Qué oculta |
|-------|--------|------------|--------------|------------|
| "v_clientes_publico" | Columnas | Ventanilla y cualquier empleado | Nombre, apellidos, fecha de alta, gestor y su sucursal | DNI (RESTRINGIDO), fecha de nacimiento, correo, teléfono, dirección, ciudad y CP (CONFIDENCIAL) |
| "v_empleados_directorio" | Columnas | Toda la plantilla | Nombre, puesto, sucursal, correo corporativo y si está activo | DNI (RESTRINGIDO), teléfono personal y salario (CONFIDENCIAL) |
| "v_mis_cuentas" | Filas | Cliente | Sus cuentas con IBAN, saldo y estado | Las cuentas de los demás clientes |
| "v_mis_movimientos" | Filas | Cliente | Los movimientos de todas sus cuentas | Los movimientos de los demás |
| "v_mis_clientes" | Filas y columnas | Gestor | Sus clientes asignados, con contacto, número de cuentas y saldo total | Los clientes de otros gestores, el DNI y la fecha de nacimiento |

Las columnas que se ocultan salen de la clasificación de M0. "v_mis_clientes" responde a la amenaza T04 (un gestor que consulta clientes que no lleva).

Las vistas de filas saben quién consulta porque el usuario de MySQL se llama igual que su usuario de la app ("usuarios.usuario"):

```sql
FROM cuentas c
JOIN usuarios   u ON u.id_clientes   = c.id_clientes
JOIN sucursales s ON s.id_sucursales = c.id_sucursales
WHERE u.usuario = SUBSTRING_INDEX(USER(), '@', 1)
  AND u.activo = 1;
```

Las vistas son SQL SECURITY DEFINER (definer "root"@"localhost"), por lo que al usuario le basta con SELECT sobre la vista. Dentro de una vista DEFINER "CURRENT_USER()" devuelve el definer y no quien consulta (comprobado en el apartado 4.2), por eso se usa "USER()". Con "u.activo = 1" un usuario de la app bloqueado deja de ver nada.

Para probarlas, "04_usuarios_prueba.sh" crea 3 usuarios de MySQL: "cliente.demo" (cliente 1, una cuenta), "anabelen.garcia969" (cliente 4, tres cuentas, para comparar) y "empleado.demo" (gestor con 12 clientes). Es un ".sh" porque la contraseña sale de "MYSQL_DEMO_PASSWORD" del ".env". Cada uno tiene solo SELECT sobre sus vistas, sin roles (la matriz RBAC es de M2).

### 3.2 Transacciones

Las dos operaciones son procedimientos almacenados en "db/init/03_transacciones.sql", por lo que la app de M3 solo tiene que hacer un CALL y leer el resultado. Los dos fijan su nivel de aislamiento, abren la transacción, bloquean lo que van a tocar, comprueban las reglas, escriben y hacen COMMIT.

| Procedimiento | Qué escribe | Reglas que comprueba |
|---------------|-------------|----------------------|
| "sp_transferencia" | La transferencia, el cargo en origen con su movimiento y, si el IBAN es de PandaBank, el abono en destino con su movimiento | Importe mayor que 0, origen que existe y está activa, saldo suficiente, destino distinto del origen, IBAN de PandaBank que existe y está activo |
| "sp_conceder_prestamo" | El préstamo aprobado, la suma del importe a la cuenta y el movimiento del abono | Importe entre 3000 y 60000, plazo entre 12 y 120 meses, interés entre 0 y 20, gestor o director activo, cuenta activa, como mucho 2 préstamos vivos por cliente |

Los errores de negocio se lanzan con SIGNAL y caen en el mismo manejador que los de MySQL, que hace ROLLBACK siempre y deja el motivo en el parámetro de salida con el protocolo de strings del proyecto:

```sql
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
    GET DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
    ROLLBACK;                                       #PASE LO QUE PASE, ROLLBACK
    SET p_resultado = CASE v_errno
        WHEN 1644 THEN v_msg                        #SIGNAL nuestro, el mensaje ya es el estado
        WHEN 1568 THEN 'TRANSACCION_YA_ABIERTA'
        WHEN 1213 THEN 'DEADLOCK'                   #Se puede reintentar
        WHEN 1205 THEN 'LOCK_TIMEOUT'               #Idem
        ELSE CONCAT('SOMETHING_WENT_WRONG ', v_errno)
    END;
END;
```

Si se llama con una transacción ya abierta, el SET TRANSACTION falla (error 1568) y el manejador deshace también lo que hubiera abierto quien llama. La transferencia bloquea las dos cuentas de golpe ("WHERE id_cuentas IN (origen, destino) FOR UPDATE"). InnoDB recorre la PK de menor a mayor, por lo que dos transferencias cruzadas piden los bloqueos en el mismo orden (se ve en "data_locks" en el apartado 4.5).

Las pruebas ("db/m1/pruebas/transacciones.sql", como root) guardan una foto de los saldos de las 406 cuentas y del número de filas y provocan 16 fallos:

- 12 errores de negocio, uno por regla.
- 1 error de MySQL de verdad: beneficiario NULL en una columna NOT NULL (error 1048).
- 2 fallos a mitad, uno por procedimiento. Un trigger de prueba hace fallar el INSERT del movimiento de abono si la sesión pone "@fallo_provocado = 1". En la transferencia el cargo y el abono ya están hechos (amenaza T05 de M0).
- 1 llamada con una transacción abierta que ha cambiado un saldo sin su movimiento.

Después se compara con la foto y se lanzan 3 casos buenos. El trigger lo crea root solo durante la prueba (con el binlog activo el usuario de la app no puede crear triggers, error 1419).

### 3.3 Reproducción de los tres problemas

"db/m1/dos_sesiones.sh" abre dos conexiones de MySQL a la vez (A y B, con el usuario de la app), cada una leyendo de su propia FIFO, y les manda los pasos de un escenario ("#[A]", "#[B]") con 2 segundos entre paso y paso. Cada línea lleva la hora y la sesión. Una tercera conexión de root (R) solo consulta "innodb_trx" y "data_locks". Los escenarios también se pueden hacer a mano en dos terminales.

| Problema | Escenario | Dónde aparece | Qué pasa | Dónde no aparece |
|----------|-----------|---------------|----------|------------------|
| Lectura sucia | "01_lectura_sucia.sql" | READ UNCOMMITTED | B ve en la cuenta 6 un ingreso de 5000 sin confirmar que A luego deshace | READ COMMITTED |
| Lectura no repetible | "02_lectura_no_repetible.sql" | READ COMMITTED | B lee dos veces el saldo de la cuenta 4 en la misma transacción y entre medias A transfiere 300 | REPEATABLE READ |
| Lectura fantasma | "03_lectura_fantasma.sql" | READ COMMITTED | B cuenta las transferencias de la cuenta 5, A hace una nueva y a B le sale una más | REPEATABLE READ (lectura normal) y SERIALIZABLE (el INSERT de A espera) |

En 02 y 03 A usa "sp_transferencia" de verdad. El escenario 03 enseña además que en REPEATABLE READ una lectura con "FOR SHARE" lee lo último confirmado y ve el fantasma, aunque la lectura normal no lo vea. Una operación que lee para decidir y luego escribe no queda protegida solo por estar en REPEATABLE READ.

### 3.4 Nivel de aislamiento de cada operación

| Operación | Nivel | Problema que evita | Demostración |
|-----------|-------|--------------------|--------------|
| Transferencia | READ COMMITTED + "SELECT ... FOR UPDATE" de las dos cuentas | Lectura sucia (por el nivel). No repetible y actualización perdida sobre el saldo (por el bloqueo) | Escenario 04 |
| Concesión de préstamo | SERIALIZABLE | Lectura fantasma en el límite de préstamos vivos | Escenario 05 |
| Consultas e informes (extracto, auditor) | REPEATABLE READ (por defecto) | No repetible y fantasma dentro del mismo informe | Escenarios 02 y 03 |

Cada procedimiento fija su nivel con SET TRANSACTION, que solo afecta a la transacción siguiente, por lo que no depende de quien lo llame.

**Transferencia.** Decide sobre dos filas concretas y lo que la protege es el bloqueo de esas filas hasta el COMMIT. El nivel tiene que cumplir dos cosas: no dejar ver datos sin confirmar y que las lecturas normales que el procedimiento hace después del bloqueo vean lo último confirmado.

- READ UNCOMMITTED no cumple la primera (escenario 01).
- REPEATABLE READ no cumple la segunda. El procedimiento busca primero la cuenta destino por su IBAN con una lectura normal y ahí InnoDB saca la foto de la transacción. Si luego espera al bloqueo de otra operación, el saldo que lee después es el de la foto (escenario 04).
- SERIALIZABLE da el mismo resultado que READ COMMITTED, pero cada lectura normal deja un bloqueo compartido más. No aporta nada a una operación que ya bloquea lo que toca.

Se elige READ COMMITTED, el nivel más bajo con el que el procedimiento es correcto.

**Préstamo.** Decide sobre un conjunto de filas, cuántos préstamos vivos tiene el cliente, que es justo el caso de la lectura fantasma. Dos altas a la vez para el mismo cliente en cuentas distintas no chocan por la cuenta: cada una cuenta 1 y las dos pasan. En SERIALIZABLE el COUNT pasa a ser una lectura con bloqueo compartido sobre los préstamos del cliente y el hueco del índice, por lo que la otra alta no puede entrar hasta que esta acabe.

Según la documentación de InnoDB, REPEATABLE READ con "FOR SHARE" en el COUNT también bloquearía el hueco, pero depende de no olvidar el "FOR SHARE" en ninguna lectura que decida algo. En SERIALIZABLE bloquean todas. El coste son más bloqueos y más deadlocks, que se acepta porque las concesiones son pocas (80 préstamos en el seed frente a 600 transferencias solo en el último año) y el procedimiento devuelve "DEADLOCK" para que la app reintente.

**Consultas.** Lo que solo lee no necesita bloquear nada. En REPEATABLE READ todas las lecturas de la transacción salen de la misma foto y un informe no ve filas que cambian ni filas nuevas a mitad. En M3 la app abrirá una transacción por informe.

## 4. Evidencias

Todas las salidas son de un arranque desde cero (15/11, volumen vacío) lanzando las pruebas en el orden del README. Las salidas completas están en [evidencias/vistas.md](evidencias/vistas.md), [evidencias/transacciones.md](evidencias/transacciones.md) y [evidencias/aislamiento.md](evidencias/aislamiento.md). Aquí van extractos sin bordes de tabla ni líneas "Query OK".

La secuencia completa se repite después otra vez desde cero siguiendo el README y sale lo mismo, salvo las horas, los ids de conexión y el orden de las filas de "innodb_trx" (que se ordenan por id de conexión).

### 4.1 Arranque

```
$ docker compose logs db | grep initdb.d
[Entrypoint]: /usr/local/bin/docker-entrypoint.sh: running /docker-entrypoint-initdb.d/01_schema.sql
[Entrypoint]: /usr/local/bin/docker-entrypoint.sh: running /docker-entrypoint-initdb.d/02_vistas.sql
[Entrypoint]: /usr/local/bin/docker-entrypoint.sh: running /docker-entrypoint-initdb.d/03_transacciones.sql
[Entrypoint]: /usr/local/bin/docker-entrypoint.sh: sourcing /docker-entrypoint-initdb.d/04_usuarios_prueba.sh
[M1] usuarios de prueba creados: cliente.demo, anabelen.garcia969, empleado.demo
```

El seed carga las mismas 13.646 filas que en M0 y "clasificacion.sql" sigue dando 5 columnas públicas, 44 internas, 34 confidenciales y 5 restringidas, ninguna sin clasificar.

### 4.2 Vistas con usuarios reales

La misma consulta con los dos clientes. Se piden las cuentas de los dos y cada uno recibe solo las suyas:

```
-- cliente.demo
mysql> SELECT id_cuentas, iban FROM v_mis_cuentas WHERE id_cuentas IN (1, 4, 5, 6);
|          1 | ES5090260475205139547211 |
1 row in set (0.00 sec)
-- anabelen.garcia969
mysql> SELECT id_cuentas, iban FROM v_mis_cuentas WHERE id_cuentas IN (1, 4, 5, 6);
|          4 | ES4690260623475643707312 |
|          5 | ES1790260738811416377562 |
|          6 | ES5090260374477789061900 |
3 rows in set (0.00 sec)
```

Lo que tiene que fallar, falla:

```
-- cliente.demo
mysql> SELECT * FROM cuentas LIMIT 1;
ERROR 1142 (42000) at line 19: SELECT command denied to user 'cliente.demo'@'localhost' for table 'cuentas'
mysql> UPDATE v_mis_cuentas SET saldo = 1000000;
ERROR 1142 (42000) at line 23: UPDATE command denied to user 'cliente.demo'@'localhost' for table 'v_mis_cuentas'
-- empleado.demo (12 clientes en v_mis_clientes, el 1 y el 4 no son suyos)
mysql> SELECT id_clientes, nombre FROM v_mis_clientes WHERE id_clientes IN (1, 4);
Empty set (0.00 sec)
mysql> SELECT dni FROM v_clientes_publico LIMIT 1;
ERROR 1054 (42S22) at line 17: Unknown column 'dni' in 'field list'
mysql> SELECT dni, salario FROM empleados LIMIT 1;
ERROR 1142 (42000) at line 20: SELECT command denied to user 'empleado.demo'@'localhost' for table 'empleados'
```

Root no es usuario de la app y las vistas de filas no le devuelven nada (406 cuentas en la tabla, 0 en "v_mis_cuentas"). Con "anabelen.garcia969" bloqueada en "usuarios" su vista sale vacía, y al desbloquearla vuelven sus 3 cuentas. Una vista DEFINER de prueba consultada por "cliente.demo" enseña por qué "USER()":

```
| current_user_fuera | current_user_dentro | user_dentro            |
| cliente.demo@%     | root@localhost      | cliente.demo@localhost |
```

### 4.3 Transacciones con fallos provocados

Resumen que saca el propio script ("esperado" es lo que tiene que devolver cada caso):

```
| n  | caso                          | esperado                    | resultado                   | ok |
|  1 | T importe negativo            | IMPORTE_INVALIDO            | IMPORTE_INVALIDO            | OK |
|  2 | T origen no existe            | CUENTA_NO_EXISTE            | CUENTA_NO_EXISTE            | OK |
|  3 | T origen bloqueada            | CUENTA_NO_ACTIVA            | CUENTA_NO_ACTIVA            | OK |
|  4 | T sin saldo                   | SALDO_INSUFICIENTE          | SALDO_INSUFICIENTE          | OK |
|  5 | T misma cuenta                | MISMA_CUENTA                | MISMA_CUENTA                | OK |
|  6 | T destino bloqueado           | CUENTA_DESTINO_NO_ACTIVA    | CUENTA_DESTINO_NO_ACTIVA    | OK |
|  7 | T destino PandaBank no existe | CUENTA_DESTINO_NO_EXISTE    | CUENTA_DESTINO_NO_EXISTE    | OK |
|  8 | T error de MySQL (NOT NULL)   | SOMETHING_WENT_WRONG 1048   | SOMETHING_WENT_WRONG 1048   | OK |
|  9 | T fallo a mitad (abono)       | FALLO_PROVOCADO_EN_EL_ABONO | FALLO_PROVOCADO_EN_EL_ABONO | OK |
| 10 | T con transaccion abierta     | TRANSACCION_YA_ABIERTA      | TRANSACCION_YA_ABIERTA      | OK |
| 11 | P importe fuera de rango      | IMPORTE_INVALIDO            | IMPORTE_INVALIDO            | OK |
| 12 | P plazo de 6 meses            | PLAZO_INVALIDO              | PLAZO_INVALIDO              | OK |
| 13 | P lo concede un cajero        | EMPLEADO_NO_AUTORIZADO      | EMPLEADO_NO_AUTORIZADO      | OK |
| 14 | P cuenta bloqueada            | CUENTA_NO_ACTIVA            | CUENTA_NO_ACTIVA            | OK |
| 15 | P cliente con 2 vivos         | LIMITE_PRESTAMOS            | LIMITE_PRESTAMOS            | OK |
| 16 | P fallo a mitad (abono)       | FALLO_PROVOCADO_EN_EL_ABONO | FALLO_PROVOCADO_EN_EL_ABONO | OK |
| 17 | T interna                     | SUCCESS                     | SUCCESS                     | OK |
| 18 | T externa                     | SUCCESS                     | SUCCESS                     | OK |
| 19 | P concedido                   | SUCCESS                     | SUCCESS                     | OK |
```

Después de los 16 fallos ningún saldo ha cambiado, incluido el de la cuenta 6, a la que la sesión del caso 10 había sumado 1000 sin movimiento:

```
| cuentas_con_saldo_cambiado |
|                          0 |
| momento | transferencias | movimientos | prestamos | saldo_total |
| antes   |            600 |       10098 |        80 |  4252755.04 |
| despues |            600 |       10098 |        80 |  4252755.04 |
```

Los fallos a mitad sí llegaron a escribir antes del ROLLBACK. Los AUTO_INCREMENT que gastaron no se recuperan: la transferencia 601 y el préstamo 81 no existen, y los casos buenos son las transferencias 602 y 603 y el préstamo 82.

"db/checks/comprobaciones.sql" da todo a 0 después de las pruebas y otra vez al final de los escenarios (514 transferencias completadas con su cargo y, al final, 519).

### 4.4 Los tres problemas con dos sesiones

A (conexión 31) y B (conexión 32), lectura sucia:

```
17:28:44 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;
17:28:46 B | ---- B mira el saldo de la 6 y ve los 5000 que A todavia no ha confirmado (LECTURA SUCIA)
17:28:46 B | | 21008.53 |
17:28:48 A | ---- El cheque no tiene fondos, A hace ROLLBACK
17:28:50 B | | 16008.53 |
17:28:56 B | ---- B solo ve lo confirmado, y tampoco se queda esperando a A
17:28:56 B | | 16008.53 |
```

Lectura no repetible:

```
17:29:03 B | | 12645.47 |
17:29:05 A | mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
17:29:07 B | ---- B vuelve a leer el saldo en la MISMA transaccion y le sale otro (LECTURA NO REPETIBLE)
17:29:07 B | | 12345.47 |
17:29:09 B | ---- Ahora lo mismo con B en REPEATABLE READ
17:29:13 B | ---- B lee lo mismo que al principio: trabaja sobre la foto del inicio de su transaccion
17:29:13 B | | 12345.47 |
```

Lectura fantasma:

```
17:29:19 B | |              3 | 817.15 |
17:29:21 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
17:29:23 B | ---- B repite la MISMA consulta y le sale una fila mas (LECTURA FANTASMA)
17:29:23 B | |              4 | 937.15 |
17:29:29 B | ---- En REPEATABLE READ el fantasma no aparece, la foto es la del principio
17:29:29 B | |              4 | 937.15 |
17:29:31 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5 FOR SHARE;
17:29:31 B | |              5 | 1057.15 |
```

### 4.5 El nivel elegido evita el problema

Transferencia. A tiene la cuenta 2 bloqueada con un reintegro de 90 sin confirmar (de 100.95 a 10.95). B pide una transferencia de 50 desde una sesión en READ UNCOMMITTED, espera 4 segundos y decide con el saldo bueno:

```
17:29:49 B | mysql> CALL sp_transferencia(2, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Regalo', @r);
17:29:51 R | |       53 | LOCK WAIT | READ COMMITTED      | SELECT COUNT(*) INTO v_bloqueadas FROM cuentas     WHERE id_ |
17:29:51 R | |       52 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 2         |
17:29:51 R | |       53 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 1         |
17:29:51 R | |       53 | PRIMARY    | X,REC_NOT_GAP | WAITING     | 2         |
17:29:53 A | mysql> COMMIT;
17:29:53 B | Query OK, 0 rows affected (4.01 sec)
17:29:55 B | | SALDO_INSUFICIENTE |
17:29:55 B | | READ-UNCOMMITTED   |
```

Los mismos pasos a mano en REPEATABLE READ (A saca otros 5 y B espera el bloqueo) y en SERIALIZABLE (dos transferencias a la cuenta 1):

```
17:30:03 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
17:30:03 B | | 10.95 |
17:30:03 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
17:30:03 B | |  5.95 |

17:30:13 R | |       52 | iban       | S,REC_NOT_GAP | GRANTED     | 'ES5090260475205139547211', 1 |
17:30:13 R | |       53 | iban       | S,REC_NOT_GAP | GRANTED     | 'ES5090260475205139547211', 1 |
17:30:13 R | |       53 | PRIMARY    | X,REC_NOT_GAP | WAITING     | 1                             |
```

Préstamo. Parte 1 en REPEATABLE READ: los dos cuentan 1 vivo y el cliente 259 acaba con 3. Parte 2: A concede uno en SERIALIZABLE sin confirmar y B llama a "sp_conceder_prestamo", que espera en el COUNT y no concede:

```
17:30:31 A | |           53 |        344 | 15000.00 | 2026-09-06   |
17:30:31 A | |           83 |        344 |  5000.00 | 2026-11-15   |
17:30:31 A | |           84 |        345 |  7000.00 | 2026-11-15   |

17:30:35 B | mysql> CALL sp_conceder_prestamo(345, 45, 7000, 7.0, 24, @r);
17:30:37 R | |       61 | LOCK WAIT | SERIALIZABLE        | SELECT COUNT(*) INTO v_vivos FROM prestamos WHERE id_cliente |
17:30:39 A | mysql> COMMIT;
17:30:39 B | Query OK, 0 rows affected (4.01 sec)
17:30:41 B | | LIMITE_PRESTAMOS |
17:30:41 B | |           53 |        344 | 15000.00 | 2026-09-06   |
17:30:41 B | |           85 |        344 |  5000.00 | 2026-11-15   |
```

## 5. Problemas encontrados y cómo se resolvieron

Lo primero fue `como.sh`, que lanza los `.sql` con `mysql -vvv` para que se vea cada sentencia. Los comentarios `#` salían como sentencias con su `Query OK, 0 rows affected` (mysql en batch los manda como una query vacía) y los `ERROR` aparecían antes que la sentencia que los provocaba, porque stdout y stderr viajan por separado en el `docker compose exec`. Lo primero lo limpia `consola.awk` y lo segundo se arregla con el `2>&1` dentro del contenedor.

Al crear las vistas, `clasificacion.sql` de M0 dejó de cuadrar. Yo esperaba que todas las columnas de una vista salieran sin COMMENT (en una prueba rápida con una vista de solo funciones salían vacías), y no: las que vienen directas de una tabla heredan el COMMENT y solo las calculadas (`gestor`, `sucursal`, `n_cuentas`, `saldo_total`) salían como "sin clasificar". Ahora la consulta mira solo las tablas. De paso, el informe de M0 dice 87 columnas pero 5 + 44 + 34 + 5 son 88, que es lo que da la consulta. Errata del informe.

El más feo. Para enseñar lo de `USER()` creo una vista de prueba, le doy SELECT a `cliente.demo` y la borro. Después de lanzar las pruebas, el `SHOW GRANTS` de `cliente.demo` seguía sacando un SELECT sobre `v_prueba_quien`: `DROP VIEW` NO quita los GRANT, se quedan en `mysql.tables_priv`. Si alguien crea otra vista con ese nombre, `cliente.demo` ya la puede leer. Ahora la prueba hace `REVOKE` antes del `DROP`, y ojito con esto en M2.

`dos_sesiones.sh` también tuvo lo suyo. La sentencia que se quedaba esperando un bloqueo salía con la hora de cuando ACABABA, porque mysql en batch no vacía stdout hasta el final (arreglado con `stdbuf -oL`). Luego líneas de A y B del mismo segundo salían descolocadas por usar un `date` por línea, y con el `printf '%(%T)T'` de bash, sabroso. Más pequeñas: con el binlog activo el usuario de la app no puede crear el trigger de prueba (`ERROR 1419`) y las pruebas de transacciones van como root, y `realpath /dev/stdin` petaba con una pipe en `como.sh`.

Lo último fue de diseño. Para justificar que la transferencia no fuera en SERIALIZABLE preparé un escenario donde dos transferencias a la misma cuenta destino acababan en deadlock, porque la búsqueda por IBAN deja un bloqueo compartido y luego las dos piden el exclusivo. No cuajó. El bloqueo compartido cae en el índice `iban` y no en la fila, y la segunda simplemente espera. Mirando por qué salió el problema de verdad, que es REPEATABLE READ: esa búsqueda saca la foto y el saldo que se lee después del bloqueo es el viejo (10.95 en vez de 5.95). El escenario 04 se quedó con lo que pasa de verdad y el comentario está también en el procedimiento.

## 6. Riesgos pendientes

Amenazas de M0 que tocaban en M1:

| ID | Estado tras M1 | Qué falta |
|----|----------------|-----------|
| T04 | Mitigada. El gestor tiene "v_mis_clientes" y los usuarios de prueba no pueden leer las tablas | Que todos los roles de negocio vayan solo por las vistas (M2) |
| T05 | Corregida. Transferencia y préstamo son atómicos, probado con fallos a mitad | Que la app use los procedimientos (M3) |
| T06 | Corregida para las dos operaciones, con el nivel probado con dos sesiones | Reintentar en la app cuando devuelven "DEADLOCK" o "LOCK_TIMEOUT" (M3) |
| T10 | Mitigada. Las operaciones escriben saldo y movimiento en la misma transacción | El UPDATE directo sobre "cuentas.saldo" sigue siendo posible para quien tenga privilegios sobre la tabla (M2) |

Lo que sigue sin proteger:

- El usuario de la app ("pandabank_app") sigue con ALL PRIVILEGES sobre "pandabank" (T02). Puede leer las tablas sin pasar por las vistas y llamar a los procedimientos con cualquier cuenta. Los usuarios de prueba son el mínimo para probar M1, con GRANT directo y sin roles. La matriz RBAC y los roles se hacen en M2.
- Los procedimientos no comprueban que quien llama sea el titular de la cuenta origen ni que el gestor sea el del cliente. Hoy solo el usuario de la app tiene EXECUTE. Se aborda en M2 (privilegios) y M3 (la app pasa el usuario autenticado).
- Las vistas de filas identifican al usuario por su usuario de MySQL. En M3 la app se conectará con un solo usuario de MySQL y "USER()" ya no dirá qué cliente es. Se decide en M3 cómo llega el usuario autenticado a la BD sin que se pueda falsear.
- Vistas y procedimientos tienen DEFINER "root"@"localhost". En M2 se pasan a una cuenta sin login y con los privilegios justos.
- "DROP VIEW" no quita los GRANT de la vista (apartado 5). En M2 se revisa "mysql.tables_priv" dentro de la checklist CIS.
- Los 3 usuarios de prueba comparten la contraseña de "MYSQL_DEMO_PASSWORD", sin política de contraseñas (M2). "anabelen.garcia969" depende de la semilla del seed y se retira cuando existan los roles.
- "v_clientes_publico" oculta el DNI entero. El enmascaramiento parcial y el cifrado del DNI, el PAN y la caducidad van en M3.
- El director no tiene una vista con los clientes de toda su sucursal (TODO en "02_vistas.sql"), se resuelve con los roles de M2.
- Las operaciones no dejan registro en "auditoria" (T12). Se añade con la app en M3.
- Las cuotas mensuales de los préstamos siguen sin existir, igual que en el seed.
