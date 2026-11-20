#!/usr/bin/env bash
# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio)                                |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Todas las pruebas de las vistas seguidas, cada una con su usuario de MySQL de verdad.
#   db/m1/pruebas/vistas.sh
# No cambia ningun dato (el bloqueo de anabelen se deshace al final)

set -euo pipefail
cd "$(dirname "$0")/../../.."                           #Raiz del repo
como=db/m1/como.sh

echo "########## cliente.demo ##########"
$como cliente.demo db/m1/pruebas/vistas_cliente.sql

echo
echo "########## anabelen.garcia969 (mismo fichero) ##########"
$como anabelen.garcia969 db/m1/pruebas/vistas_cliente.sql

echo
echo "########## empleado.demo (gestor) ##########"
$como empleado.demo db/m1/pruebas/vistas_gestor.sql

echo
echo "########## root ##########"
$como root db/m1/pruebas/vistas_root.sql

echo
echo "########## usuario de la app bloqueado = no ve nada ##########"
echo "UPDATE usuarios SET activo = 0 WHERE usuario = 'anabelen.garcia969';" | $como root
echo "SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;" | $como anabelen.garcia969
echo "UPDATE usuarios SET activo = 1 WHERE usuario = 'anabelen.garcia969';" | $como root
echo "SELECT COUNT(*) AS cuentas_que_ve FROM v_mis_cuentas;" | $como anabelen.garcia969

echo
echo "########## por que USER() y no CURRENT_USER() ##########"
#Vista de usar y tirar, DEFINER como las de verdad. M2: las cuentas de prueba ya son @'localhost' y no @'%'
$como root <<'SQL'
CREATE VIEW v_prueba_quien AS SELECT CURRENT_USER() AS current_user_dentro, USER() AS user_dentro;
GRANT SELECT ON v_prueba_quien TO 'cliente.demo'@'localhost';
SQL
echo "SELECT CURRENT_USER() AS current_user_fuera, v.* FROM v_prueba_quien v;" | $como cliente.demo
#OJITO: DROP VIEW NO quita los GRANT de la vista, se quedan en mysql.tables_priv. Si otro dia alguien
#crea una vista con el mismo nombre, cliente.demo ya la puede leer. Primero REVOKE y luego DROP
$como root <<'SQL'
REVOKE SELECT ON v_prueba_quien FROM 'cliente.demo'@'localhost';
DROP VIEW v_prueba_quien;
SELECT COUNT(*) AS grants_huerfanos FROM mysql.tables_priv WHERE Table_name = 'v_prueba_quien';
SQL
