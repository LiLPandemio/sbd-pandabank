# Pruebas de sp_transferencia y sp_conceder_prestamo con fallos provocados. Como root:
#   db/m1/como.sh root db/m1/pruebas/transacciones.sql
#   db/m1/como.sh root db/checks/comprobaciones.sql          -> y despues, que todo siga cuadrando
# root porque el trigger del fallo a mitad necesita SUPER (con el binlog activo el usuario de la
# app no puede crear triggers, error 1419)
#
# OJITO: los 3 casos que van bien SI cambian datos (2 transferencias y 1 prestamo de prueba).
# Para volver a los datos del seed: docker compose run --rm seed python generar_datos.py --force
#
# Cuentas que se usan (datos del seed, semilla 2026):
#   1   cliente.demo, corriente, casi sin saldo        4, 5, 6   anabelen.garcia969
#   395 bloqueada                                      60        cliente 49, que ya tiene 2 prestamos vivos

#-------------------------------------------------------------------------
# FOTO DE ANTES
#-------------------------------------------------------------------------
CREATE TEMPORARY TABLE foto_cuentas AS SELECT id_cuentas, saldo FROM cuentas;
CREATE TEMPORARY TABLE foto_filas AS
SELECT (SELECT COUNT(*) FROM transferencias) AS transferencias,
       (SELECT COUNT(*) FROM movimientos)    AS movimientos,
       (SELECT COUNT(*) FROM prestamos)      AS prestamos,
       (SELECT SUM(saldo) FROM cuentas)      AS saldo_total;
SELECT * FROM foto_filas;
SELECT id_cuentas, saldo, estado FROM cuentas WHERE id_cuentas IN (1, 4, 5, 6, 60, 395);

CREATE TEMPORARY TABLE resultados (n INT AUTO_INCREMENT PRIMARY KEY, caso VARCHAR(60), esperado VARCHAR(64), resultado VARCHAR(64));

#Trigger SOLO para las pruebas: si la sesion pone @fallo_provocado = 1 peta el INSERT del abono
#(movimiento con importe > 0). El cargo (importe < 0) pasa, por lo que el fallo es A MITAD
DELIMITER //
CREATE TRIGGER trg_prueba_fallo_abono BEFORE INSERT ON movimientos FOR EACH ROW
BEGIN
    IF @fallo_provocado = 1 AND NEW.importe > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FALLO_PROVOCADO_EN_EL_ABONO';
    END IF;
END //
DELIMITER ;

#-------------------------------------------------------------------------
# TRANSFERENCIAS QUE TIENEN QUE FALLAR
#-------------------------------------------------------------------------
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', -50, 'Importe negativo', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T importe negativo', 'IMPORTE_INVALIDO', @r);
CALL sp_transferencia(99999, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Origen que no existe', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T origen no existe', 'CUENTA_NO_EXISTE', @r);
CALL sp_transferencia(395, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Origen bloqueada', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T origen bloqueada', 'CUENTA_NO_ACTIVA', @r);
CALL sp_transferencia(1, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 100, 'Sin saldo', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T sin saldo', 'SALDO_INSUFICIENTE', @r);
CALL sp_transferencia(4, 'ES4690260623475643707312', 'Ana Belén Garcia Perales', 50, 'A si misma', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T misma cuenta', 'MISMA_CUENTA', @r);
CALL sp_transferencia(4, 'ES8990260623447698179489', 'Titular cuenta 395', 50, 'Destino bloqueado', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T destino bloqueado', 'CUENTA_DESTINO_NO_ACTIVA', @r);
CALL sp_transferencia(4, 'ES0090260000000000000000', 'Nadie', 50, 'IBAN nuestro que no existe', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T destino PandaBank no existe', 'CUENTA_DESTINO_NO_EXISTE', @r);

#Error de MySQL de verdad (no un SIGNAL nuestro): beneficiario NULL en una columna NOT NULL
CALL sp_transferencia(4, 'ES5090260475205139547211', NULL, 50, 'Sin beneficiario', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T error de MySQL (NOT NULL)', 'SOMETHING_WENT_WRONG 1048', @r);

#Fallo A MITAD: el cargo en la 4 y la transferencia ya estan hechos cuando peta el abono en la 1
SET @fallo_provocado = 1;
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Peta el abono', @r);
SET @fallo_provocado = 0;
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T fallo a mitad (abono)', 'FALLO_PROVOCADO_EN_EL_ABONO', @r);

#Llamada con una transaccion abierta que ha tocado un saldo SIN su movimiento. Se rechaza y ese
#cambio a medias tambien se va con el ROLLBACK (la 6 tiene que seguir igual en la foto de despues)
START TRANSACTION;
UPDATE cuentas SET saldo = saldo + 1000 WHERE id_cuentas = 6;
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 50, 'Con transaccion abierta', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T con transaccion abierta', 'TRANSACCION_YA_ABIERTA', @r);

#-------------------------------------------------------------------------
# PRESTAMOS QUE TIENEN QUE FALLAR
#-------------------------------------------------------------------------
CALL sp_conceder_prestamo(6, 4, 500000, 6.5, 48, @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P importe fuera de rango', 'IMPORTE_INVALIDO', @r);
CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 6, @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P plazo de 6 meses', 'PLAZO_INVALIDO', @r);
CALL sp_conceder_prestamo(6, 5, 10000, 6.5, 48, @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P lo concede un cajero', 'EMPLEADO_NO_AUTORIZADO', @r);
CALL sp_conceder_prestamo(395, 4, 10000, 6.5, 48, @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P cuenta bloqueada', 'CUENTA_NO_ACTIVA', @r);
CALL sp_conceder_prestamo(60, 4, 10000, 6.5, 48, @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P cliente con 2 vivos', 'LIMITE_PRESTAMOS', @r);

#Fallo A MITAD: el prestamo y la suma al saldo ya estan hechos cuando peta el movimiento del abono
SET @fallo_provocado = 1;
CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 48, @r);
SET @fallo_provocado = 0;
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P fallo a mitad (abono)', 'FALLO_PROVOCADO_EN_EL_ABONO', @r);

DROP TRIGGER trg_prueba_fallo_abono;

#-------------------------------------------------------------------------
# DESPUES DE LOS FALLOS: TODO TIENE QUE ESTAR COMO EN LA FOTO
#-------------------------------------------------------------------------
SELECT COUNT(*) AS cuentas_con_saldo_cambiado
FROM cuentas c JOIN foto_cuentas f ON f.id_cuentas = c.id_cuentas
WHERE c.saldo <> f.saldo;

SELECT 'antes' AS momento, f.* FROM foto_filas f
UNION ALL
SELECT 'despues', (SELECT COUNT(*) FROM transferencias), (SELECT COUNT(*) FROM movimientos),
       (SELECT COUNT(*) FROM prestamos), (SELECT SUM(saldo) FROM cuentas);

#-------------------------------------------------------------------------
# CASOS QUE VAN BIEN
#-------------------------------------------------------------------------
#Interna: de anabelen (4) a cliente.demo (1)
CALL sp_transferencia(4, 'ES5090260475205139547211', 'Salomé Álvarez Viñas', 150, 'Devolucion cena', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T interna', 'SUCCESS', @r);
#Externa: a otro banco, solo hay cargo
CALL sp_transferencia(5, 'ES3379451697775893713618', 'Bonifacio Cipriano Heras Comas', 80, 'Factura', @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('T externa', 'SUCCESS', @r);
#Prestamo de 10000 a anabelen en su corriente (6), lo concede su gestor (4)
CALL sp_conceder_prestamo(6, 4, 10000, 6.5, 48, @r);
INSERT INTO resultados (caso, esperado, resultado) VALUES ('P concedido', 'SUCCESS', @r);

SELECT f.id_cuentas, f.saldo AS antes, c.saldo AS despues, c.saldo - f.saldo AS diferencia
FROM foto_cuentas f JOIN cuentas c ON c.id_cuentas = f.id_cuentas
WHERE c.saldo <> f.saldo;

#Lo que han dejado escrito (los ids que gastaron los ROLLBACK no se recuperan, por eso hay huecos)
SELECT id_transferencias, id_cuentas_origen, iban_destino, importe, concepto, estado
FROM transferencias ORDER BY id_transferencias DESC LIMIT 2;
SELECT id_movimientos, id_cuentas, id_transferencias, tipo, importe, saldo_resultante, concepto
FROM movimientos ORDER BY id_movimientos DESC LIMIT 4;
SELECT id_prestamos, id_clientes, id_cuentas, id_empleados, importe, plazo_meses, fecha_inicio, estado
FROM prestamos ORDER BY id_prestamos DESC LIMIT 1;

#-------------------------------------------------------------------------
# RESUMEN
#-------------------------------------------------------------------------
SELECT n, caso, esperado, resultado, IF(resultado = esperado, 'OK', 'MAL') AS ok FROM resultados ORDER BY n;
