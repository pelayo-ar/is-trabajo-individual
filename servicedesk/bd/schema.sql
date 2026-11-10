-- Creamos la base de datos con charset utf8mb4 para admitir cualquier carácter.
CREATE DATABASE IF NOT EXISTS servicedesk
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE servicedesk;

-- Tabla de usuarios: cada persona que puede reportar o comentar incidencias.
CREATE TABLE IF NOT EXISTS usuarios (
    id    INT AUTO_INCREMENT PRIMARY KEY,
    name  VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE
) ENGINE=InnoDB;

-- Tabla de incidencias. Los ENUM limitan los valores válidos en la propia base de datos.
CREATE TABLE IF NOT EXISTS incidencias (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    title       VARCHAR(200) NOT NULL,
    description TEXT,
    priority    ENUM('baja','media','alta','critica') NOT NULL DEFAULT 'media',
    status      ENUM('abierta','en_curso','resuelta','cerrada') NOT NULL DEFAULT 'abierta',
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Tabla de comentarios asociados a una incidencia y a un usuario.
-- Ambas claves foráneas usan CASCADE, según lo acordado.
CREATE TABLE IF NOT EXISTS comentarios (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    incident_id INT NOT NULL,
    user_id     INT NOT NULL,
    comment     TEXT NOT NULL,
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_comentarios_incidencia
        FOREIGN KEY (incident_id) REFERENCES incidencias(id) ON DELETE CASCADE,
    CONSTRAINT fk_comentarios_usuario
        FOREIGN KEY (user_id) REFERENCES usuarios(id) ON DELETE CASCADE
) ENGINE=InnoDB;