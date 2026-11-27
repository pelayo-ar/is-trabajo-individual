#!/usr/bin/env bash
# Sincronizamos el código versionado del repositorio con los sitios donde lo usa el sistema.
# Debe ejecutarse desde la raíz del repositorio: ~/is-trabajo-individual.
# No copiamos /etc/servicedesk/servicedesk.env: contiene la contraseña de la base de datos y se gestiona aparte.
set -euo pipefail

RAIZ_REPO="servicedesk"

# Comprobamos que estamos en la raíz del repositorio antes de copiar nada.
if [ ! -d "$RAIZ_REPO/api" ]; then
    echo "[SINCRONIZAR] Ejecutar desde la raíz del repositorio" >&2
    exit 1
fi

# 1. Código de la API: copiamos la carpeta completa a /opt/servicedesk/api.
#    --delete elimina en destino lo que ya no existe en el repositorio.
#    --exclude evita copiar las cachés de Python.
echo "[SINCRONIZAR] Código de la API"
sudo rsync -a --delete --chown=root:root --exclude '__pycache__/' \
    "$RAIZ_REPO/api/" /opt/servicedesk/api/

# 2. Unidad de systemd de la API. Usamos install para fijar propietario y permisos.
#    Después recargamos systemd para que lea la unidad nueva.
echo "[SINCRONIZAR] Unidad servicedesk-api.service"
sudo install -m 644 -o root -g root \
    "$RAIZ_REPO/systemd/servicedesk-api.service" /etc/systemd/system/servicedesk-api.service
sudo systemctl daemon-reload

# 3. Unidad de systemd de Node Exporter, si existe en el repositorio.
if [ -f "$RAIZ_REPO/monitorizacion/node_exporter.service" ]; then
    echo "[SINCRONIZAR] Unidad node_exporter.service"
    sudo install -m 644 -o root -g root \
        "$RAIZ_REPO/monitorizacion/node_exporter.service" /etc/systemd/system/node_exporter.service
    sudo systemctl daemon-reload
fi

# 4. Configuración de Nginx activa (HTTPS). Validamos antes de recargar:
#    si la configuración tiene errores, nginx -t falla, el script se detiene y Nginx sigue con la configuración anterior.
echo "[SINCRONIZAR] Configuración de Nginx"
sudo install -m 644 -o root -g root \
    "$RAIZ_REPO/nginx/default_https.conf" /etc/nginx/sites-available/servicedesk
sudo nginx -t
sudo systemctl reload nginx

echo "[SINCRONIZAR] Código y configuración copiados."
echo "[SINCRONIZAR] Si ha cambiado el código o la unidad de la API, reiníciala: sudo systemctl restart servicedesk-api"