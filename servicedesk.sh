#!/usr/bin/env bash
# Controlamos ServiceDesk a través de systemd: arranque, parada, reinicio y estado.
# La API la gestiona systemd (servicedesk-api.service); este script solo la invoca y la consulta.
# Uso: ./servicedesk.sh {arrancar|parar|reiniciar|estado}
set -euo pipefail

UNIDAD="servicedesk-api"
PUERTO=5000

# Mostramos el estado de MariaDB, de la unidad de la API y de la respuesta HTTP local.
estado() {
    echo "[MariaDB] $(systemctl is-active mariadb)"
    echo "[API] $(systemctl is-active "$UNIDAD")"

    # Comprobamos qué proceso ocupa el puerto, para detectar un Gunicorn lanzado a mano.
    local propietario
    propietario=$(sudo ss -tlnp | grep ":$PUERTO\s" || true)
    if [ -n "$propietario" ] && ! echo "$propietario" | grep -q "gunicorn"; then
        echo "[AVISO] El puerto $PUERTO lo usa otro proceso: $propietario"
    fi

    echo "[HTTP] /api/users -> $(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PUERTO/api/users" || echo 'sin respuesta')"
}

case "${1:-}" in
    arrancar)
        # Arrancamos MariaDB si hace falta y después la API. Si el puerto está ocupado, systemd no arranca la unidad.
        sudo systemctl start mariadb
        sudo systemctl start "$UNIDAD"
        estado
        ;;
    parar)
        # Paramos solo la API. MariaDB sigue activa porque otros procesos pueden necesitarla.
        sudo systemctl stop "$UNIDAD"
        ;;
    reiniciar)
        sudo systemctl restart "$UNIDAD"
        estado
        ;;
    estado)
        estado
        ;;
    *)
        echo "Uso: $0 {arrancar|parar|reiniciar|estado}"
        exit 1
        ;;
esac