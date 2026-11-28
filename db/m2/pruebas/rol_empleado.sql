# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_empleado (ventanilla) con nmateos5, cajero de la sucursal 1 (empleado 5).
# lo lanza db/m2/pruebas/roles.sh

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
#ficha minima de los clientes (sin DNI ni contacto) y el directorio de la plantilla
SELECT * FROM v_clientes_publico WHERE id_clientes IN (1, 4, 39);
SELECT * FROM v_empleados_directorio WHERE id_empleados IN (1, 2, 5);

#---------- lo que TIENE que fallar ----------
#lo del gestor: sus clientes y conceder prestamos (1142 y 1370)
SELECT COUNT(*) FROM v_mis_clientes;
CALL sp_gestor_conceder_prestamo(47, 6000, 6.5, 48, @r);
#lo de los clientes y las tablas (1142)
SELECT COUNT(*) FROM v_mis_cuentas;
SELECT COUNT(*) FROM clientes;
#el DNI no esta en la vista (1054). no es un tema de privilegios, es el filtro de columnas de M1
SELECT dni FROM v_clientes_publico LIMIT 1;

SHOW GRANTS;
