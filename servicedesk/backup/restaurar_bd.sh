#!/usr/bin/env bash
# Restauramos la base servicedesk a partir de una copia. Es una operación destructiva: pedimos confirmación.
# Uso: sudo ./restaurar_bd.sh <fichero.sql.gz>
set -euo pipefail

BD="servicedesk"
DESTINO="/var/backups/servicedesk"
fichero="${1:?Indique el fichero de copia a restaurar}"

# 1. Comprobamos la huella antes de tocar nada.
( cd "$(dirname "$fichero")" && sha256sum -c "$(basename "$fichero").sha256" )

# 2. Pedimos confirmación explícita.
echo "ATENCIÓN: los datos actuales de '$BD' se sustituirán por los de:"
echo "  $fichero"
read -r -p "Escriba SI para continuar: " respuesta
if [ "$respuesta" != "SI" ]; then
    echo "[RESTAURAR] Cancelado."
    exit 1
fi

# 3. Guardamos el estado actual por si la restauración no es la que queremos.
previa="$DESTINO/previa_restauracion_$(date +%Y%m%d_%H%M%S).sql.gz"
umask 077
mariadb-dump --single-transaction --routines --triggers --events --no-tablespaces "$BD" | gzip -9 > "$previa"
echo "[RESTAURAR] Copia previa guardada en $previa"

# 4. Restauramos. El volcado incluye DROP TABLE IF EXISTS, así que sustituye las tablas actuales.
zcat "$fichero" | mariadb "$BD"
echo "[RESTAURAR] Restauración terminada. Compruebe los datos con la consulta de verificación de la guía."