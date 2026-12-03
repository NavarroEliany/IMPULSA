# Base de datos de Impulsa

La base de datos corre en Supabase (PostgreSQL 17). Esta carpeta tiene las 14 migraciones que la crearon, en el orden en que se aplicaron.

| Archivo | Qué hace |
|---|---|
| 01_impulsa_01_esquema.sql | Extensiones (unaccent, pg_trgm, pg_cron, pg_net) y las tablas principales |
| 02_impulsa_02_funciones.sql | Funciones de búsqueda, recomendación (afinidad), registro de usuarios y panel |
| 03_impulsa_03_seguridad.sql | Row Level Security y políticas de acceso por rol |
| 04_impulsa_04_ajustes.sql | Ajustes de índices y permisos |
| 05_impulsa_05_admin_y_catalogos.sql | Panel de administración, catálogos y suspensión de cuentas |
| 06 y 07 | Correcciones a la protección de roles y la suspensión |
| 08_busqueda_semantica_ia.sql | pgvector, embeddings gte-small de 384 dimensiones e índice HNSW |
| 09 a 11 | Carga de catálogos y reindexado de vectores |
| 12_radar_demanda.sql | Radar de demanda para el emprendedor |
| 13_catalogos_leidos_por_ia.sql | Productos creados a partir de un catálogo PDF |
| 14_panel_extras_y_afinidad_por_busquedas.sql | Seguidores en el panel e historial de búsquedas en la afinidad |

Para recrear la base en un proyecto nuevo de Supabase, se ejecutan los archivos en orden desde el SQL Editor. Los datos de prueba no están en estas migraciones. Los scripts `backend/seed_catalogo.py` y `backend/seed_catalogo2.py` generan el SQL que carga categorías, negocios y productos de demostración.
