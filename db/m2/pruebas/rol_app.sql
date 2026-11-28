# +-----------------------------------------------------------------------+
# |  @author     Adria Vidosa (Aty)                                       |
# |  @email      adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# pruebas de rol_app con la cuenta de la app (MYSQL_USER, pandabank_app). en M1 tenia ALL sobre pandabank,
# ahora solo lo del login de M3. lo lanza db/m2/pruebas/roles.sh

SELECT CURRENT_USER(), CURRENT_ROLE();

#---------- lo que TIENE que funcionar ----------
#login: leer el hash y el estado del usuario, apuntar el login y dejar registro
SELECT id_usuarios, usuario, LEFT(contraseña, 12) AS hash, rol, activo, intentos_fallidos FROM usuarios WHERE usuario = 'cliente.demo';
UPDATE usuarios SET intentos_fallidos = 0, ultimo_login = NOW() WHERE usuario = 'cliente.demo';
INSERT INTO auditoria (id_usuarios, accion, tabla_afectada, id_registro, ip, detalle)
VALUES (54, 'LOGIN_OK', 'usuarios', 54, '127.0.0.1', 'Prueba de rol_app (M2)');

#---------- lo que TIENE que fallar ----------
#columnas de usuarios que no son del login. Con * pide columnas que no tiene y salta a nivel de tabla (1142), con el UPDATE a nivel de columna (1143)
SELECT * FROM usuarios WHERE usuario = 'cliente.demo';
UPDATE usuarios SET rol = 'admin' WHERE usuario = 'cliente.demo';
#tapar el rastro: borrar o cambiar el registro (1142)
DELETE FROM auditoria WHERE id_auditoria = 1;
UPDATE auditoria SET detalle = 'nada que ver' WHERE id_auditoria = 1;
#datos y procedimientos (1142 y 1370)
SELECT COUNT(*) FROM cuentas;
SELECT COUNT(*) FROM v_mis_cuentas;
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 1, 'Desde la app', @r);
#y lo de M1: redefinir una vista de seguridad (1142)
CREATE OR REPLACE VIEW v_mis_cuentas AS SELECT id_usuarios, usuario FROM usuarios;

SHOW GRANTS;
