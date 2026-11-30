# USO_FASE_15: Health check (Parte 2, Fase 4)

> **Documento privado.** No forma parte de los entregables.
> Correspondencia: Parte 2 (Operación y evolución), Fase 4 "Health Check" del enunciado. Numeración global 15.

## 1. Identificación y requisitos del enunciado

- **Parte 2, Fase 4: Health Check.** Endpoint de comprobación de estado (`/health`) que indica si la API funciona y si la base de datos está disponible. Debe reflejar el problema si la base de datos cae.
- El enunciado también pide explicar la diferencia entre métrica, health check, log y alerta. Esa explicación está en `memoria/fase15/fase15_health_check.md`.

## 2. Objetivo y resultado esperado

Disponer de `GET /health` que responda:

- `200 {"status":"ok","database":"ok"}` cuando la API y MariaDB funcionan.
- `503 {"status":"error","database":"error"}` cuando MariaDB no responde, sin reiniciar la API.

## 3. Dependencias y estado previo

- Fases 1 a 3 de la Parte 1 (MariaDB, API Flask, unidad `servicedesk-api`) operativas.
- Fase 3 de la Parte 2 (global 14) cerrada: Gunicorn con **un worker** (`-w 1`).
- `servicedesk.sh` y la unidad systemd no cambian en esta fase.

## 4. Requisitos de software, versiones y permisos

- Sin dependencias nuevas: se usan `Flask 3.1.2` y `SQLAlchemy 2.0.36` ya instalados en `/opt/servicedesk/venv`.
- Permisos: `sudo` para sincronizar, reiniciar servicios y leer `journalctl`.

## 5. Archivos implicados

| Ruta (desde `~/is-trabajo-individual`) | Función | Estado |
|---|---|---|
| `servicedesk/api/servicedesk_api/health/__init__.py` | Crea el blueprint `health`. | Nuevo |
| `servicedesk/api/servicedesk_api/health/views.py` | Vista `GET /health` con `SELECT 1`. | Nuevo |
| `servicedesk/api/servicedesk_api/__init__.py` | Registra el blueprint `health` en la raíz. | Modificado |
| `servicedesk/systemd/sincronizar_api.sh` | Copia el código a `/opt/servicedesk/api`. | Sin cambios |
| `memoria/fase15/fase15_health_check.md` | Borrador de la memoria (entregable). | Nuevo |

El registro en `create_app()` queda así, después del blueprint de la interfaz:

```python
from .health import health as health_blueprint
app.register_blueprint(health_blueprint)
```

## 6. Variables de entorno y configuración

- Sin variables nuevas. La API sigue leyendo `SERVICEDESK_DB_URI` desde `/etc/servicedesk/servicedesk.env` (modo 600). No se muestra ningún secreto en esta guía.
- `config.py` mantiene `pool_pre_ping=True` y `pool_recycle=280`. Son necesarios para que la API se recupere sin reinicio.
- Nginx: sin cambios. `/health` se sirve por `location /` y está **expuesto** a través de 443 (decisión confirmada, ver memoria).

## 7. Preparación del entorno

No requiere preparación adicional. Comprobar el estado previo:

```bash
# Directorio: ~/is-trabajo-individual (en la VM, usuario uo300233)
sudo systemctl is-active mariadb servicedesk-api nginx
```

Esperado: `active` tres veces.

## 8. Comandos de despliegue

```bash
# Directorio: ~/is-trabajo-individual (VM)

# 1. Copiamos el código del repositorio a /opt/servicedesk/api.
bash servicedesk/systemd/sincronizar_api.sh

# 2. Reiniciamos la API para cargar el nuevo blueprint.
sudo systemctl restart servicedesk-api
sudo systemctl status servicedesk-api --no-pager
```

## 9. Explicación de los comandos importantes

- `sincronizar_api.sh`: hace `rsync --delete` desde `servicedesk/api/` a `/opt/servicedesk/api/`. Sin este paso, `/opt` no tendría la vista nueva.
- `systemctl restart`: Gunicorn solo carga los blueprints al arrancar, por eso hace falta reiniciar.

## 10. Puesta en marcha

1. Ejecutar la sección 8.
2. Comprobar `curl -i -k https://127.0.0.1/health` (ver sección 14).

## 11. Parada, reinicio y comprobación del estado

```bash
# Directorio: ~/is-trabajo-individual (VM)
sudo systemctl status servicedesk-api --no-pager
sudo systemctl restart servicedesk-api
curl -i -k https://127.0.0.1/health
```

No hace falta parar la API para esta fase. Para parar MariaDB de forma controlada, ver la sección 14.

## 12. Pruebas funcionales y de integración

**Prueba 1: estado normal, por Nginx**

```bash
curl -i -k https://127.0.0.1/health
```

Esperado: `HTTP/1.1 200 OK`, cuerpo `{"database":"ok","status":"ok"}`.

**Prueba 2: estado normal, directo a Gunicorn (solo local)**

```bash
curl -i http://127.0.0.1:5000/health
```

Esperado: `200` con el mismo cuerpo.

**Prueba 3: base de datos parada**

```bash
sudo systemctl stop mariadb
curl -i -k https://127.0.0.1/health
sudo journalctl -u servicedesk-api --since "-2 min" --no-pager | tail -n 5
```

Esperado: `503` con `{"database":"error","status":"error"}` y una línea `ERROR in views: Health check: base de datos no disponible ... Connection refused`.

**Prueba 4: recuperación sin reiniciar la API**

```bash
sudo systemctl start mariadb
curl -i -k https://127.0.0.1/health
```

Esperado: `200` sin reinicio de `servicedesk-api`.

> **Advertencia:** la prueba 3 deja sin servicio la aplicación y la interfaz web durante el tiempo que MariaDB esté parada. Ejecutarla solo en la VM y durante una ventana controlada.

## 13. Resultados esperados y criterio de cierre

La fase se considera correcta si se cumplen las cuatro pruebas de la sección 12. Resultados obtenidos el 30/11/2026 (pegados por el usuario):

| Prueba | Obtenido |
|---|---|
| 1 | 200, `{"database":"ok","status":"ok"}` |
| 2 | 200, mismo cuerpo |
| 3 | 503, `database: error`; log con `Connection refused` |
| 4 | 200 sin reiniciar la API |

Las salidas completas deben guardarse en `evidencias/fase15/` (pendiente).

## 14. Logs y comandos de diagnóstico

```bash
sudo journalctl -u servicedesk-api --no-pager | grep "Health check"
sudo journalctl -u mariadb --since "-10 min" --no-pager
sudo ss -tlnp | grep -E ':(5000|3306)\s'
```

- El log de la aplicación se encuentra en el journal de `servicedesk-api`, no en un fichero propio.
- Gunicorn no registra las peticiones HTTP (no tiene access log). Las peticiones a `/health` se consultan en `/var/log/nginx/access.log`:

```bash
sudo grep "GET /health" /var/log/nginx/access.log | tail -n 5
```

## 15. Errores habituales y cómo resolverlos

| Síntoma | Causa probable | Solución |
|---|---|---|
| 404 en `/health` | El código de `/opt` no está actualizado o no se reinició la API | Ejecutar `sincronizar_api.sh` y `systemctl restart servicedesk-api` |
| 502 desde Nginx | La API no está en marcha | `sudo systemctl status servicedesk-api`; revisar `journalctl` |
| 503 con MariaDB activa | Credenciales o `SERVICEDESK_DB_URI` incorrectas | Comprobar `/etc/servicedesk/servicedesk.env` (sin mostrar la contraseña) y que `servicedesk_app` puede conectar |
| `/health` tarda mucho | MariaDB no responde (no rechaza la conexión) | Pendiente de medir; ver limitaciones |

## 16. Procedimiento de limpieza o reversión

Si hay que retirar la fase:

1. Quitar en `servicedesk_api/__init__.py` las dos líneas del registro del blueprint `health`.
2. Borrar `servicedesk/api/servicedesk_api/health/`.
3. Sincronizar y reiniciar:

```bash
bash servicedesk/systemd/sincronizar_api.sh
sudo systemctl restart servicedesk-api
```

Comprobar que `/health` devuelve 404 y que `/api/incidents` sigue respondiendo 200.

## 17. Riesgos y operaciones destructivas

- Ninguna operación de esta fase borra datos.
- Parar MariaDB corta el servicio completo. No dejarla parada fuera de la prueba.
- `/health` está expuesto por 443. La respuesta es mínima, pero cualquier cliente de Internet puede consultarla (decisión documentada en la memoria).

## 18. Evidencias que conviene guardar para la memoria

- Salida de `curl -i -k https://127.0.0.1/health` en estado normal y con MariaDB parada.
- Salida de `journalctl` con la línea de error del health check.
- Salida de `systemctl status servicedesk-api` tras el reinicio.
- Guardar en `evidencias/fase15/` con fecha en el nombre del fichero.

## 19. Limitaciones conocidas y tareas pendientes

- `/health` no indica la causa del fallo: hay que revisar el log y la unidad `mariadb`.
- `SELECT 1` detecta una caída o una conexión rechazada, pero no una base de datos lenta ni colgada.