# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_director con mledesma1, director de la sucursal 1 (empleado 1).
# rol_director hereda rol_gestor (y este rol_empleado). lo lanza db/m2/pruebas/roles.sh
# cuentas: la 13 es del cliente 10 (gestor 3, su sucursal). la 1 es de cliente.demo, que lo lleva el gestor 34 (sucursal 6)

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
#todos los clientes de su sucursal, por gestor
SELECT gestor, COUNT(*) AS clientes, SUM(saldo_total) AS saldo_total FROM v_clientes_sucursal GROUP BY gestor ORDER BY gestor;
#como gestor no lleva a nadie, la vista heredada le sale vacia
SELECT COUNT(*) AS clientes_propios FROM v_mis_clientes;
#prestamo a un cliente de un gestor de su sucursal
CALL sp_gestor_conceder_prestamo(13, 6000, 6.5, 48, @r);
SELECT @r AS cliente_de_su_sucursal;

#---------- lo que TIENE que fallar ----------
#cliente de otra sucursal: CLIENTE_NO_ASIGNADO (el procedimiento)
CALL sp_gestor_conceder_prestamo(1, 6000, 6.5, 48, @r);
SELECT @r AS cliente_de_otra_sucursal;
#tablas, registro y gestion de usuarios (1142)
SELECT COUNT(*) FROM clientes;
SELECT COUNT(*) FROM v_auditoria;
SELECT COUNT(*) FROM v_usuarios_app;

SHOW GRANTS;
