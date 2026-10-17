# Clasificación de datos de PandaBank

Se clasifican todas las columnas del esquema en cuatro niveles de sensibilidad. La clasificación está guardada en la propia BD, en el COMMENT de cada columna y de cada tabla, por lo que no se queda desactualizada en un documento aparte. Se consulta con "db/checks/clasificacion.sql".

Este listado sale de esa consulta a fecha 17/10 (87 columnas, ninguna sin clasificar).

## Niveles

- PUBLICO: se puede publicar sin problema, por ejemplo en la web del banco.
- INTERNO: uso dentro del banco. Si se filtra no perjudica a nadie de forma directa (identificadores, estados, tipos, puestos).
- CONFIDENCIAL: datos personales y financieros de clientes y empleados. Si se filtran hay daño para el cliente y para el banco.
- RESTRINGIDO: datos que permiten suplantar a alguien o hacer fraude de forma directa. Acceso mínimo y cifrado en M3.

Entre paréntesis va la categoría del dato: personal, financiero, laboral, credenciales o actividad. Con esto se cubren de sobra las 3 categorías de datos sensibles que pide el enunciado.

El nivel de cada tabla es el más alto de sus columnas.

## Resumen

- PUBLICO: 5 columnas
- INTERNO: 44 columnas
- CONFIDENCIAL: 34 columnas
- RESTRINGIDO: 5 columnas

Por tabla:

- RESTRINGIDO: "clientes", "empleados", "tarjetas", "usuarios"
- CONFIDENCIAL: "auditoria", "cuentas", "movimientos", "prestamos", "transferencias"
- PUBLICO: "sucursales"

## RESTRINGIDO

- clientes.dni (personal)
- empleados.dni (personal)
- tarjetas.numero (financiero)
- tarjetas.caducidad (financiero)
- usuarios.contraseña (credenciales)

El DNI va aquí y no en confidencial porque junto con el nombre y la fecha de nacimiento basta para suplantar al cliente en muchos trámites. El PAN y la caducidad juntos permiten pagar en webs que no piden CVV. El CVV no se guarda.

## CONFIDENCIAL

- clientes: nombre, apellidos, fecha_nacimiento, correo, telefono, direccion, ciudad, codigo_postal (personal)
- cuentas: iban, saldo (financiero)
- movimientos: fecha, tipo, importe, saldo_resultante, concepto (financiero)
- transferencias: iban_destino, importe, concepto, fecha (financiero) y beneficiario (personal)
- prestamos: importe, tipo_interes, plazo_meses, fecha_inicio, estado (financiero)
- tarjetas: limite_diario (financiero)
- empleados: telefono (personal) y salario (laboral)
- usuarios: usuario (credenciales) y ultimo_login (actividad)
- auditoria: fecha, accion, detalle (actividad) e ip (personal)

El nombre del beneficiario de una transferencia es un dato personal de alguien que muchas veces no es cliente nuestro, por lo que se trata igual que los datos de clientes.

## INTERNO

- Todos los identificadores (id_*) y claves foráneas.
- Estados, tipos y flags: cuentas.tipo, cuentas.estado, tarjetas.tipo, tarjetas.estado, transferencias.estado, usuarios.rol, usuarios.activo, usuarios.intentos_fallidos, empleados.activo.
- Fechas de alta: clientes.fecha_alta, cuentas.fecha_apertura, empleados.fecha_alta, usuarios.fecha_creacion.
- Datos corporativos de empleados: nombre, apellidos, correo de empresa y puesto (laboral).
- auditoria.tabla_afectada y auditoria.id_registro.

## PUBLICO

- sucursales: codigo, nombre, direccion, ciudad, telefono

## Uso en los siguientes hitos

- M1: las vistas de columnas ocultan lo CONFIDENCIAL y RESTRINGIDO a quien no lo necesita.
- M2: los roles se dan sobre vistas y no sobre las tablas de nivel RESTRINGIDO.
- M3: cifrado de columnas para "tarjetas.numero" y "clientes.dni", y enmascaramiento en vistas del IBAN y del PAN.
