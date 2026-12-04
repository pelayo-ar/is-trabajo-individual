# USO FASE 25: Simulación de incidentes

> Documento privado. No forma parte de los entregables.

**Equivalencia:** Parte 2, Fase 14 del enunciado (simulación de incidentes). Numeración global 25.

## 1. Objetivo

Comprobar que la plataforma detecta, notifica y permite resolver cuatro incidentes: API caída, base de datos parada, consumo elevado de CPU y disco próximo a llenarse.

## 2. Requisitos previos

- Servicios activos: `servicedesk-api`, `mariadb`, `nginx`, `prometheus`, `alertmanager`, `node_exporter`, `alert-receiver`, `grafana-server`.
- `promtool check rules /etc/prometheus/alerts.yml` correcto (5 reglas).
- Ninguna alerta en estado `firing` antes de empezar.
- Espacio libre de `/` superior a 5 GB antes del incidente 4.
- Tres terminales SSH desde PowerShell:
  - **T1:** comandos.
  - **T2:** `sudo journalctl -f -o short-iso -u servicedesk-api -u mariadb -u prometheus -u alertmanager -u alert-receiver`
  - **T3:** `ssh -L 3000:127.0.0.1:3000 uo300233@156.35.165.4` y Grafana en `http://127.0.0.1:3000` (ventana de 15 minutos, refresco de 5 s).

## 3. Reglas de alerta utilizadas

| Alerta | Condición | `for` | Severidad |
|---|---|---|---|
| `ServiceDeskAPIDown` | `up{job="servicedesk"} == 0` | 1 m | critical |
| `ServiceDeskCPUHigh` | CPU media (rate 5 m) > 90 % | 5 m | warning |
| `ServiceDeskHighErrorRate` | 5xx / total > 0,05 y total > 0,05 req/s | 2 m | critical |
| `ServiceDeskDiskHigh` | uso de `/` > 85 % | 5 m | warning |
| `ServiceDeskMariaDBDown` | `mariadb.service` no activo | 1 m | critical |

El receptor de notificaciones es `alert-receiver` (127.0.0.1:5001). Registra en `/var/lib/servicedesk-alertas/alertas.jsonl`.

## 4. Procedimiento por incidente

### 4.1 API caída

**Directorio:** `~/is-trabajo-individual`. Carpeta de evidencias: `evidencias/fase25/01_api_caida/`.

1. T1: `date` en `hora_inicio.txt`.
2. T1: bucle de peticiones cada 2 s a `https://127.0.0.1/api/incidents`, en segundo plano, con el PID en `pid_bucle.txt`.
3. T1: `sudo systemctl stop servicedesk-api`, anotando la hora en `hora_parada.txt`.
4. Esperar unos 90 s y consultar `/api/v1/alerts` de Prometheus y `/api/v2/alerts` de Alertmanager.
5. Captura de Grafana.
6. T1: anotar `hora_arranque.txt`, `systemctl start servicedesk-api`, comprobar `/health` y matar el bucle.
7. Esperar el `resolved` en `alertas.jsonl`.
8. Extraer `journal_api.txt` y `error_nginx.txt`.

**Resultado esperado:** 502 en Nginx durante la caída; alerta en `firing` tras 1 min; `resolved` tras la recuperación.

**Problema de procedimiento:** el primer intento se descartó porque la captura de Grafana no incluía los últimos 5 minutos. Las evidencias están en `evidencias/fase25/descartadas/`.

### 4.2 Base de datos parada

**Carpeta:** `evidencias/fase25/02_bd_parada/`.

1. Antes de parar: comprobar que `servicedesk_http_errors_total` existe con la etiqueta `status`. Sin ella, `ServiceDeskHighErrorRate` no puede dispararse.
2. Bucle de peticiones a `/api/incidents` (necesario por la condición de tráfico mínimo).
3. `sudo systemctl stop mariadb`, anotando la hora.
4. Comprobar `503` en `/api/incidents` y `/health` (con `"database": "error"`).
5. Esperar unos 3 minutos y consultar alertas.
6. `sudo systemctl start mariadb`. Comprobar `/health` **sin reiniciar la API** (`pool_pre_ping`).
7. Parar el bucle, extraer `journal_mariadb.txt` y `journal_api.txt`, y exportar `query_error_rate.json` con `query_range`.

**Resultado esperado:** 503 durante la caída; `ServiceDeskMariaDBDown` en 1 min; `ServiceDeskHighErrorRate` en 2 min con tráfico continuo.

### 4.3 CPU alta

**Carpeta:** `evidencias/fase25/03_cpu_alta/`.

1. Línea base: `uptime`, `top -bn1` y consulta de CPU en Prometheus.
2. Dos procesos `nice -n 19 sh -c 'while :; do :; done'` bajo `timeout 720`. PIDs en `pids.txt`.
3. Tras 60 s: `top_durante.txt` y `ps_durante.txt`.
4. Vigilar la alerta a partir del minuto 6 (estado `pending` → `firing`).
5. Captura de Grafana.
6. Parar la carga con `pkill -f 'while :; do :; done'` o dejar que termine por `timeout`. Anotar `hora_recuperacion.txt`.
7. `top_despues.txt` y espera del `resolved`.

**Punto de atención:** no parar la carga antes del `firing`. La media de 5 minutos necesita que la carga se mantenga.

### 4.4 Disco casi lleno

**Carpeta:** `evidencias/fase25/04_disco_lleno/`.

1. Línea base: `df -h /`, `df_antes.txt` y consulta de uso en Prometheus.
2. Cálculo del relleno para dejar al menos 2 GiB libres (`AVAIL - 2200 MiB`). Si el resultado es negativo, no crear el fichero.
3. `fallocate -l <RELLENO> /var/tmp/relleno_fase25.bin`, con la hora en `hora_relleno.txt` y `df_despues.txt`.
4. Esperar 6-7 minutos a `firing`. Captura de Grafana.
5. `rm /var/tmp/relleno_fase25.bin` después del `firing`, con la hora en `hora_recuperacion.txt` y `df_recuperado.txt`.
6. Esperar el `resolved`.

**Atención:** no borrar el fichero antes del `firing`. El umbral se calcula sobre `avail`, no sobre `used`, por lo que la cifra de `df` y la de la regla pueden diferir ligeramente.

## 5. Evidencias a conservar

- Horas de cada fase (`hora_*.txt`).
- Salidas de `/api/v1/alerts`, `/api/v2/alerts` y `alertas.jsonl`.
- Capturas de Grafana de cada incidente.
- Journals y `error_nginx.txt` (incidentes 1 y 2).
- `query_error_rate.json` (incidente 2) y `top_*`, `ps_durante.txt` (incidente 3).
- `df_*.txt` (incidente 4).

## 6. Limitaciones conocidas

- Sin tráfico no hay alerta de errores: la condición de tráfico mínimo hace que una caída con cero peticiones no se detecte por esa vía. `ServiceDeskMariaDBDown` y `ServiceDeskAPIDown` sí lo detectan.
- Al parar el bucle, `ServiceDeskHighErrorRate` se resuelve por la caída del tráfico y no por la bajada de la tasa de errores.
- `ServiceDeskCPUHigh` tiene severidad `warning` por diseño.
- La detección de `ServiceDeskAPIDown` y de `ServiceDeskMariaDBDown` depende del scrape de 15 s y del `for` de 1 min.
