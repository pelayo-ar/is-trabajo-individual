#!/usr/bin/env bash
# Generamos una copia de seguridad de la base servicedesk, la verificamos y aplicamos la retención.
# Lo ejecuta root desde servicedesk-backup.service. Uso manual: sudo /usr/local/lib/servicedesk/backup/backup_bd.sh
set -euo pipefail

BD="servicedesk"
DESTINO="/var/backups/servicedesk"
DIAS_GUARDADAS=7

# Creamos los ficheros nuevos solo legibles por root, porque contienen todos los datos del servicio.
umask 077
mkdir -p "$DESTINO"
chmod 700 "$DESTINO"

marca=$(date +%Y%m%d_%H%M%S)
fichero="$DESTINO/${BD}_${marca}.sql.gz"
temporal="$fichero.tmp"

# Si algo falla, eliminamos el temporal para no dejar copias incompletas.
trap 'rm -f "$temporal"' ERR

echo "[BACKUP] Iniciamos la copia de $BD en $fichero"

# Volcamos la base con una transacción única: InnoDB nos da una foto consistente sin bloquear la API.
# No usamos --databases para que el fichero no dependa del nombre de la base de origen.
mariadb-dump --single-transaction --routines --triggers --events --no-tablespaces "$BD" \
    | gzip -9 > "$temporal"

# Comprobamos que el fichero comprimido no está corrupto.
gzip -t "$temporal"

# Comprobamos que el volcado terminó: mariadb-dump escribe esta marca al final de una copia completa.
if ! zcat "$temporal" | tail -n 1 | grep -q "Dump completed"; then
    echo "[BACKUP] ERROR: el volcado no contiene la marca de fin" >&2
    exit 1
fi

# Renombramos al nombre definitivo solo cuando la copia está completa, y generamos su huella SHA-256.
mv "$temporal" "$fichero"
( cd "$DESTINO" && sha256sum "$(basename "$fichero")" > "$(basename "$fichero").sha256" )
echo "[BACKUP] Copia generada: $fichero ($(du -h "$fichero" | cut -f1))"

# Aplicamos la retención: ordenamos por nombre (la fecha va en el nombre) y eliminamos lo que sobra.
mapfile -t copias < <(ls -1 "$DESTINO"/${BD}_*.sql.gz 2>/dev/null | sort -r)
for ((i = DIAS_GUARDADAS; i < ${#copias[@]}; i++)); do
    echo "[BACKUP] Eliminamos copia antigua: ${copias[$i]}"
    rm -f "${copias[$i]}" "${copias[$i]}.sha256"
done

echo "[BACKUP] Copias conservadas: $(ls -1 "$DESTINO"/${BD}_*.sql.gz | wc -l)"