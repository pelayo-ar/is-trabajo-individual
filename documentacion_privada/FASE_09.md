# USO_FASE_09: Logs y diagnóstico

> **Documento privado.** No forma parte de los entregables académicos.
> La memoria de la fase está en `memoria/fase09/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 9, Logs.
- **Numeración global:** 09.
- **Requisitos que cubre:** identificar y documentar los registros de Nginx, la API, la base de datos y systemd; responder con logs a cinco preguntas; incluir ejemplos de logs en la memoria.

## 2. Objetivo y resultado

Documentar dónde registra cada componente, cómo consultarlo y demostrar que los logs responden a las preguntas del enunciado.

**Resultado:** cumplido, con una incidencia menor pendiente de análisis (aviso de SIGTERM al parar la API).

## 3. Dependencias

- Fase 3 (API), Fase 6 (Nginx), Fase 7 (HTTPS) y Fase 8 (systemd) completadas.
- Fase 5 corregida durante esta fase: rutas de los estáticos en `index.html`.

## 4. Requisitos de software y permisos

- Nginx, Gunicorn gestionado por systemd, MariaDB 11.8.6.
- Consultas con `sudo` para leer `/var/log/nginx/` y `journalctl`.
- Usuario de administración `uo300233`.

## 5. Archivos implicados

| Ruta | Función | Modificado en esta fase |
|---|---|---|
| `/etc/nginx/sites-available/servicedesk` | Configuración de Nginx. Formato de log por defecto. | No. |
| `/etc/systemd/system/servicedesk-api.service` | Unidad de la API. Salida capturada por journald. | No. |
| `servicedesk/api/servicedesk_api/interfaz/static/index.html` | Página de la interfaz. | Sí: rutas de estáticos a `/recursos/`. |
| `/opt/servicedesk/api/` | Copia de producción que ejecuta la unidad. | Sí: sincronizada desde el repositorio. |

## 6. Variables de entorno

No se usan en esta fase.

## 7. Preparación

```bash
# Directorio: ~
sudo ls -l /var/log/nginx/
systemctl status servicedesk-api --no-pager | head -n 3
```

## 8. Instalación

No aplica: todos los registros los generan los servicios ya instalados.

## 9. Comandos

### 9.1 Corrección de los recursos de la interfaz

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
sed -i 's|href="estilo.css"|href="/recursos/estilo.css"|; s|src="app.js"|src="/recursos/app.js"|' servicedesk_api/interfaz/static/index.html
grep -n -E 'href=|src=' servicedesk_api/interfaz/static/index.html

sudo rsync -a --exclude venv --exclude __pycache__ ./ /opt/servicedesk/api/
sudo systemctl restart servicedesk-api
```

### 9.2 Consulta de logs

Comandos completos en la sección 12 de la memoria (`memoria/fase09/fase09_logs.md`).

### 9.3 Generar peticiones de prueba

```bash
# Directorio: equipo local
curl -i http://156.35.165.4/              # 308 esperado
curl -sk https://156.35.165.4/ -o /dev/null -w "%{http_code}\n"
curl -sk https://156.35.165.4/api/incidents/9999 -o /dev/null -w "%{http_code}\n"   # 404 esperado
```

## 10. Puesta en marcha

1. Corregir `index.html` en el repositorio (9.1).
2. Sincronizar a `/opt/servicedesk/api` y reiniciar la API.
3. Generar peticiones de prueba (9.3).
4. Consultar los logs (memoria, sección 12) y guardar las salidas en `evidencias/fase09/`.

## 11. Parada, reinicio y comprobación

```bash
# Directorio: cualquiera
systemctl is-active servicedesk-api   # active
systemctl is-active nginx             # active
systemctl is-active mariadb           # active
```

## 12. Pruebas y resultados

| Prueba | Resultado |
|---|---|
| `access.log` registra peticiones de la interfaz | Cumplida |
| Redirección HTTP → HTTPS registrada con 308 | Cumplida |
| 404 de recursos detectados con `awk` | Cumplida (y corregidos) |
| `error.log` sin entradas | Cumplida |
| Arranques y paradas visibles en journald | Cumplida |
| `NRestarts=0` (sin reinicios automáticos) | Cumplida |
| Aviso SIGTERM al parar la API | Pendiente de análisis |

## 13. Evidencias

Guardar en `evidencias/fase09/`, con la fecha de captura:

- Salida de `access.log` antes y después de la corrección (200 en `/recursos/...`).
- Salida de `journalctl -u servicedesk-api` con arranque y parada.
- Salida de `journalctl -u mariadb` con la conexión abortada.
- Salida de `systemctl show servicedesk-api -p NRestarts,ActiveEnterTimestamp`.

## 14. Errores habituales

| Síntoma | Causa | Solución |
|---|---|---|
| 404 en `/estilo.css` o `/app.js` | Rutas relativas en `index.html`. | Usar `/recursos/...` (9.1). |
| Cambios no visibles tras editar | La unidad ejecuta `/opt`, no el repositorio. | Ejecutar `rsync` y reiniciar. |
| `Permission denied` al leer logs | Falta `sudo`. | Usar `sudo`. |

## 15. Limpieza

No hay nada que revertir. Los logs rotan según la configuración de logrotate y journald.

## 16. Riesgos

- Los logs de Nginx contienen IPs de clientes. Revisarlos antes de incluir capturas en la entrega.
- Los mensajes de MariaDB muestran el usuario `servicedesk_app`, sin contraseña.

## 17. Limitaciones y pendientes

- Análisis pendiente del aviso `Worker was sent SIGTERM!` al parar la API.
- El log de acceso no distingue HTTP y HTTPS; se deduce del código 308.
- Gunicorn no registra peticiones; el registro es responsabilidad de Nginx.
- La memoria de la Fase 5 debe reflejar la corrección de rutas.