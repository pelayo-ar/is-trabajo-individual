# USO_FASE_18: Sistema de alertas (Parte 2, fase 7)

> Documento privado. No forma parte de los entregables.

**Numeración global:** fase 18.
**Enunciado:** Parte 2, fase 7 "Sistema de alertas".
**Fases previas necesarias:** 13 (Node Exporter y Prometheus), 14 (métricas de la aplicación), 15 (health check), 16 (Grafana) y 17 (umbrales).

## 1. Objetivo

Definir las alertas mínimas exigidas por el enunciado, cargarlas en Prometheus, conectar Prometheus con Alertmanager y demostrar con una prueba real que la alerta `ServiceDeskAPIDown` pasa por `pending` y `firing` y llega a Alertmanager.

## 2. Archivos implicados

| Ruta (repositorio) | Ruta en la VM | Función |
|---|---|---|
| `servicedesk/monitorizacion/prometheus.yml` | `/etc/prometheus/prometheus.yml` | Jobs, `rule_files` y `alerting`. |
| `servicedesk/monitorizacion/alerts.yml` | `/etc/prometheus/alerts.yml` | Cinco reglas de alerta. |
| `servicedesk/monitorizacion/alertmanager.yml` | `/etc/alertmanager/alertmanager.yml` | Enrutado con receptor vacío (notificación en la fase 19). |
| `servicedesk/monitorizacion/alertmanager.service` | `/etc/systemd/system/alertmanager.service` | Unidad de Alertmanager, escuchando solo en `127.0.0.1:9093`. |
| `servicedesk/monitorizacion/sincronizar_monitorizacion.sh` | (script) | Valida, respalda, instala, recarga y comprueba. |

Los binarios están en `/usr/local/bin/alertmanager` y `/usr/local/bin/amtool`, versión 0.29.0. Prometheus es la versión instalada en la fase 13.

## 3. Requisitos previos

- Prometheus en `127.0.0.1:9090` con el job `servicedesk` en `UP`.
- `curl -s http://127.0.0.1:5000/metrics` devuelve las series `servicedesk_http_*`.
- Usuario `alertmanager` creado, sin shell ni directorio personal.
- `promtool` disponible (incluido en el paquete de Prometheus).

## 4. Instalación de Alertmanager (solo la primera vez)

Desde `/tmp`:

```bash
cd /tmp
wget https://github.com/prometheus/alertmanager/releases/download/v0.29.0/alertmanager-0.29.0.linux-amd64.tar.gz
sha256sum alertmanager-0.29.0.linux-amd64.tar.gz   # comparar con sha256sums.txt de la release
tar xzf alertmanager-0.29.0.linux-amd64.tar.gz
sudo install -o root -g root -m 755 alertmanager-0.29.0.linux-amd64/alertmanager /usr/local/bin/alertmanager
sudo install -o root -g root -m 755 alertmanager-0.29.0.linux-amd64/amtool /usr/local/bin/amtool
sudo useradd --system --no-create-home --shell /usr/sbin/nologin alertmanager
sudo mkdir -p /etc/alertmanager /var/lib/alertmanager
sudo chown alertmanager:alertmanager /var/lib/alertmanager
```

## 5. Puesta en marcha

Desde `~/is-trabajo-individual`:

```bash
sudo install -o root -g root -m 644 servicedesk/monitorizacion/alertmanager.service /etc/systemd/system/alertmanager.service
sudo install -o root -g root -m 644 servicedesk/monitorizacion/alertmanager.yml /etc/alertmanager/alertmanager.yml
sudo systemctl daemon-reload
sudo systemctl enable --now alertmanager
./servicedesk/monitorizacion/sincronizar_monitorizacion.sh
```

El script valida las reglas con `promtool check rules`, respalda lo existente, instala los tres ficheros, valida la configuración instalada con `promtool check config` y `amtool check-config`, recarga Prometheus y Alertmanager y comprueba `/-/ready` en ambos. Si algo falla, restaura el estado anterior.

Recarga: Prometheus no define `ExecReload` en su unidad, así que el script reinicia el servicio. Alertmanager sí lo define y se recarga con `SIGHUP`.

## 6. Comprobaciones

```bash
# Reglas cargadas: deben aparecer las cinco
curl -s http://127.0.0.1:9090/api/v1/rules | grep -o '"name":"[^"]*"' | sort -u

# Target servicedesk en UP
curl -s http://127.0.0.1:9090/api/v1/targets | python3 -m json.tool | grep -A12 '"job": "servicedesk"' | grep '"health"'

# Alertmanager activo y configuración válida
curl -s http://127.0.0.1:9093/api/v2/status > /dev/null && echo "Alertmanager OK"
amtool check-config /etc/alertmanager/alertmanager.yml

# Socket de cluster desactivado (solo debe aparecer 9093)
sudo ss -tlnp | grep -E ':(9093|9094)\s'
```

Resultados esperados: cinco reglas, target en `up`, `SUCCESS` de `amtool` y ningún `9094` escuchando.

## 7. Prueba de disparo de `ServiceDeskAPIDown`

Carpeta de evidencias: `evidencias/fase18/`.

```bash
mkdir -p evidencias/fase18
curl -s http://127.0.0.1:9090/api/v1/alerts > evidencias/fase18/01_alertas_antes.json
date '+%Y-%m-%d %H:%M:%S' | tee evidencias/fase18/parada.txt
sudo systemctl stop servicedesk-api
sleep 30
curl -s http://127.0.0.1:9090/api/v1/targets | python3 -m json.tool | grep -A12 '"job": "servicedesk"' | grep -E '"health"|"lastError"'
curl -s http://127.0.0.1:9090/api/v1/alerts | python3 -m json.tool | grep -E '"alertname"|"state"'
sleep 75
curl -s http://127.0.0.1:9090/api/v1/alerts | python3 -m json.tool | grep -E '"alertname"|"state"' > evidencias/fase18/02_prometheus_firing.txt
curl -s http://127.0.0.1:9093/api/v2/alerts | python3 -m json.tool | grep -E '"alertname"|"severity"|"state"' > evidencias/fase18/03_alertmanager.txt
sudo systemctl start servicedesk-api
date '+%Y-%m-%d %H:%M:%S' | tee evidencias/fase18/recuperacion.txt
sleep 60
curl -s http://127.0.0.1:9090/api/v1/alerts > evidencias/fase18/04_alertas_despues.json
curl -sk -o /dev/null -w '%{http_code}\n' https://127.0.0.1/health
```

Resultados esperados:

- Paso 1: `"alerts":[]`.
- A los 30 s: target `down` con `connection refused` y alerta en `pending`.
- Tras 105 s en total: alerta en `firing` en Prometheus y `active` con `severity: critical` en Alertmanager.
- Tras el arranque: alertas vacías y `/health` responde `200`.

Nota: `02_prometheus_firing.txt` y `03_alertmanager.txt` solo recogen el estado final. Para ver `pending` hay que usar la salida del paso de 30 s, que no se guarda en fichero. Si se quiere evidencia completa, guardarla en un fichero en la siguiente ejecución.

## 8. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `cp: cannot stat '/etc/prometheus/alerts.yml'` en la primera ejecución | No existía el fichero destino | Corregido en el script: si no existe, se anota como nuevo y se borra al restaurar. |
| `Falta servicedesk/monitorizacion/alertmanager.yml` | Se ejecutó desde otro directorio o falta el fichero | Ejecutar desde `~/is-trabajo-individual`. |
| `No files found for alertmanager.service` | Unidad no instalada | Paso 5. |
| Target `down` sin parar la API | Gunicorn manual ocupa el puerto 5000 o la API no arrancó | Comprobar `sudo ss -tlnp \| grep 5000`. |
| Métricas `servicedesk_http_*` ausentes | Blueprint `metrics` no registrado | Revisar factoría y `sincronizar_api.sh`. |
| Alerta en `pending` pero nunca `firing` | `evaluation_interval` o `for` mal configurados | Revisar `prometheus.yml` y `promtool check rules`. |

## 9. Limpieza y reversión

```bash
# Desactivar la alerta de forma temporal: quitar la regla y recargar
sudo rm /etc/prometheus/alerts.yml
sudo systemctl restart prometheus
```

No parar Alertmanager sin avisar, porque Prometheus seguirá intentando enviarle alertas y generará errores en su log. Para revertir la instalación completa: `sudo systemctl disable --now alertmanager`, borrar la unidad y los binarios.

## 10. Riesgos

- La memoria de la VM es limitada (1,6 GiB, con alrededor de 370 MiB disponibles en reposo). Prometheus y Alertmanager comparten esos recursos con la API y MariaDB.
- La prueba de disparo detiene la API durante unos minutos. Hacerla en horario sin uso.

## 11. Evidencias para la memoria

- `evidencias/fase18/01_alertas_antes.json`
- `evidencias/fase18/parada.txt`, `recuperacion.txt`
- `evidencias/fase18/02_prometheus_firing.txt` y `03_alertmanager.txt`
- `evidencias/fase18/04_alertas_despues.json`
- Salidas de `promtool` y `amtool` de la sección 6.

## 12. Limitaciones y pendientes

- Solo se ha disparado `ServiceDeskAPIDown`. `ServiceDeskCPUHigh`, `ServiceDeskDiskHigh`, `ServiceDeskHighErrorRate` y `ServiceDeskMariaDBDown` están validadas sintácticamente, pero sin prueba de disparo. Las dos de CPU y disco se pueden provocar con carga controlada, y la de MariaDB parando el servicio.
- La regla de errores 5xx no se ha probado. Requiere generar errores 500 controlados, lo que no está previsto en la aplicación.
- El receptor de Alertmanager está vacío. La notificación llega en la fase 19.