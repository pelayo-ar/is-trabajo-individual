# Lanzamiento de ServiceDesk

Esta guía explica cómo poner en marcha ServiceDesk en una máquina Ubuntu 26.04 LTS, primero en conjunto y después por componentes.

## Requisitos

- Acceso a `sudo`.
- Paquetes necesarios:

```bash
sudo apt update
sudo apt install -y mariadb-server nginx python3 python3-venv openssl ufw fail2ban rsync curl
```

## Puesta en marcha completa

Los pasos siguientes deben ejecutarse en orden. Cada uno indica el directorio desde el que se lanza.

### 1. Base de datos

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/bd
sudo mariadb < schema.sql
```

Crea el usuario de aplicación una sola vez. Sustituye `<CONTRASEÑA>` por una contraseña real y no la guardes en el repositorio:

```bash
sudo mariadb -e "CREATE USER 'servicedesk_app'@'localhost' IDENTIFIED BY '<CONTRASEÑA>';
GRANT SELECT, INSERT, UPDATE, DELETE ON servicedesk.* TO 'servicedesk_app'@'localhost';
FLUSH PRIVILEGES;"
```

Datos de prueba (opcional, vacía las tablas antes de insertar):

```bash
sudo mariadb < datos_prueba.sql
```

### 2. Código de la aplicación y entorno virtual

El servicio ejecuta una copia del código en `/opt/servicedesk`, no el código del repositorio. Se copia con el script de sincronización:

```bash
# Directorio: ~/is-trabajo-individual
sudo mkdir -p /opt/servicedesk
./servicedesk/systemd/sincronizar_api.sh
sudo python3 -m venv /opt/servicedesk/venv
sudo /opt/servicedesk/venv/bin/pip install -r /opt/servicedesk/api/requirements.txt
```

Cada vez que cambie el código del repositorio, vuelve a ejecutar `sincronizar_api.sh` y reinicia la API.

### 3. Configuración sensible

Crea el fichero de entorno con la cadena de conexión. Solo debe poder leerlo root:

```bash
# Directorio: cualquiera
sudo mkdir -p /etc/servicedesk
sudo install -m 600 -o root -g root /dev/null /etc/servicedesk/servicedesk.env
sudo tee /etc/servicedesk/servicedesk.env > /dev/null <<'EOF'
SERVICEDESK_DB_URI=mysql+pymysql://servicedesk_app:<CONTRASEÑA>@127.0.0.1:3306/servicedesk
EOF
```

Si la contraseña contiene `@`, `:`, `/`, `#` o `%`, debe codificarse en la URL (`@` → `%40`, `#` → `%23`, `%` → `%25`).

Comprueba los permisos:

```bash
sudo stat -c '%a %U %G' /etc/servicedesk/servicedesk.env
```

Debe devolver `600 root root`.

### 4. Cuenta de servicio y unidad systemd

Crea la cuenta de sistema sin shell ni directorio personal. Si ya existe, este paso se omite:

```bash
id servicedesk >/dev/null 2>&1 || sudo adduser --system --group --no-create-home --shell /usr/sbin/nologin servicedesk
```

Instala la unidad y actívala:

```bash
# Directorio: ~/is-trabajo-individual
sudo cp servicedesk/systemd/servicedesk-api.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now servicedesk-api
```

### 5. Certificado TLS y Nginx

Genera el certificado autofirmado. Las rutas de salida son las que usa la configuración de Nginx:

```bash
# Directorio: cualquiera
sudo mkdir -p /etc/nginx/ssl
sudo openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
  -keyout /etc/ssl/private/servicedesk.key \
  -out /etc/nginx/ssl/servicedesk.crt \
  -subj "/C=ES/O=ServiceDesk/CN=servicedesk" \
  -addext "subjectAltName=DNS:servicedesk,DNS:localhost,IP:156.35.165.4,IP:127.0.0.1"
sudo chmod 600 /etc/ssl/private/servicedesk.key
```

Activa el sitio de Nginx y elimina el sitio por defecto:

```bash
# Directorio: ~/is-trabajo-individual
sudo cp servicedesk/nginx/default_https.conf /etc/nginx/sites-available/servicedesk
sudo ln -sf /etc/nginx/sites-available/servicedesk /etc/nginx/sites-enabled/servicedesk
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
```

### 6. Cortafuegos

Solo se permiten SSH, HTTP y HTTPS. La API y MariaDB escuchan únicamente en `127.0.0.1`.

Antes de activar el cortafuegos, abre una sesión SSH de reserva y comprueba que la regla de SSH está creada:

```bash
sudo ufw allow 22/tcp comment 'SSH'
sudo ufw allow 80/tcp comment 'HTTP Nginx'
sudo ufw allow 443/tcp comment 'HTTPS Nginx'
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw enable
sudo ufw status verbose
```

### 7. Comprobación

```bash
# Directorio: cualquiera
systemctl is-active mariadb nginx servicedesk-api
sudo ss -tlnp | grep -E ':(80|443|5000|3306)\s'
curl -s -o /dev/null -k -w "%{http_code}\n" https://156.35.165.4/api/incidents
```

Resultado esperado: tres veces `active`, los puertos 80 y 443 escuchando en todas las interfaces, los puertos 5000 y 3306 solo en `127.0.0.1`, y `200` en la última petición.

## Puesta en marcha por componentes

Cada componente puede controlarse por separado. El orden de dependencias es MariaDB, después la API y por último Nginx.

| Componente | Arrancar | Parar | Estado |
|---|---|---|---|
| MariaDB | `sudo systemctl start mariadb` | `sudo systemctl stop mariadb` | `systemctl status mariadb --no-pager` |
| API | `sudo systemctl start servicedesk-api` | `sudo systemctl stop servicedesk-api` | `systemctl status servicedesk-api --no-pager` |
| Nginx | `sudo systemctl start nginx` | `sudo systemctl stop nginx` | `systemctl status nginx --no-pager` |

Para reiniciar la API tras un cambio en el código:

```bash
# Directorio: ~/is-trabajo-individual
./servicedesk/systemd/sincronizar_api.sh
sudo systemctl restart servicedesk-api
```

## Control desde el repositorio

Desde la raíz del repositorio, `servicedesk.sh` controla la API a través de systemd:

```bash
# Directorio: ~/is-trabajo-individual
./servicedesk.sh arrancar    # Arranca MariaDB y la API
./servicedesk.sh estado      # Muestra MariaDB, la API y la respuesta de /api/users
./servicedesk.sh reiniciar   # Reinicia la API
./servicedesk.sh parar       # Para la API. MariaDB sigue activo
```

## Acceso

- **Uso normal:** `https://156.35.165.4`. El navegador mostrará un aviso porque el certificado es autofirmado.
- **Diagnóstico sin Nginx:** túnel SSH hacia el puerto de la API:

```bash
# Directorio: equipo local
ssh -L 5000:127.0.0.1:5000 uo300233@156.35.165.4
```

Después, accede a `http://localhost:5000`.

## Puerto ocupado

Si la API no arranca porque el puerto 5000 está en uso, identifica el proceso:

```bash
sudo ss -tlnp | grep ':5000'
pgrep -af gunicorn
```

Si el proceso no pertenece a `servicedesk-api`, deténlo con `kill <PID>` y vuelve a arrancar la unidad. Un proceso lanzado a mano debe eliminarse, porque no está bajo el control de systemd.

## Registros

- **API:** `sudo journalctl -u servicedesk-api --no-pager`
- **Peticiones HTTP:** `/var/log/nginx/access.log`
- **Errores de Nginx:** `/var/log/nginx/error.log`
- **MariaDB:** `sudo journalctl -u mariadb --no-pager`