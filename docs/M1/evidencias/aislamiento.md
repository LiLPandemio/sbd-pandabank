# Evidencias M1: aislamiento con dos sesiones

Salidas completas de "db/m1/dos_sesiones.sh" sobre un arranque desde cero (15/11/2026), lanzadas en este orden y una detrás de otra, después de las pruebas de vistas y transacciones. A y B son dos conexiones distintas de MySQL abiertas a la vez con el usuario de la app (se ve el "CONNECTION_ID()" de cada una al principio). R es una conexión de root que solo consulta "information_schema.innodb_trx" y "performance_schema.data_locks".

Cada línea lleva la hora a la que la escribe su sesión. Las líneas "----" marcan el momento en que se manda cada paso. Entre paso y paso hay 2 segundos, por lo que una sentencia que se queda esperando un bloqueo sale sin resultado y lo recibe más tarde, con el tiempo de espera que da mysql ("4.01 sec").

Volver al informe: [SBD_GrupoX_M1.md](../SBD_GrupoX_M1.md)

## 1. Lectura sucia

Escenario: [db/m1/aislamiento/01_lectura_sucia.sql](../../../db/m1/aislamiento/01_lectura_sucia.sql)

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/01_lectura_sucia.sql
17:28:40 A | ---- A se presenta
17:28:41 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:28:41 A | +----------+-------------------------+
17:28:41 A | | conexion | usuario                 |
17:28:41 A | +----------+-------------------------+
17:28:41 A | |       31 | pandabank_app@localhost |
17:28:41 A | +----------+-------------------------+
17:28:41 A | 1 row in set (0.00 sec)
17:28:41 A |

17:28:42 B | ---- B se presenta y se pone en READ UNCOMMITTED
17:28:42 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:28:42 B | +----------+-------------------------+
17:28:42 B | | conexion | usuario                 |
17:28:42 B | +----------+-------------------------+
17:28:42 B | |       32 | pandabank_app@localhost |
17:28:42 B | +----------+-------------------------+
17:28:42 B | 1 row in set (0.00 sec)
17:28:42 B |
17:28:42 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
17:28:42 B | Query OK, 0 rows affected (0.00 sec)
17:28:42 B |
17:28:42 B | mysql> SELECT @@transaction_isolation;
17:28:42 B | +-------------------------+
17:28:42 B | | @@transaction_isolation |
17:28:42 B | +-------------------------+
17:28:42 B | | READ-UNCOMMITTED        |
17:28:42 B | +-------------------------+
17:28:42 B | 1 row in set (0.00 sec)
17:28:42 B |

17:28:44 A | ---- A empieza a ingresar el cheque de 5000 en la cuenta 6, SIN COMMIT
17:28:44 A | mysql> START TRANSACTION;
17:28:44 A | Query OK, 0 rows affected (0.00 sec)
17:28:44 A |
17:28:44 A | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
17:28:44 A | +----------+
17:28:44 A | | saldo    |
17:28:44 A | +----------+
17:28:44 A | | 16008.53 |
17:28:44 A | +----------+
17:28:44 A | 1 row in set (0.00 sec)
17:28:44 A |
17:28:44 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;
17:28:44 A | Query OK, 1 row affected (0.00 sec)
17:28:44 A | Rows matched: 1  Changed: 1  Warnings: 0
17:28:44 A |

17:28:46 B | ---- B mira el saldo de la 6 y ve los 5000 que A todavia no ha confirmado (LECTURA SUCIA)
17:28:46 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
17:28:46 B | +----------+
17:28:46 B | | saldo    |
17:28:46 B | +----------+
17:28:46 B | | 21008.53 |
17:28:46 B | +----------+
17:28:46 B | 1 row in set (0.00 sec)
17:28:46 B |

17:28:48 A | ---- El cheque no tiene fondos, A hace ROLLBACK
17:28:48 A | mysql> ROLLBACK;
17:28:48 A | Query OK, 0 rows affected (0.00 sec)
17:28:48 A |

17:28:50 B | ---- B vuelve a mirar: esos 5000 no han existido nunca
17:28:50 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
17:28:50 B | +----------+
17:28:50 B | | saldo    |
17:28:50 B | +----------+
17:28:50 B | | 16008.53 |
17:28:50 B | +----------+
17:28:50 B | 1 row in set (0.00 sec)
17:28:50 B |

17:28:52 B | ---- Ahora lo mismo con B en READ COMMITTED
17:28:52 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
17:28:52 B | Query OK, 0 rows affected (0.00 sec)
17:28:52 B |
17:28:52 B | mysql> SELECT @@transaction_isolation;
17:28:52 B | +-------------------------+
17:28:52 B | | @@transaction_isolation |
17:28:52 B | +-------------------------+
17:28:52 B | | READ-COMMITTED          |
17:28:52 B | +-------------------------+
17:28:52 B | 1 row in set (0.00 sec)
17:28:52 B |

17:28:54 A | ---- A repite el ingreso, SIN COMMIT
17:28:54 A | mysql> START TRANSACTION;
17:28:54 A | Query OK, 0 rows affected (0.00 sec)
17:28:54 A |
17:28:54 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 6;
17:28:54 A | Query OK, 1 row affected (0.00 sec)
17:28:54 A | Rows matched: 1  Changed: 1  Warnings: 0
17:28:54 A |

17:28:56 B | ---- B solo ve lo confirmado, y tampoco se queda esperando a A
17:28:56 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
17:28:56 B | +----------+
17:28:56 B | | saldo    |
17:28:56 B | +----------+
17:28:56 B | | 16008.53 |
17:28:56 B | +----------+
17:28:56 B | 1 row in set (0.00 sec)
17:28:56 B |

17:28:58 A | ---- A se echa atras otra vez
17:28:58 A | mysql> ROLLBACK;
17:28:58 A | Query OK, 0 rows affected (0.00 sec)
17:28:58 A |
17:28:58 A | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 6;
17:28:58 A | +----------+
17:28:58 A | | saldo    |
17:28:58 A | +----------+
17:28:58 A | | 16008.53 |
17:28:58 A | +----------+
17:28:58 A | 1 row in set (0.00 sec)
17:28:58 A |
```

## 2. Lectura no repetible

Escenario: [db/m1/aislamiento/02_lectura_no_repetible.sql](../../../db/m1/aislamiento/02_lectura_no_repetible.sql)

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/02_lectura_no_repetible.sql
17:29:01 A | ---- A se presenta
17:29:01 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:29:01 A | +----------+-------------------------+
17:29:01 A | | conexion | usuario                 |
17:29:01 A | +----------+-------------------------+
17:29:01 A | |       38 | pandabank_app@localhost |
17:29:01 A | +----------+-------------------------+
17:29:01 A | 1 row in set (0.00 sec)
17:29:01 A |

17:29:03 B | ---- B se presenta, se pone en READ COMMITTED y empieza el extracto
17:29:03 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:29:03 B | +----------+-------------------------+
17:29:03 B | | conexion | usuario                 |
17:29:03 B | +----------+-------------------------+
17:29:03 B | |       37 | pandabank_app@localhost |
17:29:03 B | +----------+-------------------------+
17:29:03 B | 1 row in set (0.00 sec)
17:29:03 B |
17:29:03 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
17:29:03 B | Query OK, 0 rows affected (0.00 sec)
17:29:03 B |
17:29:03 B | mysql> START TRANSACTION;
17:29:03 B | Query OK, 0 rows affected (0.00 sec)
17:29:03 B |
17:29:03 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
17:29:03 B | +----------+
17:29:03 B | | saldo    |
17:29:03 B | +----------+
17:29:03 B | | 12645.47 |
17:29:03 B | +----------+
17:29:03 B | 1 row in set (0.00 sec)
17:29:03 B |

17:29:05 A | ---- A transfiere 300 de la 4 a la 1 (sp_transferencia hace su propio COMMIT)
17:29:05 A | mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
17:29:05 A | Query OK, 0 rows affected (0.00 sec)
17:29:05 A |
17:29:05 A | mysql> SELECT @r;
17:29:05 A | +---------+
17:29:05 A | | @r      |
17:29:05 A | +---------+
17:29:05 A | | SUCCESS |
17:29:05 A | +---------+
17:29:05 A | 1 row in set (0.00 sec)
17:29:05 A |

17:29:07 B | ---- B vuelve a leer el saldo en la MISMA transaccion y le sale otro (LECTURA NO REPETIBLE)
17:29:07 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
17:29:07 B | +----------+
17:29:07 B | | saldo    |
17:29:07 B | +----------+
17:29:07 B | | 12345.47 |
17:29:07 B | +----------+
17:29:07 B | 1 row in set (0.00 sec)
17:29:07 B |
17:29:07 B | mysql> COMMIT;
17:29:07 B | Query OK, 0 rows affected (0.00 sec)
17:29:07 B |

17:29:09 B | ---- Ahora lo mismo con B en REPEATABLE READ
17:29:09 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
17:29:09 B | Query OK, 0 rows affected (0.00 sec)
17:29:09 B |
17:29:09 B | mysql> START TRANSACTION;
17:29:09 B | Query OK, 0 rows affected (0.00 sec)
17:29:09 B |
17:29:09 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
17:29:09 B | +----------+
17:29:09 B | | saldo    |
17:29:09 B | +----------+
17:29:09 B | | 12345.47 |
17:29:09 B | +----------+
17:29:09 B | 1 row in set (0.00 sec)
17:29:09 B |

17:29:11 A | ---- A hace otra transferencia de 300 desde la 4
17:29:11 A | mysql> CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 300, 'Alquiler', @r);
17:29:11 A | Query OK, 0 rows affected (0.01 sec)
17:29:11 A |
17:29:11 A | mysql> SELECT @r;
17:29:11 A | +---------+
17:29:11 A | | @r      |
17:29:11 A | +---------+
17:29:11 A | | SUCCESS |
17:29:11 A | +---------+
17:29:11 A | 1 row in set (0.00 sec)
17:29:11 A |

17:29:13 B | ---- B lee lo mismo que al principio: trabaja sobre la foto del inicio de su transaccion
17:29:13 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
17:29:13 B | +----------+
17:29:13 B | | saldo    |
17:29:13 B | +----------+
17:29:13 B | | 12345.47 |
17:29:13 B | +----------+
17:29:13 B | 1 row in set (0.00 sec)
17:29:13 B |
17:29:13 B | mysql> COMMIT;
17:29:13 B | Query OK, 0 rows affected (0.00 sec)
17:29:13 B |

17:29:15 B | ---- Al acabar la transaccion ya ve el saldo de verdad
17:29:15 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 4;
17:29:15 B | +----------+
17:29:15 B | | saldo    |
17:29:15 B | +----------+
17:29:15 B | | 12045.47 |
17:29:15 B | +----------+
17:29:15 B | 1 row in set (0.00 sec)
17:29:15 B |
```

## 3. Lectura fantasma

Escenario: [db/m1/aislamiento/03_lectura_fantasma.sql](../../../db/m1/aislamiento/03_lectura_fantasma.sql)

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/03_lectura_fantasma.sql
17:29:17 A | ---- A se presenta
17:29:17 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:29:17 A | +----------+-------------------------+
17:29:17 A | | conexion | usuario                 |
17:29:17 A | +----------+-------------------------+
17:29:17 A | |       45 | pandabank_app@localhost |
17:29:17 A | +----------+-------------------------+
17:29:17 A | 1 row in set (0.00 sec)
17:29:17 A |

17:29:19 B | ---- B se presenta, se pone en READ COMMITTED y empieza el informe
17:29:19 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:29:19 B | +----------+-------------------------+
17:29:19 B | | conexion | usuario                 |
17:29:19 B | +----------+-------------------------+
17:29:19 B | |       44 | pandabank_app@localhost |
17:29:19 B | +----------+-------------------------+
17:29:19 B | 1 row in set (0.00 sec)
17:29:19 B |
17:29:19 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;
17:29:19 B | Query OK, 0 rows affected (0.00 sec)
17:29:19 B |
17:29:19 B | mysql> START TRANSACTION;
17:29:19 B | Query OK, 0 rows affected (0.00 sec)
17:29:19 B |
17:29:19 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
17:29:19 B | +----------------+--------+
17:29:19 B | | transferencias | total  |
17:29:19 B | +----------------+--------+
17:29:19 B | |              3 | 817.15 |
17:29:19 B | +----------------+--------+
17:29:19 B | 1 row in set (0.00 sec)
17:29:19 B |

17:29:21 A | ---- A hace una transferencia nueva desde la 5
17:29:21 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
17:29:21 A | Query OK, 0 rows affected (0.01 sec)
17:29:21 A |
17:29:21 A | mysql> SELECT @r;
17:29:21 A | +---------+
17:29:21 A | | @r      |
17:29:21 A | +---------+
17:29:21 A | | SUCCESS |
17:29:21 A | +---------+
17:29:21 A | 1 row in set (0.00 sec)
17:29:21 A |

17:29:23 B | ---- B repite la MISMA consulta y le sale una fila mas (LECTURA FANTASMA)
17:29:23 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
17:29:23 B | +----------------+--------+
17:29:23 B | | transferencias | total  |
17:29:23 B | +----------------+--------+
17:29:23 B | |              4 | 937.15 |
17:29:23 B | +----------------+--------+
17:29:23 B | 1 row in set (0.00 sec)
17:29:23 B |
17:29:23 B | mysql> COMMIT;
17:29:23 B | Query OK, 0 rows affected (0.00 sec)
17:29:23 B |

17:29:25 B | ---- Ahora lo mismo con B en REPEATABLE READ
17:29:25 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
17:29:25 B | Query OK, 0 rows affected (0.00 sec)
17:29:25 B |
17:29:25 B | mysql> START TRANSACTION;
17:29:25 B | Query OK, 0 rows affected (0.00 sec)
17:29:25 B |
17:29:25 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
17:29:25 B | +----------------+--------+
17:29:25 B | | transferencias | total  |
17:29:25 B | +----------------+--------+
17:29:25 B | |              4 | 937.15 |
17:29:25 B | +----------------+--------+
17:29:25 B | 1 row in set (0.00 sec)
17:29:25 B |

17:29:27 A | ---- A hace otra transferencia desde la 5
17:29:27 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);
17:29:27 A | Query OK, 0 rows affected (0.01 sec)
17:29:27 A |
17:29:27 A | mysql> SELECT @r;
17:29:27 A | +---------+
17:29:27 A | | @r      |
17:29:27 A | +---------+
17:29:27 A | | SUCCESS |
17:29:27 A | +---------+
17:29:27 A | 1 row in set (0.00 sec)
17:29:27 A |

17:29:29 B | ---- En REPEATABLE READ el fantasma no aparece, la foto es la del principio
17:29:29 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
17:29:29 B | +----------------+--------+
17:29:29 B | | transferencias | total  |
17:29:29 B | +----------------+--------+
17:29:29 B | |              4 | 937.15 |
17:29:29 B | +----------------+--------+
17:29:29 B | 1 row in set (0.00 sec)
17:29:29 B |

17:29:31 B | ---- OJITO: pero si B LEE CON BLOQUEO (lo que haria antes de decidir algo y escribir) lee lo ultimo confirmado y el fantasma sale
17:29:31 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5 FOR SHARE;
17:29:31 B | +----------------+---------+
17:29:31 B | | transferencias | total   |
17:29:31 B | +----------------+---------+
17:29:31 B | |              5 | 1057.15 |
17:29:31 B | +----------------+---------+
17:29:31 B | 1 row in set (0.00 sec)
17:29:31 B |
17:29:31 B | mysql> COMMIT;
17:29:31 B | Query OK, 0 rows affected (0.00 sec)
17:29:31 B |

17:29:33 B | ---- Y en SERIALIZABLE la consulta bloquea el rango, la siguiente transferencia de A tiene que esperar a B
17:29:33 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
17:29:33 B | Query OK, 0 rows affected (0.00 sec)
17:29:33 B |
17:29:33 B | mysql> START TRANSACTION;
17:29:33 B | Query OK, 0 rows affected (0.00 sec)
17:29:33 B |
17:29:33 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
17:29:33 B | +----------------+---------+
17:29:33 B | | transferencias | total   |
17:29:33 B | +----------------+---------+
17:29:33 B | |              5 | 1057.15 |
17:29:33 B | +----------------+---------+
17:29:33 B | 1 row in set (0.00 sec)
17:29:33 B |

17:29:35 A | ---- A intenta otra transferencia desde la 5, se queda esperando
17:29:35 A | mysql> CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 120, 'Factura', @r);

17:29:37 R | ---- (root solo mira) quien espera a quien
17:29:37 R | mysql> SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
17:29:37 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:29:37 R | | conexion | trx_state | trx_isolation_level | query                                                        |
17:29:37 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:29:37 R | |       44 | RUNNING   | SERIALIZABLE        | NULL                                                         |
17:29:37 R | |       45 | LOCK WAIT | READ COMMITTED      | INSERT INTO transferencias (id_cuentas_origen, iban_destino, |
17:29:37 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:29:37 R | 2 rows in set (0.00 sec)
17:29:37 R |

17:29:39 B | ---- B repite la consulta, sigue igual, y hace COMMIT. Entonces A sigue
17:29:39 B | mysql> SELECT COUNT(*) AS transferencias, SUM(importe) AS total FROM transferencias WHERE id_cuentas_origen = 5;
17:29:39 B | +----------------+---------+
17:29:39 B | | transferencias | total   |
17:29:39 B | +----------------+---------+
17:29:39 B | |              5 | 1057.15 |
17:29:39 B | +----------------+---------+
17:29:39 B | 1 row in set (0.00 sec)
17:29:39 B |
17:29:39 B | mysql> COMMIT;
17:29:39 B | Query OK, 0 rows affected (0.00 sec)
17:29:39 B |
17:29:39 A | Query OK, 0 rows affected (4.01 sec)
17:29:39 A |

17:29:41 A | ---- A ya ha terminado
17:29:41 A | mysql> SELECT @r;
17:29:41 A | +---------+
17:29:41 A | | @r      |
17:29:41 A | +---------+
17:29:41 A | | SUCCESS |
17:29:41 A | +---------+
17:29:41 A | 1 row in set (0.00 sec)
17:29:41 A |
```

## 4. Nivel de la transferencia (READ COMMITTED + FOR UPDATE)

Escenario: [db/m1/aislamiento/04_nivel_transferencia.sql](../../../db/m1/aislamiento/04_nivel_transferencia.sql)

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/04_nivel_transferencia.sql
17:29:43 A | ---- A se presenta
17:29:43 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:29:43 A | +----------+-------------------------+
17:29:43 A | | conexion | usuario                 |
17:29:43 A | +----------+-------------------------+
17:29:43 A | |       52 | pandabank_app@localhost |
17:29:43 A | +----------+-------------------------+
17:29:43 A | 1 row in set (0.00 sec)
17:29:43 A |

17:29:45 B | ---- B se presenta y se pone en READ UNCOMMITTED, lo peor con lo que se puede llamar al procedimiento
17:29:45 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:29:45 B | +----------+-------------------------+
17:29:45 B | | conexion | usuario                 |
17:29:45 B | +----------+-------------------------+
17:29:45 B | |       53 | pandabank_app@localhost |
17:29:45 B | +----------+-------------------------+
17:29:45 B | 1 row in set (0.00 sec)
17:29:45 B |
17:29:45 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
17:29:45 B | Query OK, 0 rows affected (0.00 sec)
17:29:45 B |
17:29:45 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
17:29:45 B | +--------+
17:29:45 B | | saldo  |
17:29:45 B | +--------+
17:29:45 B | | 100.95 |
17:29:45 B | +--------+
17:29:45 B | 1 row in set (0.00 sec)
17:29:45 B |

17:29:47 A | ---- A saca 90 en el cajero: bloquea la cuenta, resta y apunta el movimiento, SIN COMMIT
17:29:47 A | mysql> START TRANSACTION;
17:29:47 A | Query OK, 0 rows affected (0.00 sec)
17:29:47 A |
17:29:47 A | mysql> SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
17:29:47 A | Query OK, 1 row affected (0.00 sec)
17:29:47 A |
17:29:47 A | mysql> UPDATE cuentas SET saldo = saldo - 90 WHERE id_cuentas = 2;
17:29:47 A | Query OK, 1 row affected (0.00 sec)
17:29:47 A | Rows matched: 1  Changed: 1  Warnings: 0
17:29:47 A |
17:29:47 A | mysql> INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
17:29:47 A |     -> VALUES (2, NOW(), 'reintegro', -90, @s - 90, 'Reintegro cajero');
17:29:47 A | Query OK, 1 row affected (0.00 sec)
17:29:47 A |
17:29:47 A | mysql> SELECT @s AS saldo_antes, saldo AS saldo_ahora FROM cuentas WHERE id_cuentas = 2;
17:29:47 A | +-------------+-------------+
17:29:47 A | | saldo_antes | saldo_ahora |
17:29:47 A | +-------------+-------------+
17:29:47 A | |      100.95 |       10.95 |
17:29:47 A | +-------------+-------------+
17:29:47 A | 1 row in set (0.00 sec)
17:29:47 A |

17:29:49 B | ---- B pide una transferencia de 50 desde la 2 y se queda esperando al bloqueo de A
17:29:49 B | mysql> CALL sp_transferencia(2, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Regalo', @r);

17:29:51 R | ---- (root solo mira) B esta en LOCK WAIT y su transaccion va en READ COMMITTED, aunque su sesion diga otra cosa
17:29:51 R | mysql> SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
17:29:51 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:29:51 R | | conexion | trx_state | trx_isolation_level | query                                                        |
17:29:51 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:29:51 R | |       52 | RUNNING   | REPEATABLE READ     | NULL                                                         |
17:29:51 R | |       53 | LOCK WAIT | READ COMMITTED      | SELECT COUNT(*) INTO v_bloqueadas FROM cuentas     WHERE id_ |
17:29:51 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:29:51 R | 2 rows in set (0.00 sec)
17:29:51 R |
17:29:51 R | mysql> SELECT t.PROCESSLIST_ID AS conexion, l.INDEX_NAME, l.LOCK_MODE, l.LOCK_STATUS, l.LOCK_DATA
17:29:51 R |     -> FROM performance_schema.data_locks l JOIN performance_schema.threads t ON t.THREAD_ID = l.THREAD_ID
17:29:51 R |     -> WHERE l.OBJECT_NAME = 'cuentas' AND l.LOCK_TYPE = 'RECORD' ORDER BY conexion, l.INDEX_NAME, l.LOCK_DATA;
17:29:51 R | +----------+------------+---------------+-------------+-----------+
17:29:51 R | | conexion | INDEX_NAME | LOCK_MODE     | LOCK_STATUS | LOCK_DATA |
17:29:51 R | +----------+------------+---------------+-------------+-----------+
17:29:51 R | |       52 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 2         |
17:29:51 R | |       53 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 1         |
17:29:51 R | |       53 | PRIMARY    | X,REC_NOT_GAP | WAITING     | 2         |
17:29:51 R | +----------+------------+---------------+-------------+-----------+
17:29:51 R | 3 rows in set (0.00 sec)
17:29:51 R |

17:29:53 A | ---- A confirma el reintegro
17:29:53 A | mysql> COMMIT;
17:29:53 A | Query OK, 0 rows affected (0.01 sec)
17:29:53 A |
17:29:53 B | Query OK, 0 rows affected (4.01 sec)
17:29:53 B |

17:29:55 B | ---- B ha decidido con el saldo de despues del reintegro, y su sesion sigue en READ UNCOMMITTED
17:29:55 B | mysql> SELECT @r;
17:29:55 B | +--------------------+
17:29:55 B | | @r                 |
17:29:55 B | +--------------------+
17:29:55 B | | SALDO_INSUFICIENTE |
17:29:55 B | +--------------------+
17:29:55 B | 1 row in set (0.00 sec)
17:29:55 B |
17:29:55 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
17:29:55 B | +-------+
17:29:55 B | | saldo |
17:29:55 B | +-------+
17:29:55 B | | 10.95 |
17:29:55 B | +-------+
17:29:55 B | 1 row in set (0.00 sec)
17:29:55 B |
17:29:55 B | mysql> SELECT @@transaction_isolation AS nivel_de_la_sesion;
17:29:55 B | +--------------------+
17:29:55 B | | nivel_de_la_sesion |
17:29:55 B | +--------------------+
17:29:55 B | | READ-UNCOMMITTED   |
17:29:55 B | +--------------------+
17:29:55 B | 1 row in set (0.00 sec)
17:29:55 B |

17:29:57 A | ---- POR QUE NO REPEATABLE READ. A saca otros 5 de la 2 en el cajero, SIN COMMIT
17:29:57 A | mysql> START TRANSACTION;
17:29:57 A | Query OK, 0 rows affected (0.00 sec)
17:29:57 A |
17:29:57 A | mysql> SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
17:29:57 A | Query OK, 1 row affected (0.00 sec)
17:29:57 A |
17:29:57 A | mysql> UPDATE cuentas SET saldo = saldo - 5 WHERE id_cuentas = 2;
17:29:57 A | Query OK, 1 row affected (0.00 sec)
17:29:57 A | Rows matched: 1  Changed: 1  Warnings: 0
17:29:57 A |
17:29:57 A | mysql> INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
17:29:57 A |     -> VALUES (2, NOW(), 'reintegro', -5, @s - 5, 'Reintegro cajero');
17:29:57 A | Query OK, 1 row affected (0.00 sec)
17:29:57 A |

17:29:59 B | ---- B hace a mano los pasos de sp_transferencia en REPEATABLE READ: busca el destino por IBAN (aqui saca la foto) y bloquea las cuentas, espera a A
17:29:59 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
17:29:59 B | Query OK, 0 rows affected (0.00 sec)
17:29:59 B |
17:29:59 B | mysql> START TRANSACTION;
17:29:59 B | Query OK, 0 rows affected (0.00 sec)
17:29:59 B |
17:29:59 B | mysql> SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
17:29:59 B | +------------+
17:29:59 B | | id_cuentas |
17:29:59 B | +------------+
17:29:59 B | |          1 |
17:29:59 B | +------------+
17:29:59 B | 1 row in set (0.00 sec)
17:29:59 B |
17:29:59 B | mysql> SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (2, 1) FOR UPDATE;

17:30:01 A | ---- A confirma el reintegro
17:30:01 A | mysql> COMMIT;
17:30:01 A | Query OK, 0 rows affected (0.00 sec)
17:30:01 B | +----------+
17:30:01 A |
17:30:01 B | | COUNT(*) |
17:30:01 B | +----------+
17:30:01 B | |        2 |
17:30:01 B | +----------+
17:30:01 B | 1 row in set (2.01 sec)
17:30:01 B |

17:30:03 B | ---- B ya tiene el bloqueo, pero la lectura normal del saldo (la que usa el procedimiento para decidir) le da la foto de ANTES del reintegro
17:30:03 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2;
17:30:03 B | +-------+
17:30:03 B | | saldo |
17:30:03 B | +-------+
17:30:03 B | | 10.95 |
17:30:03 B | +-------+
17:30:03 B | 1 row in set (0.00 sec)
17:30:03 B |
17:30:03 B | mysql> SELECT saldo FROM cuentas WHERE id_cuentas = 2 FOR UPDATE;
17:30:03 B | +-------+
17:30:03 B | | saldo |
17:30:03 B | +-------+
17:30:03 B | |  5.95 |
17:30:03 B | +-------+
17:30:03 B | 1 row in set (0.00 sec)
17:30:03 B |
17:30:03 B | mysql> ROLLBACK;
17:30:03 B | Query OK, 0 rows affected (0.00 sec)
17:30:03 B |

17:30:05 A | ---- POR QUE NO SERIALIZABLE. A (de la 4 a la 1) busca el destino por IBAN en SERIALIZABLE
17:30:05 A | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
17:30:05 A | Query OK, 0 rows affected (0.00 sec)
17:30:05 A |
17:30:05 A | mysql> START TRANSACTION;
17:30:05 A | Query OK, 0 rows affected (0.00 sec)
17:30:05 A |
17:30:05 A | mysql> SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
17:30:05 A | +------------+
17:30:05 A | | id_cuentas |
17:30:05 A | +------------+
17:30:05 A | |          1 |
17:30:05 A | +------------+
17:30:05 A | 1 row in set (0.00 sec)
17:30:05 A |

17:30:07 B | ---- B (de la 5 a la 1) hace lo mismo, a la misma cuenta destino
17:30:07 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
17:30:07 B | Query OK, 0 rows affected (0.00 sec)
17:30:07 B |
17:30:07 B | mysql> START TRANSACTION;
17:30:07 B | Query OK, 0 rows affected (0.00 sec)
17:30:07 B |
17:30:07 B | mysql> SELECT id_cuentas FROM cuentas WHERE iban = 'ES5090260475205139547211';
17:30:07 B | +------------+
17:30:07 B | | id_cuentas |
17:30:07 B | +------------+
17:30:07 B | |          1 |
17:30:07 B | +------------+
17:30:07 B | 1 row in set (0.00 sec)
17:30:07 B |

17:30:09 A | ---- A bloquea sus dos cuentas a la primera
17:30:09 A | mysql> SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (4, 1) FOR UPDATE;
17:30:09 A | +----------+
17:30:09 A | | COUNT(*) |
17:30:09 A | +----------+
17:30:09 A | |        2 |
17:30:09 A | +----------+
17:30:09 A | 1 row in set (0.00 sec)
17:30:09 A |

17:30:11 B | ---- B espera a A, igual que en READ COMMITTED
17:30:11 B | mysql> SELECT COUNT(*) FROM cuentas WHERE id_cuentas IN (5, 1) FOR UPDATE;

17:30:13 R | ---- (root solo mira) los mismos bloqueos que en READ COMMITTED y ademas uno COMPARTIDO de cada sesion en el indice del IBAN
17:30:13 R | mysql> SELECT t.PROCESSLIST_ID AS conexion, l.INDEX_NAME, l.LOCK_MODE, l.LOCK_STATUS, l.LOCK_DATA
17:30:13 R |     -> FROM performance_schema.data_locks l JOIN performance_schema.threads t ON t.THREAD_ID = l.THREAD_ID
17:30:13 R |     -> WHERE l.OBJECT_NAME = 'cuentas' AND l.LOCK_TYPE = 'RECORD' ORDER BY conexion, l.INDEX_NAME, l.LOCK_DATA;
17:30:13 R | +----------+------------+---------------+-------------+-------------------------------+
17:30:13 R | | conexion | INDEX_NAME | LOCK_MODE     | LOCK_STATUS | LOCK_DATA                     |
17:30:13 R | +----------+------------+---------------+-------------+-------------------------------+
17:30:13 R | |       52 | iban       | S,REC_NOT_GAP | GRANTED     | 'ES5090260475205139547211', 1 |
17:30:13 R | |       52 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 1                             |
17:30:13 R | |       52 | PRIMARY    | X,REC_NOT_GAP | GRANTED     | 4                             |
17:30:13 R | |       53 | iban       | S,REC_NOT_GAP | GRANTED     | 'ES5090260475205139547211', 1 |
17:30:13 R | |       53 | PRIMARY    | X,REC_NOT_GAP | WAITING     | 1                             |
17:30:13 R | +----------+------------+---------------+-------------+-------------------------------+
17:30:13 R | 5 rows in set (0.00 sec)
17:30:13 R |

17:30:15 A | ---- A acaba (no ha escrito nada) y B sigue
17:30:15 A | mysql> ROLLBACK;
17:30:15 A | Query OK, 0 rows affected (0.00 sec)
17:30:15 A |
17:30:15 B | +----------+
17:30:15 B | | COUNT(*) |
17:30:15 B | +----------+
17:30:15 B | |        2 |
17:30:15 B | +----------+
17:30:15 B | 1 row in set (4.01 sec)
17:30:15 B |

17:30:17 B | ---- B tambien deshace
17:30:17 B | mysql> ROLLBACK;
17:30:17 B | Query OK, 0 rows affected (0.00 sec)
17:30:17 B |
```

## 5. Nivel del préstamo (SERIALIZABLE)

Escenario: [db/m1/aislamiento/05_nivel_prestamo.sql](../../../db/m1/aislamiento/05_nivel_prestamo.sql)

```
$ db/m1/dos_sesiones.sh db/m1/aislamiento/05_nivel_prestamo.sql
17:30:19 A | ---- A se presenta y se pone en REPEATABLE READ
17:30:19 A | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:30:19 A | +----------+-------------------------+
17:30:19 A | | conexion | usuario                 |
17:30:19 A | +----------+-------------------------+
17:30:19 A | |       63 | pandabank_app@localhost |
17:30:19 A | +----------+-------------------------+
17:30:19 A | 1 row in set (0.00 sec)
17:30:19 A |
17:30:19 A | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
17:30:19 A | Query OK, 0 rows affected (0.00 sec)
17:30:19 A |

17:30:21 B | ---- B se presenta y se pone en REPEATABLE READ
17:30:21 B | mysql> SELECT CONNECTION_ID() AS conexion, USER() AS usuario;
17:30:21 B | +----------+-------------------------+
17:30:21 B | | conexion | usuario                 |
17:30:21 B | +----------+-------------------------+
17:30:21 B | |       61 | pandabank_app@localhost |
17:30:21 B | +----------+-------------------------+
17:30:21 B | 1 row in set (0.00 sec)
17:30:21 B |
17:30:21 B | mysql> SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;
17:30:21 B | Query OK, 0 rows affected (0.00 sec)
17:30:21 B |

17:30:23 A | ---- PARTE 1. A empieza un prestamo para el 259 y cuenta los vivos: 1, puede
17:30:23 A | mysql> START TRANSACTION;
17:30:23 A | Query OK, 0 rows affected (0.00 sec)
17:30:23 A |
17:30:23 A | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
17:30:23 A | +-------+
17:30:23 A | | vivos |
17:30:23 A | +-------+
17:30:23 A | |     1 |
17:30:23 A | +-------+
17:30:23 A | 1 row in set (0.00 sec)
17:30:23 A |

17:30:25 B | ---- B empieza otro para el 259 y cuenta: tambien 1, tambien puede
17:30:25 B | mysql> START TRANSACTION;
17:30:25 B | Query OK, 0 rows affected (0.00 sec)
17:30:25 B |
17:30:25 B | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
17:30:25 B | +-------+
17:30:25 B | | vivos |
17:30:25 B | +-------+
17:30:25 B | |     1 |
17:30:25 B | +-------+
17:30:25 B | 1 row in set (0.00 sec)
17:30:25 B |

17:30:27 A | ---- A da de alta el suyo y hace COMMIT
17:30:27 A | mysql> INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
17:30:27 A |     -> VALUES (259, 344, 45, 5000, 7.0, 24, CURDATE(), 'aprobado');
17:30:27 A | Query OK, 1 row affected (0.00 sec)
17:30:27 A |
17:30:27 A | mysql> COMMIT;
17:30:27 A | Query OK, 0 rows affected (0.00 sec)
17:30:27 A |

17:30:29 B | ---- B vuelve a contar (sigue viendo 1, es su foto) y da de alta el suyo
17:30:29 B | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
17:30:29 B | +-------+
17:30:29 B | | vivos |
17:30:29 B | +-------+
17:30:29 B | |     1 |
17:30:29 B | +-------+
17:30:29 B | 1 row in set (0.00 sec)
17:30:29 B |
17:30:29 B | mysql> INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
17:30:29 B |     -> VALUES (259, 345, 45, 7000, 7.0, 24, CURDATE(), 'aprobado');
17:30:29 B | Query OK, 1 row affected (0.00 sec)
17:30:29 B |
17:30:29 B | mysql> COMMIT;
17:30:29 B | Query OK, 0 rows affected (0.01 sec)
17:30:29 B |

17:30:31 A | ---- El cliente tiene 3 prestamos vivos y el maximo es 2. Se borran los dos de la prueba (no tienen abono)
17:30:31 A | mysql> SELECT id_prestamos, id_cuentas, importe, fecha_inicio FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
17:30:31 A | +--------------+------------+----------+--------------+
17:30:31 A | | id_prestamos | id_cuentas | importe  | fecha_inicio |
17:30:31 A | +--------------+------------+----------+--------------+
17:30:31 A | |           53 |        344 | 15000.00 | 2026-09-06   |
17:30:31 A | |           83 |        344 |  5000.00 | 2026-11-15   |
17:30:31 A | |           84 |        345 |  7000.00 | 2026-11-15   |
17:30:31 A | +--------------+------------+----------+--------------+
17:30:31 A | 3 rows in set (0.01 sec)
17:30:31 A |
17:30:31 A | mysql> DELETE FROM prestamos WHERE id_clientes = 259 AND fecha_inicio = CURDATE() AND importe IN (5000, 7000);
17:30:31 A | Query OK, 2 rows affected (0.00 sec)
17:30:31 A |

17:30:33 A | ---- PARTE 2. A concede uno en SERIALIZABLE con los pasos de sp_conceder_prestamo (con abono), SIN COMMIT
17:30:33 A | mysql> SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;
17:30:33 A | Query OK, 0 rows affected (0.00 sec)
17:30:33 A |
17:30:33 A | mysql> START TRANSACTION;
17:30:33 A | Query OK, 0 rows affected (0.00 sec)
17:30:33 A |
17:30:33 A | mysql> SELECT saldo INTO @s FROM cuentas WHERE id_cuentas = 344 FOR UPDATE;
17:30:33 A | Query OK, 1 row affected (0.00 sec)
17:30:33 A |
17:30:33 A | mysql> SELECT COUNT(*) AS vivos FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
17:30:33 A | +-------+
17:30:33 A | | vivos |
17:30:33 A | +-------+
17:30:33 A | |     1 |
17:30:33 A | +-------+
17:30:33 A | 1 row in set (0.00 sec)
17:30:33 A |
17:30:33 A | mysql> INSERT INTO prestamos (id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado)
17:30:33 A |     -> VALUES (259, 344, 45, 5000, 7.0, 24, CURDATE(), 'aprobado');
17:30:33 A | Query OK, 1 row affected (0.00 sec)
17:30:33 A |
17:30:33 A | mysql> SET @id = LAST_INSERT_ID();
17:30:33 A | Query OK, 0 rows affected (0.00 sec)
17:30:33 A |
17:30:33 A | mysql> UPDATE cuentas SET saldo = saldo + 5000 WHERE id_cuentas = 344;
17:30:33 A | Query OK, 1 row affected (0.00 sec)
17:30:33 A | Rows matched: 1  Changed: 1  Warnings: 0
17:30:33 A |
17:30:33 A | mysql> INSERT INTO movimientos (id_cuentas, fecha, tipo, importe, saldo_resultante, concepto)
17:30:33 A |     -> VALUES (344, NOW(), 'ingreso', 5000, @s + 5000, CONCAT('Abono prestamo ', @id));
17:30:33 A | Query OK, 1 row affected (0.00 sec)
17:30:33 A |

17:30:35 B | ---- B pide otro para la 345 con sp_conceder_prestamo y se queda esperando
17:30:35 B | mysql> CALL sp_conceder_prestamo(345, 45, 7000, 7.0, 24, @r);

17:30:37 R | ---- (root solo mira) B espera en el COUNT del procedimiento, en SERIALIZABLE
17:30:37 R | mysql> SELECT trx_mysql_thread_id AS conexion, trx_state, trx_isolation_level, LEFT(REPLACE(trx_query, '\n', ' '), 60) AS query FROM information_schema.innodb_trx ORDER BY trx_mysql_thread_id;
17:30:37 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:30:37 R | | conexion | trx_state | trx_isolation_level | query                                                        |
17:30:37 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:30:37 R | |       61 | LOCK WAIT | SERIALIZABLE        | SELECT COUNT(*) INTO v_vivos FROM prestamos WHERE id_cliente |
17:30:37 R | |       63 | RUNNING   | SERIALIZABLE        | NULL                                                         |
17:30:37 R | +----------+-----------+---------------------+--------------------------------------------------------------+
17:30:37 R | 2 rows in set (0.00 sec)
17:30:37 R |

17:30:39 A | ---- A confirma su prestamo
17:30:39 A | mysql> COMMIT;
17:30:39 A | Query OK, 0 rows affected (0.00 sec)
17:30:39 A |
17:30:39 B | Query OK, 0 rows affected (4.01 sec)
17:30:39 B |

17:30:41 B | ---- B ha contado DESPUES del COMMIT de A: ve 2 vivos y no concede. El cliente se queda en 2
17:30:41 B | mysql> SELECT @r;
17:30:41 B | +------------------+
17:30:41 B | | @r               |
17:30:41 B | +------------------+
17:30:41 B | | LIMITE_PRESTAMOS |
17:30:41 B | +------------------+
17:30:41 B | 1 row in set (0.00 sec)
17:30:41 B |
17:30:41 B | mysql> SELECT id_prestamos, id_cuentas, importe, fecha_inicio FROM prestamos WHERE id_clientes = 259 AND estado = 'aprobado';
17:30:41 B | +--------------+------------+----------+--------------+
17:30:41 B | | id_prestamos | id_cuentas | importe  | fecha_inicio |
17:30:41 B | +--------------+------------+----------+--------------+
17:30:41 B | |           53 |        344 | 15000.00 | 2026-09-06   |
17:30:41 B | |           85 |        344 |  5000.00 | 2026-11-15   |
17:30:41 B | +--------------+------------+----------+--------------+
17:30:41 B | 2 rows in set (0.00 sec)
17:30:41 B |
```

## Comprobaciones de M0 al final de todo

```
$ db/m1/como.sh root db/checks/comprobaciones.sql
mysql> -- comprobaciones de que los datos del seed tienen sentido;
Query OK, 0 rows affected (0.00 sec)

mysql> -- lanzar con:;
Query OK, 0 rows affected (0.00 sec)

mysql> --   docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/comprobaciones.sql;
Query OK, 0 rows affected (0.00 sec)

mysql> -- todo lo que pone "tiene que dar 0" si da otra cosa hay algo mal en el seed;
Query OK, 0 rows affected (0.00 sec)

mysql> -- 15/10: con el seed de ahora sale casi todo mal (saldos negativos, iban de 400 bancos distintos etc), avisado a marc;
Query OK, 0 rows affected (0.00 sec)

mysql> -- 16/10: con lo que ha cambiado marc ya sale todo bien;
Query OK, 0 rows affected (0.00 sec)

mysql> -- filas por tabla;
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT 'sucursales' AS tabla, COUNT(*) AS filas FROM sucursales
    -> UNION ALL SELECT 'empleados', COUNT(*) FROM empleados
    -> UNION ALL SELECT 'clientes', COUNT(*) FROM clientes
    -> UNION ALL SELECT 'usuarios', COUNT(*) FROM usuarios
    -> UNION ALL SELECT 'cuentas', COUNT(*) FROM cuentas
    -> UNION ALL SELECT 'tarjetas', COUNT(*) FROM tarjetas
    -> UNION ALL SELECT 'transferencias', COUNT(*) FROM transferencias
    -> UNION ALL SELECT 'movimientos', COUNT(*) FROM movimientos
    -> UNION ALL SELECT 'prestamos', COUNT(*) FROM prestamos
    -> UNION ALL SELECT 'auditoria', COUNT(*) FROM auditoria;
+----------------+-------+
| tabla          | filas |
+----------------+-------+
| sucursales     |     8 |
| empleados      |    53 |
| clientes       |   300 |
| usuarios       |   305 |
| cuentas        |   406 |
| tarjetas       |   340 |
| transferencias |   607 |
| movimientos    | 10112 |
| prestamos      |    82 |
| auditoria      |  1456 |
+----------------+-------+
10 rows in set (0.00 sec)

mysql> -- cuentas con saldo negativo (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS cuentas_saldo_negativo FROM cuentas WHERE saldo < 0;
+------------------------+
| cuentas_saldo_negativo |
+------------------------+
|                      0 |
+------------------------+
1 row in set (0.00 sec)

mysql> -- movimientos que dejan la cuenta en negativo (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_saldo_negativo FROM movimientos WHERE saldo_resultante < 0;
+----------------------------+
| movimientos_saldo_negativo |
+----------------------------+
|                          0 |
+----------------------------+
1 row in set (0.00 sec)

mysql> -- el saldo de la cuenta tiene que ser la suma de sus movimientos (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS saldo_no_cuadra_con_suma
    -> FROM cuentas c
    -> LEFT JOIN (SELECT id_cuentas, SUM(importe) AS total FROM movimientos GROUP BY id_cuentas) m
    ->        ON m.id_cuentas = c.id_cuentas
    -> WHERE c.saldo <> IFNULL(m.total, 0);
+--------------------------+
| saldo_no_cuadra_con_suma |
+--------------------------+
|                        0 |
+--------------------------+
1 row in set (0.01 sec)

mysql> -- y tambien el saldo_resultante del ultimo movimiento (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS saldo_no_cuadra_con_ultimo
    -> FROM cuentas c
    -> WHERE c.saldo <> IFNULL((SELECT m.saldo_resultante FROM movimientos m
    ->                          WHERE m.id_cuentas = c.id_cuentas
    ->                          ORDER BY m.fecha DESC, m.id_movimientos DESC LIMIT 1), 0);
+----------------------------+
| saldo_no_cuadra_con_ultimo |
+----------------------------+
|                          0 |
+----------------------------+
1 row in set (0.01 sec)

mysql> -- pagos con tarjeta sin tarjeta (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS pagos_sin_tarjeta FROM movimientos WHERE tipo = 'pago_tarjeta' AND id_tarjetas IS NULL;
+-------------------+
| pagos_sin_tarjeta |
+-------------------+
|                 0 |
+-------------------+
1 row in set (0.01 sec)

mysql> -- transferencias completadas vs movimientos de transferencia emitida (tienen que ser iguales);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT (SELECT COUNT(*) FROM transferencias WHERE estado = 'completada') AS transf_completadas,
    ->        (SELECT COUNT(*) FROM movimientos WHERE tipo = 'transferencia_emitida') AS mov_transf_emitida;
+--------------------+--------------------+
| transf_completadas | mov_transf_emitida |
+--------------------+--------------------+
|                519 |                519 |
+--------------------+--------------------+
1 row in set (0.00 sec)

mysql> -- transferencias completadas sin su movimiento de cargo en la cuenta origen (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS completadas_sin_cargo
    -> FROM transferencias t
    -> WHERE t.estado = 'completada'
    ->   AND NOT EXISTS (SELECT 1 FROM movimientos m
    ->                   WHERE m.id_transferencias = t.id_transferencias
    ->                     AND m.id_cuentas = t.id_cuentas_origen
    ->                     AND m.importe = -t.importe);
+-----------------------+
| completadas_sin_cargo |
+-----------------------+
|                     0 |
+-----------------------+
1 row in set (0.00 sec)

mysql> -- transferencias internas completadas (destino es un iban nuestro) sin el abono en destino (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS internas_sin_abono
    -> FROM transferencias t
    -> JOIN cuentas d ON d.iban = t.iban_destino
    -> WHERE t.estado = 'completada'
    ->   AND NOT EXISTS (SELECT 1 FROM movimientos m
    ->                   WHERE m.id_transferencias = t.id_transferencias
    ->                     AND m.id_cuentas = d.id_cuentas
    ->                     AND m.importe = t.importe);
+--------------------+
| internas_sin_abono |
+--------------------+
|                  0 |
+--------------------+
1 row in set (0.00 sec)

mysql> -- rechazadas o pendientes que han movido dinero (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS no_completadas_con_movimiento
    -> FROM transferencias t
    -> JOIN movimientos m ON m.id_transferencias = t.id_transferencias
    -> WHERE t.estado <> 'completada';
+-------------------------------+
| no_completadas_con_movimiento |
+-------------------------------+
|                             0 |
+-------------------------------+
1 row in set (0.00 sec)

mysql> -- pagos con tarjeta caducada o con tarjeta de otra cuenta (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> -- ojo con el DATE(), la tarjeta vale todo el dia de la caducidad. sin el DATE salia 1 falso positivo (pago el mismo dia a las 17h);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS pagos_tarjeta_raros
    -> FROM movimientos m
    -> JOIN tarjetas t ON t.id_tarjetas = m.id_tarjetas
    -> WHERE DATE(m.fecha) > t.caducidad OR t.id_cuentas <> m.id_cuentas;
+---------------------+
| pagos_tarjeta_raros |
+---------------------+
|                   0 |
+---------------------+
1 row in set (0.00 sec)

mysql> -- todas las cuentas tendrian que ser del mismo banco (codigo de entidad, posiciones 5-8 del iban);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(DISTINCT SUBSTRING(iban, 5, 4)) AS entidades_distintas FROM cuentas;
+---------------------+
| entidades_distintas |
+---------------------+
|                   1 |
+---------------------+
1 row in set (0.00 sec)

mysql> -- prestamos que empiezan antes de abrir la cuenta (tiene que dar 0);
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS prestamos_antes_de_cuenta
    -> FROM prestamos p JOIN cuentas c ON c.id_cuentas = p.id_cuentas
    -> WHERE p.fecha_inicio < c.fecha_apertura;
+---------------------------+
| prestamos_antes_de_cuenta |
+---------------------------+
|                         0 |
+---------------------------+
1 row in set (0.00 sec)

mysql> -- prestamos amortizados que no les ha dado tiempo a pagarse (tiene que dar 0)  [marc];
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS amortizados_imposibles
    -> FROM prestamos
    -> WHERE estado = 'amortizado' AND DATE_ADD(fecha_inicio, INTERVAL plazo_meses MONTH) > '2026-10-12';
+------------------------+
| amortizados_imposibles |
+------------------------+
|                      0 |
+------------------------+
1 row in set (0.00 sec)
```
