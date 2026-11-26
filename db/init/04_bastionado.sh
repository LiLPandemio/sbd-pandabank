# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |              adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Bastionado de PandaBank que se hace desde dentro (M2). Lo que es config del server esta en
# db/conf/pandabank.cnf, aqui va lo que necesita SQL o el entorno del contenedor:
#   - permisos del datadir (CIS 3.1)
#   - fuera root@'%' (punto 2 del enunciado y 7.6)
#   - la cuenta de la app sin el ALL que le da la imagen y sin '%' (5.9 y 7.6)
#   - politica de contraseñas (7.5) y comprobar que las del .env la cumplen
#   - privilegios del DEFINER de vistas y procedimientos (5.10)
# Va DESPUES de vistas y procedimientos y ANTES de roles y cuentas (05_roles.sql y 06_usuarios.sh),
# asi las cuentas de prueba ya se crean con la politica puesta.
#
# Es un .sh porque necesita MYSQL_USER y las pass del .env. Igual que 06_usuarios.sh: el entrypoint
# le hace source y por eso existe docker_process_sql.
# OJITO: que NO sea ejecutable (sin chmod +x), si no el entrypoint lo ejecuta y no hay docker_process_sql

#-------------------------------------------------------------------------
# 3.1 PERMISOS DEL DATADIR
#-------------------------------------------------------------------------
#La imagen deja /var/lib/mysql en 1777 (escribe cualquiera) para poder arrancar con cualquier uid.
#El initdb corre como el usuario mysql, que es el dueño, asi que lo puede cerrar. Se queda en el volumen
chmod 750 "${DATADIR:-/var/lib/mysql}"

#-------------------------------------------------------------------------
# CUENTAS QUE CREA LA IMAGEN Y POLITICA DE CONTRASEÑAS
#-------------------------------------------------------------------------
#OJITO: heredoc sin comillas para que se expanda MYSQL_USER, por eso los backticks van con \
docker_process_sql <<EOSQL
-- root solo en local. La imagen crea root@'%' porque MYSQL_ROOT_HOST por defecto es '%'.
-- Con skip_name_resolve, root@localhost es SOLO el socket de dentro del contenedor
DROP USER IF EXISTS 'root'@'%';

-- La imagen crea MYSQL_USER con host '%' y ALL sobre la BD. Con eso podia leer todas las tablas,
-- borrar auditoria y REDEFINIR las vistas de seguridad (docs/M2/evidencias/fallos_m1.md).
-- Fuera todo y a localhost. Lo que si necesita le llega por rol_app (05_roles.sql y 06_usuarios.sh)
REVOKE ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* FROM '${MYSQL_USER}'@'%';
RENAME USER '${MYSQL_USER}'@'%' TO '${MYSQL_USER}'@'localhost';

-- 7.5 Politica de contraseñas. La config (MEDIUM, 14 caracteres, mayuscula, minuscula, numero y
-- simbolo, que no sea el nombre de la cuenta) esta en el cnf con loose-, el componente la coge al cargarse
INSTALL COMPONENT 'file://component_validate_password';

-- 5.10 Privilegios del DEFINER de vistas y procedimientos (la cuenta se crea en 02_vistas.sql). Lo justo
-- para el codigo de 02 y 03, objeto a objeto. Lo RESTRINGIDO (dni, contraseña) y lo que ninguna vista saca
-- (salario, direccion, fecha de nacimiento...) NO: si el dueño no lo puede leer, no hay vista ni
-- procedimiento que lo saque, por mucho que se toquen.
-- OJITO: todo por un rol (rol_definer) que es su rol POR DEFECTO, y no con GRANT directo a la cuenta. Con
-- GRANT directo y sin ningun rol por defecto, en cuanto quien consulta tenia un rol activo (o sea siempre, todas
-- las cuentas de negocio van por rol) la vista petaba con 1143 contra pandabank_definer aunque tuviera el
-- privilegio. Como root o con GRANT directo a la vista iba bien. Con un rol por defecto en el definer, bien
CREATE ROLE 'rol_definer'@'localhost';
GRANT SELECT (id_clientes, nombre, apellidos, correo, telefono, ciudad, id_empleados, fecha_alta)
      ON clientes TO 'rol_definer'@'localhost';
GRANT SELECT (id_empleados, id_sucursales, nombre, apellidos, correo, puesto, activo)
      ON empleados TO 'rol_definer'@'localhost';
GRANT SELECT (id_usuarios, usuario, rol, id_clientes, id_empleados, activo, intentos_fallidos, ultimo_login, fecha_creacion)
      ON usuarios TO 'rol_definer'@'localhost';
GRANT UPDATE (activo, intentos_fallidos) ON usuarios TO 'rol_definer'@'localhost';   -- (adria) el UPDATE del admin por v_usuarios_app
GRANT SELECT         ON sucursales     TO 'rol_definer'@'localhost';
GRANT SELECT, UPDATE ON cuentas        TO 'rol_definer'@'localhost';   -- UPDATE del saldo (y el FOR UPDATE lo pide)
GRANT SELECT, INSERT ON movimientos    TO 'rol_definer'@'localhost';
GRANT SELECT, INSERT ON transferencias TO 'rol_definer'@'localhost';   -- (adria) SELECT para v_control_integridad
GRANT SELECT         ON auditoria      TO 'rol_definer'@'localhost';   -- (adria) v_auditoria. Solo leer, ni el definer escribe
GRANT SELECT, INSERT ON prestamos      TO 'rol_definer'@'localhost';   -- el COUNT de vivos y el alta
-- El definer tambien tiene que poder ejecutar SUS procedimientos, si no ni root puede llamarlos (error 1370).
-- El EXECUTE de fn_usuario_conectado va directo en 02_vistas.sql, porque mysql lo pide al crear las vistas
GRANT EXECUTE ON PROCEDURE sp_transferencia_base     TO 'rol_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE sp_transferencia          TO 'rol_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE sp_cliente_transferencia  TO 'rol_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE sp_conceder_prestamo_base TO 'rol_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE sp_conceder_prestamo      TO 'rol_definer'@'localhost';
GRANT EXECUTE ON PROCEDURE sp_gestor_conceder_prestamo TO 'rol_definer'@'localhost';
GRANT 'rol_definer'@'localhost' TO 'pandabank_definer'@'localhost';
SET DEFAULT ROLE ALL TO 'pandabank_definer'@'localhost';
EOSQL

#Las pass de root y de la app las pone el entrypoint ANTES de que exista la politica, asi que se miran
#aqui a mano. Las del .env que van a cuentas de MySQL tienen que dar 75 o mas (75 = cumple MEDIUM).
#Si alguna no llega, el initdb se para aqui con un mensaje claro y no a mitad de un CREATE USER
for var in MYSQL_ROOT_PASSWORD MYSQL_PASSWORD MYSQL_DEMO_PASSWORD MYSQL_CARGA_PASSWORD; do
    fuerza=$(docker_process_sql --skip-column-names <<<"SELECT VALIDATE_PASSWORD_STRENGTH('${!var}');")
    if [ "${fuerza:-0}" -lt 75 ]; then
        echo "[M2] WEAK_PASSWORD: $var no cumple la politica de contraseñas (da $fuerza de 100 y hacen falta 75: 14 caracteres con mayuscula, minuscula, numero y simbolo)"
        return 1                                        #Con el set -e del entrypoint el initdb se para aqui
    fi
done

echo "[M2] bastionado: datadir en 750, fuera root@'%', ${MYSQL_USER} sin privilegios y en localhost, validate_password instalado"
