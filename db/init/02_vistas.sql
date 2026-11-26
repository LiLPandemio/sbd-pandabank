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
--   v_clientes_sucursal (M2)                   -> igual pero el director, los de toda su sucursal
-- Los roles de negocio tienen que ir SIEMPRE por aqui y no por las tablas (en M2 se cierra con GRANT)
--
-- Las de filas saben quien eres porque el usuario de MySQL se llama igual que el de la app
-- (usuarios.usuario), ej 'cliente.demo'@'localhost'. Las cuentas de prueba se crean en 06_usuarios.sh
--
-- M2: el DEFINER ya no es root sino pandabank_definer (cuenta bloqueada, sus privilegios en 04_bastionado.sh)
-- y el filtro de las vistas de filas va con fn_usuario_conectado() comparado en binario (ver abajo)

SET NAMES utf8mb4;

#-------------------------------------------------------------------------
# DUEÑO DE VISTAS Y PROCEDIMIENTOS (M2)
#-------------------------------------------------------------------------
#En M1 el DEFINER de todo era root@localhost: cualquier vista o procedimiento corria con TODO el server.
#Ahora es una cuenta que no puede iniciar sesion (bloqueada y con un hash que no sale de ninguna pass, el
#mismo truco que usa mysql con mysql.sys) y con lo justo para lo que hacen estos objetos (CIS 5.10).
#Se crea aqui porque es el primer fichero que la usa. Sus privilegios estan en 04_bastionado.sh
CREATE USER 'pandabank_definer'@'localhost'
    IDENTIFIED WITH caching_sha2_password AS '$A$005$THISISACOMBINATIONOFINVALIDSALTANDPASSWORDTHATMUSTNEVERBRBEUSED'
    ACCOUNT LOCK;

#Quien esta conectado, para las vistas de filas y los procedimientos (FIX de la revision de M1):
#  - M1: SUBSTRING_INDEX(USER(), '@', 1) comparado con utf8mb4_0900_ai_ci. No distingue mayusculas ni tildes
#    y corta en la PRIMERA @, asi que 'CLIENTE.DEMO', 'clíente.demo' y 'cliente.demo@x' veian lo de cliente.demo
#  - M2: el nombre es todo lo de antes de la ULTIMA @ (el host no puede llevar @, el nombre si) y quien la
#    usa lo compara en BINARIO (COLLATE utf8mb4_bin), byte a byte
#USER() y no CURRENT_USER(): dentro de algo DEFINER, CURRENT_USER() es el definer (comprobado en M1)
#OJITO: USER() es el nombre que MANDA el cliente. Coincide con el de la cuenta mientras no haya cuentas
#anonimas (''@algo), con una de esas cualquiera diria que se llama como quisiera. Lo mira el 7.7 del checklist
DELIMITER //
CREATE DEFINER = 'pandabank_definer'@'localhost' FUNCTION fn_usuario_conectado()
    RETURNS VARCHAR(255) CHARSET utf8mb4
    NOT DETERMINISTIC NO SQL SQL SECURITY DEFINER
    RETURN LEFT(USER(), CHAR_LENGTH(USER()) - CHAR_LENGTH(SUBSTRING_INDEX(USER(), '@', -1)) - 1) //
DELIMITER ;
#OJITO: este GRANT TIENE que ir aqui y no en 04_bastionado.sh con los demas. Al crear una vista DEFINER que
#llama a una funcion, mysql ya mira que el definer la pueda ejecutar (error 1370), con las tablas no lo mira hasta usarlas
GRANT EXECUTE ON FUNCTION fn_usuario_conectado TO 'pandabank_definer'@'localhost';

#-------------------------------------------------------------------------
# VISTAS QUE FILTRAN COLUMNAS
#-------------------------------------------------------------------------

#Ficha minima del cliente para ventanilla y cualquier empleado: quien es y quien le lleva.
#Fuera el DNI (RESTRINGIDO) y fecha de nacimiento, correo, telefono, direccion, ciudad y CP (CONFIDENCIAL)
#TODO: en M3 sacar aqui el DNI enmascarado (****1234X), que en ventanilla hace falta para identificar
CREATE OR REPLACE DEFINER = 'pandabank_definer'@'localhost' SQL SECURITY DEFINER VIEW v_clientes_publico AS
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
CREATE OR REPLACE DEFINER = 'pandabank_definer'@'localhost' SQL SECURITY DEFINER VIEW v_empleados_directorio AS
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
#OJITO: USER() y NO CURRENT_USER(). Las vistas son SQL SECURITY DEFINER y dentro de la vista
#CURRENT_USER() devuelve el DEFINER, no quien consulta. USER() es "usuario@host" del que se ha conectado.
#M1: SUBSTRING_INDEX(USER(), '@', 1). M2: fn_usuario_conectado() en binario, ver arriba
#Usuario de la app bloqueado (activo = 0) = no ve nada

#Cuentas del cliente conectado
CREATE OR REPLACE DEFINER = 'pandabank_definer'@'localhost' SQL SECURITY DEFINER VIEW v_mis_cuentas AS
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
WHERE u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
  AND u.activo = 1;

#Movimientos de todas las cuentas del cliente conectado (el extracto)
CREATE OR REPLACE DEFINER = 'pandabank_definer'@'localhost' SQL SECURITY DEFINER VIEW v_mis_movimientos AS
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
WHERE u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
  AND u.activo = 1;

#Clientes que tiene asignados el gestor conectado (amenaza T04 de M0, el gestor cotilla).
#Ve el contacto, que lo necesita para llevarlos, y el saldo total, pero NO el DNI ni la fecha de nacimiento
#TODO: el director tendria que ver los de toda su sucursal, lo miramos con los roles de M2 -> M2: v_clientes_sucursal
CREATE OR REPLACE DEFINER = 'pandabank_definer'@'localhost' SQL SECURITY DEFINER VIEW v_mis_clientes AS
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
WHERE u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
  AND u.activo = 1
GROUP BY cl.id_clientes;

#M2: clientes de TODA la sucursal del director conectado (los que lleva cualquier gestor de su sucursal), lo
#mismo que v_mis_clientes mas quien es su gestor. Solo si el conectado es director de verdad (puesto en
#empleados): si alguien le da rol_director a quien no toca, la vista le sale vacia igual
CREATE OR REPLACE DEFINER = 'pandabank_definer'@'localhost' SQL SECURITY DEFINER VIEW v_clientes_sucursal AS
SELECT cl.id_clientes,
       cl.nombre,
       cl.apellidos,
       cl.correo,
       cl.telefono,
       cl.ciudad,
       cl.fecha_alta,
       CONCAT(g.nombre, ' ', g.apellidos) AS gestor,
       COUNT(c.id_cuentas)               AS n_cuentas,
       IFNULL(SUM(c.saldo), 0)           AS saldo_total
FROM usuarios u
JOIN empleados d   ON d.id_empleados  = u.id_empleados AND d.puesto = 'director' AND d.activo = 1
JOIN empleados g   ON g.id_sucursales = d.id_sucursales                  #Todos los de su sucursal
JOIN clientes  cl  ON cl.id_empleados = g.id_empleados
LEFT JOIN cuentas c ON c.id_clientes  = cl.id_clientes
WHERE u.usuario = fn_usuario_conectado() COLLATE utf8mb4_bin
  AND u.activo = 1
GROUP BY cl.id_clientes, g.id_empleados;
