# Diseño de la base de datos

## Descripción general

La base de datos `servicedesk` almacena los usuarios que intervienen en el servicio, las incidencias registradas y los comentarios asociados a cada incidencia. El esquema se define en `servicedesk/bd/schema.sql` y se utiliza con el motor MariaDB 11.8 con codificación `utf8mb4` y motor de almacenamiento `InnoDB`, lo que permite claves foráneas y transacciones.

## Modelo entidad-relación

```mermaid
erDiagram
    USUARIOS ||--o{ COMENTARIOS : escribe
    INCIDENCIAS ||--o{ COMENTARIOS : recibe

    USUARIOS {
        int id PK
        varchar name
        varchar email UK
    }

    INCIDENCIAS {
        int id PK
        varchar title
        text description
        enum priority
        enum status
        timestamp created_at
        timestamp updated_at
    }

    COMENTARIOS {
        int id PK
        int incident_id FK
        int user_id FK
        text comment
        timestamp created_at
    }
```

## Diccionario de datos

| Tabla | Campo | Tipo | Restricciones | Descripción |
|---|---|---|---|---|
| usuarios | id | INT | PK, autoincremento | Identificador del usuario. |
| usuarios | name | VARCHAR(100) | NOT NULL | Nombre del usuario. |
| usuarios | email | VARCHAR(255) | NOT NULL, UNIQUE | Correo electrónico, sin repetidos. |
| incidencias | id | INT | PK, autoincremento | Identificador de la incidencia. |
| incidencias | title | VARCHAR(200) | NOT NULL | Título breve. |
| incidencias | description | TEXT | Opcional | Descripción detallada. |
| incidencias | priority | ENUM | NOT NULL, por defecto `media` | `baja`, `media`, `alta`, `critica`. |
| incidencias | status | ENUM | NOT NULL, por defecto `abierta` | `abierta`, `en_curso`, `resuelta`, `cerrada`. |
| incidencias | created_at | TIMESTAMP | Por defecto la fecha actual | Fecha de creación. |
| incidencias | updated_at | TIMESTAMP | Se actualiza al modificar | Fecha de la última modificación. |
| comentarios | id | INT | PK, autoincremento | Identificador del comentario. |
| comentarios | incident_id | INT | FK → incidencias.id, NOT NULL | Incidencia a la que pertenece. |
| comentarios | user_id | INT | FK → usuarios.id, NOT NULL | Autor del comentario. |
| comentarios | comment | TEXT | NOT NULL | Contenido del comentario. |
| comentarios | created_at | TIMESTAMP | Por defecto la fecha actual | Fecha de creación. |

## Claves foráneas y borrado en cascada

- `comentarios.incident_id` referencia a `incidencias.id` con `ON DELETE CASCADE`. Al eliminar una incidencia se eliminan sus comentarios, lo que evita comentarios huérfanos.
- `comentarios.user_id` referencia a `usuarios.id` con `ON DELETE CASCADE`. Esta decisión implica que al eliminar un usuario se pierden sus comentarios. Es una elección de diseño que se acepta por simplicidad en el alcance de la práctica; una alternativa más conservadora sería `RESTRICT` para preservar el historial.

## Justificación de los tipos ENUM

Los campos `priority` y `status` se definen como `ENUM` para que la propia base de datos rechace valores fuera del conjunto previsto. Esto garantiza la integridad sin depender únicamente de la validación de la API. Su desventaja es que añadir un valor nuevo requiere una modificación del esquema (`ALTER TABLE`), que se reserva al administrador.

## Gestión de usuarios de la base de datos

La aplicación utiliza un usuario propio, `servicedesk_app`, limitado a `localhost` y con privilegios `SELECT, INSERT, UPDATE, DELETE` sobre `servicedesk.*`. No dispone de permisos para modificar la estructura de las tablas (`CREATE`, `ALTER`, `DROP`), lo que se ha comprobado con un error `ERROR 1142` al intentar crear una tabla.