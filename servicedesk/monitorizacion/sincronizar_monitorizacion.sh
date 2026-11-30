#!/usr/bin/env bash
# Sincronizamos la configuración de monitorización versionada en el repositorio
# con las rutas del sistema: Prometheus (configuración y reglas) y Alertmanager.
# Validamos antes de tocar /etc, respaldamos lo que exista y lo restauramos si algo falla.
# Debe ejecutarse desde la raíz del repositorio:
#   ~/is-trabajo-individual
#   ./servicedesk/monitorizacion/sincronizar_monitorizacion.sh
set -euo pipefail

ORIGEN="servicedesk/monitorizacion"
PROM_DIR="/etc/prometheus"
AM_DIR="/etc/alertmanager"

# Comprobamos que estamos en la raíz del repositorio antes de copiar nada.
if [ ! -d "$ORIGEN" ]; then
    echo "[MONITORIZACION] Ejecutar desde la raíz del repositorio" >&2
    exit 1
fi

# Comprobamos que existen los tres ficheros del repositorio.
for f in prometheus.yml alerts.yml alertmanager.yml; do
    if [ ! -f "$ORIGEN/$f" ]; then
        echo "[MONITORIZACION] Falta $ORIGEN/$f" >&2
        exit 1
    fi
done

# Creamos un directorio temporal para las copias de seguridad y lo borramos al terminar.
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# Validamos las reglas del repositorio antes de tocar nada en el sistema.
echo "[MONITORIZACION] Validamos las reglas del repositorio..."
promtool check rules "$ORIGEN/alerts.yml"

# Lista de pares "destino origen-de-copia" para respaldar e instalar.
# El destino es la ruta en la VM; el nombre es el fichero del respaldo.
DESTINOS=(
    "$PROM_DIR/prometheus.yml"
    "$PROM_DIR/alerts.yml"
    "$AM_DIR/alertmanager.yml"
)
ORIGENES=(
    "$ORIGEN/prometheus.yml"
    "$ORIGEN/alerts.yml"
    "$ORIGEN/alertmanager.yml"
)

# Respaldamos solo los ficheros que ya existen. Si no existen, anotamos que son nuevos.
echo "[MONITORIZACION] Respaldamos la configuración existente en $TMP..."
for i in "${!DESTINOS[@]}"; do
    if sudo test -f "${DESTINOS[$i]}"; then
        sudo cp -p "${DESTINOS[$i]}" "$TMP/$i.bak"
    else
        touch "$TMP/$i.nuevo"
    fi
done

# Restauramos el estado previo: copiamos el respaldo o borramos los ficheros que creamos.
restaurar() {
    echo "[MONITORIZACION] Error: restauramos la configuración anterior." >&2
    for i in "${!DESTINOS[@]}"; do
        if [ -f "$TMP/$i.bak" ]; then
            sudo install -o root -g root -m 644 "$TMP/$i.bak" "${DESTINOS[$i]}"
        elif [ -f "$TMP/$i.nuevo" ]; then
            sudo rm -f "${DESTINOS[$i]}"
        fi
    done
    exit 1
}
trap restaurar ERR

# Instalamos los ficheros con propietario root y permisos de solo lectura para el resto.
echo "[MONITORIZACION] Instalamos los ficheros..."
for i in "${!DESTINOS[@]}"; do
    sudo install -o root -g root -m 644 "${ORIGENES[$i]}" "${DESTINOS[$i]}"
done

# Validamos la configuración instalada, que es la que usan realmente los servicios.
echo "[MONITORIZACION] Validamos la configuración instalada..."
promtool check config "$PROM_DIR/prometheus.yml"
amtool check-config "$AM_DIR/alertmanager.yml"

# Recargamos un servicio: reload si la unidad define ExecReload; si no, restart.
recargar() {
    local unidad="$1" contenido
    contenido=$(systemctl cat "$unidad")
    if grep -q '^ExecReload=' <<< "$contenido"; then
        echo "[MONITORIZACION] Recargamos $unidad..."
        sudo systemctl reload "$unidad"
    else
        echo "[MONITORIZACION] $unidad no define ExecReload; reiniciamos..."
        sudo systemctl restart "$unidad"
    fi
}

recargar prometheus
recargar alertmanager

# Esperamos a que ambos servicios estén listos tras la recarga.
sleep 3
curl -fsS http://127.0.0.1:9090/-/ready > /dev/null
curl -fsS http://127.0.0.1:9093/-/ready > /dev/null

# Todo ha ido bien: quitamos la trampa de restauración.
trap - ERR
echo "[MONITORIZACION] Sincronización correcta. Prometheus y Alertmanager están listos."