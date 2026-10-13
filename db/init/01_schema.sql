-- +-----------------------------------------------------------------------+
-- |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
-- |  @email      marc.moreno@estudiant.enti.cat                           |
-- |              adria.vidosa@estudiant.enti.cat                          |
-- |  @project    sbd-pandabank                                            |
-- +-----------------------------------------------------------------------+
-- Esquema de PandaBank. La BD la crea el compose (MYSQL_DATABASE), aqui
-- solo van las tablas.

SET NAMES utf8mb4;

--------------------------------------------------------------------------
-- CLIENTES
--------------------------------------------------------------------------
CREATE TABLE clientes (
    id_clientes       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    dni               CHAR(9)       NOT NULL UNIQUE,  --DNI con letra
    nombre            VARCHAR(60)   NOT NULL,
    apellidos         VARCHAR(100)  NOT NULL,
    fecha_nacimiento  DATE          NOT NULL,
    correo            VARCHAR(120)  NOT NULL UNIQUE,
    telefono          VARCHAR(20)   NOT NULL,
    direccion         VARCHAR(150)  NOT NULL,
    ciudad            VARCHAR(60)   NOT NULL,
    codigo_postal     CHAR(5)       NOT NULL,
    fecha_alta        DATE          NOT NULL
) ENGINE=InnoDB;

--------------------------------------------------------------------------
-- CUENTAS
--------------------------------------------------------------------------
CREATE TABLE cuentas (
    id_cuentas        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    iban              CHAR(24)      NOT NULL UNIQUE,  --IBAN ES = 24 caracteres
    id_clientes       INT UNSIGNED  NOT NULL,         --Titular
    tipo              ENUM('corriente','ahorro','nomina') NOT NULL DEFAULT 'corriente',
    saldo             DECIMAL(12,2) NOT NULL DEFAULT 0,
    fecha_apertura    DATE          NOT NULL,
    estado            ENUM('activa','bloqueada','cancelada') NOT NULL DEFAULT 'activa',
    CONSTRAINT fk_cuentas_clientes FOREIGN KEY (id_clientes) REFERENCES clientes(id_clientes)
) ENGINE=InnoDB;

--------------------------------------------------------------------------
-- TARJETAS
--------------------------------------------------------------------------
CREATE TABLE tarjetas (
    id_tarjetas       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_cuentas        INT UNSIGNED  NOT NULL,
    numero            CHAR(16)      NOT NULL UNIQUE,  --PAN en claro de momento
    tipo              ENUM('debito','credito') NOT NULL,
    caducidad         DATE          NOT NULL,
    limite_diario     DECIMAL(8,2)  NOT NULL DEFAULT 600,
    estado            ENUM('activa','bloqueada','caducada') NOT NULL DEFAULT 'activa',
    --CVV NO SE GUARDA, ni de broma
    CONSTRAINT fk_tarjetas_cuentas FOREIGN KEY (id_cuentas) REFERENCES cuentas(id_cuentas)
) ENGINE=InnoDB;

--------------------------------------------------------------------------
-- MOVIMIENTOS
--------------------------------------------------------------------------
CREATE TABLE movimientos (
    id_movimientos    BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    id_cuentas        INT UNSIGNED  NOT NULL,
    id_tarjetas       INT UNSIGNED  NULL,             --Solo si es pago con tarjeta
    fecha             DATETIME      NOT NULL,
    tipo              ENUM('ingreso','reintegro','transferencia_emitida','transferencia_recibida','pago_tarjeta','recibo','nomina','comision') NOT NULL,
    importe           DECIMAL(12,2) NOT NULL,         --Negativo = cargo, positivo = abono
    saldo_resultante  DECIMAL(12,2) NOT NULL,
    concepto          VARCHAR(140)  NOT NULL,
    CONSTRAINT fk_mov_cuentas  FOREIGN KEY (id_cuentas)  REFERENCES cuentas(id_cuentas),
    CONSTRAINT fk_mov_tarjetas FOREIGN KEY (id_tarjetas) REFERENCES tarjetas(id_tarjetas),
    INDEX idx_mov_cuenta_fecha (id_cuentas, fecha)
) ENGINE=InnoDB;

--TODO: sucursales, empleados, usuarios de la app, transferencias, auditoria...
