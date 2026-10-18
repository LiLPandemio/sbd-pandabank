-- comprobaciones de que los datos del seed tienen sentido
-- lanzar con:
--   docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/comprobaciones.sql
-- todo lo que pone "tiene que dar 0" si da otra cosa hay algo mal en el seed
-- 15/10: con el seed de ahora sale casi todo mal (saldos negativos, iban de 400 bancos distintos etc), avisado a marc
-- 16/10: con lo que ha cambiado marc ya sale todo bien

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

-- transferencias completadas sin su movimiento de cargo en la cuenta origen (tiene que dar 0)
SELECT COUNT(*) AS completadas_sin_cargo
FROM transferencias t
WHERE t.estado = 'completada'
  AND NOT EXISTS (SELECT 1 FROM movimientos m
                  WHERE m.id_transferencias = t.id_transferencias
                    AND m.id_cuentas = t.id_cuentas_origen
                    AND m.importe = -t.importe);

-- transferencias internas completadas (destino es un iban nuestro) sin el abono en destino (tiene que dar 0)
SELECT COUNT(*) AS internas_sin_abono
FROM transferencias t
JOIN cuentas d ON d.iban = t.iban_destino
WHERE t.estado = 'completada'
  AND NOT EXISTS (SELECT 1 FROM movimientos m
                  WHERE m.id_transferencias = t.id_transferencias
                    AND m.id_cuentas = d.id_cuentas
                    AND m.importe = t.importe);

-- rechazadas o pendientes que han movido dinero (tiene que dar 0)
SELECT COUNT(*) AS no_completadas_con_movimiento
FROM transferencias t
JOIN movimientos m ON m.id_transferencias = t.id_transferencias
WHERE t.estado <> 'completada';

-- pagos con tarjeta caducada o con tarjeta de otra cuenta (tiene que dar 0)
-- ojo con el DATE(), la tarjeta vale todo el dia de la caducidad. sin el DATE salia 1 falso positivo (pago el mismo dia a las 17h)
SELECT COUNT(*) AS pagos_tarjeta_raros
FROM movimientos m
JOIN tarjetas t ON t.id_tarjetas = m.id_tarjetas
WHERE DATE(m.fecha) > t.caducidad OR t.id_cuentas <> m.id_cuentas;

-- todas las cuentas tendrian que ser del mismo banco (codigo de entidad, posiciones 5-8 del iban)
SELECT COUNT(DISTINCT SUBSTRING(iban, 5, 4)) AS entidades_distintas FROM cuentas;

-- prestamos que empiezan antes de abrir la cuenta (tiene que dar 0)
SELECT COUNT(*) AS prestamos_antes_de_cuenta
FROM prestamos p JOIN cuentas c ON c.id_cuentas = p.id_cuentas
WHERE p.fecha_inicio < c.fecha_apertura;

-- prestamos amortizados que no les ha dado tiempo a pagarse (tiene que dar 0)  [marc]
SELECT COUNT(*) AS amortizados_imposibles
FROM prestamos
WHERE estado = 'amortizado' AND DATE_ADD(fecha_inicio, INTERVAL plazo_meses MONTH) > '2026-10-12';
