# Lanzamiento de ServiceDesk

Esta guía explica cómo poner en marcha ServiceDesk desde cero en una máquina Ubuntu 26.04 LTS.

- **Pasos 1 a 7 (Parte 1):** servicio de incidencias. Base de datos, API, interfaz web, Nginx, HTTPS, systemd y cortafuegos.
- **Pasos 8 a 18 (Parte 2):** operación. Monitorización, alertas, notificaciones, Grafana, copias de seguridad, restauración y comprobación del arranque automático.

Convenciones:

- Los comandos se ejecutan en la VM (`156.35.165.4`, usuario `uo300233`), salvo que se indique otra cosa.
- Cada paso indica el directorio desde el que se lanza. `~/is-trabajo-individual` es la raíz del repositorio.

## Requisitos

Paquetes de la Parte 1:

```bash
sudo apt update
sudo apt install -y mariadb-server nginx python3 python3-venv openssl ufw fail2ban rsync curl bc
```

Versiones de los componentes de la Parte 2:

| Componente | Versión | Origen |
|---|---|---|
| Node Exporter | 1.12.1 | Release oficial de GitHub |
| Prometheus y `promtool` | 3.15.0 | Release oficial de GitHub |
| Alertmanager y `amtool` | 0.29.0 | Release oficial de GitHub |
| Grafana | Última disponible en el repositorio APT de Grafana | `apt` (paso 15) |
| `hey` | Binario incluido en `servicedesk/carga/` | Se ejecuta en el PC con Windows, no en la VM |

---

## Parte 1: servicio

### 1. Base de datos

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/bd
sudo mariadb < schema.sql
```

Crea el usuario de la aplicación una sola vez. Solo tiene permisos de datos sobre `servicedesk`, no de estructura:

```bash
sudo mariadb -e "CREATE USER 'servicedesk_app'@'localhost' IDENTIFIED BY '<CONTRASEÑA>';
GRANT SELECT, INSERT, UPDATE, DELETE ON servicedesk.* TO 'servicedesk_app'@'localhost';
FLUSH PRIVILEGES;"
```

Datos de prueba (opcional). **Atención:** el script vacía las tablas antes de insertar los datos:

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/bd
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

Cada vez que cambie el código del repositorio, vuelve a ejecutar `sincronizar_api.sh` y reinicia la API (ver el paso 14).

### 3. Configuración sensible

Crea el fichero de entorno con la cadena de conexión. Solo puede leerlo root:

```bash
# Directorio: cualquiera
sudo mkdir -p /etc/servicedesk
sudo install -m 600 -o root -g root /dev/null /etc/servicedesk/servicedesk.env
sudo tee /etc/servicedesk/servicedesk.env > /dev/null <<'EOF'
SERVICEDESK_DB_URI=mysql+pymysql://servicedesk_app:<CONTRASEÑA>@127.0.0.1:3306/servicedesk
EOF
```

Si la contraseña contiene `@`, `:`, `/`, `#` o `%`, codifícala en la URL (`@` → `%40`, `#` → `%23`, `%` → `%25`).

Comprueba los permisos. Debe devolver `600 root root`:

```bash
sudo stat -c '%a %U %G' /etc/servicedesk/servicedesk.env
```

### 4. Cuenta de servicio y unidad de la API

Crea la cuenta de sistema sin shell ni directorio personal. Si ya existe, este paso se omite:

```bash
id servicedesk >/dev/null 2>&1 || sudo adduser --system --group --no-create-home --shell /usr/sbin/nologin servicedesk
```

Instala la unidad y actívala. La unidad ejecuta Gunicorn con **un único worker** (`-w 1`), decisión de la Parte 2 explicada en el paso 14:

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

Activa el sitio de Nginx y desactiva el sitio por defecto:

```bash
# Directorio: ~/is-trabajo-individual
sudo cp servicedesk/nginx/default_https.conf /etc/nginx/sites-available/servicedesk
sudo ln -sf /etc/nginx/sites-available/servicedesk /etc/nginx/sites-enabled/servicedesk
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
```

### 6. Cortafuegos

Solo se permiten SSH, HTTP y HTTPS. La API, MariaDB, Prometheus, Alertmanager, Node Exporter, el receptor de alertas y Grafana escuchan únicamente en `127.0.0.1`, así que no necesitan regla.

Antes de activar el cortafuegos, abre una sesión SSH de reserva y comprueba que la regla de SSH existe:

```bash
sudo ufw allow 22/tcp comment 'SSH'
sudo ufw allow 80/tcp comment 'HTTP Nginx'
sudo ufw allow 443/tcp comment 'HTTPS Nginx'
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw enable
sudo ufw status verbose
```

### 7. Comprobación de la Parte 1

```bash
# Directorio: cualquiera
systemctl is-active mariadb nginx servicedesk-api
sudo ss -tlnp | grep -E ':(80|443|5000|3306)\s'
curl -s -o /dev/null -k -w "%{http_code}\n" https://156.35.165.4/api/incidents
```

Resultado esperado: tres veces `active`; los puertos 80 y 443 escuchando en todas las interfaces; los puertos 5000 y 3306 solo en `127.0.0.1`; y `200` en la última petición.

---

## Parte 2: operación

### 8. Usuarios de sistema y directorios

Cada servicio de monitorización y copia tiene su propio usuario de sistema, sin shell ni directorio personal. Si el usuario ya existe, la línea se omite:

```bash
# Directorio: cualquiera
id node_exporter >/dev/null 2>&1 || sudo useradd --system --no-create-home --shell /usr/sbin/nologin node_exporter
id prometheus    >/dev/null 2>&1 || sudo useradd --system --no-create-home --shell /usr/sbin/nologin prometheus
id alertmanager  >/dev/null 2>&1 || sudo useradd --system --no-create-home --shell /usr/sbin/nologin alertmanager
id alertas       >/dev/null 2>&1 || sudo useradd --system --no-create-home --shell /usr/sbin/nologin alertas

sudo mkdir -p /etc/prometheus /var/lib/prometheus
sudo mkdir -p /etc/alertmanager /var/lib/alertmanager
sudo mkdir -p /var/lib/servicedesk-alertas /opt/servicedesk/monitorizacion

sudo chown prometheus:prometheus /var/lib/prometheus
sudo chown alertmanager:alertmanager /var/lib/alertmanager
sudo chown alertas:alertas /var/lib/servicedesk-alertas
```

### 9. Binarios de Node Exporter, Prometheus y Alertmanager

Descarga cada herramienta desde `/tmp`, verifica su huella SHA-256 y la instala en `/usr/local/bin`.

**Node Exporter 1.12.1:**

```bash
# Directorio: /tmp
cd /tmp
curl -LO https://github.com/prometheus/node_exporter/releases/download/v1.12.1/node_exporter-1.12.1.linux-amd64.tar.gz
curl -LO https://github.com/prometheus/node_exporter/releases/download/v1.12.1/sha256sums.txt
sha256sum -c --ignore-missing sha256sums.txt
tar -xzf node_exporter-1.12.1.linux-amd64.tar.gz
sudo install -m 0755 node_exporter-1.12.1.linux-amd64/node_exporter /usr/local/bin/node_exporter
node_exporter --version
```

**Prometheus 3.15.0 (incluye `promtool`):**

```bash
# Directorio: /tmp
cd /tmp
curl -LO https://github.com/prometheus/prometheus/releases/download/v3.15.0/prometheus-3.15.0.linux-amd64.tar.gz
curl -LO https://github.com/prometheus/prometheus/releases/download/v3.15.0/sha256sums.txt
sha256sum -c --ignore-missing sha256sums.txt
tar -xzf prometheus-3.15.0.linux-amd64.tar.gz
sudo install -m 0755 prometheus-3.15.0.linux-amd64/prometheus /usr/local/bin/prometheus
sudo install -m 0755 prometheus-3.15.0.linux-amd64/promtool /usr/local/bin/promtool
prometheus --version
```

**Alertmanager 0.29.0 (incluye `amtool`):**

```bash
# Directorio: /tmp
cd /tmp
curl -LO https://github.com/prometheus/alertmanager/releases/download/v0.29.0/alertmanager-0.29.0.linux-amd64.tar.gz
curl -LO https://github.com/prometheus/alertmanager/releases/download/v0.29.0/sha256sums.txt
sha256sum -c --ignore-missing sha256sums.txt
tar -xzf alertmanager-0.29.0.linux-amd64.tar.gz
sudo install -m 0755 alertmanager-0.29.0.linux-amd64/alertmanager /usr/local/bin/alertmanager
sudo install -m 0755 alertmanager-0.29.0.linux-amd64/amtool /usr/local/bin/amtool
alertmanager --version
```

### 10. Receptor de alertas

El receptor es un pequeño servidor HTTP que recibe las notificaciones de Alertmanager y las guarda en `/var/lib/servicedesk-alertas/alertas.jsonl`.

**Importante:** ningún script de sincronización copia `alert_receiver.py` a `/opt`. Hay que copiarlo a mano, y repetir el copiado si se modifica:

```bash
# Directorio: ~/is-trabajo-individual
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/alert_receiver.py /opt/servicedesk/monitorizacion/alert_receiver.py
```

### 11. Configuración de Prometheus y Alertmanager

Instala las reglas y las configuraciones en sus rutas del sistema. Valida cada fichero antes de arrancar los servicios:

```bash
# Directorio: ~/is-trabajo-individual
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/alerts.yml /etc/prometheus/alerts.yml
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/prometheus.yml /etc/prometheus/prometheus.yml
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/alertmanager.yml /etc/alertmanager/alertmanager.yml

promtool check rules /etc/prometheus/alerts.yml
promtool check config /etc/prometheus/prometheus.yml
amtool check-config /etc/alertmanager/alertmanager.yml
```

Las reglas de alerta definidas son `ServiceDeskAPIDown`, `ServiceDeskCPUHigh`, `ServiceDeskHighErrorRate`, `ServiceDeskDiskHigh` y `ServiceDeskMariaDBDown`. Los umbrales y su justificación están en la memoria.

### 12. Unidades de systemd y arranque de la monitorización

Instala las unidades de los servicios de monitorización y el receptor, y actívalas. Todas se habilitan para arrancar con la máquina:

```bash
# Directorio: ~/is-trabajo-individual
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/node_exporter.service /etc/systemd/system/node_exporter.service
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/prometheus.service /etc/systemd/system/prometheus.service
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/alertmanager.service /etc/systemd/system/alertmanager.service
sudo install -m 0644 -o root -g root servicedesk/monitorizacion/alert-receiver.service /etc/systemd/system/alert-receiver.service

sudo systemctl daemon-reload
sudo systemctl enable --now node_exporter prometheus alertmanager alert-receiver
```

Los servicios escuchan solo en local: Node Exporter en `127.0.0.1:9100`, Prometheus en `127.0.0.1:9090`, Alertmanager en `127.0.0.1:9093` y el receptor en `127.0.0.1:5001`.

Comprobación:

```bash
# Directorio: cualquiera
systemctl is-active node_exporter prometheus alertmanager alert-receiver
sudo ss -tlnp | grep -E ':(9090|9093|9100|5001)\s'
curl -s -o /dev/null -w "Prometheus: %{http_code}\n" http://127.0.0.1:9090/-/ready
curl -s -o /dev/null -w "Alertmanager: %{http_code}\n" http://127.0.0.1:9093/-/ready
curl -s http://127.0.0.1:9090/api/v1/targets | python3 -c "import sys,json; [print(t['labels']['job'], t['health']) for t in json.load(sys.stdin)['data']['activeTargets']]"
```

Resultado esperado: cuatro veces `active`; los puertos solo en `127.0.0.1`; `200` en ambos `/-/ready`; y los targets `prometheus` y `node` en `up`. El target `servicedesk` estará en `up` después del paso 14.

**Sincronización posterior de la configuración de monitorización.** Cuando cambie algún fichero de `servicedesk/monitorizacion/`, usa el script de sincronización. Valida las reglas, respalda la configuración anterior, instala los ficheros, recarga los servicios y restaura lo anterior si algo falla:

```bash
# Directorio: ~/is-trabajo-individual
./servicedesk/monitorizacion/sincronizar_monitorizacion.sh
```

### 13. Notificaciones: prueba de extremo a extremo

Comprueba que una alerta llega desde Prometheus hasta el receptor. Detén la API durante unos minutos y revisa el fichero de alertas. Después la recuperas:

```bash
# Directorio: cualquiera
sudo systemctl stop servicedesk-api
# Esperamos unos 90 segundos a que Prometheus pase la alerta a "firing".
sudo systemctl start servicedesk-api
sudo tail -n 4 /var/lib/servicedesk-alertas/alertas.jsonl
```

Deben aparecer las notificaciones `firing` y, tras la recuperación, `resolved` de `ServiceDeskAPIDown`.

### 14. Instrumentación de la aplicación: métricas y health check

La aplicación ya incluye su instrumentación (`servicedesk_api/metricas.py`) y el endpoint `/health` (`servicedesk_api/health/`). Solo hay que sincronizar el código y reiniciar la API:

```bash
# Directorio: ~/is-trabajo-individual
./servicedesk/systemd/sincronizar_api.sh
sudo systemctl restart servicedesk-api
```

Comprueba las métricas y el health check:

```bash
# Directorio: cualquiera
curl -s http://127.0.0.1:5000/metrics | grep -E '^servicedesk_' | cut -d' ' -f1 | sort -u
curl -sk -w "\n%{http_code}\n" https://127.0.0.1/health
```

Resultado esperado: aparecen las métricas `servicedesk_http_requests_total`, `servicedesk_http_errors_total`, `servicedesk_http_request_duration_seconds` y `servicedesk_app_up`. `/health` devuelve `200` con `{"status": "ok", "database": "ok"}`.

**Bloqueo de `/metrics` desde el exterior.** Las métricas no deben publicarse en el puerto 443. El bloque HTTPS de Nginx debe contener la regla siguiente, por encima de `location /`:

```nginx
location = /metrics {
    deny all;
}
```

Comprueba que Nginx la aplica. Debe devolver `403`, mientras que la aplicación sigue respondiendo `200` en su puerto local:

```bash
# Directorio: cualquiera
curl -sk -o /dev/null -w "Nginx /metrics: %{http_code}\n" https://127.0.0.1/metrics
curl -s -o /dev/null -w "Gunicorn /metrics: %{http_code}\n" http://127.0.0.1:5000/metrics
```

**Por qué un único worker.** La unidad de la API usa `-w 1`. Las métricas de `prometheus_client` se guardan en la memoria de cada proceso. Con varios workers, cada lectura de `/metrics` puede caer en un proceso distinto y los contadores parecen retroceder. Con un worker los datos son coherentes, a costa de la concurrencia. Para volver a varios workers haría falta el modo multiproceso de `prometheus_client`, que no está implementado.

### 15. Grafana

Instala Grafana desde su repositorio oficial:

```bash
# Directorio: cualquiera
sudo apt update
sudo apt install -y apt-transport-https software-properties-common wget gnupg
sudo mkdir -p /etc/apt/keyrings
wget -q -O - https://apt.grafana.com/gpg-full.key | gpg --dearmor | sudo tee /etc/apt/keyrings/grafana.gpg > /dev/null
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" | sudo tee /etc/apt/sources.list.d/grafana.list
sudo apt update
sudo apt install -y grafana
```

Grafana tiene que escuchar solo en local. Comprueba la dirección configurada:

```bash
sudo grep -E '^;?http_(addr|port)' /etc/grafana/grafana.ini
```

Si `http_addr` no está fijado a `127.0.0.1`, Grafana escucha en todas las interfaces. Edita `/etc/grafana/grafana.ini`, fija `http_addr = 127.0.0.1` y reinicia el servicio. Después habilítalo y arráncalo:

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now grafana-server
systemctl status grafana-server --no-pager
```

**Acceso desde el PC.** Grafana no se publica en Internet. Abre un túnel SSH desde el PC con Windows y mantenlo abierto mientras se usa Grafana:

```powershell
# Directorio: cualquiera en el PC
ssh -L 3000:127.0.0.1:3000 uo300233@156.35.165.4
```

Abre `http://127.0.0.1:3000` en el navegador. El usuario inicial es `admin`. Cambia la contraseña en el primer acceso y no la guardes en el repositorio.

**Configuración inicial:**

1. En **Connections → Data sources**, añade un datasource **Prometheus** con la URL `http://127.0.0.1:9090` y pulsa **Save & test**.
2. En **Dashboards → New → Import → Upload JSON file**, selecciona `servicedesk/monitorizacion/grafana/servicedesk-dashboard.json` y elige el datasource Prometheus. El dashboard se llama **ServiceDesk - Operación**.

Para consultar Prometheus desde el PC, evita el puerto local 9090, porque Windows suele tenerlo reservado. Usa otro puerto local:

```powershell
ssh -L 19090:127.0.0.1:9090 uo300233@156.35.165.4
```

Después abre `http://127.0.0.1:19090`.

### 16. Copias de seguridad

Instala los scripts, las unidades y el temporizador de copias. El temporizador genera una copia diaria a las `03:00`:

```bash
# Directorio: ~/is-trabajo-individual
sudo ./servicedesk/systemd/instalar_backup.sh
```

Los scripts quedan en `/usr/local/lib/servicedesk/backup/` y las copias en `/var/backups/servicedesk/`, con permisos `700` y propietario `root`. Se conservan las últimas siete copias. Cada copia lleva un fichero `.sha256`.

Genera una copia manual para comprobar el proceso:

```bash
sudo systemctl start servicedesk-backup.service
sudo journalctl -u servicedesk-backup --no-pager | tail -n 10
sudo ls -l /var/backups/servicedesk/
sudo bash -c 'cd /var/backups/servicedesk && sha256sum -c *.sha256'
sudo /usr/local/lib/servicedesk/backup/verificar_copia.sh
systemctl list-timers servicedesk-backup.timer --no-pager
```

`verificar_copia.sh` comprueba la integridad, la huella, la marca de fin del volcado y restaura la copia en una base temporal (`servicedesk_verificacion`), que elimina al terminar. Los recuentos de la base temporal pueden diferir si hubo escrituras después de la copia.

### 17. Restauración

**Operación destructiva.** Los datos actuales se sustituyen por los de la copia. Todo lo creado después de la copia se pierde. El script guarda antes una copia previa del estado actual en `/var/backups/servicedesk/previa_restauracion_*`.

```bash
# Directorio: ~/is-trabajo-individual
sudo ls -l /var/backups/servicedesk/
sudo systemctl stop servicedesk-api
sudo /usr/local/lib/servicedesk/backup/restaurar_bd.sh /var/backups/servicedesk/NOMBRE.sql.gz
sudo systemctl start servicedesk-api
curl -sk -o /dev/null -w "%{http_code}\n" https://127.0.0.1/health
```

Sustituye `NOMBRE.sql.gz` por la copia elegida. El script verifica la huella y pide escribir `SI` para continuar.

Parar la API durante la restauración evita escrituras concurrentes. Así se conoce con precisión el tiempo de recuperación (RTO).

### 18. Reinicio de la máquina y arranque automático

Reinicia la VM y comprueba que todos los servicios arrancan sin intervención manual:

```bash
# Directorio: cualquiera
sudo reboot
```

Tras reconectar por SSH:

```bash
systemctl is-enabled mariadb nginx servicedesk-api prometheus alertmanager node_exporter grafana-server alert-receiver servicedesk-backup.timer ufw fail2ban
systemctl is-active mariadb nginx servicedesk-api prometheus alertmanager node_exporter grafana-server alert-receiver servicedesk-backup.timer ufw fail2ban
curl -sk -o /dev/null -w "%{http_code}\n" https://127.0.0.1/health
```

Resultado esperado: todos los servicios en `enabled` y `active`, y `200` en el health check.

**Punto ciego durante el reinicio.** Mientras la VM está apagada no hay monitorización, así que no se generan alertas. Eso es esperable, pero hay que tenerlo en cuenta al revisar el historial de alertas.

---

## Pruebas de carga

Las pruebas de carga se ejecutan desde el PC con Windows, contra la VM propia y solo contra esta.

```powershell
# Directorio: servicedesk\carga del repositorio en el PC (donde está hey.exe)
powershell -ExecutionPolicy Bypass -File .\prueba_carga.ps1
```

El script lanza `hey` con 1, 5, 10, 20 y 40 conexiones, durante 60 segundos cada escalón, y guarda los resultados en `evidencias\fase20_AAAAMMDD_HHMMSS\`. Se detiene si más del 5 % de las respuestas son `5xx`.

Crea la carpeta de evidencias en el directorio desde el que se ejecuta. Si quieres guardarla en el repositorio, muévela a `evidencias/` antes de confirmar los cambios.

---

## Puesta en marcha por componentes

Cada componente puede controlarse por separado. El orden de dependencias es MariaDB, después la API y por último Nginx. La monitorización depende de la API y de MariaDB para poder observarlas.

| Componente | Arrancar | Parar | Estado |
|---|---|---|---|
| MariaDB | `sudo systemctl start mariadb` | `sudo systemctl stop mariadb` | `systemctl status mariadb --no-pager` |
| API | `sudo systemctl start servicedesk-api` | `sudo systemctl stop servicedesk-api` | `systemctl status servicedesk-api --no-pager` |
| Nginx | `sudo systemctl start nginx` | `sudo systemctl stop nginx` | `systemctl status nginx --no-pager` |
| Node Exporter | `sudo systemctl start node_exporter` | `sudo systemctl stop node_exporter` | `systemctl status node_exporter --no-pager` |
| Prometheus | `sudo systemctl start prometheus` | `sudo systemctl stop prometheus` | `systemctl status prometheus --no-pager` |
| Alertmanager | `sudo systemctl start alertmanager` | `sudo systemctl stop alertmanager` | `systemctl status alertmanager --no-pager` |
| Receptor de alertas | `sudo systemctl start alert-receiver` | `sudo systemctl stop alert-receiver` | `systemctl status alert-receiver --no-pager` |
| Grafana | `sudo systemctl start grafana-server` | `sudo systemctl stop grafana-server` | `systemctl status grafana-server --no-pager` |
| Copias (temporizador) | `sudo systemctl start servicedesk-backup.timer` | `sudo systemctl stop servicedesk-backup.timer` | `systemctl list-timers servicedesk-backup.timer --no-pager` |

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

## Comprobación final de exposición

Tras completar los pasos, los puertos abiertos hacia el exterior deben ser solo `22`, `80` y `443`. El resto deben estar en `127.0.0.1`:

```bash
# Directorio: cualquiera
sudo ss -tlnp
sudo ufw status
```

| Puerto | Servicio | Dirección esperada |
|---|---|---|
| 22 | OpenSSH | `0.0.0.0` y `[::]` |
| 80 | Nginx (redirige a HTTPS) | `0.0.0.0` y `[::]` |
| 443 | Nginx (HTTPS) | `0.0.0.0` y `[::]` |
| 5000 | Gunicorn (API) | `127.0.0.1` |
| 3306 | MariaDB | `127.0.0.1` |
| 9090 | Prometheus | `127.0.0.1` |
| 9093 | Alertmanager | `127.0.0.1` |
| 9100 | Node Exporter | `127.0.0.1` |
| 5001 | Receptor de alertas | `127.0.0.1` |
| 3000 | Grafana | `127.0.0.1` |

## Acceso

- **Uso normal del servicio:** `https://156.35.165.4`. El navegador mostrará un aviso porque el certificado es autofirmado.
- **Health check:** `https://156.35.165.4/health` (con `-k` en `curl`).
- **Grafana:** túnel SSH descrito en el paso 15.
- **Diagnóstico de la API sin Nginx:** túnel SSH hacia el puerto de la API.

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

| Componente | Dónde mirar |
|---|---|
| API | `sudo journalctl -u servicedesk-api --no-pager` |
| Peticiones HTTP | `/var/log/nginx/access.log` |
| Errores de Nginx | `/var/log/nginx/error.log` |
| MariaDB | `sudo journalctl -u mariadb --no-pager` |
| Prometheus | `sudo journalctl -u prometheus --no-pager` |
| Alertmanager | `sudo journalctl -u alertmanager --no-pager` |
| Node Exporter | `sudo journalctl -u node_exporter --no-pager` |
| Grafana | `sudo journalctl -u grafana-server --no-pager` |
| Receptor de alertas | `sudo journalctl -u alert-receiver --no-pager` y `/var/lib/servicedesk-alertas/alertas.jsonl` |
| Copias de seguridad | `sudo journalctl -u servicedesk-backup --no-pager` |