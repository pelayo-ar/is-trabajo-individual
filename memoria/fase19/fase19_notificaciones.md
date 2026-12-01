# Notificación de alertas

Prometheus evalúa las reglas de alerta y envía las alertas activas a Alertmanager, que las agrupa y las entrega a los receptores configurados. En ServiceDesk, el receptor es un webhook local (`127.0.0.1:5001`) implementado con la biblioteca estándar de Python. Cada notificación se guarda como una línea JSON en `/var/lib/servicedesk-alertas/alertas.jsonl`.

El receptor se ejecuta como servicio systemd con el usuario `alertas`, sin shell ni directorio personal, y escribe solo en su directorio de evidencias.

Para demostrar el funcionamiento, se detuvo `servicedesk-api`. La alerta `ServiceDeskAPIDown` (severidad critical) pasó a *firing* a las 10:18:30 y, tras el reinicio de la API, a *resolved* a las 10:19:30. Ambas notificaciones quedaron registradas en el fichero de evidencias.

Tiempo de detección: 86 s desde la parada de la API (10:17:04) hasta la notificación firing (10:18:30). Es el resultado de la suma de: el siguiente scrape de Prometheus (hasta 15 s), la evaluación de la regla (hasta 1 min según evaluation_interval), la condición for: 1m y el group_wait de Alertmanager (10 s).

La API volvió a arrancar a las 10:18:56, 112 s después de la parada. La notificación resolved llegó a las 10:19:30. El tiempo de indisponibilidad sirve como primer dato para el RTO de la Fase 13.

Medición de recuperación. Tras detener la API, el webhook registró la alerta firing a las 10:18:30 y la API volvió a arrancar a las 10:18:56. Medida la recuperación con systemctl restart y el sondeo a /health por HTTPS, la primera respuesta 200 llegó a los 2,49 s. Este valor incluye la comprobación de MariaDB que realiza el endpoint y no es comparable directamente con el de la Parte 1, que se midió contra /api/incidents.