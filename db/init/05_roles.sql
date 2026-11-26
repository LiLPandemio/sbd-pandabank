-- +-----------------------------------------------------------------------+
-- |  @author     Adria Vidosa (Aty), Marc Moreno (LiLPandemio)             |
-- |  @email      adria.vidosa@estudiant.enti.cat                          |
-- |              marc.moreno@estudiant.enti.cat                           |
-- |  @project    sbd-pandabank                                            |
-- +-----------------------------------------------------------------------+
-- Roles de PandaBank (M2). Es la matriz de docs/M2/matriz_rbac.md pasada a SQL, si se toca
-- una hay que tocar la otra.
--
-- Los roles de negocio SOLO tienen vistas y procedimientos, ninguna tabla. Los tecnicos (app y
-- carga del seed) si tienen tablas, pero tabla a tabla o columna a columna, nunca pandabank.*
-- Las cuentas y a que rol va cada una estan en 06_usuarios.sh

SET NAMES utf8mb4;

#-------------------------------------------------------------------------
# ROLES
#-------------------------------------------------------------------------
#OJITO: host 'localhost' y no el '%' que pone mysql por defecto. Un rol en mysql es una cuenta
#bloqueada y sin pass, y con '%' saldria en el 7.6 del CIS como cuenta con comodin. Un rol no
#inicia sesion, asi que no cambia nada mas, pero hay que nombrarlo SIEMPRE con su @'localhost'
CREATE ROLE 'rol_cliente'@'localhost', 'rol_empleado'@'localhost', 'rol_gestor'@'localhost',
            'rol_director'@'localhost', 'rol_auditor'@'localhost', 'rol_admin'@'localhost',
            'rol_app'@'localhost', 'rol_carga'@'localhost';

#-------------------------------------------------------------------------
# ROLES DE NEGOCIO
#-------------------------------------------------------------------------
#Cliente: lo suyo y nada mas (las vistas filtran por la cuenta de MySQL conectada)
GRANT SELECT ON pandabank.v_mis_cuentas          TO 'rol_cliente'@'localhost';
GRANT SELECT ON pandabank.v_mis_movimientos      TO 'rol_cliente'@'localhost';
#Transferir, solo desde sus cuentas (sp_cliente_transferencia lo comprueba). sp_transferencia NO
GRANT EXECUTE ON PROCEDURE pandabank.sp_cliente_transferencia TO 'rol_cliente'@'localhost';

#Empleado de ventanilla (cajero): saber quien es el cliente y quien es quien en el banco
GRANT SELECT ON pandabank.v_clientes_publico     TO 'rol_empleado'@'localhost';
GRANT SELECT ON pandabank.v_empleados_directorio TO 'rol_empleado'@'localhost';

#Gestor = ventanilla + sus clientes asignados
GRANT 'rol_empleado'@'localhost'                 TO 'rol_gestor'@'localhost';
GRANT SELECT ON pandabank.v_mis_clientes         TO 'rol_gestor'@'localhost';
#(marc) conceder prestamos a SUS clientes, sp_gestor_conceder_prestamo lo comprueba. sp_conceder_prestamo NO
GRANT EXECUTE ON PROCEDURE pandabank.sp_gestor_conceder_prestamo TO 'rol_gestor'@'localhost';

#Director = gestor + los clientes de toda su sucursal. Los prestamos a los de su sucursal le llegan por
#la misma sp_gestor_conceder_prestamo (heredada), que mira si es director
GRANT 'rol_gestor'@'localhost'                   TO 'rol_director'@'localhost';
GRANT SELECT ON pandabank.v_clientes_sucursal    TO 'rol_director'@'localhost';

#Auditor: solo lectura. El registro, la integridad de los datos (solo recuentos) y el directorio
GRANT SELECT ON pandabank.v_auditoria            TO 'rol_auditor'@'localhost';
GRANT SELECT ON pandabank.v_control_integridad   TO 'rol_auditor'@'localhost';
GRANT SELECT ON pandabank.v_empleados_directorio TO 'rol_auditor'@'localhost';

#Admin de la app: gestiona usuarios de la app, NO ve datos de clientes. UPDATE solo de dos columnas de la
#vista: bloquear o desbloquear y resetear intentos. Ni rol, ni usuario, ni a quien pertenece (error 1143)
GRANT SELECT, UPDATE (activo, intentos_fallidos) ON pandabank.v_usuarios_app TO 'rol_admin'@'localhost';
GRANT SELECT ON pandabank.v_auditoria            TO 'rol_admin'@'localhost';
GRANT SELECT ON pandabank.v_empleados_directorio TO 'rol_admin'@'localhost';

#-------------------------------------------------------------------------
# ROLES TECNICOS
#-------------------------------------------------------------------------
#App (M3): lo que seguro necesita el login. Leer el hash para comprobarlo, contar intentos fallidos
#(T08 de M0), apuntar el ultimo login y dejar registro en auditoria. Sin DELETE ni UPDATE en
#auditoria, la app no puede tapar nada (T12)
GRANT SELECT (id_usuarios, usuario, contraseña, rol, id_clientes, id_empleados, activo, intentos_fallidos)
      ON pandabank.usuarios TO 'rol_app'@'localhost';
GRANT UPDATE (intentos_fallidos, ultimo_login) ON pandabank.usuarios TO 'rol_app'@'localhost';
GRANT INSERT ON pandabank.auditoria TO 'rol_app'@'localhost';

#Carga de los datos sinteticos (el seed). SELECT para contar, INSERT para meter y DELETE para el
#--force. Sin UPDATE y sin DDL. OJITO: el --force del seed hace TRUNCATE, que pide DROP, tiene que pasar a DELETE
GRANT SELECT, INSERT, DELETE ON pandabank.sucursales     TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.empleados      TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.clientes       TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.usuarios       TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.cuentas        TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.tarjetas       TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.transferencias TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.movimientos    TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.prestamos      TO 'rol_carga'@'localhost';
GRANT SELECT, INSERT, DELETE ON pandabank.auditoria      TO 'rol_carga'@'localhost';
