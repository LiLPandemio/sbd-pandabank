# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_admin con admin.demo (sistemas, empleado 51). admin de la APP, no de mysql.
# lo lanza db/m2/pruebas/roles.sh (el bloqueo de anabelen y lo que ve ella mientras tanto va en roles.sh)

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
SELECT usuario, rol, activo, intentos_fallidos FROM v_usuarios_app WHERE usuario IN ('cliente.demo', 'anabelen.garcia969');
#resetear los intentos fallidos de un usuario (UPDATE de una columna que si tiene)
UPDATE v_usuarios_app SET intentos_fallidos = 0 WHERE usuario = 'cliente.demo';
SELECT accion, COUNT(*) AS veces FROM v_auditoria WHERE accion IN ('ALTA_USUARIO', 'BLOQUEO_USUARIO') GROUP BY accion;

#---------- lo que TIENE que fallar ----------
#cambiar el rol o el nombre de un usuario (1143, columnas que no tiene)
UPDATE v_usuarios_app SET rol = 'admin' WHERE usuario = 'cliente.demo';
UPDATE v_usuarios_app SET usuario = 'otro.nombre' WHERE usuario = 'cliente.demo';
#la contraseña no esta en la vista (1054, filtro de columnas) y la tabla no la puede leer (1142)
SELECT contraseña FROM v_usuarios_app LIMIT 1;
SELECT COUNT(*) FROM usuarios;
#datos de clientes (1142)
SELECT COUNT(*) FROM v_clientes_publico;
SELECT COUNT(*) FROM v_mis_cuentas;
#es admin de la app y no de mysql: no crea cuentas (1227)
CREATE USER 'colado'@'localhost' IDENTIFIED BY 'Colado_Prueba_2026x';

SHOW GRANTS;
