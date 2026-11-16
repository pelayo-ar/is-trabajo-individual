# Lanzamiento de ServiceDesk

Guía para poner en marcha el proyecto desde cero o en otra máquina Ubuntu.

## Requisitos

- Ubuntu con `mariadb-server`, `python3`, `python3-venv`, `curl` y `sudo`.
- Acceso `sudo` para el usuario que ejecuta el proyecto.

## Creación de la base de datos (manual)

El script `servicedesk.sh` hace estos pasos automáticamente. Si quieres hacerlos a mano:

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/bd
sudo mariadb < schema.sql
```

Después, crea el usuario de aplicación (sustituye `<CONTRASEÑA>`, no la guardes en el repositorio):

```bash
sudo mariadb -e "CREATE USER 'servicedesk_app'@'localhost' IDENTIFIED BY '<CONTRASEÑA>';
GRANT SELECT, INSERT, UPDATE, DELETE ON servicedesk.* TO 'servicedesk_app'@'localhost';
FLUSH PRIVILEGES;"
```

Datos de prueba (opcional; vacía las tablas antes de insertar):

```bash
sudo mariadb < datos_prueba.sql
```

## Puesta en marcha y parada de MariaDB

```bash
sudo systemctl start mariadb      # Arrancar
sudo systemctl stop mariadb       # Parar
sudo systemctl restart mariadb    # Reiniciar
systemctl status mariadb --no-pager
```

## Lanzamiento del proyecto

Desde la raíz del repositorio:

```bash
./servicedesk.sh arrancar   # Pide la contraseña de servicedesk_app
./servicedesk.sh estado     # Comprueba MariaDB, la API y /api/users
./servicedesk.sh parar      # Para la API (MariaDB sigue activo)
```

## Acceso

La API y la interfaz escuchan solo en `127.0.0.1:5000`, por diseño de seguridad. Desde tu equipo, abre un túnel SSH:

```bash
# Directorio: equipo local
ssh -L 5000:127.0.0.1:5000 uo300233@156.35.165.4
```

Después entra en `http://localhost:5000`.

## Puerto ocupado

```bash
sudo ss -tlnp | grep ':5000'
pgrep -af gunicorn
kill <PID_del_proceso_principal>
```

## Registros

- `logs/acceso.log`: peticiones HTTP recibidas por Gunicorn.
- `logs/error.log`: errores de la API.
- `journalctl -u mariadb`: registros de MariaDB.