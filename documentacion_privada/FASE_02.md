# USO_FASE_02: Servicio de base de datos

> **Documento privado.** No forma parte de los entregables académicos.
> Los fragmentos de memoria del diseño y la justificación del SGBD están en `memoria/fragmentos/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 2, Servicio de base de datos.
- **Numeración global del proyecto:** 02.
- **Requisitos del enunciado que cubre:**
  - Instalar y configurar un servicio de base de datos (PostgreSQL u otro equivalente).
  - Base de datos `servicedesk`.
  - Usuario específico para la aplicación, distinto del administrador.
  - Entidades `usuarios`, `incidencias` y `comentarios` con los campos exigidos.
  - Diseño de la base de datos documentado.

## 2. Objetivo y resultado esperado

Disponer de un servidor de base de datos relacional con el esquema de ServiceDesk cargado, un usuario de aplicación con privilegios mínimos y sin exposición a la red externa.

**Resultado obtenido:** cumplido. Véase la sección 12.

## 3. Dependencias y estado previo

- **Fase 1 completada.** Usuario `servicedesk` creado, ufw activo con solo 22/tcp abierto.
- **Pendiente heredado de la Fase 1:** comprobación del fichero `99-hostname.cfg`. El hostname se mantiene tras el reinicio de la VM, pero el fichero debe confirmarse de forma explícita.
- **Decisión de SGBD:** MariaDB en lugar de PostgreSQL. Justificación en `memoria/fragmentos/fase02_justificacion_mariadb.md`.

## 4. Requisitos de software, permisos y recursos

- **Sistema operativo:** Ubuntu 26.04.1 LTS.
- **Servidor de base de datos:** MariaDB 11.8.6 (`11.8.6-MariaDB-5ubuntu0.1 from Ubuntu`), paquete `mariadb-server` de los repositorios oficiales.
- **Cliente:** `mariadb` 15.2.
- **Permisos:** la administración se realiza con `sudo` y autenticación por socket de `root`, sin contraseña de red.
- **Recursos:** unos 100 MB de memoria en ejecución (pico de 105,3 MB en `systemctl status`).

## 5. Archivos y configuraciones implicados

| Ruta | Función | Modificado en esta fase |
|---|---|---|
| `/etc/mysql/mariadb.conf.d/50-server.cnf` | Configuración del servidor. Contiene `bind-address = 127.0.0.1`. | No (se verifica). |
| `/etc/mysql/mariadb.conf.d/60-galera.cnf` | Configuración de Galera. `bind-address` comentado. | No. |
| `/etc/mysql/debian.cnf` | Credenciales de mantenimiento de Debian. Acceso denegado al usuario `uo300233`, comportamiento correcto. | No. |
| `~/is-trabajo-individual/servicedesk/bd/schema.sql` | Crea la base `servicedesk` y las tres tablas. | Sí. |
| `~/is-trabajo-individual/servicedesk/bd/datos_prueba.sql` | Datos de prueba. Vacía las tablas antes de insertar. | Sí. |

## 6. Variables de entorno y configuración

No se usan variables de entorno en esta fase.

| Parámetro | Valor |
|---|---|
| Base de datos | `servicedesk` |
| Usuario | `servicedesk_app` |
| Host permitido | `localhost` |
| Privilegios | `SELECT, INSERT, UPDATE, DELETE` sobre `servicedesk.*` |
| Contraseña | **Secreta.** Guardada en papel por el administrador. No figura en el repositorio ni en esta guía. |

La aplicación deberá recibir la contraseña mediante variable de entorno o fichero fuera del repositorio. Se decidirá en la Fase 3.

## 7. Preparación del entorno

1. Conectarse por SSH:

   ```bash
   # Directorio: equipo local
   ssh uo300233@156.35.165.4
   ```

2. Comprobar si hay una instalación previa:

   ```bash
   # Directorio: ~
   mariadb --version 2>/dev/null || echo "MariaDB no instalado"
   ```

3. Crear la estructura de la práctica:

   ```bash
   # Directorio: /home/uo300233/is-trabajo-individual
   mkdir -p servicedesk/bd
   ```

## 8. Instalación de dependencias

```bash
# Directorio: ~
sudo apt update
sudo apt install -y mariadb-server
mariadb --version
sudo systemctl status mariadb --no-pager
```

Resultado: servicio `active (running)`, versión `11.8.6`, habilitado para arrancar con el sistema.

### 8.1 Asegurar la instalación

```bash
# Directorio: ~
sudo mariadb_secure_installation
```

Respuestas utilizadas:

| Pregunta | Respuesta |
|---|---|
| Current root password | Enter |
| Switch to unix_socket authentication | Y |
| Change the root password | n |
| Remove anonymous users | Y |
| Disallow root login remotely | Y |
| Remove test database | Y |
| Reload privilege tables | Y |

## 9. Comandos ejecutados

### 9.1 Comprobación de la escucha de red

```bash
# Directorio: ~
grep -rn "bind-address" /etc/mysql/
sudo ss -tlnp | grep 3306
```

```text
/etc/mysql/mariadb.conf.d/50-server.cnf:27:bind-address            = 127.0.0.1
LISTEN 0  80  127.0.0.1:3306  0.0.0.0:*  users:(("mariadbd",pid=19779,fd=28))
```

### 9.2 Creación del esquema

```bash
# Directorio: /home/uo300233/is-trabajo-individual/servicedesk/bd
sudo mariadb < schema.sql; echo "Código de salida: $?"
```

Resultado: código de salida `0`.

### 9.3 Creación del usuario de aplicación

Ejecutado a mano, fuera del repositorio, porque contiene la contraseña:

```bash
# Directorio: ~
sudo mariadb
```

```sql
CREATE USER 'servicedesk_app'@'localhost' IDENTIFIED BY '<CONTRASEÑA>';
GRANT SELECT, INSERT, UPDATE, DELETE ON servicedesk.* TO 'servicedesk_app'@'localhost';
FLUSH PRIVILEGES;
EXIT;
```

### 9.4 Carga de datos de prueba

```bash
# Directorio: /home/uo300233/is-trabajo-individual/servicedesk/bd
sudo mariadb < datos_prueba.sql; echo "Código de salida: $?"
```

Resultado esperado y verificado: 3 usuarios, 5 incidencias y 5 comentarios. Código de salida `0`.

## 10. Procedimiento de puesta en marcha

1. Actualizar el sistema e instalar `mariadb-server`.
2. Ejecutar `sudo mariadb_secure_installation` con las respuestas de la sección 8.1.
3. Verificar que `bind-address` vale `127.0.0.1` y que el 3306 solo escucha en local.
4. Crear el usuario de aplicación (sección 9.3).
5. Cargar el esquema desde `servicedesk/bd`: `sudo mariadb < schema.sql`.
6. Cargar datos de prueba si se necesitan: `sudo mariadb < datos_prueba.sql`.
7. Verificar tablas y permisos (sección 12).

## 11. Parada, reinicio y comprobación

```bash
# Directorio: ~
systemctl is-active mariadb          # active
systemctl is-enabled mariadb         # enabled
sudo ss -tlnp | grep 3306            # 127.0.0.1:3306
sudo ufw status verbose              # 22/tcp únicamente
```

Parada y arranque manual:

```bash
sudo systemctl stop mariadb
sudo systemctl start mariadb
```

**Reinicio de la VM:** comprobado. MariaDB arranca automáticamente, escucha en `127.0.0.1:3306` y el hostname se mantiene tras el reinicio.

## 12. Pruebas y resultados

| Prueba | Comando | Resultado esperado | Resultado obtenido |
|---|---|---|---|
| Servicio activo | `systemctl status mariadb` | `active (running)` | ✔ |
| Versión | `mariadb --version` | MariaDB 11.x | ✔ 11.8.6 |
| Escucha local | `ss -tlnp \| grep 3306` | `127.0.0.1:3306` | ✔ |
| Esquema cargado | `SHOW TABLES;` | `comentarios`, `incidencias`, `usuarios` | ✔ |
| Privilegios | `SHOW GRANTS FOR 'servicedesk_app'@'localhost';` | Solo DML sobre `servicedesk.*` | ✔ |
| Lectura con usuario de aplicación | `SELECT COUNT(*) FROM incidencias;` | `0` antes de cargar datos | ✔ |
| Denegación de DDL | `CREATE TABLE prueba (id INT);` | `ERROR 1142 ... CREATE command denied` | ✔ |
| Datos de prueba | `sudo mariadb < datos_prueba.sql` | 3 usuarios, 5 incidencias, 5 comentarios | ✔ |
| Acceso externo al 3306 | `nc -zv -w 5 156.35.165.4 3306` desde equipo local | Sin conexión | ✔ `Connection refused` (ver nota) |
| Arranque tras reinicio | Reinicio de la VM | MariaDB activo sin intervención | ✔ |

**Nota sobre `nc`:** con `deny incoming` en ufw, lo habitual sería un timeout por descarte silencioso. El resultado `Connection refused` indica que el equipo responde con un rechazo. El resultado es válido para el objetivo (el 3306 no es accesible desde fuera), pero para la memoria conviene explicarlo así: MariaDB no escucha en la interfaz pública y el puerto no está permitido en ufw. La causa exacta del rechazo se ha revisado con `sudo ufw status verbose`.

## 13. Logs y diagnóstico

```bash
# Directorio: ~
sudo journalctl -u mariadb --no-pager | tail -n 30
sudo systemctl status mariadb --no-pager
sudo ss -tlnp | grep 3306
```

Extracto de arranque correcto:

```text
Server socket created on IP: '127.0.0.1', port: '3306'.
ready for connections.
Version: '11.8.6-MariaDB-5ubuntu0.1 from Ubuntu'  socket: '/run/mysqld/mysqld.sock'  port: 3306
```

## 14. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `ERROR 1049 (42000): Unknown database 'servicedesk'` | `schema.sql` no ejecutado o fallido. | Ejecutar de nuevo `sudo mariadb < schema.sql` desde `servicedesk/bd` y revisar el código de salida. |
| `ERROR 1142 ... CREATE command denied` | Comportamiento esperado con el usuario de aplicación. | No es un fallo. Confirma el mínimo privilegio. |
| `ERROR 1045 ... Access denied` | Contraseña incorrecta o host distinto de `localhost`. | Comprobar la contraseña en papel. |
| `CREATE USER` falla porque el usuario existe | Creación previa. | `SELECT user, host FROM mysql.user;` y, si hace falta, `ALTER USER`. |
| `bind-address` distinto de `127.0.0.1` | Configuración modificada. | Corregir en `50-server.cnf`, reiniciar MariaDB y repetir `ss`. |

## 15. Limpieza o reversión

- **Vaciar datos de prueba** (no destruye el esquema):

  ```bash
  # Directorio: /home/uo300233/is-trabajo-individual/servicedesk/bd
  sudo mariadb < datos_prueba.sql
  ```

- **Eliminar el esquema** (destructivo):

  ```bash
  sudo mariadb -e "DROP DATABASE servicedesk;"
  ```

- **Eliminar el usuario de aplicación:**

  ```bash
  sudo mariadb -e "DROP USER 'servicedesk_app'@'localhost';"
  ```

- **Desinstalar MariaDB** (no ejecutar sin copia de seguridad):

  ```bash
  sudo apt purge -y mariadb-server
  ```

## 16. Riesgos y advertencias

- **`TRUNCATE` en `datos_prueba.sql`:** borra todos los datos de las tres tablas antes de insertar. Usar solo en pruebas, nunca sobre datos que deban conservarse.
- **Contraseña del usuario de aplicación:** fuera del repositorio y fuera del historial de la shell.
- **Acceso root por socket:** cualquier usuario con `sudo` puede administrar la base. Riesgo asumido en la práctica.
- **Borrado en cascada:** al eliminar un usuario o una incidencia se eliminan sus comentarios sin confirmación. Decisión registrada; reversible si se cambia a `RESTRICT`.
- **`ENUM` para prioridad y estado:** añadir valores exige `ALTER TABLE`, reservado al administrador.
- **Repositorio:** `schema.sql` y `datos_prueba.sql` pueden versionarse porque no contienen credenciales. Revisar `git status` antes de cada commit.

## 17. Evidencias para la memoria

- Salida de `mariadb --version` y `systemctl status mariadb`.
- Salida de `ss -tlnp | grep 3306`.
- Salida de `SHOW TABLES;`.
- Salida de `SHOW GRANTS` para `servicedesk_app@localhost`, omitiendo la línea `GRANT USAGE` con el hash.
- Salida de la prueba de permisos con `ERROR 1142`.
- Salida de `nc -zv` desde el equipo local y de `sudo ufw status verbose`.
- Salida del `datos_prueba.sql` con el recuento de registros.
- Salida de `systemctl is-enabled mariadb` tras el reinicio.
- Fragmentos de memoria en `memoria/fragmentos/`.