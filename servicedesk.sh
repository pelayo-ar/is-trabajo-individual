#!/usr/bin/env bash
# Gestionamos ServiceDesk: arranque, parada y estado de MariaDB y la API.
# Uso (desde la raíz del repositorio): ./servicedesk.sh {arrancar|parar|estado}
set -euo pipefail

# Calculamos las rutas a partir de la ubicación de este script, para poder ejecutarlo desde cualquier directorio.
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
API="$RAIZ/servicedesk/api"
BD="$RAIZ/servicedesk/bd"
VENV="$RAIZ/venv"
RUN_DIR="$RAIZ/run"
LOG_DIR="$RAIZ/logs"
PID_FILE="$RUN_DIR/gunicorn.pid"
PUERTO=5000
BASE_DATOS="servicedesk"
USUARIO_APP="servicedesk_app"

# Comprobamos que MariaDB está activo y lo arrancamos si no lo está.
arrancar_mariadb() {
    if ! systemctl is-active --quiet mariadb; then
        echo "[MariaDB] Arrancamos el servicio..."
        sudo systemctl start mariadb
    else
        echo "[MariaDB] Ya está activo."
    fi
}

# Creamos la base de datos y el usuario de aplicación si todavía no existen.
preparar_bd() {
    # Ejecutamos schema.sql. Usa CREATE ... IF NOT EXISTS, así que puede repetirse sin problemas.
    echo "[BD] Creamos o verificamos el esquema '$BASE_DATOS'..."
    sudo mariadb < "$BD/schema.sql"

    # Comprobamos si el usuario de aplicación ya existe.
    local existe
    existe=$(sudo mariadb -N -B -e "SELECT COUNT(*) FROM mysql.user WHERE user='$USUARIO_APP' AND host='localhost';")
    if [ "$existe" = "0" ]; then
        echo "[BD] El usuario '$USUARIO_APP' no existe. Lo creamos ahora."
        # La contraseña ya se ha pedido en "arrancar"; la reutilizamos.
        # Escapamos las comillas simples para que no rompan la sentencia SQL.
        local pass_sql="${PASS_APP//\'/\'\'}"
        sudo mariadb -e "CREATE USER '$USUARIO_APP'@'localhost' IDENTIFIED BY '$pass_sql';
                         GRANT SELECT, INSERT, UPDATE, DELETE ON $BASE_DATOS.* TO '$USUARIO_APP'@'localhost';
                         FLUSH PRIVILEGES;"
    else
        echo "[BD] El usuario '$USUARIO_APP' ya existe. Si cambiaste la contraseña, no se actualiza aquí."
    fi
}

# Preparamos el entorno virtual e instalamos dependencias solo la primera vez.
preparar_venv() {
    if [ ! -d "$VENV" ]; then
        echo "[Python] Creamos el entorno virtual e instalamos dependencias..."
        python3 -m venv "$VENV"
        "$VENV/bin/pip" install -q -r "$API/requirements.txt"
    fi
}

# Arrancamos Gunicorn en segundo plano, guardando su PID para poder pararlo después.
arrancar_api() {
    # Si ya tenemos un PID válido, la API está en marcha y no la arrancamos dos veces.
    if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
        echo "[API] Ya está en marcha (PID $(cat "$PID_FILE"))."
        return
    fi

    # Comprobamos que el puerto está libre antes de intentar arrancar.
    if ss -tln | grep -q ":$PUERTO\s"; then
        echo "[API] ERROR: el puerto $PUERTO ya está en uso por:"
        sudo ss -tlnp | grep ":$PUERTO\s"
        echo "[API] Libéralo siguiendo LANZAMIENTO.md, sección 'Puerto ocupado'."
        exit 1
    fi

    mkdir -p "$RUN_DIR" "$LOG_DIR"

    # Construimos la URL de conexión con la contraseña codificada, por si contiene caracteres especiales.
    local pass_url
    pass_url=$(python3 -c 'import urllib.parse,sys; print(urllib.parse.quote(sys.argv[1], safe=""))' "$PASS_APP")
    export SERVICEDESK_DB_URI="mysql+pymysql://$USUARIO_APP:$pass_url@127.0.0.1:3306/$BASE_DATOS"

    echo "[API] Arrancamos Gunicorn en 127.0.0.1:$PUERTO..."
    cd "$API"
    "$VENV/bin/gunicorn" -b "127.0.0.1:$PUERTO" -w 2 --daemon \
        --pid "$PID_FILE" \
        --access-logfile "$LOG_DIR/acceso.log" \
        --error-logfile "$LOG_DIR/error.log" \
        lanzar:app

    # Esperamos un momento y comprobamos que la API responde.
    sleep 2
    local codigo
    codigo=$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:$PUERTO/api/users" || true)
    if [ "$codigo" = "200" ]; then
        echo "[API] Operativa (HTTP 200 en /api/users)."
    else
        echo "[API] ERROR: /api/users devuelve '$codigo'. Revisa $LOG_DIR/error.log"
        exit 1
    fi
}

# Paramos Gunicorn enviando SIGTERM al proceso principal, que cierra sus workers.
parar_api() {
    if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
        kill "$(cat "$PID_FILE")"
        rm -f "$PID_FILE"
        echo "[API] Parada."
    else
        echo "[API] No está en marcha según $PID_FILE."
    fi
}

# Mostramos el estado de cada componente.
estado() {
    echo "[MariaDB] $(systemctl is-active mariadb)"
    if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
        echo "[API] En marcha (PID $(cat "$PID_FILE"))"
    else
        echo "[API] Parada"
    fi
    echo "[HTTP] /api/users -> $(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:$PUERTO/api/users || echo 'sin respuesta')"
}

case "${1:-}" in
    arrancar)
        # Pedimos la contraseña una sola vez. Se usa para crear el usuario (si falta) y para conectar la API.
        read -rsp "Contraseña de $USUARIO_APP: " PASS_APP; echo
        arrancar_mariadb
        preparar_bd
        preparar_venv
        arrancar_api
        ;;
    parar)
        parar_api
        ;;
    estado)
        estado
        ;;
    *)
        echo "Uso: $0 {arrancar|parar|estado}"
        exit 1
        ;;
esac