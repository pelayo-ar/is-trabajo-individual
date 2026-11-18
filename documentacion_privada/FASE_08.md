# USO_FASE_08: Gestión mediante systemd

> **Documento privado.** No forma parte de los entregables académicos.
> Los fragmentos de memoria están en `memoria/fase08/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 8, Gestión mediante systemd.
- **Numeración global del proyecto:** 08.
- **Requisitos del enunciado que cubre:**
  - La API se ejecuta como servicio del sistema, no desde una terminal.
  - Comandos `systemctl start|stop|restart|status servicedesk-api`.
  - Arranque automático al iniciar la VM.
  - Configuración explícita de usuario de ejecución, directorio de trabajo, variables de entorno, dependencias y reinicio automático.

## 2. Objetivo y resultado esperado

Ejecutar la API como unidad `servicedesk-api.service`, gestionada por systemd, con usuario sin privilegios, código en `/opt/servicedesk`, configuración sensible fuera del repositorio y reinicio automático ante fallo.

**Resultado obtenido:** parcialmente cumplido. Queda pendiente la prueba de reinicio de la VM y la de reinicio ante fallo (sección 12).

## 3. Dependencias y estado previo

- **Fase 1:** usuario de sistema `servicedesk` (sin shell, sin home), ufw activo con 22/tcp.
- **Fase 2:** MariaDB habilitada, usuario `servicedesk_app` con DML sobre `servicedesk`.
- **Fase 3:** API Flask con Gunicorn. El arranque manual queda sustituido por esta fase.
- **Fase 7:** completada (no es requisito técnico de systemd, pero el proyecto ya la tiene cerrada).

## 4. Requisitos de software, permisos y recursos

- **Sistema:** Ubuntu 26.04.1 LTS, systemd del sistema (sin dependencias adicionales).
- **Python del venv:** el del sistema (3.14), en `/opt/servicedesk/venv`.
- **Paquetes nuevos:** `rsync` (para el script de sincronización). Comprobar con `rsync --version`.
- **Permisos:** la sincronización, la copia de la unidad y la gestión de systemd requieren `sudo`. La API corre como `servicedesk`.
- **Recursos:** despreciables, con la RAM de la VM (1,6 GiB) como límite general.

## 5. Archivos implicados

| Ruta | Función | Dónde está la fuente |
|---|---|---|
| `servicedesk/systemd/servicedesk-api.service` | Unidad de systemd. | Repositorio. Se copia a `/etc/systemd/system/`. |
| `servicedesk/systemd/sincronizar_api.sh` | Copia `servicedesk/api/` a `/opt/servicedesk/api/` con `rsync`. | Repositorio. |
| `/etc/systemd/system/servicedesk-api.service` | Copia activa de la unidad. | Generado con `install`. No editar directamente. |
| `/etc/servicedesk/servicedesk.env` | `SERVICEDESK_DB_URI` con la contraseña de `servicedesk_app`. | Solo en la VM (root, 600). Fuera del repositorio. |
| `/opt/servicedesk/api/` | Código desplegado. | Copia sincronizada, propiedad de root. |
| `/opt/servicedesk/venv/` | Entorno virtual con `requirements.txt`. | Creado en la VM. |

## 6. Variables de entorno y configuración

| Parámetro | Valor | Motivo |
|---|---|---|
| `User` / `Group` | `servicedesk` | Mínimo privilegio. |
| `WorkingDirectory` | `/opt/servicedesk/api` | Gunicorn encuentra `lanzar.py`. |
| `EnvironmentFile` | `/etc/servicedesk/servicedesk.env` | Carga `SERVICEDESK_DB_URI` sin exponerla en la unidad. |
| `Environment` | `PYTHONDONTWRITEBYTECODE=1` | Evita escribir `__pycache__` en `/opt`. |
| `ExecStart` | `/opt/servicedesk/venv/bin/gunicorn -b 127.0.0.1:5000 -w 2 lanzar:app` | Escucha solo en local. |
| `After` / `Wants` | `network-online.target mariadb.service` | Orden de arranque. `Wants` y no `Requires`, para que la API siga viva si MariaDB cae. |
| `Restart` / `RestartSec` | `on-failure` / `5` | Reinicio automático ante fallo. |
| `StartLimitIntervalSec` / `StartLimitBurst` | `300` / `5` | Evita bucles de reinicio infinitos. |
| `NoNewPrivileges`, `PrivateTmp`, `ProtectSystem=full`, `ProtectHome=true` | `true` / `full` | Endurecimiento básico. |
| `WantedBy` | `multi-user.target` | Arranque automático con `enable`. |

Contenido del fichero de entorno, sin valores reales (la contraseña se codifica según `USO_FASE_03.md`, sección 6):

```text
SERVICEDESK_DB_URI=mysql+pymysql://servicedesk_app:<CONTRASEÑA>@127.0.0.1:3306/servicedesk
```

## 7. Preparación del entorno

```bash
# Directorio: ~
sudo install -d -o root -g root -m 755 /opt/servicedesk /opt/servicedesk/api /etc/servicedesk
sudo install -o root -g root -m 600 /dev/null /etc/servicedesk/servicedesk.env
sudoedit /etc/servicedesk/servicedesk.env
```

## 8. Instalación de dependencias

```bash
# Directorio: ~
rsync --version | head -n 1 || sudo apt install -y rsync

# Directorio: ~
sudo python3 -m venv /opt/servicedesk/venv
```

El venv se instala después de sincronizar el código (sección 9.2), porque necesita `requirements.txt` desde `/opt`:

```bash
# Directorio: ~
sudo /opt/servicedesk/venv/bin/pip install -r /opt/servicedesk/api/requirements.txt
```

## 9. Comandos de puesta en marcha

### 9.1 Copiar la unidad

```bash
# Directorio: ~/is-trabajo-individual
sudo install -o root -g root -m 644 servicedesk/systemd/servicedesk-api.service /etc/systemd/system/servicedesk-api.service
diff servicedesk/systemd/servicedesk-api.service /etc/systemd/system/servicedesk-api.service && echo "SIN DIFERENCIAS"
```

### 9.2 Sincronizar el código

```bash
# Directorio: ~/is-trabajo-individual
chmod +x servicedesk/systemd/sincronizar_api.sh
./servicedesk/systemd/sincronizar_api.sh
```

### 9.3 Validar y cargar la unidad

```bash
# Directorio: ~
sudo systemd-analyze verify /etc/systemd/system/servicedesk-api.service
sudo systemctl daemon-reload
```

### 9.4 Habilitar y arrancar

```bash
# Directorio: ~
sudo systemctl enable servicedesk-api
sudo systemctl start servicedesk-api
```

## 10. Procedimiento de puesta en marcha

1. Crear directorios y fichero de entorno (sección 7).
2. Instalar `rsync` y crear el venv (sección 8).
3. Sincronizar el código (9.2) y, después, instalar dependencias en el venv.
4. Copiar la unidad (9.1) y cargarla (9.3).
5. Parar la Gunicorn de primer plano si existiera (liberar el puerto 5000).
6. Habilitar y arrancar (9.4).
7. Comprobar (sección 11).

## 11. Parada, reinicio y comprobación

```bash
# Directorio: ~
sudo systemctl stop servicedesk-api
sudo systemctl start servicedesk-api
sudo systemctl restart servicedesk-api
systemctl status servicedesk-api --no-pager
systemctl is-enabled servicedesk-api
sudo ss -tlnp | grep 5000
curl -i http://127.0.0.1:5000/api/users
```

Tras la sincronización, comprobar que no hay diferencias entre el repositorio y el despliegue:

```bash
# Directorio: ~/is-trabajo-individual
diff -rq --exclude=__pycache__ servicedesk/api /opt/servicedesk/api && echo "SIN DIFERENCIAS"
```

Y que el usuario de servicio no puede leer el home:

```bash
# Directorio: ~
sudo -u servicedesk test -r /opt/servicedesk/api/lanzar.py && echo "LEE OPT: OK"
sudo -u servicedesk test -r /home/uo300233/is-trabajo-individual/servicedesk/api/lanzar.py && echo "LEE HOME: MAL" || echo "LEE HOME: denegado (correcto)"
```

## 12. Pruebas y resultados

| # | Prueba | Comando | Resultado esperado | Estado |
|---|---|---|---|---|
| 1 | Entorno de la VM (fichero env 600, sin diferencias, sin acceso al home) | Secciones 7 y 11 | Según esperado | ✔ Verificado por el administrador |
| 2 | Validación de la unidad | `systemd-analyze verify` | Sin errores | ✔ Verificado |
| 3 | Arranque manual con systemd | `systemctl start` + `status` | `active (running)`, usuario `servicedesk` | ✔ Verificado |
| 4 | Respuesta de la API | `curl .../api/users` | `200 OK` con datos iniciales | ✔ Verificado |
| 5 | Habilitación | `systemctl is-enabled` | `enabled` | ✔ Verificado |
| 6 | Parada, inicio, reinicio | `stop` / `start` / `restart` | Estados correctos y API respondiendo tras cada operación | ✔ Verificado |
| 7 | Arranque automático tras reinicio de la VM | `sudo reboot` + `uptime -s` | `active` sin intervención | ⏳ Pendiente |
| 8 | Reinicio automático ante fallo | `kill -9` al maestro | Relanzado tras `RestartSec=5`, registrado en el journal | ⏳ Pendiente |

Las pruebas 7 y 8 son obligatorias en la Fase 11 (recuperación) y la Fase 15 (reinicio de la infraestructura). Si se ejecutan en esta fase, actualizar la tabla y la memoria.

## 13. Logs y diagnóstico

```bash
# Directorio: ~
sudo journalctl -u servicedesk-api --no-pager -n 50
sudo journalctl -u servicedesk-api --since today --no-pager
sudo journalctl -u servicedesk-api -b --no-pager
systemctl show servicedesk-api -p ActiveState -p SubState -p MainPID -p NRestarts
```

- El journal registra el arranque (`Started ServiceDesk API`), los errores de los workers y los reinicios automáticos.
- `NRestarts` indica cuántas veces ha reiniciado systemd la unidad.

## 14. Errores habituales

| Síntoma | Causa | Solución |
|---|---|---|
| `Unit servicedesk-api.service not found` | No se ejecutó `daemon-reload` o la unidad no está en `/etc/systemd/system/`. | Repetir 9.1 y 9.3. |
| `status=200/CHDIR` | `WorkingDirectory` no existe o no es legible por `servicedesk`. | Revisar la sincronización (9.2) y `ls -ld /opt/servicedesk/api`. |
| `Failed to load environment files: Permission denied` | El fichero `.env` no es legible por root o tiene un formato incorrecto. | `sudo ls -l /etc/servicedesk/servicedesk.env`. |
| `Address already in use` | Gunicorn manual o de otra prueba ocupa el 5000. | `sudo ss -tlnp \| grep 5000` y parar ese proceso. |
| `Start request repeated too quickly` | Se superó `StartLimitBurst` por fallos repetidos. | Revisar `journalctl`, corregir la causa y ejecutar `sudo systemctl reset-failed servicedesk-api`. |
| `Falta la variable de entorno SERVICEDESK_DB_URI` | El `.env` no tiene la variable o `EnvironmentFile` no está bien escrito. | Revisar el fichero y `systemctl show servicedesk-api -p EnvironmentFiles`. |
| `Access denied for user 'servicedesk_app'` | Contraseña incorrecta o sin codificar. | Corregir el `.env` y reiniciar el servicio. |
| `diff` muestra diferencias | Se editó `/opt/servicedesk/api` directamente. | Editar en el repositorio y volver a ejecutar 9.2. |

## 15. Limpieza o reversión

```bash
# Directorio: ~
sudo systemctl disable --now servicedesk-api
sudo rm /etc/systemd/system/servicedesk-api.service
sudo systemctl daemon-reload
sudo systemctl reset-failed
```

Para volver a la ejecución manual de la Fase 3, arrancar Gunicorn desde `/opt/servicedesk/api` con el venv de `/opt`. No se borra ningún dato de la base de datos.

## 16. Riesgos y advertencias

- **Contraseña en `/etc/servicedesk/servicedesk.env`:** legible solo por root. No copiar este fichero al repositorio ni a capturas de pantalla.
- **Edición fuera del repositorio:** si se cambia el código en `/opt`, la siguiente sincronización lo sobrescribe con `--delete`.
- **`Wants` en lugar de `Requires`:** si MariaDB cae, la API arranca igualmente y responde 503 en las rutas que dependen de la base de datos. Es intencionado.
- **Reinicio de la VM:** pendiente de ejecutar. Antes, mantener una sesión SSH de reserva y tener acceso a la consola del hipervisor si está disponible.
- **Sin autenticación:** la API sigue expuesta solo en local. Se trata en la Fase 10.

## 17. Evidencias para la memoria técnica

- Salida de `systemctl status servicedesk-api --no-pager` (tras `restart`).
- Salida de `systemctl is-enabled servicedesk-api`.
- Salida de `systemd-analyze verify` sin errores.
- Salida de `sudo ss -tlnp | grep 5000`.
- Salida de `curl -i .../api/users` con `200`.
- Salida de `sudo -u servicedesk test ...` (acceso a `/opt` y denegación al home).
- Salida de `journalctl -u servicedesk-api` con el arranque.
- Pendientes: `uptime -s` y `status` tras el reinicio; `journalctl` y `NRestarts` tras el `kill -9`.

## 18. Limitaciones conocidas y tareas pendientes

- Prueba de reinicio de la VM pendiente (prueba 7).
- Prueba de reinicio ante fallo pendiente (prueba 8).
- Gunicorn sigue con dos workers en el mismo proceso de systemd. El reinicio del maestro reinicia también los workers.
- Sin HTTPS dentro de esta unidad: la terminación TLS la hace Nginx (Fase 7 completada).
- La línea `Documentation=` de la unidad debe eliminarse de `servicedesk-api.service` (ver nota en la respuesta).
- Los logs del journal no se rotan explícitamente; se revisará junto con los logs de la Fase 9.