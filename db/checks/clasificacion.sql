-- clasificacion de datos sacada de los COMMENT del schema
-- lanzar con:
--   docker compose exec -T db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 pandabank' < db/checks/clasificacion.sql
-- M1 (marc): solo TABLAS, sin las vistas. las columnas de una vista heredan el COMMENT de la columna
-- de la tabla, pero las calculadas (CONCAT, COUNT...) salen vacias y aparecian como "sin clasificar"

-- resumen, cuantas columnas hay de cada nivel
SELECT SUBSTRING_INDEX(column_comment, ' ', 1) AS nivel, COUNT(*) AS columnas
FROM information_schema.columns
WHERE table_schema = DATABASE()
  AND table_name IN (SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE')
GROUP BY nivel
ORDER BY FIELD(nivel, 'PUBLICO', 'INTERNO', 'CONFIDENCIAL', 'RESTRINGIDO');

-- nivel de cada tabla
SELECT table_name AS tabla, table_comment AS nivel_tabla
FROM information_schema.tables
WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE'
ORDER BY FIELD(table_comment, 'RESTRINGIDO', 'CONFIDENCIAL', 'INTERNO', 'PUBLICO'), table_name;

-- detalle de lo restringido y confidencial
SELECT table_name AS tabla, column_name AS columna, column_comment AS clasificacion
FROM information_schema.columns
WHERE table_schema = DATABASE()
  AND table_name IN (SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE')
  AND (column_comment LIKE 'RESTRINGIDO%' OR column_comment LIKE 'CONFIDENCIAL%')
ORDER BY FIELD(SUBSTRING_INDEX(column_comment, ' ', 1), 'RESTRINGIDO', 'CONFIDENCIAL'), table_name, ordinal_position;

-- columnas sin clasificar, tiene que salir vacio
SELECT table_name AS tabla, column_name AS columna
FROM information_schema.columns
WHERE table_schema = DATABASE() AND column_comment = ''
  AND table_name IN (SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE');
