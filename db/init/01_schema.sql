-- +-----------------------------------------------------------------------+
-- |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
-- |  @email      marc.moreno@estudiant.enti.cat                           |
-- |              adria.vidosa@estudiant.enti.cat                          |
-- |  @project    sbd-pandabank                                            |
-- +-----------------------------------------------------------------------+
-- Esquema de PandaBank. La BD la crea el compose (MYSQL_DATABASE), aqui
-- solo van las tablas. El orden importa por las FK, no lo cambieis.

SET NAMES utf8mb4;

#-------------------------------------------------------------------------
# SUCURSALES
#-------------------------------------------------------------------------
CREATE TABLE sucursales (
    id_sucursales     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    codigo            CHAR(4)       NOT NULL UNIQUE,  #Codigo de oficina, va dentro del IBAN
    nombre            VARCHAR(80)   NOT NULL,
    direccion         VARCHAR(150)  NOT NULL,
    ciudad            VARCHAR(60)   NOT NULL,
    telefono          VARCHAR(20)   NOT NULL
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# EMPLEADOS
#-------------------------------------------------------------------------
CREATE TABLE empleados (
    id_empleados      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_sucursales     INT UNSIGNED  NULL,             #NULL = servicios centrales
    dni               CHAR(9)       NOT NULL UNIQUE,
    nombre            VARCHAR(60)   NOT NULL,
    apellidos         VARCHAR(100)  NOT NULL,
    correo            VARCHAR(120)  NOT NULL UNIQUE,  #Correo corporativo
    telefono          VARCHAR(20)   NOT NULL,
    puesto            ENUM('director','gestor','cajero','auditor','sistemas') NOT NULL,
    salario           DECIMAL(8,2)  NOT NULL,         #Bruto mensual
    fecha_alta        DATE          NOT NULL,
    activo            TINYINT(1)    NOT NULL DEFAULT 1,
    CONSTRAINT fk_empleados_sucursales FOREIGN KEY (id_sucursales) REFERENCES sucursales(id_sucursales)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# CLIENTES
#-------------------------------------------------------------------------
CREATE TABLE clientes (
    id_clientes       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    dni               CHAR(9)       NOT NULL UNIQUE,  #DNI con letra
    nombre            VARCHAR(60)   NOT NULL,
    apellidos         VARCHAR(100)  NOT NULL,
    fecha_nacimiento  DATE          NOT NULL,
    correo            VARCHAR(120)  NOT NULL UNIQUE,
    telefono          VARCHAR(20)   NOT NULL,
    direccion         VARCHAR(150)  NOT NULL,
    ciudad            VARCHAR(60)   NOT NULL,
    codigo_postal     CHAR(5)       NOT NULL,
    id_empleados      INT UNSIGNED  NULL,             #Gestor asignado
    fecha_alta        DATE          NOT NULL,
    CONSTRAINT fk_clientes_gestor FOREIGN KEY (id_empleados) REFERENCES empleados(id_empleados)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# USUARIOS (login de la app, sirve para clientes y empleados)
#-------------------------------------------------------------------------
CREATE TABLE usuarios (
    id_usuarios       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    usuario           VARCHAR(50)   NOT NULL UNIQUE,
    contraseña        VARCHAR(255)  NOT NULL,         #HASH, nunca en claro
    rol               ENUM('admin','empleado','auditor','cliente') NOT NULL,
    id_clientes       INT UNSIGNED  NULL,             #Si es cliente
    id_empleados      INT UNSIGNED  NULL,             #Si es empleado/admin/auditor
    activo            TINYINT(1)    NOT NULL DEFAULT 1,
    intentos_fallidos TINYINT UNSIGNED NOT NULL DEFAULT 0,
    ultimo_login      DATETIME      NULL,
    fecha_creacion    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_usuarios_clientes  FOREIGN KEY (id_clientes)  REFERENCES clientes(id_clientes)   ON DELETE SET NULL,
    CONSTRAINT fk_usuarios_empleados FOREIGN KEY (id_empleados) REFERENCES empleados(id_empleados) ON DELETE SET NULL
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# CUENTAS
#-------------------------------------------------------------------------
CREATE TABLE cuentas (
    id_cuentas        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    iban              CHAR(24)      NOT NULL UNIQUE,  #IBAN ES = 24 caracteres
    id_clientes       INT UNSIGNED  NOT NULL,         #Titular
    id_sucursales     INT UNSIGNED  NOT NULL,         #Oficina donde se abrio
    tipo              ENUM('corriente','ahorro','nomina') NOT NULL DEFAULT 'corriente',
    saldo             DECIMAL(12,2) NOT NULL DEFAULT 0,
    fecha_apertura    DATE          NOT NULL,
    estado            ENUM('activa','bloqueada','cancelada') NOT NULL DEFAULT 'activa',
    CONSTRAINT fk_cuentas_clientes   FOREIGN KEY (id_clientes)   REFERENCES clientes(id_clientes),
    CONSTRAINT fk_cuentas_sucursales FOREIGN KEY (id_sucursales) REFERENCES sucursales(id_sucursales)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# TARJETAS
#-------------------------------------------------------------------------
CREATE TABLE tarjetas (
    id_tarjetas       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_cuentas        INT UNSIGNED  NOT NULL,
    numero            CHAR(16)      NOT NULL UNIQUE,  #PAN en claro de momento
    tipo              ENUM('debito','credito') NOT NULL,
    caducidad         DATE          NOT NULL,
    limite_diario     DECIMAL(8,2)  NOT NULL DEFAULT 600,
    estado            ENUM('activa','bloqueada','caducada') NOT NULL DEFAULT 'activa',
    #CVV NO SE GUARDA, ni de broma
    CONSTRAINT fk_tarjetas_cuentas FOREIGN KEY (id_cuentas) REFERENCES cuentas(id_cuentas)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# TRANSFERENCIAS
#-------------------------------------------------------------------------
CREATE TABLE transferencias (
    id_transferencias INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_cuentas_origen INT UNSIGNED  NOT NULL,
    iban_destino      VARCHAR(34)   NOT NULL,         #Puede ser de otro banco
    beneficiario      VARCHAR(120)  NOT NULL,
    importe           DECIMAL(12,2) NOT NULL,
    concepto          VARCHAR(140)  NOT NULL,
    fecha             DATETIME      NOT NULL,
    estado            ENUM('pendiente','completada','rechazada') NOT NULL DEFAULT 'pendiente',
    CONSTRAINT fk_transf_origen FOREIGN KEY (id_cuentas_origen) REFERENCES cuentas(id_cuentas),
    CONSTRAINT chk_transf_importe CHECK (importe > 0)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# MOVIMIENTOS
#-------------------------------------------------------------------------
CREATE TABLE movimientos (
    id_movimientos    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_cuentas        INT UNSIGNED  NOT NULL,
    id_tarjetas       INT UNSIGNED  NULL,             #Solo si es pago con tarjeta
    fecha             DATETIME      NOT NULL,
    tipo              ENUM('ingreso','reintegro','transferencia_emitida','transferencia_recibida','pago_tarjeta','recibo','nomina','comision') NOT NULL,
    importe           DECIMAL(12,2) NOT NULL,         #Negativo = cargo, positivo = abono
    saldo_resultante  DECIMAL(12,2) NOT NULL,
    concepto          VARCHAR(140)  NOT NULL,
    CONSTRAINT fk_mov_cuentas  FOREIGN KEY (id_cuentas)  REFERENCES cuentas(id_cuentas),
    CONSTRAINT fk_mov_tarjetas FOREIGN KEY (id_tarjetas) REFERENCES tarjetas(id_tarjetas),
    INDEX idx_mov_cuenta_fecha (id_cuentas, fecha)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# PRESTAMOS
#-------------------------------------------------------------------------
CREATE TABLE prestamos (
    id_prestamos      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_clientes       INT UNSIGNED  NOT NULL,
    id_cuentas        INT UNSIGNED  NOT NULL,         #Cuenta donde se abona y se cobran cuotas
    id_empleados      INT UNSIGNED  NOT NULL,         #Quien lo tramita
    importe           DECIMAL(12,2) NOT NULL,
    tipo_interes      DECIMAL(5,3)  NOT NULL,         #TIN anual en %
    plazo_meses       SMALLINT UNSIGNED NOT NULL,
    fecha_inicio      DATE          NOT NULL,
    estado            ENUM('estudio','aprobado','denegado','amortizado') NOT NULL DEFAULT 'estudio',
    CONSTRAINT fk_prest_clientes  FOREIGN KEY (id_clientes)  REFERENCES clientes(id_clientes),
    CONSTRAINT fk_prest_cuentas   FOREIGN KEY (id_cuentas)   REFERENCES cuentas(id_cuentas),
    CONSTRAINT fk_prest_empleados FOREIGN KEY (id_empleados) REFERENCES empleados(id_empleados)
) ENGINE=InnoDB;

#-------------------------------------------------------------------------
# AUDITORIA (log de acciones de la app)
#-------------------------------------------------------------------------
CREATE TABLE auditoria (
    id_auditoria      BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_usuarios       INT UNSIGNED  NULL,             #NULL si el login falla con un usuario que no existe
    fecha             DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    accion            VARCHAR(40)   NOT NULL,         #LOGIN_OK, LOGIN_FAIL, CONSULTA_SALDO...
    tabla_afectada    VARCHAR(40)   NULL,
    id_registro       BIGINT UNSIGNED NULL,
    ip                VARCHAR(45)   NOT NULL,         #45 por si viene IPv6
    detalle           VARCHAR(255)  NULL,
    CONSTRAINT fk_audit_usuarios FOREIGN KEY (id_usuarios) REFERENCES usuarios(id_usuarios)
) ENGINE=InnoDB;

#TODO: beneficiarios guardados? de momento no hace falta
