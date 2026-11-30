# USO_FASE_16: Dashboard con Grafana

**Correspondencia:** Parte 2, Fase 5 del enunciado (numeración global: fase 16).

**Requisitos del enunciado que cubre:**
- Desplegar Grafana y conectarlo a Prometheus.
- Crear un dashboard específico del servicio con: sistema (CPU, RAM, disco, tráfico de red), aplicación (peticiones por segundo, errores HTTP, latencia, disponibilidad) y estado general.
- Permitir identificar rápidamente si el servicio funciona.

## 1. Objetivo y resultado esperado

Grafana muestra en un único dashboard el estado de la VM y de ServiceDesk, alimentado por Prometheus. El resultado correcto es que un operador pueda responder de un vistazo a: ¿está la API disponible?, ¿está MariaDB activa?, ¿cuánta CPU, RAM y disco se usan?, ¿cuántas peticiones y errores hay?

## 2. Dependencias

- **Fases previas:** Fase 13 (Prometheus y Node Exporter operativos) y Fase 14 (métricas de la aplicación en `/metrics`).
- **Estado necesario:** `servicedesk-api` activo, MariaDB activa, Prometheus en `127.0.0.1:9090` y Node Exporter en `127.0.0.1:9100`.

## 3. Requisitos y versiones

- Ubuntu 26.04.1 LTS (VM `156.35.165.4`).
- Grafana instalado desde el repositorio apt oficial (`apt.grafana.com`).
- Prometheus con los jobs `prometheus`, `node` y `servicedesk`.
- Acceso SSH del usuario `uo300233` (contraseña).

## 4. Archivos implicados

| Ruta | Función |
|---|---|
| `/etc/prometheus/prometheus.yml` | Configuración de Prometheus. Incluye el job `servicedesk` (añadido en esta fase). Copia previa: `prometheus.yml.bak`. |
| `/etc/grafana/grafana.ini` | Configuración de Grafana. Escucha en `127.0.0.1:3000`. |
| `servicedesk/monitorizacion/grafana/servicedesk-dashboard.json` | Dashboard exportado para importar en Grafana. |

## 5. Configuración necesaria (sin secretos)

- **Prometheus (`prometheus.yml`), job añadido:**
  ```yaml
  - job_name: "servicedesk"
    metrics_path: /metrics
    static_configs:
      - targets: ["127.0.0.1:5000"]
  ```
- **Grafana:** la contraseña de `admin` se cambia en el primer acceso. No se guarda en el repositorio.
- **Datasource:** Prometheus en `http://127.0.0.1:9090`.

## 6. Instalación y configuración

Ejecutar en la VM, desde cualquier directorio:

```bash
# Instalamos Grafana desde el repositorio oficial.
sudo apt update
sudo apt install -y apt-transport-https software-properties-common wget gnupg
sudo mkdir -p /etc/apt/keyrings
wget -q -O - https://apt.grafana.com/gpg-full.key | gpg --dearmor | sudo tee /etc/apt/keyrings/grafana.gpg > /dev/null
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" | sudo tee /etc/apt/sources.list.d/grafana.list
sudo apt update
sudo apt install -y grafana

# Comprobamos que Grafana escucha solo en local.
sudo grep -E '^;?http_(addr|port)' /etc/grafana/grafana.ini
sudo systemctl daemon-reload
sudo systemctl enable --now grafana-server
```

Añadir el job `servicedesk` a Prometheus (ver sección 5) y recargar:

```bash
sudo cp /etc/prometheus/prometheus.yml /etc/prometheus/prometheus.yml.bak
sudo nano /etc/prometheus/prometheus.yml
promtool check config /etc/prometheus/prometheus.yml
sudo systemctl restart prometheus
```

Importar el dashboard: en Grafana, **Dashboards → New → Import → Upload JSON file**, seleccionar `servicedesk-dashboard.json` y elegir el datasource Prometheus.

## 7. Acceso desde el exterior (túnel SSH)

Grafana no está expuesto en Internet. Se accede mediante túnel desde el equipo local:

```powershell
ssh -L 3000:127.0.0.1:3000 uo300233@156.35.165.4
```

Después, abrir `http://127.0.0.1:3000` en el navegador. Mantener la terminal abierta mientras se usa Grafana.

En Windows no se reenvía el puerto 9090: al intentar enlazarlo local da `Permission denied`.

## 8. Comprobaciones

```bash
systemctl status grafana-server --no-pager
curl -i http://127.0.0.1:3000/api/health
curl -s http://127.0.0.1:9090/-/healthy
curl -s http://127.0.0.1:9090/api/v1/targets | grep -o '"job":"[^"]*","health":"[^"]*"' | sort -u
```

Resultados esperados: Grafana responde `200` con `"database": "ok"`; Prometheus responde `Prometheus Server is Healthy.`; los jobs `prometheus`, `node` y `servicedesk` aparecen con `"health":"up"`.

## 9. Pruebas del dashboard

1. **Estado general:** API, Node Exporter y MariaDB en verde.
2. **Tráfico:** `for i in $(seq 1 100); do curl -sk -o /dev/null https://127.0.0.1/api/incidents; done`. Debe subir "Peticiones por segundo".
3. **Errores:** `for i in $(seq 1 20); do curl -sk -o /dev/null https://127.0.0.1/no-existe; done`. Debe aparecer un pico en "Errores HTTP por segundo".
4. **Latencia:** media y p95 con valores en segundos.
5. **Fallo de API:** `sudo systemctl stop servicedesk-api`. El panel "API ServiceDesk" pasa a CAÍDA. Anotar el tiempo de detección. Restaurar con `sudo systemctl start servicedesk-api`.
6. **Fallo de MariaDB:** `sudo systemctl stop mariadb`. El panel "MariaDB" pasa a PARADA. `/health` devuelve 503. Restaurar con `sudo systemctl start mariadb`.
7. **CPU (opcional):** `timeout 120 sh -c 'while :; do :; done' &`. Parar con `pkill -f "while :; do :; done"`.

## 10. Resultados esperados y criterios de éxito

- El dashboard muestra datos reales en los seis bloques de paneles.
- La caída de la API se refleja en el panel de estado en menos de un minuto.
- Los valores de CPU, RAM y disco coinciden con `top`, `free -h` y `df -h /` (margen razonable).

## 11. Logs y diagnóstico

```bash
sudo journalctl -u grafana-server -n 50 --no-pager
sudo journalctl -u prometheus -n 50 --no-pager
sudo ss -tlnp | grep -E ':(3000|9090|9100|5000)\s'
curl -s http://127.0.0.1:5000/metrics | grep -E '^servicedesk_' | cut -d' ' -f1 | sort -u
```

## 12. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `Unit grafana-server.service could not be found` | Grafana no instalado | Repetir la sección 6. |
| Túnel abierto pero "se ha restablecido la conexión" | Grafana no está arrancado en la VM | `systemctl status grafana-server`, arrancarlo. |
| `bind [127.0.0.1]:9090: Permission denied` | Windows reserva ese puerto local | No reenviar 9090; usar otro puerto local. |
| Job `servicedesk` en `down` | Gunicorn no escucha o la app no expone `/metrics` | Revisar `systemctl status servicedesk-api` y `curl 127.0.0.1:5000/metrics`. |
| Paneles de aplicación vacíos | Nombre de métrica distinto | Comparar con `grep '^servicedesk_'` y editar la consulta. |

## 13. Evidencias a guardar

- Captura del estado general en verde.
- Captura del dashboard durante la prueba de tráfico.
- Captura del panel de API en CAÍDA con la hora de la parada.
- Salida de `curl` a `/api/health` de Grafana y a `/targets` de Prometheus.
- Salida de `promtool check config`.
- Copia del `servicedesk-dashboard.json` exportado desde Grafana.

Guardar las evidencias en `evidencias/fase16_<fecha>/`.

## 14. Riesgos y advertencias

- No abrir el puerto 3000 en ufw: expondría Grafana sin TLS.
- Cambiar la contraseña por defecto de `admin` antes de cualquier uso.
- Las pruebas de carga y de CPU solo se hacen dentro de la VM.

## 15. Limitaciones conocidas y pendientes

- El dashboard no incluye Nginx. Se puede añadir mediante un job de Nginx si se instala un exporter.
- El panel de disponibilidad usa una ventana de 5 minutos y reacciona con retraso.