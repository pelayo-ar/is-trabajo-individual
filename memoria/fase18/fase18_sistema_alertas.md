# Sistema de alertas (Parte 2, fase 7)

## Reglas de alerta

El sistema define cinco reglas en Prometheus. Los umbrales se han fijado a partir de las medidas en reposo de la máquina (ver la fase de umbrales).

| Alerta | Condición | Duración | Severidad |
|---|---|---|---|
| ServiceDeskAPIDown | `up{job="servicedesk"} == 0` | 1 min | critical |
| ServiceDeskCPUHigh | uso de CPU > 90 % | 5 min | warning |
| ServiceDeskHighErrorRate | errores 5xx > 5 % de las peticiones, con tráfico mínimo | 2 min | critical |
| ServiceDeskDiskHigh | uso de `/` > 85 % | 5 min | warning |
| ServiceDeskMariaDBDown | `mariadb.service` no activa | 1 min | critical |

Justificación de los criterios:

- **Solo 5xx en la alerta de errores.** Los 4xx indican errores del cliente (una petición mal formada o un recurso inexistente), no un fallo del servicio. Contarlos generaría alertas por el uso normal.
- **Duraciones (`for`).** Evitan avisos por picos breves. La caída de la API se alerta en 1 min porque el impacto es inmediato.
- **Tráfico mínimo en la regla de errores.** Con pocas peticiones, un único error supera el 5 % y generaría falsas alarmas.

## Arquitectura de alertas

Prometheus evalúa las reglas cada 15 s y envía las alertas activas a Alertmanager en `127.0.0.1:9093`. Alertmanager agrupa las alertas por `alertname` y `severity`, y las enruta a un receptor. En esta fase el receptor no envía nada: la notificación se implementa en la fase 19. Alertmanager escucha solo en local y su socket de cluster está desactivado.

Las reglas, la configuración y la unidad de Alertmanager se versionan en `servicedesk/monitorizacion/`. El script `sincronizar_monitorizacion.sh` valida los ficheros antes de instalarlos en `/etc`, respalda la configuración anterior y la restaura si algo falla.

## Prueba de disparo: ServiceDeskAPIDown

Se detuvo `servicedesk-api` y se midió el paso de la alerta por sus estados:

| Momento | Estado observado |
|---|---|
| 15:56:47 | Parada de `servicedesk-api`. |
| +30 s | Target `servicedesk` en `down` (`connection refused`). Alerta en `pending`. |
| +105 s | Alerta en `firing` en Prometheus y `active` con `severity: critical` en Alertmanager. |
| 15:58:57 | Arranque de `servicedesk-api`. |
| +60 s | Lista de alertas vacía y `/health` responde `200`. |

Tiempo de detección: alrededor de 2 minutos desde la caída, que corresponde al scrape cada 15 s, a la duración de 1 min y al ciclo de evaluación. El instante exacto del paso a `firing` no se registró.

Tiempo de resolución: la alerta desaparece en menos de 60 s tras el arranque. La API volvió a responder de inmediato.

## Pruebas pendientes

Solo se ha probado la alerta de API caída. Las de CPU, disco, MariaDB y errores 5xx están validadas sintácticamente, pero no disparadas. Se documentarán si se realizan las pruebas de carga y la simulación de incidentes de las fases siguientes.

## Problemas encontrados

- **Primera ejecución del script sin copia previa.** `cp` falló porque `/etc/prometheus/alerts.yml` no existía. Se corrigió: el script anota los ficheros nuevos y, al restaurar, los borra en lugar de copiarlos.
- **Ausencia de Alertmanager.** La validación de la configuración se hizo sin el servicio instalado. Se instaló como unidad de systemd con la misma versión de la fase de monitorización.
- **Prometheus sin `ExecReload`.** La recarga de la configuración se hace reiniciando el servicio, no con `reload`.fase18_sistema_alertas.md