# Definición de umbrales de alerta

Se fijan cinco alertas con criterios justificados a partir de medidas reales de la máquina virtual (2 núcleos, 1,6 GiB de RAM, disco de 18 GB).

## Alertas definidas

| Alerta | Condición | Duración | Severidad | Justificación |
|---|---|---|---|---|
| ServiceDeskAPIDown | `up{job="servicedesk"} == 0` | 1 min | critical | Requisito del enunciado. Prometheus no puede consultar `/metrics`, lo que indica que la API no responde. |
| ServiceDeskCPUHigh | CPU > 90 % | 5 min | warning | Con 2 núcleos, un uso sostenido del 90 % indica saturación. La duración evita falsos positivos por picos breves. En reposo la CPU está en el 17,8 %. |
| ServiceDeskHighServerErrors | Errores 5xx > 5 % de las peticiones, con al menos 0,05 req/s | 5 min | critical | Solo se cuentan los errores del servidor: los 4xx los provoca el usuario. La condición de tráfico mínimo evita alarmas con una única petición. |
| ServiceDeskDiskHigh | Uso de `/` > 85 % | 10 min | warning | Requisito del enunciado. Con 18 GB, el 15 % restante son unos 2,7 GB. Deja margen para actuar antes de que se vea afectada la BD o los logs. Uso actual: 54 %. |
| ServiceDeskMariaDBDown | `mariadb.service` no activo | 1 min | critical | `/health` indica el fallo, pero no su causa. El colector systemd de Node Exporter identifica el servicio parado. |

## Métricas observadas sin alerta

| Métrica | Motivo |
|---|---|
| Latencia p95 (≈ 9 ms en reposo) | Se muestra en el dashboard. El umbral de referencia de 1 s deja margen amplio; una alerta añadiría ruido sin aportar señal en esta fase. |
| Memoria disponible (21,9 %) | Con el stack de monitorización activo se mantiene por encima del 10 %. Se vigila en el dashboard. |
| Swap ocupada (54 %) | Está llena de datos antiguos, pero sin intercambio activo (`si`/`so` ≈ 0 en vmstat). Una alerta por ocupación se dispararía en reposo. Se vigila en el dashboard. |
| iowait | Un pico puntual del 18 % en `top` no se repitió en `vmstat`. Se vigila en el dashboard. |

## Expresión de errores 5xx

```promql
(sum(rate(servicedesk_http_errors_total{status=~"5.."}[5m])) or vector(0))
/ sum(rate(servicedesk_http_requests_total[5m])) > 0.05
and sum(rate(servicedesk_http_requests_total[5m])) > 0.05
```

`or vector(0)` evita que la ausencia de errores deje la expresión sin datos.

## Medidas de referencia

| Medida (reposo, 30/11/2026) | Valor |
|---|---|
| CPU | 17,8 % |
| RAM disponible | 21,9 % |
| Swap ocupada | 54 % |
| Disco `/` | 54 % |
| p95 de latencia | ≈ 9 ms |
| Load average | 0,63 / 0,49 / 0,41 |

## Verificación

Las cinco expresiones devuelven datos en Prometheus. La de MariaDB devuelve `1` (activa) y la de API devuelve `1` (`up`). Los contadores coinciden con las peticiones de prueba (7 peticiones, 4 errores 4xx, 0 errores 5xx).

Las reglas se implementan en la Fase 18.
