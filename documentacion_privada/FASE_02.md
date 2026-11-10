# USO_FASE_02: Servicio de base de datos

> **Documento privado.** No forma parte de los entregables académicos.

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

- **Fase 1 completada:** usuario `servicedesk` creado, ufw activo con solo 22/tcp abierto.
- **Pendiente heredado de la Fase 1:** comprobación del fichero `99-hostname.cfg` tras reinicio.
- **Decisión de SGBD:** MariaDB en lugar de PostgreSQL. El enunciado admite un SGBD equivalente. Se elige por alineación con las prácticas de la asignatura (P2.1 y P2.2), que reutilizan PyMySQL y `mysql+pymysql`. Debe justificarse en la memoria como decisión de reutilización.

## 4. Requisitos de software, permisos y recursos

- **Sistema operativo:** Ubuntu 26.04.1 LTS.
- **Servidor de base de datos:** MariaDB 11.8.6 (`11.8.6-MariaDB-5ubuntu0.1 from Ubuntu`), paquete `mariadb-server` de los repositorios oficiales de Ubuntu.
- **Cliente:** `mariadb` 15.2.
- **Permisos:** el usuario administrativo utiliza `sudo`. La administración de MariaDB se realiza mediante autenticación por socket de `root`, sin contraseña de red.
- **Recursos:** la instalación ocupa aproximadamente 100 MB de memoria en ejecución (valor observado en `systemctl status`, pico de 105,3 MB).

## 5. Archivos y configuraciones implicados

| Ruta | Función | Modificado en esta fase |
|---|---|---|
| `/etc/mysql/mariadb.conf.d/50-server.cnf` | Configuración del servidor. Contiene `bind-address = 127.0.0.1`. | No (se verifica, no se modifica). |
| `/etc/mysql/mariadb.conf.d/60-galera.cnf` | Configuración de Galera. Tiene `bind-address` comentado. | No. |
| `/etc/mysql/debian.cnf` | Credenciales internas de mantenimiento de Debian. Acceso denegado al usuario `uo300233`, correcto. | No. |
| `~/is-trabajo-individual/servicedesk/bd/schema.sql` | Esquema de la base de datos. Crea la base `servicedesk` y las tres tablas. | Sí, creado en esta fase. |
| `~/is-trabajo-individual/servicedesk/bd/datos_prueba.sql` | Datos de prueba. | Pendiente. |

## 6. Variables de entorno y configuración

No se utilizan variables de entorno en esta fase.

Parámetros del usuario de aplicación:

| Parámetro | Valor |
|---|---|
| Base de datos | `servicedesk` |
| Usuario | `servicedesk_app` |
| Host permitido | `localhost` |
| Privilegios | `SELECT, INSERT, UPDATE, DELETE` sobre `servicedesk.*` |
| Contraseña | **Secreta.** Se guarda en papel por el administrador. No figura en el repositorio ni en esta guía. |

**Nota:** la aplicación deberá recibir la contraseña mediante una variable de entorno o un fichero de configuración fuera del repositorio. Esa decisión se documentará en la fase de la API (Fase 3).

## 7. Preparación del entorno

1. Conectarse por SSH con el usuario administrador:

   ```bash
   # Directorio: equipo local
   ssh uo300233@156.35.165.4
   ```

2. Comprobar que el sistema está actualizado y que no hay una instalación previa de MariaDB:

   ```bash
   # Directorio: ~
   mariadb --version 2>/dev/null || echo "MariaDB no instalado"
   ```

3. Crear la estructura de la práctica dentro del repositorio:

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

**Resultado observado:** `active (running)`, versión `11.8.6-MariaDB`. El servicio está habilitado (`enabled`) para arrancar con el sistema.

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

**Pendiente:** la salida de este asistente no se ha revisado en esta guía. Completar con las respuestas reales si difieren.

## 9. Comandos ejecutados

### 9.1 Comprobación de la escucha de red

```bash
# Directorio: ~
grep -rn "bind-address" /etc/mysql/
sudo ss -tlnp | grep 3306
```

Resultado:

```text
/etc/mysql/mariadb.conf.d/50-server.cnf:27:bind-address            = 127.0.0.1
/etc/mysql/mariadb.conf.d/60-galera.cnf:19:#bind-address = 0.0.0.0
LISTEN 0  80  127.0.0.1:3306  0.0.0.0:*  users:(("mariadbd",pid=19779,fd=28))
```

MariaDB escucha solo en la interfaz de bucle local.

### 9.2 Creación del esquema

```bash
# Directorio: /home/uo300233/is-trabajo-individual/servicedesk/bd
sudo mariadb < schema.sql; echo "Código de salida: $?"
```

El fichero `schema.sql` crea la base `servicedesk` (si no existe), selecciona la base con `USE` y crea las tablas `usuarios`, `incidencias` y `comentarios` con `IF NOT EXISTS`.

**Resultado:** código de salida `0` (confirmado por el administrador).

### 9.3 Creación del usuario de aplicación

Ejecutado manualmente, sin incluirlo en el repositorio porque contiene la contraseña:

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

**Resultado:** usuario creado sin errores (confirmado en `SELECT user, host FROM mysql.user`).

## 10. Procedimiento de puesta en marcha

Para reproducir esta fase en otra VM:

1. Actualizar el sistema e instalar `mariadb-server`.
2. Ejecutar `sudo mariadb_secure_installation` con las respuestas de la sección 8.1.
3. Verificar que `bind-address` vale `127.0.0.1` y que el puerto 3306 solo escucha en local.
4. Crear el usuario de aplicación con una contraseña elegida por el administrador (sección 9.3).
5. Cargar el esquema desde el directorio `servicedesk/bd`:
   ```bash
   sudo mariadb < schema.sql
   ```
6. Verificar tablas y permisos (sección 11).

## 11. Procedimiento de parada, reinicio y comprobación

Comprobación del estado:

```bash
# Directorio: ~
systemctl is-active mariadb          # active
systemctl is-enabled mariadb         # enabled
sudo ss -tlnp | grep 3306            # 127.0.0.1:3306
```

Parada y arranque:

```bash
sudo systemctl stop mariadb
sudo systemctl start mariadb
```

Tras un reinicio de la VM, el servicio debe arrancar automáticamente. **Pendiente de comprobar** tras el próximo reinicio.

## 12. Pruebas y resultados esperados

| Prueba | Comando | Resultado esperado | Resultado obtenido |
|---|---|---|---|
| Servicio activo | `systemctl status mariadb` | `active (running)` | ✔ Verificado |
| Versión | `mariadb --version` | MariaDB 11.x | ✔ 11.8.6 |
| Escucha local | `ss -tlnp \| grep 3306` | `127.0.0.1:3306` | ✔ Verificado |
| Esquema cargado | `SHOW TABLES;` | `comentarios`, `incidencias`, `usuarios` | ✔ Verificado |
| Privilegios del usuario | `SHOW GRANTS FOR 'servicedesk_app'@'localhost';` | Solo DML sobre `servicedesk.*` | ✔ Verificado |
| Lectura con el usuario de aplicación | `SELECT COUNT(*) FROM incidencias;` | `0` | ✔ Verificado |
| Denegación de DDL | `CREATE TABLE prueba (id INT);` | `ERROR 1142 ... CREATE command denied` | ✔ Verificado |
| Acceso externo al 3306 | `nc -zv -w 5 156.35.165.4 3306` desde equipo local | Conexión rechazada o filtrada | ✔ `Connection refused` |

**Lectura del resultado de `nc`:** `Connection refused` indica que el puerto está cerrado en la VM, porque MariaDB escucha solo en `127.0.0.1` y ufw no tiene regla para el 3306. Un timeout indicaría filtrado silencioso y no es el caso.

## 13. Logs y comandos de diagnóstico

```bash
# Directorio: ~
sudo journalctl -u mariadb --no-pager | tail -n 30
sudo systemctl status mariadb --no-pager
sudo ss -tlnp | grep 3306
```

Ejemplo de log de arranque correcto (extracto):

```text
Server socket created on IP: '127.0.0.1', port: '3306'.
ready for connections.
Version: '11.8.6-MariaDB-5ubuntu0.1 from Ubuntu'  socket: '/run/mysqld/mysqld.sock'  port: 3306
```

## 14. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `ERROR 1049 (42000): Unknown database 'servicedesk'` | El `schema.sql` no se ha ejecutado o ha fallado. | Ejecutar de nuevo `sudo mariadb < schema.sql` desde `servicedesk/bd` y revisar el código de salida. |
| `ERROR 1142 ... CREATE command denied` | Comportamiento esperado con el usuario de aplicación. | No es un error: confirma el mínimo privilegio. |
| `ERROR 1045 ... Access denied` con el usuario de aplicación | Contraseña incorrecta o `localhost` no coincide. | Comprobar la contraseña en papel. Recordar que el host es `localhost`. |
| `CREATE USER` falla porque el usuario ya existe | Creación previa. | Revisar con `SELECT user, host FROM mysql.user;`. Si hace falta cambiar la contraseña: `ALTER USER`. |
| `bind-address` distinto de `127.0.0.1` | Configuración modificada. | Corregir en `50-server.cnf`, reiniciar MariaDB y repetir la comprobación con `ss`. |

## 15. Limpieza o reversión

- **Eliminar el esquema** (destructivo, borra los datos):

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

Ninguna de estas operaciones debe ejecutarse sobre una base con datos sin copia previa. La copia de seguridad se tratará en la Fase 11 del proyecto (Parte 2).

## 16. Riesgos y advertencias

- **Contraseña del usuario de aplicación:** debe guardarse fuera del repositorio. No se debe escribir en el historial de la shell ni en ficheros versionados.
- **Acceso root por socket:** el administrador opera con `sudo`. Cualquier usuario con `sudo` puede administrar la base; es un riesgo asumido en esta práctica.
- **Esquema sin datos:** la tabla `comentarios` depende de `usuarios` e `incidencias` mediante `ON DELETE CASCADE`. Borrar un usuario o una incidencia elimina sus comentarios sin confirmación. Decisión tomada por el administrador; conviene recordarla en la memoria.
- **`ENUM` para prioridad y estado:** añadir un valor nuevo exige un `ALTER TABLE`, que pertenece a la administración del esquema y no a la aplicación.
- **Escritura en el repositorio:** `schema.sql` puede versionarse porque no contiene credenciales. Antes de cada commit, revisar `git status`.

## 17. Evidencias para la memoria técnica

Guardar en la carpeta de capturas o en `~/fase02_evidencias.txt`:

- Salida de `mariadb --version` y `systemctl status mariadb`.
- Salida de `ss -tlnp | grep 3306`.
- Salida de `SHOW TABLES;`.
- Salida de `SHOW GRANTS FOR 'servicedesk_app'@'localhost';`, omitiendo la línea `GRANT USAGE` con el hash de contraseña.
- Salida de la prueba de permisos, incluido el `ERROR 1142`.
- Salida de `nc -zv` desde el equipo local.
- Fragmento de `schema.sql` con las tres tablas y sus claves foráneas.