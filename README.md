# PandaBank — Proyecto SBD 2026-27

Grupo: X · Miembros: Adrià Vidosa, Marc Moreno

Banca online (caso 2 del enunciado). BD en MySQL + app en Python, y hito a hito le vamos metiendo capas de seguridad.

## Requisitos
- Docker y Docker Compose
- Python 3.11+

## Puesta en marcha
1. cp .env.example .env   # rellenar valores
2. docker compose up -d
3. pip install -r requirements.txt
4. python app/main.py

### Ojito con el volumen
Los `.sql` de `db/init` solo se ejecutan la primera vez, cuando el volumen de MySQL está vacío. Si tocáis el esquema (o el arranque falla a medias) hay que tirar el volumen y volver a levantar:

```
docker compose down -v
docker compose up -d
```

Si no, MySQL arranca con la BD vacía y sin decir nada (me ha costado media hora darme cuenta).

## Usuarios de prueba
| Rol | Usuario | Dónde está la contraseña |
|-----|---------|---------------------------|

## Estructura
- db/       esquema, datos, vistas, roles
- app/      aplicación Python
- backup/   scripts de backup y restauración
- docs/     informes de hito e informe final
