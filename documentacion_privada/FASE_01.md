# USO_FASE_01 — Preparación de la máquina

> **Documento privado.** No forma parte de los entregables académicos.

## 1. Identificación

- **Parte del enunciado:** Parte 1 — Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 1 — Preparación de la máquina.
- **Numeración global del proyecto:** 01.
- **Requisitos del enunciado que cubre:**
  - Actualizar el sistema.
  - Configurar correctamente el hostname.
  - Crear los usuarios necesarios.
  - Configurar el acceso SSH.
  - Comprobar la conectividad de red.
  - Identificar los puertos necesarios.
  - Configurar un firewall.
  - Justificar qué puertos quedan abiertos y para qué se usa cada uno.

## 2. Objetivo y resultado esperado

Dejar la VM lista para alojar los servicios de ServiceDesk: sistema actualizado, hostname definido, usuario de servicio creado, SSH operativo, firewall activo con solo los puertos necesarios y puertos internos sin exponer.

**Resultado obtenido:** cumplido salvo los puntos marcados como pendientes en la sección 14.

## 3. Dependencias y estado previo

- Ninguna. Es la primera fase del proyecto.
- Estado inicial de la VM (diagnóstico del 22/10/2026):
  - Hostname: `IS-mv-uo300233`.
  - ufw instalado pero **inactivo**.
  - fail2ban habilitado, pero el servicio global figuraba como `inactive` en el momento del diagnóstico.
  - SSH con `passwordauthentication yes`, por configuración de cloud-init.
  - Reinicio pendiente tras la actualización del kernel.

## 4. Requisitos de software, permisos y recursos

- **Sistema operativo:** Ubuntu 26.04.1 LTS (Resolute Raccoon), codename `resolute`.
- **Kernel:** 7.0.0-15-generic.
- **Arquitectura:** x86-64.
- **Virtualización:** Xen HVM domU.
- **Recursos:**
  - CPU: 2 núcleos.
  - RAM: 1,6 GiB. Con solo 162 MiB libres y 205 MiB de swap usada en el diagnóstico, es el recurso más limitado.
  - Swap: 1,2 GiB.
  - Disco: `/` de 18 GB, con 6,9 GB usados y 11 GB libres.
- **Usuario de administración:** `uo300233`, miembro del grupo `sudo`.
- **Paquetes utilizados:** `apt`, `ufw`, `openssh-server` (ya instalado), `cloud-init` (ya instalado), `fail2ban` (ya instalado, sin configurar en esta fase).

## 5. Archivos y configuraciones implicados

| Ruta | Función | Modificado en esta fase |
|---|---|---|
| `/etc/hostname` | Nombre estático del equipo (gestionado por `hostnamectl`). | Sí, mediante `hostnamectl set-hostname servicedesk`. |
| `/etc/hosts` | Resolución local de nombres. La línea `127.0.1.1` apuntaba al hostname antiguo. | Sí, la línea `127.0.1.1` se sustituyó por `127.0.1.1 servicedesk`. |
| `/etc/cloud/cloud.cfg.d/99-hostname.cfg` | Evita que cloud-init restaure el hostname al reiniciar (`preserve_hostname: true`). | Pendiente de confirmar. |
| `/etc/cloud/cloud.cfg.d/50-cloud-init.conf` | Fichero de cloud-init con `PasswordAuthentication yes`. | No. |
| `/etc/ssh/sshd_config` y `sshd_config.d/` | Configuración de SSH. | No. |
| `/etc/passwd`, `/etc/group` | Cuentas de usuario, gestionadas con `adduser`. | Sí, se creó el usuario `servicedesk`. |
| Reglas de ufw (`/etc/ufw/`) | Firewall del sistema. | Sí, se añadió la regla `22/tcp`, la política por defecto y la activación. |

## 6. Variables de entorno y configuración

No aplica en esta fase. No se han creado variables de entorno ni ficheros con secretos.

## 7. Preparación del entorno

1. Conectarse por SSH con el usuario administrador:
```bash
   ssh uo300233@156.35.165.4
```
   Autenticación por contraseña, como se ha decidido. Ver sección 13.
2. Mantener siempre una sesión SSH abierta de reserva antes de tocar el firewall o SSH.

## 8. Instalación de dependencias

No se instaló software nuevo. Se actualizaron los paquetes existentes:

```bash
sudo apt update
sudo apt upgrade -y
sudo apt autoremove -y
```

**Estado:** `apt upgrade -y` ejecutado el 22/10/2026 (hora pendiente de confirmar con el log). El `apt update` previo y el `autoremove` no están confirmados.

## 9. Comandos ejecutados

Ejecutados en este orden, en la VM. Cada comando tiene el directorio de ejecución `~` (home de `uo300233`).

### 9.1 Diagnóstico inicial (solo lectura)

```bash
cat /etc/os-release
uname -a
hostnamectl
id
ip -br addr
ip route
df -h
free -h
nproc
sudo ss -tlnp
systemctl list-unit-files --state=enabled --no-pager
which ufw firewall-cmd iptables nft
sudo sshd -T | grep -E '^(port|permitrootlogin|passwordauthentication|pubkeyauthentication|allowusers)'
ping -c 3 1.1.1.1
sudo ufw status verbose
sudo fail2ban-client status sshd
ls /etc/ssh/sshd_config.d/ && sudo cat /etc/ssh/sshd_config.d/*.conf
cat /var/run/reboot-required 2>/dev/null || echo "No hace falta reiniciar"
```

### 9.2 Actualización

```bash
sudo apt upgrade -y
```

Registrado en `/var/log/apt/history.log` con `Commandline: apt upgrade -y`.

Después se reinició la VM porque el kernel lo requería.

### 9.3 Hostname

```bash
sudo hostnamectl set-hostname servicedesk
sudo sed -i 's/^127\.0\.1\.1.*/127.0.1.1 servicedesk/' /etc/hosts
grep 127.0.1.1 /etc/hosts
getent hosts servicedesk
hostnamectl --static
```

Resultados:
- `grep 127.0.1.1 /etc/hosts` → `127.0.1.1 servicedesk`.
- `getent hosts servicedesk` → `127.0.1.1 servicedesk` y `127.0.0.1 servicedesk`.
- `hostnamectl --static` → `servicedesk`.

Comando previsto, **no confirmado**:

```bash
echo -e "preserve_hostname: true" | sudo tee /etc/cloud/cloud.cfg.d/99-hostname.cfg
```

### 9.4 Usuario de servicio

```bash
sudo adduser --system --group --no-create-home --shell /usr/sbin/nologin servicedesk
id servicedesk
```

Resultado de `id servicedesk`: `uid=105(servicedesk) gid=107(servicedesk) groups=107(servicedesk)`.

### 9.5 Comprobación de SSH

```bash
sudo sshd -T | grep -E '^(port|permitrootlogin|passwordauthentication)'
```

Resultado:
```
port 22
permitrootlogin prohibit-password
passwordauthentication yes
```

### 9.6 Firewall (ufw)

```bash
sudo ufw allow 22/tcp comment 'SSH'
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo systemd-run --on-active=5m /usr/sbin/ufw disable   # salvaguarda temporal
sudo ufw enable
sudo ufw status verbose
```

El primer intento de `ufw enable` se canceló al responder `n` a la pregunta de confirmación, sin efectos. El segundo se confirmó con `y`. La conexión SSH nueva desde el equipo local funcionó, y el temporizador de desactivación ya no es necesario.

Estado final de ufw:
```
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
22/tcp   ALLOW IN   Anywhere   # SSH
22/tcp (v6)   ALLOW IN   Anywhere (v6)   # SSH
```

### 9.7 Comprobación de temporizadores

```bash
systemctl list-timers --all | grep -i run-
```

Sin salida, por lo que no quedan temporizadores pendientes.

## 10. Procedimiento de puesta en marcha

Esta fase se ejecuta una sola vez, pero para reproducirla en otra VM el orden es:

1. Actualizar el sistema (`apt update`, `apt upgrade`) y reiniciar si lo pide el kernel.
2. Establecer el hostname (`hostnamectl`), ajustar `/etc/hosts` y `preserve_hostname`.
3. Crear el usuario de servicio.
4. Verificar la configuración SSH efectiva.
5. Añadir la regla SSH a ufw **antes** de activarlo.
6. Activar ufw y verificar desde una segunda sesión SSH.

## 11. Procedimiento de parada, reinicio y comprobación

Tras reiniciar la VM, comprobar:

```bash
hostnamectl --static                 # servicedesk
id servicedesk                       # usuario existente
sudo ufw status verbose              # active, con 22/tcp
sudo sshd -T | grep -E '^port'       # 22
systemctl is-enabled ufw             # enabled
```

Para reiniciar: `sudo reboot`. Antes, mantener una sesión SSH de reserva.

## 12. Pruebas y resultados esperados

| Prueba | Resultado esperado | Resultado obtenido |
|---|---|---|
| Hostname estático | `servicedesk` | ✔ Verificado |
| `127.0.1.1` en `/etc/hosts` | `127.0.1.1 servicedesk` | ✔ Verificado |
| Usuario `servicedesk` | UID < 1000, sin shell interactiva | ✔ UID 105, gid 107 |
| Configuración SSH efectiva | `port 22`, `prohibit-password`, `passwordauthentication yes` | ✔ Verificado |
| Conectividad a Internet | Respuesta de 1.1.1.1 | ✔ 0 % de pérdidas, RTT ~26 ms |
| Firewall activo | Deny incoming, 22/tcp permitido | ✔ Verificado |
| Acceso SSH tras activar ufw | Nueva conexión funcional | ✔ Confirmado por el administrador |
| Actualización del sistema | Entrada en `apt history.log` | ✔ Registrada el 22/10/2026 |
| Preservación del hostname tras reinicio | `servicedesk` tras reiniciar | Pendiente de confirmar tras el reinicio |

## 13. Decisiones tomadas

| Decisión | Motivo |
|---|---|
| Ubuntu 26.04.1 LTS | Sistema instalado en la VM proporcionada. |
| Hostname `servicedesk` | Nombre del servicio, alineado con el enunciado. |
| Usuario de servicio `servicedesk` | Principio de mínimo privilegio: la API no se ejecuta con el usuario administrador. |
| Acceso SSH con contraseña (`passwordauthentication yes`) | Decisión del administrador por comodidad. Se acepta como **riesgo residual**, mitigado con contraseña fuerte, fail2ban (pendiente de activar) y firewall. Puede requerir revisión si el profesor exige solo claves. |
| `PermitRootLogin prohibit-password` | Valor por defecto de Ubuntu; impide el acceso de root por contraseña. |
| ufw con `deny incoming` y solo 22/tcp | Principio de exposición mínima. 80 y 443 se abrirán en la Fase 6 y 7, cuando Nginx exista. |
| MariaDB en lugar de PostgreSQL | El enunciado admite un SGBD equivalente. Se reutiliza el código de P2.2 con MariaDB. Debe justificarse en la memoria como decisión de reutilización. |
| Puertos internos (5000 para la API, 3306 para MariaDB) sin abrir en ufw | Solo deben ser accesibles desde la propia máquina (`127.0.0.1`). |

## 14. Puertos identificados

| Puerto | Protocolo | Servicio | Exposición | Estado |
|---|---|---|---|---|
| 22 | TCP | SSH | Internet | Abierto en ufw |
| 80 | TCP | Nginx (redirección a HTTPS) | Internet | Cerrado, se abre en la Fase 6 |
| 443 | TCP | Nginx (HTTPS) | Internet | Cerrado, se abre en la Fase 7 |
| 5000 | TCP | API Flask/Gunicorn | Solo `127.0.0.1` | Cerrado, no expuesto |
| 3306 | TCP | MariaDB | Solo `127.0.0.1` | Cerrado, no expuesto |
| 53 | TCP/UDP | systemd-resolved | Solo `127.0.0.53` y `127.0.0.54` | No expuesto |
| — | — | Procesos `code-…` y `MainThread` | Solo `127.0.0.1` | Ajenos al servicio, no expuestos |

## 15. Errores encontrados y soluciones

| Problema | Causa | Solución |
|---|---|---|
| Hostname antiguo en `/etc/hosts` | `127.0.1.1` no se actualizó al cambiar el hostname. | `sed` sobre la línea `127.0.1.1`. |
| `ufw enable` pedía confirmación | ufw avisa de posibles cortes en conexiones SSH existentes. | Regla SSH añadida antes de activar, y sesión de reserva abierta. |
| Riesgo de quedarse sin acceso SSH | Activar ufw sin regla SSH. | Regla `22/tcp` antes del `enable`, temporizador de desactivación de respaldo y comprobación desde una segunda sesión. |

## 16. Logs y comandos de diagnóstico

```bash
sudo grep -A4 "Commandline: apt upgrade" /var/log/apt/history.log
sudo ufw status verbose
sudo journalctl -b -1 -u ssh --no-pager | tail -n 20   # solo si hay reinicio previo
sudo journalctl -u fail2ban --no-pager | tail -n 20
systemctl status ssh --no-pager
```

## 17. Errores habituales

- **Bloqueo de SSH tras activar ufw:** si no está la regla `22/tcp`, no se puede volver a entrar sin consola del hipervisor. Consultar con el profesor si existe consola web.
- **`sudo` avisa de resolución de nombre:** revisar que `127.0.1.1` en `/etc/hosts` coincide con el hostname.
- **El hostname vuelve al antiguo tras reiniciar:** revisar `/etc/cloud/cloud.cfg.d/99-hostname.cfg`.

## 18. Limpieza o reversión

- **Revertir el firewall:** `sudo ufw disable` (no recomendado en producción).
- **Revertir el hostname:** `sudo hostnamectl set-hostname IS-mv-uo300233` y restaurar la línea de `/etc/hosts`.
- **Eliminar el usuario de servicio:** `sudo deluser servicedesk`.

Ninguna de estas operaciones es destructiva para datos, pero revertir ufw o SSH puede dejar la VM expuesta.

## 19. Riesgos y advertencias

- **Autenticación por contraseña en un servidor expuesto a Internet.** Riesgo residual aceptado. Mitigaciones: contraseña fuerte, fail2ban (pendiente de activar en la fase de seguridad), firewall activo.
- **Fail2ban inactivo en el momento del diagnóstico.** Pendiente de activar y configurar.
- **Firewall activo.** Cualquier cambio en las reglas de ufw debe hacerse con una sesión SSH de reserva abierta.
- **Puerto 22 expuesto.** Es el único puerto abierto de entrada.

## 20. Evidencias para la memoria técnica

Guardar en `~/fase01_evidencias.txt` (o en la carpeta de capturas del repositorio):

- Salida de `cat /etc/os-release` y `hostnamectl`.
- Salida de `ip -br addr`, `ip route` y `ping -c 3 1.1.1.1`.
- Salida de `sudo ss -tlnp` (antes del firewall).
- Salida de `sudo sshd -T | grep ...`.
- Salida de `sudo grep -A4 "Commandline: apt upgrade" /var/log/apt/history.log`.
- Salida de `id servicedesk`.
- Salida de `sudo ufw status verbose` (estado final).
- Captura o salida del reinicio y del estado tras el arranque.

## 21. Limitaciones conocidas y tareas pendientes

- [ ] Confirmar la hora del `apt upgrade` con `Start-Date` del log (esperado: 9:30).
- [ ] Confirmar la existencia de `/etc/cloud/cloud.cfg.d/99-hostname.cfg`.
- [ ] Revisar `/etc/hosts` completo y explicar la línea `127.0.0.1 servicedesk`.
- [ ] Confirmar `apt update` previo y resultado de `autoremove`.
- [ ] Anotar la hora del reinicio y verificar que el hostname persiste.
- [ ] Activar y configurar fail2ban (Fase de seguridad).
- [ ] Consultar con el profesor si el requisito «SSH restringido a los mecanismos proporcionados por la infraestructura» exige solo claves.
- [ ] Consultar si existe consola web de la VM para recuperación.
- [ ] Mover este documento al repositorio y excluir `documentacion_privada/` del paquete de entrega.