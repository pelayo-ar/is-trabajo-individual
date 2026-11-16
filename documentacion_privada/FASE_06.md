# USO_FASE_06: Nginx como reverse proxy

> **Documento privado.** No forma parte de los entregables.
> Memoria: `memoria/fase06/fase06_reverse_proxy.md`.

## 1. Identificación
- Parte 1, Fase 6 (Nginx como reverse proxy). Numeración global: 06.

## 2. Dependencias
- Fases 3 y 5 operativas: Gunicorn en `127.0.0.1:5000`.
- Fase 1: ufw activo, sesión SSH de reserva disponible.

## 3. Archivos
| Ruta | Función |
|---|---|
| `servicedesk/nginx/default.conf` | Configuración del proxy (versionada). |
| `/etc/nginx/sites-available/servicedesk` | Copia instalada en el sistema. |
| `/etc/nginx/sites-enabled/servicedesk` | Enlace que activa el sitio. |

## 4. Puesta en marcha
Seguir la sección 3 de este fichero de la memoria (comandos de instalación, copia, `nginx -t`, `reload` y `ufw allow 80/tcp`).

## 5. Parada y reinicio
- Parar: `sudo systemctl stop nginx`. Arrancar: `sudo systemctl start nginx`.
- Tras cambiar la configuración: `sudo nginx -t && sudo systemctl reload nginx`.
- Tras reiniciar la VM: `systemctl is-enabled nginx` debe devolver `enabled`.

## 6. Pruebas
Ver sección 4 de la memoria (`curl`, `nc`, `ss`).

## 7. Diagnóstico
- `sudo tail -n 30 /var/log/nginx/error.log`
- `sudo tail -n 30 /var/log/nginx/access.log`
- `502 Bad Gateway`: Gunicorn parado o no escucha en 5000 (`sudo ss -tlnp | grep 5000`).

## 8. Limpieza o reversión
- `sudo rm /etc/nginx/sites-enabled/servicedesk && sudo systemctl reload nginx`.
- `sudo ufw delete allow 80/tcp` si se quiere cerrar el puerto.

## 9. Riesgos
- Mientras no exista HTTPS (Fase 7), las contraseñas y los datos viajan sin cifrar por el puerto 80.
- `server_name _` acepta cualquier nombre de host; aceptable en esta fase.