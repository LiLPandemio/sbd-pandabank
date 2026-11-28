# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_cliente. el MISMO fichero para cliente.demo (cliente 1, cuenta 1) y anabelen.garcia969
# (cliente 4, cuentas 4, 5 y 6), como en M1, y cada uno tiene que ver y poder hacer solo lo suyo.
# lo lanza db/m2/pruebas/roles.sh
# errores que tienen que salir: 1142 sin privilegio sobre la tabla o vista, 1370 sin EXECUTE,
# 1227 privilegio global, 3530 rol que no tiene. CUENTA_NO_AUTORIZADA es la comprobacion del procedimiento

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
#sus cuentas y su extracto
SELECT id_cuentas, iban, saldo FROM v_mis_cuentas;
SELECT COUNT(*) AS movimientos FROM v_mis_movimientos;

#1 euro desde la cuenta 1 (de cliente.demo) a la 4 y otro desde la 4 (de anabelen) a la 1.
#a cada uno solo le sale la suya, la otra CUENTA_NO_AUTORIZADA (no es un error de mysql, es el procedimiento)
CALL sp_cliente_transferencia(1, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 1, 'Prueba rol_cliente', @r);
SELECT @r AS desde_la_1;
CALL sp_cliente_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Prueba rol_cliente', @r);
SELECT @r AS desde_la_4;
SELECT id_cuentas, saldo FROM v_mis_cuentas;

#---------- lo que TIENE que fallar ----------
#las tablas (1142)
SELECT COUNT(*) FROM cuentas;
SELECT COUNT(*) FROM movimientos;
#vistas de otros roles (1142)
SELECT COUNT(*) FROM v_mis_clientes;
SELECT COUNT(*) FROM v_clientes_publico;
SELECT COUNT(*) FROM v_auditoria;
#la transferencia de M1, que no mira de quien es la cuenta (1370)
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Por la de M1', @r);
#tocar el saldo por su vista (1142)
UPDATE v_mis_cuentas SET saldo = 1000000;
#subir de privilegios: ponerse otro rol (3530), crear cuentas (1227), darse permisos (1142),
#sacar datos a un fichero (1227, hace falta FILE) y mirar las cuentas de mysql (1142)
SET ROLE 'rol_admin'@'localhost';
CREATE USER 'colado'@'localhost' IDENTIFIED BY 'Colado_Prueba_2026x';
GRANT SELECT ON pandabank.cuentas TO CURRENT_USER();
SELECT * FROM v_mis_cuentas INTO OUTFILE '/var/lib/mysql-files/mis_cuentas.csv';
SELECT user, host FROM mysql.user;

SHOW GRANTS;
