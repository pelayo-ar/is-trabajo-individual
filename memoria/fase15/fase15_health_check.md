# Fase 15: Health check

## Diferencia entre métrica, health check, log y alerta

| Elemento | Qué responde | Ejemplo en ServiceDesk | Quién lo consume |
|---|---|---|---|
| Métrica | Un valor numérico medido en el tiempo: cuántas peticiones, cuánta latencia, cuánta CPU | `amigos_http_requests_total` y `node_cpu_seconds_total` | Prometheus, Grafana |
| Health check | Un estado puntual y binario: ¿el servicio puede atender ahora mismo? | `GET /health` devuelve 200 o 503 | Operador, sondas externas, Prometheus indirectamente |
| Log | Un registro de un suceso concreto, con texto y fecha | "Health check: base de datos no disponible" en journalctl | Operador, para diagnosticar la causa |
| Alerta | Una condición evaluada sobre métricas que, si se cumple durante un tiempo, notifica a una persona | `ServiceDeskAPIDown` cuando `up == 0` durante 1 minuto | Alertmanager y, a través de él, el receptor de notificaciones |

Un health check no sustituye a las métricas: responde "¿funciona ahora?", pero no dice si el servicio va lento ni cuántos errores hay. Una métrica tampoco sustituye al health check: permite ver tendencias, pero no emite un veredicto inmediato sobre la base de datos.

## Diseño del endpoint /health

- Ruta `GET /health` en un blueprint propio (`servicedesk_api/health/`), registrado sin prefijo.
- Comprueba dos cosas: que la aplicación responde (si no responde, no obtenemos respuesta) y que MariaDB acepta una consulta `SELECT 1` a través de la misma conexión que usa la API.
- Devuelve 200 con `{"status": "ok", "database": "ok"}` o 503 con `{"status": "error", "database": "error"}`.
- Los detalles del error se registran en el log de la aplicación y no se devuelven al cliente.

Motivo de usar `SELECT 1` y no leer una tabla: la comprobación debe medir la conectividad, no el contenido. Una tabla vacía daría `ok` igualmente, y una tabla inexistente daría un error que no tiene que ver con la disponibilidad.

## Relación con Prometheus

Prometheus consulta `/metrics` en `127.0.0.1:5000`. Esa petición responde aunque MariaDB esté caída, así que `up{job="servicedesk"}` sigue valiendo 1. Por eso el estado de la base de datos no se puede deducir de `up`: hace falta `/health`. (Pendiente decidir si se añade una sonda que consulte `/health` desde Prometheus o si basta con la unidad `mariadb` en el colector systemd de Node Exporter.)

## Pruebas

| Prueba | Acción | Resultado esperado | Resultado obtenido |
|---|---|---|---|
| Estado normal | `curl -i -k https://127.0.0.1/health` | 200, `database: ok` | Pendiente |
| Base de datos parada | `systemctl stop mariadb` y `curl` | 503, `database: error` | Pendiente |
| Log del fallo | `journalctl -u servicedesk-api` | Línea "base de datos no disponible" | Pendiente |
| Recuperación | `systemctl start mariadb` y `curl` | 200 sin reiniciar la API | Pendiente |

## Limitaciones

- `/health` no indica la causa: si devuelve 503, el operador debe revisar el log y el estado de la unidad `mariadb`.
- `SELECT 1` no detecta una base de datos lenta, solo una caída o una conexión rechazada.
- Si MariaDB dejase de responder sin cerrar la conexión, la petición podría tardar más de lo esperado. Pendiente valorar un tiempo máximo de conexión en PyMySQL.
- Las peticiones a `/health` también se cuentan en las métricas de la Fase 14, porque el hook de Flask las contabiliza todas.

## Exposición del endpoint /health

El endpoint `/health` se mantiene accesible a través de Nginx en el puerto 443, al igual que el resto de rutas de la API. Hemos valorado restringirlo a la propia máquina, pero no lo hemos hecho por dos motivos. Primero, su respuesta solo contiene el estado de la API y de la base de datos (`ok` o `error`), sin datos de la aplicación ni detalles internos del error, que quedan registrados únicamente en el log. Segundo, permite comprobar el servicio desde fuera de la máquina sin necesidad de acceder por SSH, lo que resulta útil para una sonda externa o para un operador que necesite diagnosticar el servicio rápidamente.

Por el contrario, el endpoint `/metrics` se bloquea en Nginx (`location = /metrics { deny all; }`), ya que expone contadores internos de la aplicación que no deben publicarse en Internet. Prometheus lo consulta directamente en `127.0.0.1:5000`, sin pasar por Nginx.

Esta decisión supone que cualquier cliente de Internet puede consultar el estado del servicio. Aceptamos ese riesgo porque la información que devuelve es mínima. Si el servicio evolucionara hacia una exposición mayor, la restricción de `/health` sería una de las primeras medidas a revisar.