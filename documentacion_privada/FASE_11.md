# USO_FASE_11: Pruebas

> **Documento privado.** No forma parte de los entregables académicos.
> La sección de memoria está en `memoria/fase11/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 11, Pruebas.
- **Numeración global del proyecto:** 11.
- **Requisitos del enunciado que cubre:**
  - Pruebas funcionales: crear, consultar, modificar y eliminar una incidencia, y añadir un comentario.
  - Pruebas de integración: Web → API → base de datos.
  - Pruebas de recuperación: reinicio de la API y reinicio de la VM con arranque automático de los servicios.
  - Pruebas de seguridad: el servicio de base de datos no es accesible desde el exterior.

## 2. Objetivo y resultado esperado

Demostrar con evidencias que la arquitectura de la Parte 1 funciona de extremo a extremo, se recupera tras fallos controlados y no expone sus servicios internos.

**Resultado obtenido:** cumplido, con una incidencia abierta (sección 14): el 502 de Nginx durante el reinicio de la VM.

## 3. Dependencias y estado previo

- **Fase 3:** API REST operativa.
- **Fase 5:** interfaz web servida por la API.
- **Fase 6:** Nginx como proxy inverso.
- **Fase 7:** HTTPS con certificado autofirmado.
- **Fase 8:** servicio `servicedesk-api` gestionado con systemd y arranque automático.
- **Fase 10:** seguridad completada (ufw con 22, 80 y 443; servicios internos en `127.0.0.1`).
- Antes de las pruebas deben estar activos `servicedesk-api`, `nginx` y `mariadb`:

```bash
# Directorio: cualquiera
systemctl is-active servicedesk-api nginx mariadb
```

## 4. Requisitos de software, permisos y recursos

- **Herramientas en la VM:** `curl`, `systemctl`, `journalctl`, `ss`, `ufw`, `mariadb` (cliente).
- **Herramientas en el equipo local:** `curl.exe` (incluido en Windows 10 y 11) y `Test-NetConnection` de PowerShell.
- **Permisos:** `sudo` para la comprobación en MariaDB y para los reinicios.

## 5. Archivos implicados

| Ruta (desde `~/is-trabajo-individual`) | Función | Modificado en esta fase |
|---|---|---|
| `servicedesk/pruebas/pruebas_fase11.sh` | Pruebas funcionales, de integración y de borrado (12 casos). | Creado. |
| `evidencias/fase11_20261120_084105/` | Salidas del script y `resumen.txt`. | Generado por el script. |
| `servicedesk/servicedesk.sh` | Lanzamiento del servicio. | No. |
| `/etc/systemd/system/servicedesk-api.service` | Unidad de la API. | No. |

## 6. Variables de entorno y configuración

No se usan variables nuevas. El script usa `https://127.0.0.1` y `curl -k` porque el certificado es autofirmado.

## 7. Preparación del entorno

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/pruebas
chmod +x pruebas_fase11.sh
```

## 8. Instalación de dependencias

No aplica. Todas las herramientas ya están instaladas.

## 9. Comandos de ejecución

### 9.1 Pruebas funcionales, de integración y de borrado

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/pruebas
./pruebas_fase11.sh
```

Pide la contraseña de `sudo` una vez, para la comprobación en MariaDB. Resultado esperado: 12 pruebas en `OK`, `Fallos: 0` y código de salida `0`.

### 9.2 Reinicio de la API

```bash
# Directorio: cualquiera
date '+%H:%M:%S.%N'
sudo systemctl restart servicedesk-api
until curl -sk -o /dev/null -w "%{http_code}" https://127.0.0.1/api/incidents | grep -q 200; do sleep 0.5; done
date '+%H:%M:%S.%N'
systemctl status servicedesk-api --no-pager | head -n 5
```

El tiempo de recuperación es la diferencia entre la primera y la última hora impresas.

### 9.3 Reinicio de la VM

Desde el equipo local, en PowerShell, dejamos el sondeo en marcha antes de reiniciar:

```powershell
# Directorio: equipo local (PowerShell)
while ($true) {
    $codigo = & curl.exe -sk -o NUL -w "%{http_code}" --max-time 3 https://156.35.165.4/api/incidents
    "{0} {1}" -f (Get-Date -Format "HH:mm:ss"), $codigo
    Start-Sleep -Seconds 5
}
```

En la VM:

```bash
# Directorio: cualquiera
date '+%H:%M:%S'
sudo reboot
```

Tras reconectar por SSH:

```bash
# Directorio: cualquiera
uptime -s
journalctl -b -1 --no-pager | tail -n 3
systemctl is-active servicedesk-api nginx mariadb
systemctl is-enabled servicedesk-api nginx mariadb
```

### 9.4 Seguridad: acceso externo

Desde el equipo local, en PowerShell:

```powershell
# Directorio: equipo local (PowerShell)
Test-NetConnection -ComputerName 156.35.165.4 -Port 3306
Test-NetConnection -ComputerName 156.35.165.4 -Port 5000
```

En la VM:

```bash
# Directorio: cualquiera
sudo ufw status verbose
sudo ss -tlnp | grep -E ':(80|443|5000|3306)\s'
```

## 10. Procedimiento de puesta en marcha

Esta fase no pone en marcha servicios. El orden de ejecución de las pruebas es: 9.1, después 9.2, después 9.3 y por último 9.4. Las pruebas de reinicio cortan el servicio durante unos segundos, así que conviene ejecutar 9.1 justo antes para tener evidencias del estado previo.

## 11. Parada, reinicio y comprobación

Tras las pruebas de reinicio, la comprobación es la misma de la sección 9.3 (`systemctl is-active` y `is-enabled`). No hay pasos de parada específicos.

## 12. Pruebas y resultados

### 12.1 Funcionales, integración y borrado (script)

| Nº | Prueba | Esperado | Obtenido |
|---|---|---|---|
| 01 | Crear incidencia | 201 | 201 |
| 02 | Consultar incidencia | 200 | 200 |
| 03 | Modificar estado | 200 | 200 |
| 04 | Añadir comentario | 201 | 201 |
| 05 | Listar comentarios | 200 | 200 |
| 06 | Página web a través de Nginx | 200 | 200 |
| 07 | Recursos estáticos a través de Nginx | 200 | 200 |
| 08 | API a través de Nginx | 200 | 200 |
| 09 | Registro en MariaDB | Presente | Presente |
| 10 | Eliminar incidencia | 204 | 204 |
| 11 | Consultar tras borrar | 404 | 404 |
| 12 | Comentarios tras borrar | 404 | 404 |

Ejecución: `evidencias/fase11_20261120_084105/`, 20/11/2026, 12 pruebas, 0 fallos.

### 12.2 Recuperación

| Prueba | Medición | Resultado |
|---|---|---|
| Reinicio de la API | Inicio 11:47:11.094, primer 200 a las 11:47:12.741 | **1,65 s** |
| Reinicio de la VM | Parada registrada en el journal a las 11:40:33; primer 200 a las 11:41:51 | **78 s** (±5 s por muestreo) |
| Arranque automático tras el reinicio | `active` y `enabled` en `servicedesk-api`, `nginx` y `mariadb` | Superada |

En el reinicio de la VM, Nginx respondió con 502 a las 11:41:46 mientras la API aún no estaba lista. Ver sección 14.

### 12.3 Seguridad

| Comprobación | Resultado |
|---|---|
| `Test-NetConnection` a 156.35.165.4:3306 | `TcpTestSucceeded: False` |
| `Test-NetConnection` a 156.35.165.4:5000 | `TcpTestSucceeded: False` |
| `ufw status verbose` | Solo 22, 80 y 443 permitidos. |
| `ss -tlnp` | 3306 y 5000 solo en `127.0.0.1`. 80 y 443 en `0.0.0.0` y `[::]`. |

Los dos puertos responden al ping (23 y 24 ms), pero no aceptan conexiones TCP desde el exterior.

## 13. Logs y diagnóstico

```bash
# Directorio: cualquiera
sudo journalctl -u servicedesk-api --no-pager | tail -n 30
sudo tail -n 30 /var/log/nginx/error.log
sudo journalctl -b -1 --no-pager | tail -n 3
```

El registro del arranque anterior termina con la parada del journal (`systemd-shutdown`), que marca el inicio del reinicio.

## 14. Incidencias

| Incidencia | Causa | Estado |
|---|---|---|
| 502 de Nginx durante el reinicio de la VM (11:41:46) | Nginx arranca antes que Gunicorn y reenvía peticiones a un upstream que todavía no escucha. | **Abierta.** Pendiente de corregir con `After=` / `Wants=` en la unidad de Nginx, o con `Restart=on-failure` en la unidad de la API. Tras corregirlo, repetir 9.3. |
| Ruido de udev al apagar (`Failed to remove file descriptor`) | Mensaje habitual durante el apagado. | No afecta al servicio. |

## 15. Errores habituales

| Síntoma | Causa | Solución |
|---|---|---|
| `Abortamos: no se ha podido crear la incidencia` | API caída o BD no disponible. | Revisar `systemctl status servicedesk-api` y `mariadb`. |
| Prueba 09 en fallo | Sin `sudo` o título no encontrado. | Ejecutar con sudo disponible. Revisar `09_bd_registro.txt`. |
| Error de sintaxis al ejecutar el bucle en PowerShell | Se ha pegado el bucle de Bash. | Usar la versión de PowerShell de la sección 9.3. |
| `nc` no reconocido en Windows | `nc` no viene con Windows. | Usar `Test-NetConnection`. |

## 16. Limpieza o reversión

- Las evidencias antiguas pueden eliminarse con `rm -r` sobre su carpeta, sin afectar al servicio.
- El script deja la base de datos como estaba: borra la incidencia que crea.

## 17. Riesgos y advertencias

- **Los reinicios cortan el servicio** entre 1,6 s (API) y 78 s (VM). Avisar antes si hay usuarios.
- **Las pruebas escriben datos** en `servicedesk`. El script los borra al final, pero si falla a mitad puede quedar una incidencia `Prueba fase 11`.
- **`curl -k`** desactiva la verificación del certificado. Es aceptable porque el certificado es autofirmado y las pruebas son locales.

## 18. Evidencias para la memoria técnica

- Salida del script y `resumen.txt` (carpeta `evidencias/fase11_20261120_084105/`).
- Salida del reinicio de la API con las horas.
- Salida del bucle de PowerShell durante el reinicio de la VM. **Pendiente de guardar en un fichero;** se copió de la consola.
- Salida de `uptime -s` y de `journalctl -b -1`.
- Salida de `Test-NetConnection` (3306 y 5000) y de `ufw` y `ss`.

## 19. Limitaciones conocidas y tareas pendientes

- El 502 durante el reinicio de la VM está abierto (sección 14).
- La medición de la VM tiene un margen de ±5 s por el muestreo.
- Las pruebas de carga no forman parte de esta fase (Parte 2).
