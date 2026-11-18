# Fase 9: Logs y diagnóstico

## Mecanismos de registro

ServiceDesk genera registros en cuatro componentes. Cada uno escribe en un lugar distinto, por lo que el diagnóstico exige consultar varias fuentes.

| Componente | Qué registra | Dónde se almacena | Cómo se consulta |
|---|---|---|---|
| Nginx | Peticiones recibidas (log de acceso) y errores del proxy (log de error) | `/var/log/nginx/access.log` y `/var/log/nginx/error.log` | `tail`, `awk` o `grep` sobre el fichero |
| API (Gunicorn + Flask) | Arranques, paradas, señales y errores del servidor WSGI | Salida estándar de la unidad, capturada por journald | `journalctl -u servicedesk-api` |
| MariaDB | Arranques, conexiones abortadas y avisos del motor | Journald (unidad `mariadb`) | `journalctl -u mariadb` |
| systemd | Órdenes de arranque, parada y reinicio, y contadores de reinicio de cada unidad | Journald | `journalctl -u <unidad>` y `systemctl show` |

**Decisión:** Gunicorn se ejecuta sin registro de acceso (`--access-log`). Por tanto, las peticiones HTTP se consultan en el log de Nginx, que es el único punto de entrada del servicio. Esta decisión evita duplicar información.

**Limitación:** el registro de Nginx usa el formato `combined` por defecto y no indica si la petición llegó por HTTP o HTTPS; esa información se deduce del código 308 de la redirección.

## Ejemplos de registro

### Peticiones de Nginx (`access.log`)

```text
156.35.225.230 - - [18/Nov/2026:11:40:48 +0100] "GET / HTTP/1.1" 308 180 "-" "Mozilla/5.0 ... Chrome/157.0.0.0 Safari/537.36"
156.35.225.230 - - [18/Nov/2026:11:40:48 +0100] "GET / HTTP/1.1" 200 411 "-" "Mozilla/5.0 ... Chrome/157.0.0.0 Safari/537.36"
156.35.225.230 - - [18/Nov/2026:11:40:48 +0100] "GET /estilo.css HTTP/1.1" 404 155 "https://156.35.165.4/" "Mozilla/5.0 ..."
```

Campos: IP del cliente, fecha y hora, método y ruta, código de respuesta, bytes enviados, referer y agente de usuario.

La primera línea muestra la redirección de HTTP a HTTPS (`308`), que conserva el método de la petición. La segunda es la página entregada por HTTPS. Las dos últimas líneas corresponden a los recursos de la interfaz, que en ese momento devolvían 404 (ver «Incidencias detectadas»).

### Errores de Nginx (`error.log`)

Sin entradas durante el periodo analizado. Nginx no registró fallos propios del proxy.

### Arranque y parada de la API (`journalctl -u servicedesk-api`)

```text
nov 18 12:03:15 servicedesk systemd[1]: Started servicedesk-api.service - ServiceDesk API (Flask + Gunicorn).
nov 18 12:03:15 servicedesk gunicorn[202235]: [INFO] Starting gunicorn 23.0.0
nov 18 12:03:15 servicedesk gunicorn[202235]: [INFO] Listening at: http://127.0.0.1:5000 (202235)
nov 18 12:03:15 servicedesk gunicorn[202235]: [INFO] Using worker: sync
nov 18 12:04:49 servicedesk gunicorn[202235]: [INFO] Handling signal: term
nov 18 12:04:49 servicedesk systemd[1]: Stopped servicedesk-api.service - ServiceDesk API (Flask + Gunicorn).
```

### Reinicio con aviso de nivel error

```text
nov 18 12:05:19 servicedesk gunicorn[202617]: [2026-11-18 12:05:19 +0100] [202617] [ERROR] Worker (pid:202619) was sent SIGTERM!
nov 18 12:05:19 servicedesk gunicorn[202617]: [2026-11-18 12:05:19 +0100] [202617] [ERROR] Worker (pid:202620) was sent SIGTERM!
```

### Conexiones abortadas en MariaDB (`journalctl -u mariadb`)

```text
nov 18 12:04:49 servicedesk mariadbd[91262]: 2026-11-18 12:04:49 48 [Warning] Aborted connection 48 to db: 'servicedesk' user: 'servicedesk_app' host: 'localhost' (Got an error reading communication packets)
```

## Respuestas a las preguntas del enunciado

**¿Qué peticiones ha recibido el servidor?**
Se consulta `access.log`. En el periodo analizado se recibieron peticiones de la interfaz web (`GET /`, recursos estáticos y `favicon.ico`) desde el cliente `156.35.225.230`.

**¿Se ha producido algún error HTTP?**
Sí. Tres respuestas 404 sobre recursos estáticos, detectadas con `awk '$9 ~ /^[45]/' /var/log/nginx/access.log`. Causa: rutas relativas en `index.html` (ver «Incidencias detectadas»).

**¿Cuándo se inició la aplicación?**
Se consulta el journal de la unidad: `grep -i "started\|listening"`. El último arranque registrado es el del 18/11/2026 a las 12:05:20, y la unidad indica `ActiveEnterTimestamp=Wed 2026-11-18 12:05:19 CET`.

**¿Cuándo se produjo un error?**
`journalctl -u servicedesk-api -p warning` no devuelve entradas de nivel `warning` o superior. Sin embargo, la parada de las 12:05:19 generó dos mensajes `[ERROR] Worker was sent SIGTERM!`. Pendiente de análisis (ver «Incidencias detectadas»).

**¿Qué componente produjo el error?**
Para los mensajes de Gunicorn, el componente es el servidor WSGI dentro de la unidad `servicedesk-api`. Para los 404, el componente es Nginx, que devuelve la respuesta, aunque la causa está en la aplicación (ruta de los recursos).

## Comandos de diagnóstico utilizados

```bash
# Peticiones recibidas
sudo tail -n 20 /var/log/nginx/access.log

# Errores HTTP 4xx y 5xx
sudo awk '$9 ~ /^[45]/' /var/log/nginx/access.log | tail -n 20

# Errores del proxy
sudo tail -n 20 /var/log/nginx/error.log

# Logs de la API
sudo journalctl -u servicedesk-api --no-pager | tail -n 40

# Arranques de la aplicación
sudo journalctl -u servicedesk-api --no-pager | grep -i "started\|listening" | tail -n 5

# Avisos y errores de la API
sudo journalctl -u servicedesk-api -p warning --no-pager

# Logs de MariaDB
sudo journalctl -u mariadb --no-pager | tail -n 20

# Reinicios de la unidad
systemctl show servicedesk-api -p NRestarts,ActiveEnterTimestamp
```

## Incidencias detectadas

| Incidencia | Evidencia | Estado |
|---|---|---|
| Recursos de la interfaz con 404 | `access.log`: `GET /estilo.css` y `GET /app.js` con 404 | Corregida. `index.html` usaba rutas relativas; se cambiaron a `/recursos/...` y se verificó la carga. |
| Aviso `[ERROR] Worker was sent SIGTERM!` al parar la API | `journalctl`, 12:05:19 | Pendiente de análisis. Gunicorn envía SIGTERM a los workers que no han terminado a tiempo. No podemos determinar desde los logs si había peticiones en curso. |
| Peticiones de la API sin registro en Gunicorn | Ausencia en el journal | Decisión documentada. Las peticiones se consultan en el log de Nginx. |

## Conclusiones

Los logs permiten reconstruir la actividad del servicio y localizar el componente responsable de cada incidencia. Nginx registra las peticiones y los códigos de respuesta, la unidad de systemd registra cada arranque y parada, y MariaDB registra sus avisos. La combinación de estas fuentes permitió detectar un fallo de configuración de la interfaz que no aparecía como error del servidor.