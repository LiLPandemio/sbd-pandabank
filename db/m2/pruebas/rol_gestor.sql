# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_gestor con empleado.demo, gestor de la sucursal 1 (empleado 2).
# rol_gestor hereda rol_empleado. lo lanza db/m2/pruebas/roles.sh
# cuentas que se usan (seed, semilla 2026): la 47 es del cliente 39, que lleva empleado.demo. la 13 es del
# cliente 10, que lo lleva el gestor 3 (emaza3, misma sucursal)

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
#lo heredado de ventanilla
SELECT COUNT(*) AS clientes_ficha_publica FROM v_clientes_publico;
#sus clientes
SELECT id_clientes, nombre, apellidos, n_cuentas, saldo_total FROM v_mis_clientes;
#prestamo a su cliente 39 en la cuenta 47
CALL sp_gestor_conceder_prestamo(47, 6000, 6.5, 48, @r);
SELECT @r AS cliente_suyo;

#---------- lo que TIENE que fallar ----------
#prestamo a un cliente que no lleva: CLIENTE_NO_ASIGNADO (el procedimiento, no mysql)
CALL sp_gestor_conceder_prestamo(13, 6000, 6.5, 48, @r);
SELECT @r AS cliente_de_otro_gestor;
#la de M1, que deja poner el id de cualquier empleado (1370)
CALL sp_conceder_prestamo(13, 3, 6000, 6.5, 48, @r);
#lo del director, las tablas y lo de los clientes (1142)
SELECT COUNT(*) FROM v_clientes_sucursal;
SELECT COUNT(*) FROM prestamos;
SELECT COUNT(*) FROM v_mis_cuentas;

SHOW GRANTS;
