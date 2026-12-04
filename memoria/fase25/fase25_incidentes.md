# Fase 25: Simulación y resolución de incidentes

Este apartado recoge la simulación de cuatro incidentes sobre la plataforma ServiceDesk, con la detección de cada uno por Prometheus y Alertmanager, la notificación al receptor webhook y la recuperación del servicio.

## 1. Escenarios

| Nº | Incidente | Provocación | Alerta esperada |
|---|---|---|---|
| 1 | API caída | `systemctl stop servicedesk-api` | `ServiceDeskAPIDown` |
| 2 | Base de datos parada | `systemctl stop mariadb` | `ServiceDeskMariaDBDown` y `ServiceDeskHighErrorRate` |
| 3 | CPU elevada | Dos procesos de carga durante 12 min | `ServiceDeskCPUHigh` |
| 4 | Disco casi lleno | Fichero de relleno en `/var/tmp` | `ServiceDeskDiskHigh` |

## 2. Incidente 1: API caída

Parada de `servicedesk-api` a las **12:51:53**, con un cliente que hace una petición cada 2 s. El primer error 502 de Nginx (`connect() failed (111: Connection refused)`) aparece a las 12:51:54.

| Hora | Evento |
|---|---|
| 12:51:53 | Parada de la API |
| 12:53:30 | `firing` de `ServiceDeskAPIDown` |
| 12:55:20 | Arranque de la API |
| 12:55:22 | Primera respuesta 200 |
| 12:56:37 | `resolved` |

- **Tiempo de detección:** 1 min 37 s.
- **Indisponibilidad para el usuario:** 3 min 29 s.
- **Tiempo de recuperación del servicio:** 2 s desde el arranque.
- **Tiempo hasta la resolución de la alerta:** 1 min 17 s desde el arranque.

Antes se hizo un primer intento que se descartó, porque la captura de Grafana no incluía los últimos cinco minutos. Ese intento no se considera resultado.

## 3. Incidente 2: base de datos parada

Parada de MariaDB a las **13:10:00**. La API respondió `503` con `base_datos_no_disponible` y `/health` devolvió `503` con `"database": "error"`. Nginx no registró errores, porque el 503 es una respuesta válida del backend.

| Hora | Evento |
|---|---|
| 13:10:00 | Parada de MariaDB |
| 13:11:22 | `firing` de `ServiceDeskMariaDBDown` |
| 13:13:22 | `firing` de `ServiceDeskHighErrorRate` |
| 13:14:05 | Arranque de MariaDB |
| 13:14:08 | Primera respuesta 200 (sin reiniciar la API) |
| 13:15:22 | `resolved` de `ServiceDeskMariaDBDown` |
| 13:19:22 | `resolved` de `ServiceDeskHighErrorRate` |

- **Detección de MariaDB:** 1 min 22 s.
- **Detección de errores:** 3 min 22 s.
- **Indisponibilidad para el usuario:** 4 min 8 s.
- **Recuperación del servicio:** 3 s desde el arranque de MariaDB.

**Análisis del retraso de la alerta de errores.** La consulta de la tasa de error (`query_error_rate.json`) muestra que la expresión supera el 5 % desde las 13:10:30, primer valor disponible tras el primer 503. Con `for: 2m`, la alerta debería pasar a `firing` hacia las 13:12:30. El aviso llegó a las 13:13:22, unos 50 s después, que se atribuyen a la evaluación de Prometheus y al `group_wait` de Alertmanager. Este valor debe confirmarse con la configuración de `route` de Alertmanager.

**Limitación observada.** La alerta de errores se resolvió a las 13:19:22, cuando el tráfico del bucle dejó de llegar. La tasa de errores ya era cero desde la recuperación, pero la condición depende también del tráfico mínimo. La alerta refleja la proporción de errores solo mientras hay peticiones.

## 4. Incidente 3: consumo elevado de CPU

Carga de dos procesos `sh -c 'while :; do :; done'` con `nice 19` a las **16:06:40**. Durante la carga, `top` muestra cada proceso en torno al 91 % de CPU y `ps` confirma su identificación.

| Hora | Evento |
|---|---|
| 16:06:40 | Inicio de la carga |
| 16:13:18 | Alerta en `pending` |
| 16:16:33 | `firing` de `ServiceDeskCPUHigh` |
| 16:19:33 | `resolved` |

- **Tiempo de detección:** 9 min 53 s desde el inicio de la carga. Es mayor que el `for` de 5 minutos porque la media de 5 minutos tarda en superar el 90 %.
- **Fin de la carga:** [PENDIENTE: confirmar hora en `hora_recuperacion.txt`; si terminó por `timeout`, hacia las 16:18:40].
- **Severidad:** `warning`, según la decisión de la Fase 7.

## 5. Incidente 4: disco casi lleno

Relleno de unos 3 GB en `/var/tmp` para llevar el uso de `/` por encima del 85 %, dejando al menos 2 GB libres para no afectar a la base de datos ni a Prometheus.

| Hora | Evento |
|---|---|
| 16:26:26 | Inicio del incidente |
| 16:27:15 | Creación del fichero de relleno |
| 16:27:35 | La condición de `ServiceDeskDiskHigh` empieza a cumplirse (`activeAt`) |
| 16:32:35 | `firing` esperado tras 5 minutos (`for: 5m`) |
| 16:33:03 | `firing` observado en Prometheus |
| 16:33:40 | Borrado del fichero de relleno |

**Uso de `/`:** 70 % antes del relleno, 88 % durante el incidente (2,2 GB libres) y 70 % tras el borrado.

**Tiempo de detección:** 5 min 20 s desde la creación del relleno hasta el `firing` esperado. Coincide con el `for` de 5 minutos más el intervalo de scrape.

**Observación:** a diferencia de la CPU, la alerta de disco no usa ventana de tasa, así que responde directamente al estado del sistema de ficheros. Se resuelve en cuanto el espacio libre vuelve a superar el umbral.

## 6. Resumen

| Incidente | Detección | Indisponibilidad / impacto | Recuperación | Resolución de la alerta |
|---|---|---|---|---|
| 1. API caída | 1 min 37 s | 3 min 29 s | 2 s | 1 min 17 s |
| 2. BD parada | 1 min 22 s (BD); 3 min 22 s (errores) | 4 min 8 s | 3 s | 1 min 17 s (BD); 9 min 19 s (errores, por caída del tráfico) |
| 3. CPU alta | 9 min 53 s | No aplica | No aplica | Aprox. 1 min tras el fin de la carga [PENDIENTE de confirmar] |
| 4. Disco | [PENDIENTE] | No aplica | [PENDIENTE] | [PENDIENTE] |

**Conclusiones preliminares:**

- Las alertas de disponibilidad (`ServiceDeskAPIDown`, `ServiceDeskMariaDBDown`) se disparan en poco más de un minuto, lo que cumple el objetivo de detección.
- La alerta de errores depende del tráfico. Sin peticiones no se dispara ni se mantiene, así que una monitorización externa independiente (por ejemplo, una sonda a `/health`) complementaría la regla.
- La alerta de CPU tarda casi 10 minutos en dispararse, porque combina ventana de 5 minutos y `for` de 5 minutos. Es una decisión de diseño que evita falsos positivos a costa de tiempo de detección.
