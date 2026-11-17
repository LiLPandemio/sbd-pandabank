<!--
+-----------------------------------------------------------------------+
|  @author     Marc Moreno (LiLPandemio)                                |
|  @email      marc.moreno@estudiant.enti.cat                           |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Evidencias M2: fallos de M1 antes y después

Salida completa de "db/m2/pruebas/fallos_m1.sh", que reproduce los fallos de la revisión de M1 que se arreglan en M2:

- Suplantación del filtro de identidad de las vistas de filas ("CLIENTE.DEMO", "clíente.demo" y "cliente.demo@x").
- IBAN con espacios en "sp_transferencia".
- La cuenta de la app con ALL sobre "pandabank": lee las tablas, borra auditoría y redefine una vista de seguridad.

Es el mismo script en los dos casos. El antes es el código de la etiqueta M1 levantado desde cero el 08/12/2026, justo después del checklist CIS de [cis.md](cis.md). En M1 la última parte redefine "v_mis_cuentas" de verdad, por lo que después se tira el volumen.

Volver al informe: [SBD_GrupoX_M2.md](../SBD_GrupoX_M2.md)

## Antes (M1)

```
$ db/m2/pruebas/fallos_m1.sh
########## suplantacion del filtro de las vistas de filas ##########
mysql> CREATE USER 'CLIENTE.DEMO'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> CREATE USER 'clíente.demo'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.01 sec)

mysql> CREATE USER 'cliente.demo@x'@'localhost' IDENTIFIED BY 'Suplanta_Prueba_2026x';
Query OK, 0 rows affected (0.00 sec)

mysql> GRANT SELECT ON pandabank.v_mis_cuentas TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected, 3 warnings (0.01 sec)

mysql> GRANT SELECT ON pandabank.v_mis_movimientos TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected, 3 warnings (0.00 sec)


---------- CLIENTE.DEMO ----------
mysql> SELECT USER(), CURRENT_USER();
+------------------------+------------------------+
| USER()                 | CURRENT_USER()         |
+------------------------+------------------------+
| CLIENTE.DEMO@localhost | CLIENTE.DEMO@localhost |
+------------------------+------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


---------- clíente.demo ----------
mysql> SELECT USER(), CURRENT_USER();
+-------------------------+-------------------------+
| USER()                  | CURRENT_USER()          |
+-------------------------+-------------------------+
| clíente.demo@localhost  | clíente.demo@localhost  |
+-------------------------+-------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


---------- cliente.demo@x ----------
mysql> SELECT USER(), CURRENT_USER();
+--------------------------+--------------------------+
| USER()                   | CURRENT_USER()           |
+--------------------------+--------------------------+
| cliente.demo@x@localhost | cliente.demo@x@localhost |
+--------------------------+--------------------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


---------- el cliente.demo de verdad, para comparar ----------
mysql> SELECT USER(), CURRENT_USER();
+------------------------+----------------+
| USER()                 | CURRENT_USER() |
+------------------------+----------------+
| cliente.demo@localhost | cliente.demo@% |
+------------------------+----------------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
+------------+--------------------------+-------+
| id_cuentas | iban                     | saldo |
+------------+--------------------------+-------+
|          1 | ES5090260475205139547211 |  4.47 |
+------------+--------------------------+-------+
1 row in set (0.00 sec)

mysql> SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
+--------------------+
| movimientos_que_ve |
+--------------------+
|                  6 |
+--------------------+
1 row in set (0.00 sec)


mysql> DROP USER 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
Query OK, 0 rows affected (0.00 sec)

mysql> SELECT COUNT(*) AS grants_que_quedan FROM mysql.tables_priv WHERE User IN ('CLIENTE.DEMO', 'clíente.demo', 'cliente.demo@x');
+-------------------+
| grants_que_quedan |
+-------------------+
|                 0 |
+-------------------+
1 row in set (0.00 sec)


########## IBAN con espacios en sp_transferencia ##########
mysql> SELECT id_cuentas, saldo FROM cuentas WHERE id_cuentas IN (1, 4);
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          1 |     4.47 |
|          4 | 12795.47 |
+------------+----------+
2 rows in set (0.00 sec)

mysql> CALL sp_transferencia(4, 'ES50 9026 0475 2051 3954 7211', 'Salomé Álvarez Viñas', 10, 'IBAN con espacios', @r);
Query OK, 0 rows affected (0.01 sec)

mysql> SELECT @r;
+---------+
| @r      |
+---------+
| SUCCESS |
+---------+
1 row in set (0.00 sec)

mysql> SELECT id_transferencias, iban_destino, importe, estado FROM transferencias ORDER BY id_transferencias DESC LIMIT 1;
+-------------------+-------------------------------+---------+------------+
| id_transferencias | iban_destino                  | importe | estado     |
+-------------------+-------------------------------+---------+------------+
|               601 | ES50 9026 0475 2051 3954 7211 |   10.00 | completada |
+-------------------+-------------------------------+---------+------------+
1 row in set (0.00 sec)

#movimientos de esa transferencia: si es interna tiene que haber 2 (cargo y abono)
mysql> SELECT id_cuentas, tipo, importe FROM movimientos WHERE id_transferencias = (SELECT MAX(id_transferencias) FROM transferencias);
+------------+-----------------------+---------+
| id_cuentas | tipo                  | importe |
+------------+-----------------------+---------+
|          4 | transferencia_emitida |  -10.00 |
+------------+-----------------------+---------+
1 row in set (0.00 sec)

mysql> SELECT id_cuentas, saldo FROM cuentas WHERE id_cuentas IN (1, 4);
+------------+----------+
| id_cuentas | saldo    |
+------------+----------+
|          1 |     4.47 |
|          4 | 12785.47 |
+------------+----------+
2 rows in set (0.00 sec)


########## la cuenta de la app hace lo que quiere con la BD (va la ultima) ##########
mysql> SELECT CURRENT_USER();
+-----------------+
| CURRENT_USER()  |
+-----------------+
| pandabank_app@% |
+-----------------+
1 row in set (0.00 sec)

mysql> SHOW GRANTS;
+--------------------------------------------------------------+
| Grants for pandabank_app@%                                   |
+--------------------------------------------------------------+
| GRANT USAGE ON *.* TO `pandabank_app`@`%`                    |
| GRANT ALL PRIVILEGES ON `pandabank`.* TO `pandabank_app`@`%` |
+--------------------------------------------------------------+
2 rows in set (0.00 sec)

#Leer las tablas sin pasar por ninguna vista
mysql> SELECT COUNT(*) AS cuentas, SUM(saldo) AS saldo_total FROM cuentas;
+---------+-------------+
| cuentas | saldo_total |
+---------+-------------+
|     406 |  4252745.04 |
+---------+-------------+
1 row in set (0.00 sec)

#Tapar el rastro (T12 de M0)
mysql> DELETE FROM auditoria WHERE id_auditoria = 1;
Query OK, 1 row affected (0.01 sec)

#Y el gordo: redefinir una vista de seguridad. Los GRANT de los clientes van por NOMBRE, asi que siguen valiendo con la vista nueva
mysql> CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT id_cuentas, iban, tipo, saldo, estado, fecha_apertura, 'da igual' AS sucursal FROM cuentas;
Query OK, 0 rows affected (0.01 sec)


---------- y ahora cliente.demo consulta SU vista ----------
mysql> SELECT COUNT(*) AS cuentas_que_ve, SUM(saldo) AS saldo_que_ve FROM v_mis_cuentas;
+----------------+--------------+
| cuentas_que_ve | saldo_que_ve |
+----------------+--------------+
|            406 |   4252745.04 |
+----------------+--------------+
1 row in set (0.00 sec)

```
