-- +-----------------------------------------------------------------------+
-- |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
-- |  @email      marc.moreno@estudiant.enti.cat                           |
-- |              adria.vidosa@estudiant.enti.cat                          |
-- |  @project    sbd-pandabank                                            |
-- +-----------------------------------------------------------------------+
-- Esquema de PandaBank. La BD la crea el compose (MYSQL_DATABASE), aqui
-- solo van las tablas. El orden importa por las FK, no lo cambieis.
--
-- clasificacion de datos (adria): cada columna lleva en el COMMENT su nivel
-- PUBLICO / INTERNO / CONFIDENCIAL / RESTRINGIDO y entre parentesis la categoria
-- del dato (personal, financiero, laboral, credenciales, actividad).
-- el COMMENT de la tabla es el nivel mas alto que tiene dentro.
-- para sacar el listado: db/checks/clasificacion.sql

SET NAMES utf8mb4;

#-------------------------------------------------------------------------
# SUCURSALES
#-------------------------------------------------------------------------
CREATE TABLE sucursales (
    id_sucursales     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    codigo            CHAR(4)       NOT NULL UNIQUE COMMENT 'PUBLICO',  #Codigo de oficina, va dentro del IBAN
    nombre            VARCHAR(80)   NOT NULL COMMENT 'PUBLICO',
    direccion         VARCHAR(150)  NOT NULL COMMENT 'PUBLICO',
    ciudad            VARCHAR(60)   NOT NULL COMMENT 'PUBLICO',
    telefono          VARCHAR(20)   NOT NULL COMMENT 'PUBLICO'
) ENGINE=InnoDB COMMENT='PUBLICO';

#-------------------------------------------------------------------------
# EMPLEADOS
#-------------------------------------------------------------------------
CREATE TABLE empleados (
    id_empleados      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    id_sucursales     INT UNSIGNED  NULL COMMENT 'INTERNO',             #NULL = servicios centrales
    dni               CHAR(9)       NOT NULL UNIQUE COMMENT 'RESTRINGIDO (personal)',
    nombre            VARCHAR(60)   NOT NULL COMMENT 'INTERNO (personal)',
    apellidos         VARCHAR(100)  NOT NULL COMMENT 'INTERNO (personal)',
    correo            VARCHAR(120)  NOT NULL UNIQUE COMMENT 'INTERNO (personal)',  #Correo corporativo
    telefono          VARCHAR(20)   NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    puesto            ENUM('director','gestor','cajero','auditor','sistemas') NOT NULL COMMENT 'INTERNO (laboral)',
    salario           DECIMAL(8,2)  NOT NULL COMMENT 'CONFIDENCIAL (laboral)',         #Bruto mensual
    fecha_alta        DATE          NOT NULL COMMENT 'INTERNO (laboral)',
    activo            TINYINT(1)    NOT NULL DEFAULT 1 COMMENT 'INTERNO',
    CONSTRAINT fk_empleados_sucursales FOREIGN KEY (id_sucursales) REFERENCES sucursales(id_sucursales)
) ENGINE=InnoDB COMMENT='RESTRINGIDO';

#-------------------------------------------------------------------------
# CLIENTES
#-------------------------------------------------------------------------
CREATE TABLE clientes (
    id_clientes       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    dni               CHAR(9)       NOT NULL UNIQUE COMMENT 'RESTRINGIDO (personal)',  #DNI con letra
    nombre            VARCHAR(60)   NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    apellidos         VARCHAR(100)  NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    fecha_nacimiento  DATE          NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    correo            VARCHAR(120)  NOT NULL UNIQUE COMMENT 'CONFIDENCIAL (personal)',
    telefono          VARCHAR(20)   NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    direccion         VARCHAR(150)  NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    ciudad            VARCHAR(60)   NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    codigo_postal     CHAR(5)       NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    id_empleados      INT UNSIGNED  NULL COMMENT 'INTERNO',             #Gestor asignado
    fecha_alta        DATE          NOT NULL COMMENT 'INTERNO',
    CONSTRAINT fk_clientes_gestor FOREIGN KEY (id_empleados) REFERENCES empleados(id_empleados)
) ENGINE=InnoDB COMMENT='RESTRINGIDO';

#-------------------------------------------------------------------------
# USUARIOS (login de la app, sirve para clientes y empleados)
#-------------------------------------------------------------------------
CREATE TABLE usuarios (
    id_usuarios       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    usuario           VARCHAR(50)   NOT NULL UNIQUE COMMENT 'CONFIDENCIAL (credenciales)',
    contraseña        VARCHAR(255)  NOT NULL COMMENT 'RESTRINGIDO (credenciales)',         #HASH, nunca en claro. TODO: bcrypt en M3
    rol               ENUM('admin','empleado','auditor','cliente') NOT NULL COMMENT 'INTERNO',
    id_clientes       INT UNSIGNED  NULL COMMENT 'INTERNO',             #Si es cliente
    id_empleados      INT UNSIGNED  NULL COMMENT 'INTERNO',             #Si es empleado/admin/auditor
    activo            TINYINT(1)    NOT NULL DEFAULT 1 COMMENT 'INTERNO',
    intentos_fallidos TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'INTERNO',
    ultimo_login      DATETIME      NULL COMMENT 'CONFIDENCIAL (actividad)',
    fecha_creacion    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'INTERNO',
    #NADA de ON DELETE SET NULL: si la FK tiene accion MySQL no deja usar la columna en el CHECK (error 3823)
    #y en un banco no se borra un cliente con usuario sin mas, primero se da de baja el usuario
    CONSTRAINT fk_usuarios_clientes  FOREIGN KEY (id_clientes)  REFERENCES clientes(id_clientes),
    CONSTRAINT fk_usuarios_empleados FOREIGN KEY (id_empleados) REFERENCES empleados(id_empleados),
    CONSTRAINT uq_usuarios_cliente  UNIQUE (id_clientes),           #Un usuario por persona
    CONSTRAINT uq_usuarios_empleado UNIQUE (id_empleados),
    CONSTRAINT chk_usuarios_tipo CHECK (                            #O eres cliente O eres empleado, las dos cosas no
        (rol = 'cliente'  AND id_clientes IS NOT NULL AND id_empleados IS NULL) OR
        (rol <> 'cliente' AND id_empleados IS NOT NULL AND id_clientes IS NULL))
) ENGINE=InnoDB COMMENT='RESTRINGIDO';

#-------------------------------------------------------------------------
# CUENTAS
#-------------------------------------------------------------------------
CREATE TABLE cuentas (
    id_cuentas        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    iban              CHAR(24)      NOT NULL UNIQUE COMMENT 'CONFIDENCIAL (financiero)',  #IBAN ES = 24 caracteres
    id_clientes       INT UNSIGNED  NOT NULL COMMENT 'INTERNO',         #Titular
    id_sucursales     INT UNSIGNED  NOT NULL COMMENT 'INTERNO',         #Oficina donde se abrio
    tipo              ENUM('corriente','ahorro','nomina') NOT NULL DEFAULT 'corriente' COMMENT 'INTERNO',
    saldo             DECIMAL(12,2) NOT NULL DEFAULT 0 COMMENT 'CONFIDENCIAL (financiero)',
    fecha_apertura    DATE          NOT NULL COMMENT 'INTERNO',
    estado            ENUM('activa','bloqueada','cancelada') NOT NULL DEFAULT 'activa' COMMENT 'INTERNO',
    CONSTRAINT fk_cuentas_clientes   FOREIGN KEY (id_clientes)   REFERENCES clientes(id_clientes),
    CONSTRAINT fk_cuentas_sucursales FOREIGN KEY (id_sucursales) REFERENCES sucursales(id_sucursales),
    CONSTRAINT chk_cuentas_saldo CHECK (saldo >= 0)     #Sin descubiertos, que no vuelva a pasar lo del seed v1
) ENGINE=InnoDB COMMENT='CONFIDENCIAL';

#-------------------------------------------------------------------------
# TARJETAS
#-------------------------------------------------------------------------
CREATE TABLE tarjetas (
    id_tarjetas       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    id_cuentas        INT UNSIGNED  NOT NULL COMMENT 'INTERNO',
    numero            CHAR(16)      NOT NULL UNIQUE COMMENT 'RESTRINGIDO (financiero)',  #PAN en claro de momento
    tipo              ENUM('debito','credito') NOT NULL COMMENT 'INTERNO',
    caducidad         DATE          NOT NULL COMMENT 'RESTRINGIDO (financiero)',
    limite_diario     DECIMAL(8,2)  NOT NULL DEFAULT 600 COMMENT 'CONFIDENCIAL (financiero)',
    estado            ENUM('activa','bloqueada','caducada') NOT NULL DEFAULT 'activa' COMMENT 'INTERNO',
    #CVV NO SE GUARDA, ni de broma
    CONSTRAINT fk_tarjetas_cuentas FOREIGN KEY (id_cuentas) REFERENCES cuentas(id_cuentas)
) ENGINE=InnoDB COMMENT='RESTRINGIDO';

#-------------------------------------------------------------------------
# TRANSFERENCIAS
#-------------------------------------------------------------------------
CREATE TABLE transferencias (
    id_transferencias INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    id_cuentas_origen INT UNSIGNED  NOT NULL COMMENT 'INTERNO',
    iban_destino      VARCHAR(34)   NOT NULL COMMENT 'CONFIDENCIAL (financiero)',         #Puede ser de otro banco
    beneficiario      VARCHAR(120)  NOT NULL COMMENT 'CONFIDENCIAL (personal)',
    importe           DECIMAL(12,2) NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    concepto          VARCHAR(140)  NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    fecha             DATETIME      NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    estado            ENUM('pendiente','completada','rechazada') NOT NULL DEFAULT 'pendiente' COMMENT 'INTERNO',
    CONSTRAINT fk_transf_origen FOREIGN KEY (id_cuentas_origen) REFERENCES cuentas(id_cuentas),
    CONSTRAINT chk_transf_importe CHECK (importe > 0)
) ENGINE=InnoDB COMMENT='CONFIDENCIAL';

#-------------------------------------------------------------------------
# MOVIMIENTOS
#-------------------------------------------------------------------------
CREATE TABLE movimientos (
    id_movimientos    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    id_cuentas        INT UNSIGNED  NOT NULL COMMENT 'INTERNO',
    id_tarjetas       INT UNSIGNED  NULL COMMENT 'INTERNO',             #Solo si es pago con tarjeta
    id_transferencias INT UNSIGNED  NULL COMMENT 'INTERNO',             #Solo si viene de una transferencia
    fecha             DATETIME      NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    tipo              ENUM('ingreso','reintegro','transferencia_emitida','transferencia_recibida','pago_tarjeta','recibo','nomina','comision') NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    importe           DECIMAL(12,2) NOT NULL COMMENT 'CONFIDENCIAL (financiero)',         #Negativo = cargo, positivo = abono
    saldo_resultante  DECIMAL(12,2) NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    concepto          VARCHAR(140)  NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    CONSTRAINT fk_mov_cuentas  FOREIGN KEY (id_cuentas)  REFERENCES cuentas(id_cuentas),
    CONSTRAINT fk_mov_tarjetas FOREIGN KEY (id_tarjetas) REFERENCES tarjetas(id_tarjetas),
    CONSTRAINT fk_mov_transf   FOREIGN KEY (id_transferencias) REFERENCES transferencias(id_transferencias),
    CONSTRAINT chk_mov_saldo   CHECK (saldo_resultante >= 0),
    INDEX idx_mov_cuenta_fecha (id_cuentas, fecha)
) ENGINE=InnoDB COMMENT='CONFIDENCIAL';

#-------------------------------------------------------------------------
# PRESTAMOS
#-------------------------------------------------------------------------
CREATE TABLE prestamos (
    id_prestamos      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    id_clientes       INT UNSIGNED  NOT NULL COMMENT 'INTERNO',
    id_cuentas        INT UNSIGNED  NOT NULL COMMENT 'INTERNO',         #Cuenta donde se abona y se cobran cuotas
    id_empleados      INT UNSIGNED  NOT NULL COMMENT 'INTERNO',         #Quien lo tramita
    importe           DECIMAL(12,2) NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    tipo_interes      DECIMAL(5,3)  NOT NULL COMMENT 'CONFIDENCIAL (financiero)',         #TIN anual en %
    plazo_meses       SMALLINT UNSIGNED NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    fecha_inicio      DATE          NOT NULL COMMENT 'CONFIDENCIAL (financiero)',
    estado            ENUM('estudio','aprobado','denegado','amortizado') NOT NULL DEFAULT 'estudio' COMMENT 'CONFIDENCIAL (financiero)',
    CONSTRAINT fk_prest_clientes  FOREIGN KEY (id_clientes)  REFERENCES clientes(id_clientes),
    CONSTRAINT fk_prest_cuentas   FOREIGN KEY (id_cuentas)   REFERENCES cuentas(id_cuentas),
    CONSTRAINT fk_prest_empleados FOREIGN KEY (id_empleados) REFERENCES empleados(id_empleados)
) ENGINE=InnoDB COMMENT='CONFIDENCIAL';

#-------------------------------------------------------------------------
# AUDITORIA (log de acciones de la app)
#-------------------------------------------------------------------------
CREATE TABLE auditoria (
    id_auditoria      BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY COMMENT 'INTERNO',
    id_usuarios       INT UNSIGNED  NULL COMMENT 'INTERNO',             #NULL si el login falla con un usuario que no existe
    fecha             DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'CONFIDENCIAL (actividad)',
    accion            VARCHAR(40)   NOT NULL COMMENT 'CONFIDENCIAL (actividad)',         #LOGIN_OK, LOGIN_FAIL, CONSULTA_SALDO...
    tabla_afectada    VARCHAR(40)   NULL COMMENT 'INTERNO',
    id_registro       BIGINT UNSIGNED NULL COMMENT 'INTERNO',
    ip                VARCHAR(45)   NOT NULL COMMENT 'CONFIDENCIAL (personal)',         #45 por si viene IPv6
    detalle           VARCHAR(255)  NULL COMMENT 'CONFIDENCIAL (actividad)',
    CONSTRAINT fk_audit_usuarios FOREIGN KEY (id_usuarios) REFERENCES usuarios(id_usuarios)
) ENGINE=InnoDB COMMENT='CONFIDENCIAL';

#TODO: beneficiarios guardados? de momento no hace falta
