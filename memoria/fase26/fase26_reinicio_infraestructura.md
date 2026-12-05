# Fase 15: Reinicio de la infraestructura

## Objetivo

Comprobar que, tras reiniciar la máquina virtual, todos los servicios necesarios arrancan automáticamente y el servicio vuelve a estar disponible, sin intervención manual. Identificamos también qué componentes deben configurarse para iniciarse solos.

## Componentes que deben arrancar automáticamente

Cada unidad se habilita con `systemctl enable`, lo que crea el enlace en `multi-user.target`. Las dependencias de orden se declaran en la propia unidad.

| Componente | Unidad systemd | Habilitada | Dependencia de orden |
|---|---|---|---|
| Cortafuegos | `ufw` | Sí | - |
| Protección SSH | `fail2ban` | Sí | - |
| Base de datos | `mariadb` | Sí | - |
| API (Gunicorn + Flask) | `servicedesk-api` | Sí | `After=mariadb.service`, `Wants=mariadb.service` |
| Proxy inverso | `nginx` | Sí | - |
| Copias de seguridad | `servicedesk-backup.timer` | Sí | - |
| Métricas del sistema | `node_exporter` | Sí | - |
| Recogida de métricas | `prometheus` | Sí | - |
| Gestor de alertas | `alertmanager` | Sí | - |
| Receptor de alertas | `alert-receiver` | Sí | - |
| Dashboard | `grafana-server` | Sí | - |

La API depende de MariaDB porque no puede atender peticiones sin ella. Su configuración (`SERVICEDESK_DB_URI`) se carga desde `/etc/servicedesk/servicedesk.env`, un fichero con permisos restringidos fuera del repositorio.

## Procedimiento

1. **Estado previo.** Antes del reinicio comprobamos el estado de las unidades, los puertos en escucha, las respuestas HTTP y las alertas activas. Guardamos la salida en `evidencias/fase26/antes_reinicio.txt`.
2. **Reinicio.** Anotamos la hora de inicio en `inicio_reinicio.txt` y ejecutamos `sudo reboot`.
3. **Medición desde el equipo local.** Desde PowerShell consultamos `https://156.35.165.4/health` hasta obtener `200` y anotamos la hora.
4. **Comprobación posterior.** Por SSH repetimos las comprobaciones del paso 1 y revisamos el journal de arranque (`journalctl -b -p warning`). Guardamos la salida en `despues_reinicio.txt`.
5. **Monitorización.** Verificamos los targets de Prometheus, las alertas en Alertmanager y el journal de la API.

## Resultados

### Tiempos

| Hito | Hora |
|---|---|
| Comando `sudo reboot` | 2026-12-05 11:24:35 |
| Arranque del sistema (`uptime -s`) | 2026-12-05 11:25:44 |
| Arranque de `servicedesk-api` | 2026-12-05 11:25:56 |
| Primera respuesta `200` en `/health` | 2026-12-05 11:26:00 |

- Tiempo entre el comando de reinicio y la primera respuesta `200`: **1 min 25 s**.
- Tiempo entre el arranque del sistema y la primera respuesta `200`: **16 s**.

### Estado de los servicios

- Las 11 unidades de la tabla anterior están `enabled` y `active` tras el reinicio.
- `systemctl --failed` no muestra ninguna unidad fallida.
- Los puertos en escucha coinciden con los del estado previo. Los puertos internos (5000, 5001, 3306, 9090, 9093, 9100 y 3000) escuchan en `127.0.0.1`; solo los puertos 22, 80 y 443 escuchan en todas las interfaces.

### Comprobaciones HTTP y de monitorización

| Comprobación | Resultado |
|---|---|
| `https://127.0.0.1/health` | `200` |
| `https://127.0.0.1/api/incidents` (a través de Nginx) | `200` |
| `http://127.0.0.1:5000/health` (Gunicorn directo) | `200` |
| Prometheus `/-/ready` | `200` |
| Alertmanager `/-/ready` | `200` |
| Node Exporter `/metrics` | `200` |
| Grafana `/api/health` | `200` |
| Targets de Prometheus | `node`, `prometheus` y `servicedesk` en `up` |
| Alertas activas en Alertmanager y Prometheus | Ninguna |

El journal confirma que systemd arrancó la API a las 11:25:56: Gunicorn 23.0.0 escucha en `127.0.0.1:5000` con el worker `sync` y un único proceso worker, lo que coincide con la configuración de la Fase 3.

### Avisos del arranque

El journal de arranque muestra avisos sin impacto en el servicio:

- `mariadb` y `cron` avisan de variables de entorno opcionales vacías (`MYSQLD_OPTS`, `EXTRA_OPTS`).
- Avisos del kernel propios de la máquina virtual (Xen, KHO, SMBus, PM-Timer).
- Entradas `[UFW BLOCK]`: intentos de conexión SYN desde Internet a puertos no publicados, rechazados por el cortafuegos. Son evidencia de que la política `deny incoming` funciona; no proceden de la práctica.

## Observaciones y limitaciones

**Punto ciego de monitorización.** Durante el reinicio no se generó la alerta `ServiceDeskAPIDown`. El registro `alertas.jsonl` no contiene entradas del 5 de diciembre. Las causas son:

- Prometheus también estaba apagado durante la indisponibilidad, por lo que no hubo muestras de `up{job="servicedesk"} == 0` que evaluar.
- La regla tiene `for: 1m`, y la API volvió a responder casi al mismo tiempo que Prometheus arrancó, por lo que la condición nunca se mantuvo el tiempo necesario.

Una caída completa de la máquina no puede detectarse con reglas que dependen de Prometheus. Para cubrirla haría falta una comprobación externa a la VM, por ejemplo una sonda desde otro equipo o un servicio de monitorización externo. Lo dejamos como mejora propuesta.

**Dashboard de Grafana.** El dashboard no muestra la caída. Prometheus no registró muestras durante el reinicio, y Grafana representa los datos ausentes como un hueco, no como un valor de error. Por tanto, la indisponibilidad solo aparece en los registros y en los tiempos medidos, no en las gráficas.

**Pendientes cerrados de la Fase 14.** El registro muestra el `resolved` de `ServiceDeskDiskHigh` (2026-12-04 16:34:48), así como el de `ServiceDeskMariaDBDown` y `ServiceDeskHighErrorRate` del incidente 2.

## Conclusión

Tras reiniciar la máquina virtual, todos los servicios necesarios arrancan sin intervención manual. El servicio responde en 16 s desde el arranque del sistema y en 85 s desde el comando de reinicio. El reinicio evidencia que la configuración de systemd es correcta, pero también muestra que la monitorización depende de la propia máquina y no detecta su caída total.