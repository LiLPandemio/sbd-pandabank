-- comprobaciones de que los datos del seed tienen sentido
-- lanzar con:
--   docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" pandabank' < db/checks/comprobaciones.sql
-- todo lo que pone "tiene que dar 0" si da otra cosa hay algo mal en el seed
-- 15/10: con el seed de ahora sale casi todo mal (saldos negativos, iban de 400 bancos distintos etc), avisado a marc

-- filas por tabla
SELECT 'sucursales' AS tabla, COUNT(*) AS filas FROM sucursales
UNION ALL SELECT 'empleados', COUNT(*) FROM empleados
UNION ALL SELECT 'clientes', COUNT(*) FROM clientes
UNION ALL SELECT 'usuarios', COUNT(*) FROM usuarios
UNION ALL SELECT 'cuentas', COUNT(*) FROM cuentas
UNION ALL SELECT 'tarjetas', COUNT(*) FROM tarjetas
UNION ALL SELECT 'transferencias', COUNT(*) FROM transferencias
UNION ALL SELECT 'movimientos', COUNT(*) FROM movimientos
UNION ALL SELECT 'prestamos', COUNT(*) FROM prestamos
UNION ALL SELECT 'auditoria', COUNT(*) FROM auditoria;

-- cuentas con saldo negativo (tiene que dar 0)
SELECT COUNT(*) AS cuentas_saldo_negativo FROM cuentas WHERE saldo < 0;

-- movimientos que dejan la cuenta en negativo (tiene que dar 0)
SELECT COUNT(*) AS movimientos_saldo_negativo FROM movimientos WHERE saldo_resultante < 0;

-- el saldo de la cuenta tiene que ser la suma de sus movimientos (tiene que dar 0)
SELECT COUNT(*) AS saldo_no_cuadra_con_suma
FROM cuentas c
LEFT JOIN (SELECT id_cuentas, SUM(importe) AS total FROM movimientos GROUP BY id_cuentas) m
       ON m.id_cuentas = c.id_cuentas
WHERE c.saldo <> IFNULL(m.total, 0);

-- y tambien el saldo_resultante del ultimo movimiento (tiene que dar 0)
SELECT COUNT(*) AS saldo_no_cuadra_con_ultimo
FROM cuentas c
WHERE c.saldo <> IFNULL((SELECT m.saldo_resultante FROM movimientos m
                         WHERE m.id_cuentas = c.id_cuentas
                         ORDER BY m.fecha DESC, m.id_movimientos DESC LIMIT 1), 0);

-- pagos con tarjeta sin tarjeta (tiene que dar 0)
SELECT COUNT(*) AS pagos_sin_tarjeta FROM movimientos WHERE tipo = 'pago_tarjeta' AND id_tarjetas IS NULL;

-- transferencias completadas vs movimientos de transferencia emitida (tienen que ser iguales)
SELECT (SELECT COUNT(*) FROM transferencias WHERE estado = 'completada') AS transf_completadas,
       (SELECT COUNT(*) FROM movimientos WHERE tipo = 'transferencia_emitida') AS mov_transf_emitida;

-- todas las cuentas tendrian que ser del mismo banco (codigo de entidad, posiciones 5-8 del iban)
SELECT COUNT(DISTINCT SUBSTRING(iban, 5, 4)) AS entidades_distintas FROM cuentas;

-- prestamos que empiezan antes de abrir la cuenta (tiene que dar 0)
SELECT COUNT(*) AS prestamos_antes_de_cuenta
FROM prestamos p JOIN cuentas c ON c.id_cuentas = p.id_cuentas
WHERE p.fecha_inicio < c.fecha_apertura;
