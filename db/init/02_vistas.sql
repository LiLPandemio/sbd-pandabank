-- +-----------------------------------------------------------------------+
-- |  @author     Marc Moreno (LiLPandemio)                                |
-- |  @email      marc.moreno@estudiant.enti.cat                           |
-- |  @project    sbd-pandabank                                            |
-- +-----------------------------------------------------------------------+
-- Vistas de seguridad de PandaBank (M1). Se cargan despues del esquema
-- (por eso el 02) y solo con el volumen vacio, como todo lo de db/init.
--
-- Hay dos tipos:
--   v_clientes_publico, v_empleados_directorio  -> filtran COLUMNAS (fuera lo sensible)
--   v_mis_cuentas, v_mis_movimientos           -> filtran FILAS, el cliente solo ve lo suyo
--   v_mis_clientes                             -> filtra FILAS y COLUMNAS, el gestor solo ve a sus clientes y sin DNI
-- Los roles de negocio tienen que ir SIEMPRE por aqui y no por las tablas (en M2 se cierra con GRANT)
--
-- Las de filas saben quien eres porque el usuario de MySQL se llama igual que el de la app
-- (usuarios.usuario), ej 'cliente.demo'@'%'. Los usuarios de prueba se crean en 04_usuarios_prueba.sh

SET NAMES utf8mb4;

#-------------------------------------------------------------------------
# VISTAS QUE FILTRAN COLUMNAS
#-------------------------------------------------------------------------

#Ficha minima del cliente para ventanilla y cualquier empleado: quien es y quien le lleva.
#Fuera el DNI (RESTRINGIDO) y fecha de nacimiento, correo, telefono, direccion, ciudad y CP (CONFIDENCIAL)
#TODO: en M3 sacar aqui el DNI enmascarado (****1234X), que en ventanilla hace falta para identificar
CREATE OR REPLACE VIEW v_clientes_publico AS
SELECT c.id_clientes,
       c.nombre,
       c.apellidos,
       c.fecha_alta,
       CONCAT(e.nombre, ' ', e.apellidos) AS gestor,    #NULL si no tiene gestor asignado
       s.nombre                           AS sucursal_gestor
FROM clientes c
LEFT JOIN empleados  e ON e.id_empleados  = c.id_empleados
LEFT JOIN sucursales s ON s.id_sucursales = e.id_sucursales;

#Directorio de la plantilla: nombre, puesto, sucursal y correo corporativo. Lo que saldria en la intranet
#Fuera el DNI (RESTRINGIDO), el telefono personal y el SALARIO (CONFIDENCIAL)
CREATE OR REPLACE VIEW v_empleados_directorio AS
SELECT e.id_empleados,
       e.nombre,
       e.apellidos,
       e.puesto,
       IFNULL(s.nombre, 'Servicios centrales') AS sucursal,    #Sin sucursal = auditoria y sistemas
       e.correo,
       e.activo
FROM empleados e
LEFT JOIN sucursales s ON s.id_sucursales = e.id_sucursales;

#-------------------------------------------------------------------------
# VISTAS QUE FILTRAN FILAS (cada uno ve lo suyo)
#-------------------------------------------------------------------------
#OJITO: USER() y NO CURRENT_USER(). Las vistas son SQL SECURITY DEFINER (las crea root en el initdb)
#y dentro de la vista CURRENT_USER() devuelve el DEFINER, no quien consulta. Con CURRENT_USER()
#todo el mundo veria lo de root, que es nada. USER() es "usuario@host" del que se ha conectado, el
#SUBSTRING_INDEX se queda con lo de antes de la @
#Usuario de la app bloqueado (activo = 0) = no ve nada

#Cuentas del cliente conectado
CREATE OR REPLACE VIEW v_mis_cuentas AS
SELECT c.id_cuentas,
       c.iban,
       c.tipo,
       c.saldo,
       c.estado,
       c.fecha_apertura,
       s.nombre AS sucursal
FROM cuentas c
JOIN usuarios   u ON u.id_clientes   = c.id_clientes
JOIN sucursales s ON s.id_sucursales = c.id_sucursales
WHERE u.usuario = SUBSTRING_INDEX(USER(), '@', 1)
  AND u.activo = 1;

#Movimientos de todas las cuentas del cliente conectado (el extracto)
CREATE OR REPLACE VIEW v_mis_movimientos AS
SELECT m.id_movimientos,
       c.iban,
       m.fecha,
       m.tipo,
       m.importe,
       m.saldo_resultante,
       m.concepto
FROM movimientos m
JOIN cuentas  c ON c.id_cuentas  = m.id_cuentas
JOIN usuarios u ON u.id_clientes = c.id_clientes
WHERE u.usuario = SUBSTRING_INDEX(USER(), '@', 1)
  AND u.activo = 1;

#Clientes que tiene asignados el gestor conectado (amenaza T04 de M0, el gestor cotilla).
#Ve el contacto, que lo necesita para llevarlos, y el saldo total, pero NO el DNI ni la fecha de nacimiento
#TODO: el director tendria que ver los de toda su sucursal, lo miramos con los roles de M2
CREATE OR REPLACE VIEW v_mis_clientes AS
SELECT cl.id_clientes,
       cl.nombre,
       cl.apellidos,
       cl.correo,
       cl.telefono,
       cl.ciudad,
       cl.fecha_alta,
       COUNT(c.id_cuentas)      AS n_cuentas,
       IFNULL(SUM(c.saldo), 0)  AS saldo_total
FROM clientes cl
JOIN usuarios     u ON u.id_empleados = cl.id_empleados
LEFT JOIN cuentas c ON c.id_clientes  = cl.id_clientes
WHERE u.usuario = SUBSTRING_INDEX(USER(), '@', 1)
  AND u.activo = 1
GROUP BY cl.id_clientes;
