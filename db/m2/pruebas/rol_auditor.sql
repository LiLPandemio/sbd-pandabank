# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_auditor con auditor.demo (servicios centrales, empleado 49). solo lectura.
# lo lanza db/m2/pruebas/roles.sh

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
#el registro: que hay, y el intento de fuerza bruta del seed (T08 de M0)
SELECT accion, COUNT(*) AS veces FROM v_auditoria GROUP BY accion ORDER BY veces DESC;
SELECT ip, COUNT(*) AS intentos, MIN(fecha) AS desde, MAX(fecha) AS hasta FROM v_auditoria
WHERE accion = 'LOGIN_FAIL' AND usuario IS NULL GROUP BY ip;
#la integridad de los datos, solo recuentos (todo a 0)
SELECT * FROM v_control_integridad;

#---------- lo que TIENE que fallar ----------
#tocar el registro, ni por la vista ni por la tabla (1142)
DELETE FROM v_auditoria WHERE id_auditoria = 1;
UPDATE v_auditoria SET detalle = 'nada que ver' WHERE id_auditoria = 1;
SELECT COUNT(*) FROM auditoria;
#datos de clientes y gestion de usuarios (1142)
SELECT COUNT(*) FROM v_mis_clientes;
SELECT COUNT(*) FROM v_usuarios_app;
SELECT COUNT(*) FROM cuentas;

SHOW GRANTS;
