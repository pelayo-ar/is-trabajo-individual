# USO_FASE_10: Seguridad

> **Documento privado.** No forma parte de los entregables académicos.
> La memoria de esta fase está en `memoria/fase10/fase10_seguridad.md`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 10, Seguridad.
- **Numeración global del proyecto:** 10.
- **Requisitos del enunciado que cubre:** firewall; aplicación con usuario sin privilegios; usuario específico de la BD; BD no accesible desde Internet; SSH restringido; servicios innecesarios deshabilitados; HTTPS.

## 2. Objetivo y resultado esperado

Reducir la superficie de ataque de la VM y documentar cada medida con su justificación y evidencia.

**Resultado obtenido:** parcial. Cumplen firewall, usuarios, BD, HTTPS y la mayoría de servicios. Pendientes: prueba externa de puertos, endurecimiento SSH y `ProtectSystem=strict`.

## 3. Dependencias y estado previo

- Fases 1 a 9 completadas (la 8 aporta la unidad systemd con el usuario `servicedesk`).
- Acceso SSH con clave pública y contraseña, verificado.
- Sesión de reserva abierta antes de tocar ufw o SSH.

## 4. Requisitos de software y permisos

- `ufw`, `openssh-server`, `fail2ban`, `nginx`, `mariadb-server`, `openssl`. Todos ya instalados.
- Comandos con `sudo` en la VM. Comandos de prueba externa desde el equipo local.

## 5. Archivos implicados

| Ruta | Función | Modificado en esta fase |
|---|---|---|
| `/etc/ufw/` (reglas de ufw) | Firewall. | No (solo se verificó). |
| `/etc/ssh/sshd_config.d/50-cloud-init.conf` | `PasswordAuthentication yes`. | No. |
| `/etc/ssh/sshd_config.d/01-servicedesk.conf` | Endurecimiento SSH. | **No creado** (pendiente). |
| `/etc/systemd/system/servicedesk-api.service` | Usuario, endurecimiento y entorno de la API. | No. Pendiente `ProtectSystem=strict`. |
| `/etc/servicedesk/servicedesk.env` | `SERVICEDESK_DB_URI`. | No. Pendiente verificar permisos. |
| `/etc/mysql/mariadb.conf.d/50-server.cnf` | `bind-address = 127.0.0.1`. | No (se verificó). |
| `/etc/nginx/nginx.conf` y sitio por defecto | TLS y redirección. | No (se verificó). |
| `/etc/nginx/ssl/servicedesk.crt`, `/etc/ssl/private/servicedesk.key` | Certificado y clave. | No. |
| `~/.ssh/servicedesk_ed25519{,.pub}` (equipo local) | Par de claves. | Creado en el equipo local. |
| `~/.ssh/authorized_keys` (VM) | Clave pública autorizada. | Sí. |

## 6. Variables y configuración sensible

- `SERVICEDESK_DB_URI` contiene la contraseña de `servicedesk_app`. Solo vive en `/etc/servicedesk/servicedesk.env`.
- La passphrase de la clave SSH privada no se registra en ningún fichero.
- La IP del equipo cliente no se incluye en la memoria.

## 7. Preparación

```bash
# Directorio: equipo local
ssh-keygen -t ed25519 -C "uo300233@servicedesk" -f ~/.ssh/servicedesk_ed25519
ssh-copy-id -i ~/.ssh/servicedesk_ed25519.pub uo300233@156.35.165.4
```

Si `ssh-copy-id` no está disponible, la clave se pega manualmente en `~/.ssh/authorized_keys` de la VM con permisos `700` para `~/.ssh` y `600` para el fichero.

## 8. Puesta en marcha (resumen de los pasos aplicados)

1. Verificar firewall (`ufw status verbose`).
2. Verificar usuario de servicio y unidad systemd.
3. Verificar usuarios y permisos de MariaDB.
4. Verificar escucha local (`ss`) y `bind-address`.
5. Crear el par de claves y registrar la clave pública.
6. Probar acceso con clave y con contraseña.
7. Deshabilitar servicios innecesarios tras comprobar `lsblk`, `iscsiadm` y `multipath`.
8. Verificar HTTPS, redirección y certificado.

## 9. Parada, reinicio y comprobación

```bash
# Directorio: VM
sudo ufw status verbose
sudo sshd -T | grep -E '^(pubkeyauthentication|passwordauthentication|permitrootlogin)'
sudo fail2ban-client status sshd
systemctl is-active ssh nginx mariadb servicedesk-api fail2ban ufw
systemctl is-enabled open-iscsi.service motd-news.timer lxd-installer.socket
curl -kI https://127.0.0.1/api/users
```

Tras reiniciar la VM, repetir este bloque. Las unidades deshabilitadas deben seguir en `disabled`.

## 10. Pruebas

| Prueba | Comando | Resultado esperado | Estado |
|---|---|---|---|
| Firewall | `sudo ufw status verbose` | Solo 22, 80, 443 | Hecha |
| Usuario de servicio | `systemctl show servicedesk-api -p User` | `servicedesk` | Hecha |
| Permisos BD | `SHOW GRANTS FOR 'servicedesk_app'@'localhost'` | DML sobre `servicedesk.*` | Hecha |
| Escucha local | `sudo ss -tlnp` | 3306 y 5000 solo en 127.0.0.1 | Hecha |
| BD desde fuera | `nc -zv -w 5 156.35.165.4 3306` | Rechazada | **Pendiente** |
| API desde fuera | `nc -zv -w 5 156.35.165.4 5000` | Rechazada | **Pendiente** |
| Entrada con clave | `ssh -i ~/.ssh/servicedesk_ed25519 ...` | Entra | Hecha |
| Entrada con contraseña | `ssh -o PreferredAuthentications=password ...` | Entra | Hecha |
| Redirección HTTP | `curl -I http://156.35.165.4/` | 308 a HTTPS | Hecha |
| HTTPS | `curl -kI https://156.35.165.4/api/users` | 200 | Hecha |

## 11. Logs y diagnóstico

```bash
# Directorio: VM
sudo journalctl -u ssh --since "1 hour ago" --no-pager | grep -E "Accepted|Failed"
sudo fail2ban-client status sshd
sudo tail -n 50 /var/log/ufw.log
sudo journalctl -u servicedesk-api --no-pager | tail -n 30
```

## 12. Errores habituales

| Síntoma | Causa | Solución |
|---|---|---|
| `Permission denied (publickey)` | Permisos de `~/.ssh` o `authorized_keys` incorrectos. | `chmod 700 ~/.ssh` y `chmod 600 ~/.ssh/authorized_keys`. |
| Bloqueo de SSH tras cambiar sshd | Configuración inválida. | Validar con `sudo sshd -t` antes de recargar. Mantener sesión de reserva. |
| API caída tras `ProtectSystem=strict` | La API necesita escribir en alguna ruta. | Añadir `ReadWritePaths=` con la ruta concreta. |
| Un servicio deshabilitado es necesario | Dependencia no detectada. | `sudo systemctl enable --now <unidad>`. |
| Aviso de certificado en el navegador | Certificado autofirmado. | Esperado. Aceptar la excepción de forma explícita. |

## 13. Limpieza o reversión

- **Revertir un servicio:** `sudo systemctl enable --now <unidad>`.
- **Revertir ufw:** `sudo ufw delete allow <puerto>/tcp`. No ejecutar `ufw disable` sin motivo.
- **Eliminar la clave autorizada:** quitar la línea correspondiente de `~/.ssh/authorized_keys`.
- **Revertir SSH:** eliminar `01-servicedesk.conf` (si se creó) y ejecutar `sudo systemctl reload ssh`.

## 14. Riesgos y advertencias

- **Contraseña SSH activa.** Riesgo residual. Mitigado por fail2ban y la clave pública.
- **Certificado autofirmado.** No valida la identidad del servidor.
- **Cambiar SSH sin sesión de reserva** puede dejar la VM sin acceso remoto.
- **`ProtectSystem=strict`** puede impedir que la API escriba en rutas necesarias.

## 15. Evidencias para la memoria

- Salida de `ufw status verbose`.
- Salida de `ss -tulnp`.
- Salida de `SHOW GRANTS` y del listado de usuarios de MariaDB.
- Líneas `Accepted publickey` y `Accepted password` del journal.
- Salida de `systemctl list-unit-files --state=enabled` antes y después.
- Salida de `nginx -T` (líneas de TLS) y de `openssl s_client`.
- Salidas de `nc` desde el equipo local (pendientes).

## 16. Limitaciones y pendientes

- Prueba externa de puertos (`nc`): pendiente.
- Endurecimiento SSH (`X11Forwarding`, `MaxAuthTries`, `AllowUsers`): no aplicado.
- Desactivación de la contraseña SSH: pendiente de confirmar con el profesor.
- `ProtectSystem=strict`: pendiente.
- Verificación de permisos de `servicedesk.env` y de la clave privada de Nginx: pendiente.
- Verificación final de `open-iscsi`, `motd-news` y `lxd-installer`: pendiente.
- `server_tokens off` y HSTS: mejoras opcionales.