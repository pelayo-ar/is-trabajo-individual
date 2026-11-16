# Fase 3: API REST

## Descripción

La API REST de ServiceDesk expone las incidencias y los comentarios almacenados en la base de datos `servicedesk` (MariaDB, véase la Fase 2). Se ha implementado con Flask, siguiendo una factoría de aplicación y blueprints, y se sirve con Gunicorn. Solo escucha en `127.0.0.1:5000`; el acceso externo se gestionará con Nginx en la Fase 6.

## Tecnologías

| Componente | Versión | Función |
|---|---|---|
| Python | 3.14 | Lenguaje de la aplicación. |
| Flask | 3.1.2 | Framework web. |
| Flask-SQLAlchemy | 3.1.1 | Acceso a la base de datos mediante ORM. |
| SQLAlchemy | 2.0.36 | Motor ORM. |
| PyMySQL | 1.1.1 | Driver de conexión con MariaDB. |
| Gunicorn | 23.0.0 | Servidor WSGI. |

## Decisiones de diseño

| Decisión | Motivo |
|---|---|
| Flask en lugar de FastAPI | Permitido por el enunciado. Reutiliza el patrón de P2.2. |
| Usuario `servicedesk_app` con DML | Mínimo privilegio. La API no puede modificar el esquema. |
| Esquema creado por `schema.sql` | La API no ejecuta DDL. |
| Configuración por variable de entorno | Evita guardar contraseñas en el repositorio. |
| Errores en JSON uniforme | Formato `{"error", "mensaje", "detalles"}` para todas las respuestas de error. |
| Validación de todos los campos antes de escribir | Evita escrituras parciales y permite devolver todos los errores a la vez. |
| `201` con cabecera `Location` al crear | Convención REST para indicar la URL del recurso creado. |
| `204` al borrar | Convención REST: operación correcta sin contenido. |
| Borrado en cascada de comentarios | Definido en `schema.sql` (`ON DELETE CASCADE`). |
| `PUT` con envío parcial | Permite modificar solo los campos indicados. Se aparta del uso estricto de REST y se documenta en la especificación. |

## Endpoints

| Método | Ruta | Descripción | Códigos |
|---|---|---|---|
| GET | `/api/incidents` | Lista incidencias. Admite filtros `status` y `priority`. | 200, 422 |
| POST | `/api/incidents` | Crea una incidencia. | 201, 400, 422 |
| GET | `/api/incidents/{id}` | Consulta una incidencia. | 200, 404 |
| PUT | `/api/incidents/{id}` | Modifica los campos enviados. | 200, 400, 404, 422 |
| DELETE | `/api/incidents/{id}` | Elimina una incidencia y sus comentarios. | 204, 404 |
| GET | `/api/incidents/{id}/comments` | Lista los comentarios de una incidencia. | 200, 404 |
| POST | `/api/incidents/{id}/comments` | Añade un comentario. | 201, 400, 404, 422 |
| GET | `/api/users` | Lista los usuarios. | 200 |
| GET | `/api/openapi.yaml` | Especificación OpenAPI. | 200 |
| GET | `/api/docs` | Interfaz Swagger UI. | 200 |

## Códigos HTTP utilizados

| Código | Cuándo se devuelve |
|---|---|
| 200 | Lectura o modificación correcta. |
| 201 | Recurso creado. Incluye cabecera `Location`. |
| 204 | Eliminación correcta, sin cuerpo. |
| 400 | Cuerpo de la petición que no es un objeto JSON. |
| 404 | Recurso inexistente o ruta no encontrada. |
| 405 | Método no permitido en esa ruta. |
| 422 | Datos con valores no válidos. Incluye `detalles` por campo. |
| 503 | Base de datos no disponible. |
| 500 | Error interno no previsto (sin detalles internos en la respuesta). |

## Ejemplos de uso

<PEGAR SALIDA: petición y respuesta de crear incidencia (201, con cabecera Location)>

<PEGAR SALIDA: petición y respuesta de validación (422 con detalles)>

<PEGAR SALIDA: petición y respuesta de comentario creado (201)>

## Limitaciones

- Sin autenticación. Se trata en la Fase 10.
- `PUT` acepta envío parcial, lo que se aparta del uso estricto de REST.
- La API no está protegida por HTTPS hasta la Fase 7.