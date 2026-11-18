# Fase 8: Gestión mediante systemd

## Descripción

La API de ServiceDesk se ejecuta como un servicio del sistema llamado `servicedesk-api`, gestionado por systemd. Ya no se lanza manualmente desde una terminal. El servicio arranca automáticamente con la máquina, se puede parar, arrancar y reiniciar con `systemctl` y se reinicia solo si falla.

## Decisiones de diseño

El código de la API no se ejecuta desde el directorio personal del administrador. Se copia a `/opt/servicedesk/api` con un script de sincronización que parte siempre del repositorio. De este modo, la versión en producción coincide con la que está en el control de versiones, y el usuario `servicedesk` no necesita acceso al home de `uo300233`.

La contraseña de la base de datos se guarda en `/etc/servicedesk/servicedesk.env`, propiedad de root y con permisos `600`. La unidad la carga mediante `EnvironmentFile=`, de modo que el secreto no aparece en la definición del servicio ni en el repositorio.

La unidad depende de MariaDB mediante `Wants=` y no mediante `Requires=`. Si la base de datos se detiene, systemd no detiene la API, que puede seguir respondiendo con un error 503 controlado. Esto permite comprobar después el comportamiento del servicio ante la caída de la base de datos.

## Configuración de la unidad

El fichero `servicedesk/systemd/servicedesk-api.service` define:

- **Ejecución:** usuario y grupo `servicedesk`, directorio de trabajo `/opt/servicedesk/api` y Gunicorn con dos workers escuchando en `127.0.0.1:5000`.
- **Dependencias:** arranque después de la red y de MariaDB.
- **Reinicio:** `Restart=on-failure` con espera de 5 segundos. Si la unidad falla más de 5 veces en 300 segundos, systemd deja de intentarlo para evitar un bucle infinito.
- **Endurecimiento:** `NoNewPrivileges` impide la escalada de privilegios, `PrivateTmp` aísla el directorio temporal, `ProtectSystem=full` protege los directorios del sistema y `ProtectHome=true` impide el acceso a los homes de los usuarios.
- **Instalación:** `WantedBy=multi-user.target`, de modo que `systemctl enable` lo arranca con el sistema.

## Gestión del servicio

| Comando | Función |
|---|---|
| `systemctl start servicedesk-api` | Arranca la API. |
| `systemctl stop servicedesk-api` | Detiene la API. |
| `systemctl restart servicedesk-api` | Reinicia la API. |
| `systemctl status servicedesk-api` | Muestra el estado, el proceso principal y las últimas líneas del registro. |
| `systemctl enable servicedesk-api` | Habilita el arranque automático. |

Resultados de la verificación: [PEGAR SALIDA de `systemctl status servicedesk-api --no-pager` tras el restart]

## Arranque automático

El servicio está habilitado (`systemctl is-enabled servicedesk-api` devuelve `enabled`). La comprobación completa consiste en reiniciar la máquina y verificar que la API responde sin intervención manual.

[PENDIENTE: resultado del reinicio de la VM. Anotar la salida de `uptime -s` y `systemctl is-active servicedesk-api` tras el arranque.]

## Reinicio ante fallo

Si el proceso principal termina con error, systemd lo vuelve a lanzar tras 5 segundos. La prueba consiste en forzar la finalización del proceso con `kill -9` y comprobar en el registro del sistema que se produce el reinicio.

[PENDIENTE: resultado de la prueba de reinicio ante fallo.]

## Registro de eventos

systemd envía la salida de la API al diario del sistema (journal). Para consultarla:

```bash
sudo journalctl -u servicedesk-api --no-pager -n 50
```

El registro muestra el arranque del servicio, los errores de los workers y los reinicios automáticos. El contador `NRestarts` indica cuántas veces ha reiniciado systemd el servicio.

[PEGAR SALIDA: fragmento de journalctl con el arranque correcto.]

## Limitaciones

- La prueba de reinicio de la máquina y la de reinicio ante fallo están pendientes de ejecutar.
- La API no tiene autenticación; se trata en la Fase 10.
- La terminación HTTPS la realiza Nginx, no la API.