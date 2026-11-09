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
-- Los roles de negocio tienen que ir SIEMPRE por aqui y no por las tablas (en M2 se cierra con GRANT)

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
