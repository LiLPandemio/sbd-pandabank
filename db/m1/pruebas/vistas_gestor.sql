# Pruebas de las vistas de empleado con empleado.demo (gestor, empleado 2):
#   db/m1/como.sh empleado.demo db/m1/pruebas/vistas_gestor.sql

SELECT USER();

#Sus clientes, solo los que tiene asignados y sin DNI ni fecha de nacimiento
SELECT id_clientes, nombre, apellidos, ciudad, n_cuentas, saldo_total FROM v_mis_clientes;

#cliente.demo (cliente 1) y anabelen (cliente 4) los llevan otros gestores, aqui no salen
SELECT id_clientes, nombre FROM v_mis_clientes WHERE id_clientes IN (1, 4);

#Por la vista de columnas si los ve, pero sin datos personales
SELECT * FROM v_clientes_publico WHERE id_clientes IN (1, 4);
SELECT * FROM v_empleados_directorio WHERE id_empleados IN (2, 34, 49);

#Lo que TIENE que fallar: columnas que no estan en la vista y las tablas de verdad
SELECT dni FROM v_clientes_publico LIMIT 1;
SELECT salario FROM v_empleados_directorio LIMIT 1;
SELECT dni, nombre FROM clientes LIMIT 1;
SELECT dni, salario FROM empleados LIMIT 1;
SELECT * FROM v_mis_cuentas;

SHOW GRANTS;
