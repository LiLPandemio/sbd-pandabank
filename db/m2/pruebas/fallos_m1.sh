#!/usr/bin/env bash
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Los fallos de la revision de M1 que se arreglan en M2, probados de verdad y no contados.
# Es el MISMO script para el antes (etiqueta M1 levantada desde cero) y el despues (M2):
#   db/m2/pruebas/fallos_m1.sh
#
# OJITO: en M1 la parte de la cuenta de la app REDEFINE v_mis_cuentas de verdad (es el ataque) y
# borra una fila de auditoria. Despues de lanzarlo en M1 hay que levantar desde cero. Por eso va
# la ultima. En M2 no puede hacer nada de eso, que es justo lo que se prueba

set -euo pipefail
cd "$(dirname "$0")/../../.."                           #Raiz del repo
como=db/m1/como.sh

#Como como.sh pero con la pass que le digas. Para las cuentas trampa, que son de usar y tirar
#(se crean y se borran aqui mismo) y la pass da igual mientras cumpla la politica de M2
entra() {
    docker compose exec -T db sh -c "MYSQL_PWD='$2' mysql -u\"$1\" --default-character-set=utf8mb4 -t -vvv --force --unbuffered pandabank 2>&1" \
        | awk -f db/m1/consola.awk
}
pass_trampa='Suplanta_Prueba_2026x'

echo "########## suplantacion del filtro de las vistas de filas ##########"
#Tres cuentas de MySQL que NO son cliente.demo pero se le parecen: en mayusculas, con tilde y con una
#@ en el nombre. En M1 el filtro es SUBSTRING_INDEX(USER(), '@', 1) con utf8mb4_0900_ai_ci, que no
#distingue mayusculas ni tildes y corta en la PRIMERA @. Se les da lo mismo que a un cliente
$como root <<SQL
CREATE USER 'CLIENTE.DEMO'@'localhost' IDENTIFIED BY '$pass_trampa';
CREATE USER 'clíente.demo'@'localhost' IDENTIFIED BY '$pass_trampa';
CREATE USER 'cliente.demo@x'@'localhost' IDENTIFIED BY '$pass_trampa';
GRANT SELECT ON pandabank.v_mis_cuentas TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
GRANT SELECT ON pandabank.v_mis_movimientos TO 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
SQL
for u in 'CLIENTE.DEMO' 'clíente.demo' 'cliente.demo@x'; do
    echo
    echo "---------- $u ----------"
    entra "$u" "$pass_trampa" <<'SQL'
SELECT USER(), CURRENT_USER();
SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
SQL
done
echo
echo "---------- el cliente.demo de verdad, para comparar ----------"
$como cliente.demo <<'SQL'
SELECT USER(), CURRENT_USER();
SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
SELECT COUNT(*) AS movimientos_que_ve FROM v_mis_movimientos;
SQL
echo
#DROP USER si se lleva sus GRANT (no como DROP VIEW, ver M1)
$como root <<'SQL'
DROP USER 'CLIENTE.DEMO'@'localhost', 'clíente.demo'@'localhost', 'cliente.demo@x'@'localhost';
SELECT COUNT(*) AS grants_que_quedan FROM mysql.tables_priv WHERE User IN ('CLIENTE.DEMO', 'clíente.demo', 'cliente.demo@x');
SQL

echo
echo "########## la cuenta de la app hace lo que quiere con la BD (va la ultima) ##########"
#En M1 la imagen de mysql le da ALL sobre pandabank por ser MYSQL_USER
$como app <<'SQL'
SELECT CURRENT_USER();
SHOW GRANTS;
#Leer las tablas sin pasar por ninguna vista
SELECT COUNT(*) AS cuentas, SUM(saldo) AS saldo_total FROM cuentas;
#Tapar el rastro (T12 de M0)
DELETE FROM auditoria WHERE id_auditoria = 1;
#Y el gordo: redefinir una vista de seguridad. Los GRANT de los clientes van por NOMBRE, asi que siguen valiendo con la vista nueva
CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT id_cuentas, iban, tipo, saldo, estado, fecha_apertura, 'da igual' AS sucursal FROM cuentas;
SQL
echo
echo "---------- y ahora cliente.demo consulta SU vista ----------"
$como cliente.demo <<'SQL'
SELECT COUNT(*) AS cuentas_que_ve, SUM(saldo) AS saldo_que_ve FROM v_mis_cuentas;
SQL
