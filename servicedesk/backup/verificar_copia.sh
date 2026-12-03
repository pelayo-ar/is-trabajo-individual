#!/usr/bin/env bash
# Verificamos una copia: integridad, huella, marca de fin y restauración en una base temporal.
# Uso: sudo ./verificar_copia.sh [fichero.sql.gz]   (sin argumento, usa la copia más reciente)
set -euo pipefail

DESTINO="/var/backups/servicedesk"
BD_ORIGEN="servicedesk"
BD_PRUEBA="servicedesk_verificacion"

fichero="${1:-$(ls -1 "$DESTINO"/servicedesk_*.sql.gz | sort -r | head -n 1)}"
echo "[VERIFICAR] Copia: $fichero"

# 1. Comprobamos la integridad del fichero comprimido.
gzip -t "$fichero"
echo "[VERIFICAR] OK integridad gzip"

# 2. Comparamos el SHA-256 con el que generamos en el momento de la copia.
( cd "$(dirname "$fichero")" && sha256sum -c "$(basename "$fichero").sha256" )
echo "[VERIFICAR] OK SHA-256"

# 3. Comprobamos que el volcado tiene su marca de fin.
zcat "$fichero" | tail -n 1 | grep -q "Dump completed"
echo "[VERIFICAR] OK volcado completo"

# 4. Restauramos en una base temporal. La eliminamos al terminar, aunque falle algún paso.
trap 'mariadb -e "DROP DATABASE IF EXISTS $BD_PRUEBA;"' EXIT
mariadb -e "DROP DATABASE IF EXISTS $BD_PRUEBA; CREATE DATABASE $BD_PRUEBA CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
zcat "$fichero" | mariadb "$BD_PRUEBA"
echo "[VERIFICAR] OK restauración en $BD_PRUEBA"

# 5. Comparamos los registros de cada tabla. Si hubo escrituras después de la copia, verán diferencias: es esperable.
for tabla in usuarios incidencias comentarios; do
    origen=$(mariadb -N -e "SELECT COUNT(*) FROM $BD_ORIGEN.$tabla;")
    copia=$(mariadb -N -e "SELECT COUNT(*) FROM $BD_PRUEBA.$tabla;")
    if [ "$origen" = "$copia" ]; then
        echo "[VERIFICAR] OK $tabla: $copia registros"
    else
        echo "[VERIFICAR] AVISO $tabla: original=$origen copia=$copia (revisar si hubo cambios tras la copia)"
    fi
done

echo "[VERIFICAR] Verificación terminada."