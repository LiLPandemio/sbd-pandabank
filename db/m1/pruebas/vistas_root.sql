# Las vistas de filas vistas desde root, para comparar con lo que ven los usuarios de prueba
#   db/m1/como.sh root db/m1/pruebas/vistas_root.sql

#root no es usuario de la app, por lo que las vistas de filas no le devuelven nada (las tablas si)
SELECT (SELECT COUNT(*) FROM cuentas)           AS tabla_cuentas,
       (SELECT COUNT(*) FROM v_mis_cuentas)     AS v_mis_cuentas,
       (SELECT COUNT(*) FROM v_mis_movimientos) AS v_mis_movimientos,
       (SELECT COUNT(*) FROM v_mis_clientes)    AS v_mis_clientes;

#Las 5 vistas son DEFINER (se ejecutan con los permisos de root, por eso al usuario le basta con SELECT sobre la vista)
SELECT table_name, definer, security_type FROM information_schema.views WHERE table_schema = DATABASE();

#Usuarios de prueba que hay
SELECT user, host FROM mysql.user WHERE user IN ('cliente.demo', 'anabelen.garcia969', 'empleado.demo');
