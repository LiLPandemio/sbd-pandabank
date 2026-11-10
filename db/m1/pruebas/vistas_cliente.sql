# Pruebas de las vistas de cliente. Es el MISMO fichero para cliente.demo y para
# anabelen.garcia969, y cada uno tiene que ver solo lo suyo:
#   db/m1/como.sh cliente.demo db/m1/pruebas/vistas_cliente.sql
#   db/m1/como.sh anabelen.garcia969 db/m1/pruebas/vistas_cliente.sql

SELECT USER(), CURRENT_USER();

#Sus cuentas
SELECT id_cuentas, iban, tipo, saldo, estado, sucursal FROM v_mis_cuentas;

#Pidiendo cuentas de los dos clientes (1 = cliente.demo, 4-6 = anabelen) solo salen las propias
SELECT id_cuentas, iban FROM v_mis_cuentas WHERE id_cuentas IN (1, 4, 5, 6);

#Su extracto, resumido por cuenta y los 3 ultimos movimientos
SELECT iban, COUNT(*) AS movimientos, MIN(fecha) AS desde, MAX(fecha) AS hasta FROM v_mis_movimientos GROUP BY iban;
SELECT fecha, tipo, importe, saldo_resultante, concepto FROM v_mis_movimientos ORDER BY fecha DESC, id_movimientos DESC LIMIT 3;

#Lo que TIENE que fallar: las tablas, las vistas de otros roles y tocar el saldo por la vista
SELECT * FROM cuentas LIMIT 1;
SELECT * FROM movimientos LIMIT 1;
SELECT * FROM v_mis_clientes;
SELECT * FROM v_clientes_publico LIMIT 1;
UPDATE v_mis_cuentas SET saldo = 1000000;

SHOW GRANTS;
