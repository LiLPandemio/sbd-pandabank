<!--
+-----------------------------------------------------------------------+
|  @author     Adria Vidosa (Aty)                                       |
|  @email      adria.vidosa@estudiant.enti.cat                          |
|  @project    sbd-pandabank                                            |
+-----------------------------------------------------------------------+
-->
# Matriz RBAC de PandaBank (M2)

Se definen 6 roles de negocio, uno por perfil de "usuarios.rol" y, en el caso de los empleados, uno por puesto. Los roles de negocio solo tienen privilegios sobre vistas y procedimientos, nunca sobre tablas.

Leyenda: S = SELECT, I = INSERT, U = UPDATE, D = DELETE, E = EXECUTE, — = ninguno. "(h)" indica que el privilegio llega heredado de otro rol.

## Roles de negocio

| Rol | Justificación | `v_clientes_publico` | `v_empleados_directorio` | `v_mis_cuentas` | `v_mis_movimientos` | `v_mis_clientes` | `v_clientes_sucursal` | `v_usuarios_app` | `v_auditoria` | `v_control_integridad` | `sp_cliente_transferencia` | `sp_gestor_conceder_prestamo` | Tablas |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Administrador (`rol_admin`) | Administra los usuarios de la app (bloqueo y desbloqueo) y consulta el registro. No ve datos de clientes | — | S | — | — | — | — | S, U (`activo`, `intentos_fallidos`) | S | — | — | — | — |
| Empleado de ventanilla (`rol_empleado`) | Identifica clientes y compañeros en ventanilla. Base del resto de empleados | S | S | — | — | — | — | — | — | — | — | — | — |
| Empleado gestor (`rol_gestor`) | Lleva a sus clientes asignados y les concede préstamos | S (h) | S (h) | — | — | S | — | — | — | — | — | E | — |
| Empleado director (`rol_director`) | Supervisa todos los clientes de su sucursal y puede conceder préstamos a cualquiera de ellos | S (h) | S (h) | — | — | S (h) | S | — | — | — | — | E (h) | — |
| Auditor (`rol_auditor`) | Revisa el registro de actividad y la integridad de los datos, solo lectura | — | S | — | — | — | — | — | S | S | — | — | — |
| Cliente (`rol_cliente`) | Consulta sus cuentas y movimientos y transfiere desde sus propias cuentas | — | — | S | S | — | — | — | — | — | E | — | — |

Herencia: "rol_gestor" incluye "rol_empleado" y "rol_director" incluye "rol_gestor" (GRANT de rol a rol).

## Cuentas y roles técnicos

No son perfiles de negocio, por lo que van aparte. Son los únicos con privilegios sobre tablas, y siempre a nivel de tabla o de columna, nunca sobre la BD entera.

| Rol o cuenta | Justificación | Privilegios |
|---|---|---|
| `rol_app` (cuenta "pandabank_app") | Login de la app en M3: leer el hash, contar intentos fallidos y dejar registro | "usuarios": S (`id_usuarios`, `usuario`, `contraseña`, `rol`, `id_clientes`, `id_empleados`, `activo`, `intentos_fallidos`), U (`intentos_fallidos`, `ultimo_login`). "auditoria": I |
| `rol_carga` (cuenta "pandabank_carga") | Carga de los datos sintéticos (seed). Solo existe en el entorno de laboratorio | S, I, D sobre las 10 tablas. Sin UPDATE ni DDL |
| "pandabank_definer" (con `rol_definer`) | DEFINER de vistas, función y procedimientos. Cuenta bloqueada y sin contraseña válida | Lo justo para ejecutar el código de cada objeto, por columnas en "clientes", "empleados" y "usuarios" para que no pueda leer ni DNI, ni salario, ni contraseña (detalle en "db/init/04_bastionado.sh"). Lo recibe por "rol_definer", rol por defecto de la cuenta |
| "root"@"localhost" | Administración de la BD (DBA). Solo por socket dentro del contenedor | Todos |

## Cuentas de MySQL de prueba

Todas con host "localhost" (solo por socket, desde dentro del contenedor) y la contraseña de "MYSQL_DEMO_PASSWORD". El nombre coincide con el usuario de la app, que es como las vistas de filas identifican a quien consulta.

| Cuenta | Rol por defecto | Quién es en los datos del seed |
|---|---|---|
| "cliente.demo" | `rol_cliente` | Cliente 1 (1 cuenta, gestor de otra sucursal) |
| "anabelen.garcia969" | `rol_cliente` | Cliente 4 (3 cuentas) |
| "nmateos5" | `rol_empleado` | Cajero, empleado 5, sucursal 1 |
| "empleado.demo" | `rol_gestor` | Gestor, empleado 2, sucursal 1 |
| "mledesma1" | `rol_director` | Director, empleado 1, sucursal 1 |
| "auditor.demo" | `rol_auditor` | Auditor de servicios centrales, empleado 49 |
| "admin.demo" | `rol_admin` | Sistemas, empleado 51 |

## Criterios

- Mínimo privilegio. Cada rol tiene solo lo que necesita su puesto. Ningún rol de negocio tiene privilegios sobre tablas, por lo que todo pasa por los filtros de fila y columna de las vistas.
- Las escrituras de negocio van por procedimientos que comprueban quién llama. El cliente solo puede transferir desde sus cuentas y el gestor solo puede conceder préstamos a sus clientes (el director, a los de su sucursal). Los procedimientos de M1 ("sp_transferencia" y "sp_conceder_prestamo") no se conceden a ningún rol de negocio.
- Los procedimientos internos ("sp_transferencia_base" y "sp_conceder_prestamo_base") solo los ejecuta el definer desde los procedimientos de fuera.
- Separación de funciones. El administrador gestiona usuarios pero no ve datos de clientes. El auditor ve el registro y la integridad pero no puede modificar nada. Ningún rol de negocio puede escribir en "auditoria". La app solo puede hacer INSERT, y la carga del laboratorio es la única que puede borrar (para regenerar los datos).
- Sin DDL fuera de root. Ninguna cuenta ni rol que no sea "root" puede crear, modificar o borrar tablas, vistas ni rutinas.
