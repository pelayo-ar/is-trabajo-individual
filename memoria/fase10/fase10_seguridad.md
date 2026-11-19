# Fase 10: Seguridad

## 1. Objetivo y modelo de amenazas

La VM está expuesta a Internet y aloja la API, la base de datos y la interfaz web. Las medidas de esta fase reducen la superficie de ataque aplicando tres principios:

- **Exposición mínima:** solo se publican los servicios necesarios.
- **Mínimo privilegio:** cada componente se ejecuta con la cuenta y los permisos imprescindibles.
- **Defensa en capas:** cada medida protege aunque otra falle (por ejemplo, la base de datos sigue protegida aunque la API tuviera un fallo).

## 2. Superficie de exposición

| Puerto | Protocolo | Servicio | Acceso | Justificación |
|---|---|---|---|---|
| 22 | TCP | SSH | Internet | Administración remota de la VM. |
| 80 | TCP | Nginx (HTTP) | Internet | Solo redirige a HTTPS (308). |
| 443 | TCP | Nginx (HTTPS) | Internet | Interfaz web y API a través del proxy. |
| 5000 | TCP | Gunicorn (API) | Solo `127.0.0.1` | Solo lo consume Nginx. |
| 3306 | TCP | MariaDB | Solo `127.0.0.1` | Solo lo consume la API. |
| 53 | TCP/UDP | systemd-resolved | Solo loopback | Resolución DNS local. |

Verificación con `sudo ss -tulnp`: los puertos 22, 80 y 443 escuchan en todas las interfaces; el resto, solo en loopback.

## 3. Firewall (ufw)

**Implementación.** ufw activo con política `deny (incoming)` y `allow (outgoing)`. Reglas: `22/tcp`, `80/tcp` y `443/tcp`, en IPv4 e IPv6, cada una con un comentario.

**Justificación.**
- La política por defecto deniega todo lo que no se haya permitido explícitamente.
- La salida se permite porque la VM necesita actualizaciones (`apt`) y resolución DNS. Restringirla exigiría listar esos destinos.
- El logging está en `low`: registra bloqueos sin saturar el registro. Puede subirse a `medium` si hace falta para diagnóstico.

**Verificación.** `sudo ufw status verbose` (ver anexo).

**Pendiente.** Prueba de escaneo de puertos desde el exterior (`nc`), para confirmar que 3306 y 5000 no responden desde Internet.

## 4. Aplicación con usuario sin privilegios

**Implementación.**
- Cuenta de sistema `servicedesk` (UID 105, GID 107), con shell `/usr/sbin/nologin` y sin directorio personal.
- La unidad `servicedesk-api.service` ejecuta Gunicorn con `User=servicedesk` y `Group=servicedesk`.
- Endurecimiento de la unidad: `NoNewPrivileges=true` (el proceso no puede ganar privilegios), `PrivateTmp=true` (directorio temporal propio), `ProtectHome=true` (sin acceso a los directorios personales) y `ProtectSystem=full` (el sistema de ficheros del sistema queda protegido).
- La configuración de conexión se lee desde `/etc/servicedesk/servicedesk.env`, fuera del repositorio.
- El código se ejecuta desde `/opt/servicedesk/api`, separado del repositorio de trabajo.

**Verificación.** Los tres procesos de Gunicorn se ejecutan como `servicedesk`, y `systemctl show` confirma `NoNewPrivileges=yes`.

**Pendiente.**
- Cambiar `ProtectSystem` a `strict`. El comentario de la unidad ya describe ese comportamiento, pero el valor configurado es `full`. Requiere reiniciar la API y comprobar que responde.
- Verificar que `servicedesk.env` tiene permisos `600` y propietario `root`.

## 5. Usuario específico de la base de datos

**Implementación.** La aplicación usa `servicedesk_app@localhost`, con `SELECT, INSERT, UPDATE, DELETE` sobre `servicedesk.*`. No tiene permisos DDL (`CREATE`, `ALTER`, `DROP`), y así se comprobó en la Fase 2.

**Justificación.** Si la API se viera comprometida, el atacante no podría alterar el esquema ni acceder a otras bases de datos, y no podría conectarse desde otra máquina.

**Verificación.**
- Los únicos usuarios con acceso son `servicedesk_app@localhost`, `root@localhost` (autenticación por socket) y las cuentas de sistema `mysql` y `mariadb.sys`.
- No existe usuario anónimo ni `root@%`.
- La línea `GRANT USAGE` que aparece en `SHOW GRANTS` es el registro de la cuenta sin privilegios globales. No es un permiso adicional.

## 6. Base de datos no accesible desde Internet

**Implementación.** MariaDB tiene `bind-address = 127.0.0.1` en `50-server.cnf`. La línea de `60-galera.cnf` que muestra `0.0.0.0` está comentada y no tiene efecto. Gunicorn escucha solo en `127.0.0.1:5000`.

**Verificación en la VM.** `ss` muestra MariaDB en `127.0.0.1:3306` y la API en `127.0.0.1:5000`. No existe ninguna regla de ufw para 3306 ni 5000.

**Pendiente.** La prueba desde el exterior, que es la evidencia de este requisito:

```bash
# Directorio: equipo local
nc -zv -w 5 156.35.165.4 3306
nc -zv -w 5 156.35.165.4 5000
```

Resultado esperado: `Connection refused` o timeout en ambos casos.

## 7. SSH

**Implementación.**
- Autenticación por clave pública ED25519 habilitada (`pubkeyauthentication yes`).
- Autenticación por contraseña mantenida (`passwordauthentication yes`), por decisión explícita.
- `PermitRootLogin prohibit-password`: el root no puede entrar con contraseña.
- fail2ban activo con la jail `sshd`, que bloquea IPs tras intentos fallidos.

**Verificación.** Se comprobó la entrada con ambos métodos. El journal registra `Accepted publickey` (ED25519) y `Accepted password` para el mismo usuario.

**Justificación.** Mantener la contraseña es un riesgo residual aceptado. Se mitiga con fail2ban, con la política del firewall y con la clave pública, que permite entrar sin contraseña en el uso habitual. Desactivar la contraseña queda para cuando la clave lleve tiempo funcionando sin incidencias.

**Pendiente.**
- Aplicar `X11Forwarding no`, `MaxAuthTries 3` y `AllowUsers uo300233` en `/etc/ssh/sshd_config.d/01-servicedesk.conf`. Se ha decidido no aplicarlo en esta fase.
- Aclarar con el profesor el significado de «SSH restringido a los mecanismos proporcionados por la infraestructura».

## 8. Servicios innecesarios deshabilitados

**Criterio.** Se deshabilita un servicio solo si su función no es necesaria en un servidor de esta práctica y su desactivación no afecta a la red, al almacenamiento ni a la administración.

**Comprobaciones previas.**
- `lsblk`: el disco raíz `xvda` es un disco virtual sin transporte iSCSI, con LVM sobre él.
- `iscsiadm -m session`: no hay sesiones iSCSI activas.
- `multipath -ll`: no hay dispositivos multiruta.
- `snap list`: LXD no está instalado.

**Servicios deshabilitados.**

| Servicio | Motivo | Estado tras deshabilitar |
|---|---|---|
| ModemManager | No hay módem en una VM. | inactive |
| multipathd | No hay dispositivos multiruta. | inactive |
| iscsid.socket | No hay sesiones iSCSI. | inactive |
| thermald | No hay sensores térmicos gestionables. | inactive |
| gpu-manager | No hay GPU. | inactive |
| open-iscsi.service | Inicia iscsid en el arranque. | Pendiente de verificar |
| motd-news.timer | Descarga noticias por red. | Pendiente de verificar |
| lxd-installer.socket | LXD no está instalado. | Pendiente de verificar |

**Servicios mantenidos y motivo.**
- `ssh`, `nginx`, `mariadb`, `servicedesk-api`, `fail2ban`, `ufw`: servicios de la práctica.
- `unattended-upgrades`: aplica parches de seguridad.
- `rsyslog`: registro de logs (Fase 9).
- `sysstat`: métricas del sistema para la Parte 2.
- `open-vm-tools` y `xe-linux-distribution`: integración con el hipervisor.
- `getty@tty1`, `getty@tty6` y `serial-getty@hvc0`: consolas de acceso local y del hipervisor.

**Verificación.** Tras deshabilitar, `ssh`, `nginx`, `mariadb`, `servicedesk-api`, `fail2ban` y `ufw` siguen activos, y la API responde `200` por HTTPS.

## 9. HTTPS

**Implementación.**
- Certificado autofirmado (`CN=servicedesk`), válido del 17/11/2026 al 17/11/2027, almacenado en `/etc/nginx/ssl/servicedesk.crt` y `/etc/ssl/private/servicedesk.key`.
- TLS 1.2 y TLS 1.3 únicamente. Las versiones anteriores están deshabilitadas.
- Redirección de HTTP a HTTPS con `308 Permanent Redirect`. Es permanente y conserva el método HTTP.
- La API es accesible en `https://156.35.165.4/api/...`.

**Justificación.** El cifrado TLS protege la confidencialidad e integridad de las credenciales y los datos en tránsito. El certificado autofirmado cifra igual que uno emitido por una CA, pero **no valida la identidad del servidor**: el navegador mostrará un aviso y el cliente debe confiar en el certificado de forma explícita. Para producción se usaría un certificado de una CA reconocida.

**Verificación.** `nginx -t` (sintaxis correcta), `curl -I http://...` (redirección 308), `curl -kI https://...` (200) y `openssl s_client` (certificado y fechas).

**Pendiente o mejora opcional.**
- `server_tokens off;`, para no mostrar la versión de Nginx en la cabecera `Server`.
- HSTS (`Strict-Transport-Security`). Con un certificado autofirmado aporta poco, por lo que queda documentado como mejora.
- Comprobar permisos de la clave privada (`600`, `root`).

## 10. Resumen de medidas

| Medida | Estado |
|---|---|
| Firewall | Cumple |
| Usuario sin privilegios | Cumple. Pendiente: `ProtectSystem=strict` |
| Usuario de BD | Cumple |
| BD no accesible desde Internet | Cumple en local. Pendiente: prueba externa |
| SSH con clave pública | Cumple. Contraseña mantenida como riesgo residual |
| SSH endurecido (X11, MaxAuthTries, AllowUsers) | Pendiente, no aplicado |
| Servicios innecesarios | Cumple parcialmente. Pendiente de verificar tres unidades |
| HTTPS | Cumple |

---

## Anexo: salidas de referencia

Se incluyen las salidas de la verificación del firewall, de la auditoría de usuarios de la BD y de la configuración HTTPS, según los comandos ejecutados en la VM.