#!/usr/bin/env bash
# Copiamos el código de la API desde el repositorio a /opt/servicedesk/api.
# Debe ejecutarse desde la raíz del repositorio: ~/is-trabajo-individual.
set -euo pipefail

ORIGEN="servicedesk/api/"
DESTINO="/opt/servicedesk/api/"

# Comprobamos que estamos en la raíz del repositorio antes de copiar nada.
if [ ! -d "$ORIGEN" ]; then
    echo "[SINCRONIZAR] Ejecutar desde la raíz del repositorio" >&2
    exit 1
fi

# Sincronizamos con --delete para eliminar en destino lo que ya no existe en el origen,
# con --chown para que los ficheros pertenezcan a root y con --exclude para no copiar cachés.
sudo rsync -a --delete --chown=root:root --exclude '__pycache__/' "$ORIGEN" "$DESTINO"

echo "[SINCRONIZAR] API copiada a $DESTINO"