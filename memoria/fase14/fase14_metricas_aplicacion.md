# Monitorización de la aplicación

## Qué métricas exponemos

La API de ServiceDesk expone en `/metrics` cuatro métricas, instrumentadas con `prometheus_client`:

| Métrica | Tipo | Significado |
|---|---|---|
| `servicedesk_http_requests_total` | Contador | Peticiones recibidas, por método, ruta y código de respuesta. |
| `servicedesk_http_errors_total` | Contador | Respuestas 4xx y 5xx. |
| `servicedesk_http_request_duration_seconds` | Histograma | Duración de las peticiones, por ruta. |
| `servicedesk_app_up` | Gauge | Vale 1 mientras el proceso de la aplicación está en ejecución. |

Medimos con los hooks `before_app_request` y `after_app_request` de Flask. Usamos la plantilla de la ruta (por ejemplo `/incidents/<int:incidencia_id>`) y no la URL real, para que los identificadores no generen una serie nueva por cada incidencia. Las peticiones no encontradas se agrupan bajo `no_encontrada`.

Decidimos no contar las consultas a `/metrics`, para que el propio scrape de Prometheus no infle las cifras de la aplicación.

`servicedesk_app_up` indica que el proceso responde, no que la base de datos funcione. El estado de MariaDB corresponde al endpoint `/health`, que se implementa en una fase posterior.

## Un único worker de Gunicorn

La unidad `servicedesk-api.service` arranca Gunicorn con **un worker** (`-w 1`). En la Parte 1 se utilizaban dos.

**Motivo.** `prometheus_client` guarda los contadores en la memoria de cada proceso. Con dos workers, cada worker tiene sus propios valores, y una lectura de `/metrics` puede responder con los datos de un worker u otro. Así, los contadores parecerían reiniciarse o bajar entre dos lecturas consecutivas. Con un único worker, todas las peticiones pasan por el mismo proceso y los valores son coherentes.

**Coste.** Un único worker atiende una petición cada vez, así que la concurrencia de la API es menor. Para la carga de esta práctica es un compromiso aceptable. La prueba de carga de la Fase 9 medirá el efecto real.

**Cómo volver a dos workers.** No está implementado. El procedimiento sería:

1. Activar el modo multiproceso de `prometheus_client`, con la variable de entorno `PROMETHEUS_MULTIPROC_DIR` apuntando a un directorio vacío que se limpie en cada arranque.
2. Cambiar el endpoint `/metrics` para que use `MultiProcessCollector` en un registro propio.
3. Añadir un `gunicorn.conf.py` con `child_exit`, que llame a `mark_process_dead` para eliminar los datos de los workers terminados.
4. Restaurar `-w 2` en la unidad de systemd.

## Exposición de `/metrics`

Nginx bloquea `/metrics` para cualquier cliente externo con `location = /metrics { deny all; }`. Prometheus consulta la aplicación directamente en `127.0.0.1:5000`, así que no necesita pasar por Nginx. Con esto, las métricas internas no quedan publicadas en el puerto 443.

## Estado de la verificación

Pendiente. Quedan por registrar las salidas de las comprobaciones de `USO_FASE_14.md`, sección 14: respuesta 200 en el puerto 5000, respuesta 403 a través de Nginx, incremento de los contadores tras las pruebas y target en UP en Prometheus.