# Fase 17 (Parte 2, fase 6): definición de umbrales

**Numeración global:** 17. **Enunciado:** Parte 2, Fase 6, «Definición de umbrales».

## 1. Objetivo

Fijar los umbrales de las alertas de ServiceDesk y justificarlos con medidas reales de la VM. Esta fase define los valores y comprueba que cada expresión PromQL devuelve datos. **No crea reglas de alerta:** eso se hace en la Fase 18 (global), con `/etc/prometheus/alerts.yml`.

## 2. Dependencias

| Fase | Qué aporta |
|---|---|
| 13 (global) | Prometheus y Node Exporter (CPU, memoria, disco, colector systemd). |
| 14 (global) | Métricas `servicedesk_*` de la aplicación y `/metrics` en 127.0.0.1:5000. |
| 15 (global) | `/health`. Se usa como comprobación funcional, no como alerta de Prometheus. |
| 16 (global) | Grafana con el dashboard «ServiceDesk - Operación». |

Debe estar operativo: Prometheus en 127.0.0.1:9090, Node Exporter en 127.0.0.1:9100, `servicedesk-api` activo y el job `servicedesk` en `/etc/prometheus/prometheus.yml`.

## 3. Acceso a Prometheus

Las consultas se hacen contra la API HTTP local. No hace falta túnel SSH:

```bash
curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=<PromQL>'
```

Para Grafana desde Windows: `ssh -L 3000:127.0.0.1:3000 uo300233@156.35.165.4` y después `http://127.0.0.1:3000`.

## 4. Umbrales definidos

| # | Alerta | Expresión | Umbral | Duración | Severidad |
|---|---|---|---|---|---|
| 1 | ServiceDeskAPIDown | `up{job="servicedesk"} == 0` | 0 | 1 min | critical |
| 2 | ServiceDeskCPUHigh | `100 * (1 - avg(rate(node_cpu_seconds_total{mode="idle"}[5m]))) > 90` | > 90 % | 5 min | warning |
| 3 | ServiceDeskHighServerErrors | ver sección 5 | > 5 % | 5 min | critical |
| 4 | ServiceDeskDiskHigh | `(1 - node_filesystem_avail_bytes{mountpoint="/",fstype!~"tmpfs\|overlay"} / node_filesystem_size_bytes{mountpoint="/",fstype!~"tmpfs\|overlay"}) * 100 > 85` | > 85 % | 10 min | warning |
| 5 | ServiceDeskMariaDBDown | `node_systemd_unit_state{name="mariadb.service",state="active"} == 0` | 0 | 1 min | critical |

Fuera de alertas (solo paneles de Grafana): latencia p95, memoria disponible, swap ocupada e iowait.

## 5. Expresión de errores 5xx

```promql
(sum(rate(servicedesk_http_errors_total{status=~"5.."}[5m])) or vector(0))
/ sum(rate(servicedesk_http_requests_total[5m])) > 0.05
and sum(rate(servicedesk_http_requests_total[5m])) > 0.05
```

- `or vector(0)`: si no hay errores 5xx, la serie no existe y la expresión devolvería «sin datos» en lugar de 0.
- Condición de tráfico mínimo (0,05 req/s, unas 3 peticiones por minuto): evita que una única petición fallida dispare la alerta.
- Los 4xx (404, 422) no entran en la alerta, porque los provoca el usuario.

## 6. Procedimiento de verificación

1. Comprobar el job y el estado del target:
   ```bash
   curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=up{job="servicedesk"}'
   ```
   Esperado: `"1"`.
2. Generar tráfico controlado y esperar dos scrapes:
   ```bash
   curl -sk -o /dev/null -w "%{http_code}\n" https://127.0.0.1/api/incidents
   curl -sk -o /dev/null -w "%{http_code}\n" https://127.0.0.1/api/incidents/9999
   curl -sk -o /dev/null -w "%{http_code}\n" https://127.0.0.1/no-existe
   sleep 40
   ```
   Esperado: 200, 404, 404.
3. Verificar contadores y latencia:
   ```bash
   curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=sum(servicedesk_http_requests_total)'
   curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=sum(servicedesk_http_errors_total)'
   curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=histogram_quantile(0.95, sum by (le)(rate(servicedesk_http_request_duration_seconds_bucket[5m])))'
   ```
   Esperado con el estado de la fase: peticiones 7, errores 4, p95 ≈ 0,009 s.
4. Verificar disco y MariaDB:
   ```bash
   curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=(1 - node_filesystem_avail_bytes{mountpoint="/",fstype!~"tmpfs|overlay"} / node_filesystem_size_bytes{mountpoint="/",fstype!~"tmpfs|overlay"}) * 100'
   curl -s "http://127.0.0.1:9090/api/v1/query" --data-urlencode 'query=node_systemd_unit_state{name="mariadb.service",state="active"}'
   ```
   Esperado: disco ≈ 54; MariaDB `['1']`.

## 7. Medidas de referencia (reposo, 2026-11-30)

| Medida | Valor |
|---|---|
| CPU (uso medio 5 min) | 17,8 % |
| RAM disponible | 21,9 % (374 MiB de 1634) |
| Swap ocupada | 54 % sin actividad (`si`/`so` ≈ 0 en `vmstat 1 5`) |
| Disco `/` | 54 % |
| p95 latencia | ≈ 9 ms |
| Load average | 0,63 / 0,49 / 0,41 |

## 8. Errores habituales

- **Sin datos en `up{job="servicedesk"}`:** el job no existe en `prometheus.yml` o el target no está en UP (Estado → Targets en Prometheus).
- **Métricas `servicedesk_http_*` ausentes:** Gunicorn no se ha reiniciado tras sincronizar. Comprobar `systemctl show -p ActiveEnterTimestamp servicedesk-api`.
- **`rate()` sin datos:** esperar al menos dos scrapes (30 s) tras generar tráfico.

## 9. Limitaciones

- Los 404 y 422 cuentan como error en `servicedesk_http_errors_total`; por eso la alerta usa solo `status=~"5.."`.
- `/health` indica que la BD falla, pero no por qué; la alerta de MariaDB usa el colector systemd.
- Con 2 núcleos y 1,6 GiB de RAM, el stack de monitorización ocupa una parte relevante de la memoria. Hay que tenerlo en cuenta al interpretar las pruebas de carga (Fase 9 de Parte 2).