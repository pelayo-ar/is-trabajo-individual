-- Datos de prueba para la base servicedesk.
-- Este script es opcional y está pensado para las pruebas funcionales (Fase 11).
-- Lo ejecuta el administrador (root por socket), no la aplicación:
--   sudo mariadb < datos_prueba.sql
-- Es idempotente: vacía las tablas antes de insertar, así puede repetirse sin duplicados.

USE servicedesk;

-- Vaciamos las tablas en orden de dependencia (primero las hijas) y reiniciamos los contadores de ID.
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE comentarios;
TRUNCATE TABLE incidencias;
TRUNCATE TABLE usuarios;
SET FOREIGN_KEY_CHECKS = 1;

-- Usuarios de prueba. Los correos usan el dominio reservado example.com para no tratar datos reales.
INSERT INTO usuarios (name, email) VALUES
    ('Ana Pérez',     'ana.perez@example.com'),
    ('Luis García',   'luis.garcia@example.com'),
    ('Marta Ruiz',    'marta.ruiz@example.com');

-- Incidencias de prueba con los cuatro valores posibles de prioridad y estado.
INSERT INTO incidencias (title, description, priority, status) VALUES
    ('El portátil no arranca',        'Tras una actualización, el equipo se queda en la pantalla de inicio.', 'critica', 'abierta'),
    ('Impresora sin conexión',        'La impresora de la planta 2 no aparece en la red.',                   'alta',    'en_curso'),
    ('Solicitud de nuevo software',   'Se necesita una licencia de editor de vídeo para el equipo de marketing.', 'baja', 'abierta'),
    ('Correo sin sincronizar',        'El móvil no recibe los correos desde ayer.',                          'media',   'resuelta'),
    ('Acceso a carpeta compartida',   'No se puede acceder a la carpeta del proyecto X.',                    'media',   'cerrada');

-- Comentarios de prueba asociados a incidencias y usuarios existentes.
-- Los IDs se asignan en el orden de inserción anterior (incidencias 1 a 5, usuarios 1 a 3).
INSERT INTO comentarios (incident_id, user_id, comment) VALUES
    (1, 1, 'He reiniciado el equipo en modo seguro y sigue sin arrancar.'),
    (1, 3, 'Revisaremos la actualización instalada ayer.'),
    (2, 2, 'La impresora responde por IP pero no por nombre.'),
    (4, 1, 'Confirmado: el móvil ya recibe correos.'),
    (5, 3, 'Permisos restablecidos por el equipo de sistemas.');

-- Comprobación rápida: contamos registros de cada tabla para verificar la carga.
SELECT 'usuarios' AS tabla, COUNT(*) AS registros FROM usuarios
UNION ALL
SELECT 'incidencias', COUNT(*) FROM incidencias
UNION ALL
SELECT 'comentarios', COUNT(*) FROM comentarios;