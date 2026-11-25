#!/usr/bin/env bash
# Ejecutamos las pruebas funcionales y de integración de la Fase 11.
# Las peticiones pasan por Nginx (HTTPS) para comprobar la cadena Web -> API -> BD.

# Usamos HTTPS en local. El certificado es autofirmado (Fase 7), por eso añadimos -k.
BASE="https://127.0.0.1"

# Calculamos la carpeta de evidencias relativa a este script, sin depender del directorio actual.
DIR="$(cd "$(dirname "$0")" && pwd)"
EVID="$DIR/../../evidencias/fase11_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$EVID"

# Contamos las pruebas ejecutadas y los fallos para el resumen final.
TOTAL=0
FALLOS=0
ID=""

# Titulo único para poder localizar la incidencia de prueba en la base de datos.
TITULO="Prueba fase 11 $(date +%s)"

# Ejecutamos una petición, guardamos cabeceras y cuerpo y comparamos el código HTTP obtenido con el esperado.
prueba() {
    local nombre="$1" esperado="$2"
    shift 2
    TOTAL=$((TOTAL + 1))
    curl -sk -i "$@" -o "$EVID/$nombre.txt"
    local codigo
    codigo=$(head -n1 "$EVID/$nombre.txt" | awk '{print $2}')
    if [ "$codigo" = "$esperado" ]; then
        echo "OK     $nombre (HTTP $codigo)"
    else
        echo "FALLO  $nombre (esperado $esperado, obtenido ${codigo:-ninguno})"
        FALLOS=$((FALLOS + 1))
    fi
}

# Registramos un resultado de comprobación que no es una petición HTTP (por ejemplo, una consulta a la BD).
comprobacion() {
    local nombre="$1" resultado="$2"
    TOTAL=$((TOTAL + 1))
    if [ "$resultado" = "ok" ]; then
        echo "OK     $nombre"
    else
        echo "FALLO  $nombre"
        FALLOS=$((FALLOS + 1))
    fi
}

echo "=== Pruebas funcionales ==="

# Creamos una incidencia y extraemos su ID de la respuesta para usarla en el resto de pruebas.
prueba 01_crear 201 -X POST "$BASE/api/incidents" \
    -H "Content-Type: application/json" \
    -d "{\"title\":\"$TITULO\",\"description\":\"Incidencia de la Fase 11\",\"priority\":\"alta\"}"
ID=$(grep -o '"id": *[0-9]*' "$EVID/01_crear.txt" | head -n1 | grep -o '[0-9]*$')
echo "       ID de la incidencia de prueba: ${ID:-no obtenido}"

# Si no tenemos ID, las pruebas siguientes no tienen sentido.
if [ -z "$ID" ]; then
    echo "Abortamos: no se ha podido crear la incidencia."
    exit 1
fi

prueba 02_consultar 200 "$BASE/api/incidents/$ID"
prueba 03_modificar 200 -X PUT "$BASE/api/incidents/$ID" \
    -H "Content-Type: application/json" -d '{"status":"en_curso"}'
prueba 04_comentar 201 -X POST "$BASE/api/incidents/$ID/comments" \
    -H "Content-Type: application/json" -d '{"user_id":1,"comment":"Comentario de la Fase 11"}'
prueba 05_listar_comentarios 200 "$BASE/api/incidents/$ID/comments"

echo
echo "=== Pruebas de integración (Web -> API -> BD) ==="

# La interfaz web se sirve desde la API, así que comprobamos que la página responde a través de Nginx.
prueba 06_web_pagina 200 "$BASE/"

# Comprobamos que los recursos estáticos de la interfaz también llegan a través de Nginx.
prueba 07_web_recursos 200 "$BASE/recursos/app.js"

# Comprobamos que la API responde al cliente web a través de Nginx.
prueba 08_api_via_nginx 200 "$BASE/api/incidents/$ID"

# Comprobamos en MariaDB que el dato creado por la API está persistido en la base de datos.
sudo mariadb -N -e "SELECT title, status FROM servicedesk.incidencias WHERE id=$ID;" \
    > "$EVID/09_bd_registro.txt" 2>&1
if grep -q "$TITULO" "$EVID/09_bd_registro.txt"; then
    comprobacion "09_bd_contiene_registro" ok
else
    comprobacion "09_bd_contiene_registro" fallo
fi

echo
echo "=== Borrado y comprobación final ==="

# Eliminamos la incidencia y comprobamos que sus comentarios desaparecen en cascada.
prueba 10_eliminar 204 -X DELETE "$BASE/api/incidents/$ID"
prueba 11_consultar_tras_borrar 404 "$BASE/api/incidents/$ID"
prueba 12_comentarios_tras_borrar 404 "$BASE/api/incidents/$ID/comments"

# Guardamos el resumen de la ejecución en la carpeta de evidencias.
{
    echo "Pruebas ejecutadas: $TOTAL"
    echo "Fallos: $FALLOS"
    echo "Fecha: $(date '+%Y-%m-%d %H:%M:%S')"
} | tee "$EVID/resumen.txt"

echo "Evidencias guardadas en: $EVID"
exit "$FALLOS"
