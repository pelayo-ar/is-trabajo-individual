#!/usr/bin/env bash
# Instalamos los scripts y las unidades de copia de seguridad en el sistema y activamos el timer.
# Ejecutar desde la raíz del repositorio: cd ~/is-trabajo-individual && sudo ./servicedesk/systemd/instalar_backup.sh
set -euo pipefail

ORIGEN="servicedesk"
DIR_SCRIPTS="/usr/local/lib/servicedesk/backup"
DIR_COPIAS="/var/backups/servicedesk"

if [ ! -d "$ORIGEN/backup" ]; then
    echo "[INSTALAR] Ejecutar desde la raíz del repositorio" >&2
    exit 1
fi

# Copiamos los scripts a una ruta propiedad de root, para que el servicio no ejecute código del directorio personal.
install -d -m 750 -o root -g root "$DIR_SCRIPTS"
install -m 750 -o root -g root "$ORIGEN"/backup/*.sh "$DIR_SCRIPTS"/

# Creamos el directorio de copias y restringimos su acceso a root.
install -d -m 700 -o root -g root "$DIR_COPIAS"

# Instalamos las unidades de systemd y activamos el timer para que arranque con la máquina.
install -m 644 -o root -g root \
    "$ORIGEN"/systemd/servicedesk-backup.service \
    "$ORIGEN"/systemd/servicedesk-backup.timer \
    /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now servicedesk-backup.timer

echo "[INSTALAR] Scripts en $DIR_SCRIPTS y timer activo:"
systemctl list-timers servicedesk-backup.timer --no-pager