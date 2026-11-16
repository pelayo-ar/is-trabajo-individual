# USO_FASE_04: Documentación de la API

> **Documento privado.** No forma parte de los entregables académicos.
> Los fragmentos de memoria están en `memoria/fase04/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 4, Documentación de la API.
- **Numeración global del proyecto:** 04.
- **Requisitos del enunciado que cubre:**
  - La API está documentada (se valora Swagger).
  - La documentación especifica endpoints, métodos HTTP, parámetros, formato de peticiones y respuestas, códigos HTTP y ejemplos de utilización.
  - El funcionamiento de la API puede demostrarse con `curl` o herramientas equivalentes.

## 2. Objetivo y resultado esperado

Disponer de un contrato OpenAPI 3.0.3 que describa la API de ServiceDesk, servido por la propia aplicación en `/api/openapi.yaml`, con una interfaz Swagger UI en `/api/docs`, y verificar con pruebas reproducibles que el comportamiento real coincide con lo documentado.

**Resultado obtenido:** pendiente de confirmación final. Las pruebas de funcionamiento (16 casos) devuelven los códigos esperados. Falta comprobar el contrato revisado (sección 12).

## 3. Dependencias y estado previo

- **Fase 3 completada.** La API responde en `127.0.0.1:5000` con Gunicorn y los endpoints de incidencias, comentarios y usuarios funcionan.
- **Fase 2 completada.** MariaDB operativa con el esquema `servicedesk` y los datos de `datos_prueba.sql`.
- **Ficheros previos:** `servicedesk/api/openapi.yaml` y `servicedesk/api/servicedesk_api/api/documentacion.py` (sirven `/api/openapi.yaml` y `/api/docs`).

## 4. Requisitos de software, permisos y recursos

- **Python:** 3.14, entorno virtual `~/is-trabajo-individual/venv`.
- **Dependencias nuevas:** ninguna. La Fase 4 no añade paquetes a `requirements.txt`.
- **Herramientas de prueba:** `curl` (incluido en Ubuntu).
- **Herramienta opcional de validación:** `pyyaml` para comprobar que el YAML es válido. Solo se usa en la comprobación, no en la aplicación. Si no está instalada, se puede omitir la validación del paso 9.2 o instalarla en el venv sin añadirla a `requirements.txt`.
- **Permisos:** las pruebas se ejecutan con el usuario `uo300233`. No se requiere `sudo`.
- **Recursos:** despreciables.

## 5. Archivos implicados

| Ruta (desde `~/is-trabajo-individual`) | Función | Modificado en esta fase |
|---|---|---|
| `servicedesk/api/openapi.yaml` | Contrato OpenAPI 3.0.3 de la API. | Sí. |
| `servicedesk/api/servicedesk_api/api/documentacion.py` | Sirve `/api/openapi.yaml` y `/api/docs` (Swagger UI). | No. |
| `servicedesk/api/pruebas_api.sh` | Script que ejecuta las pruebas de Fase 3 y Fase 4 y guarda las salidas. | Creado en esta fase. |
| `evidencias/api_AAAAMMDD_HHMMSS/` | Salidas de cada prueba (cabeceras y cuerpo). | Generado por el script. |
| `fase03_api_rest.md` (`memoria/`) | Ejemplos de uso rellenados con salidas reales. | Sí. |

## 6. Variables de entorno y configuración

| Variable | Uso | Valor |
|---|---|---|
| `SERVICEDESK_DB_URI` | Conexión a MariaDB (necesaria para que la API arranque). | Ver `USO_FASE_03.md`. Contiene la contraseña: no copiarla en ficheros del repositorio. |

No se introducen variables nuevas en esta fase.

## 7. Preparación del entorno

```bash
# Directorio: ~/is-trabajo-individual
source venv/bin/activate
```

Comprobar que la API está arrancada en otra terminal (ver sección 9).

## 8. Instalación de dependencias

No aplica. Ver sección 4.

## 9. Comandos de puesta en marcha y verificación

### 9.1 Arrancar la API

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
source ../../venv/bin/activate
export SERVICEDESK_DB_URI="<ver USO_FASE_03.md, sección 6>"
gunicorn -b 127.0.0.1:5000 -w 2 lanzar:app
```

### 9.2 Validar el contrato OpenAPI (opcional)

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
python -c "import yaml; yaml.safe_load(open('openapi.yaml', encoding='utf-8')); print('YAML válido')"
```

Resultado esperado: `YAML válido`. Esta comprobación solo verifica la sintaxis, no que el contrato sea completo.

### 9.3 Ejecutar las pruebas y guardar evidencias

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
./pruebas_api.sh
```

El script crea `~/is-trabajo-individual/evidencias/api_AAAAMMDD_HHMMSS/` con un fichero por prueba.

## 10. Procedimiento de puesta en marcha

1. Arrancar la API (sección 9.1) y comprobar que escucha solo en local.
2. Ejecutar la validación YAML (sección 9.2), si se desea.
3. Ejecutar `./pruebas_api.sh` (sección 9.3).
4. Revisar los códigos (sección 14) y los ejemplos de la memoria.

## 11. Parada, reinicio y comprobación

- **Parada:** `Ctrl+C` en la terminal de Gunicorn.
- **Comprobación de documentación:**

```bash
# Directorio: cualquiera
curl -i http://127.0.0.1:5000/api/openapi.yaml
curl -i http://127.0.0.1:5000/api/docs
```

Ambas deben devolver `200 OK`. Comprobar también el tipo de contenido del contrato:

```bash
curl -s -o /dev/null -w "%{content_type}\n" http://127.0.0.1:5000/api/openapi.yaml
```

Resultado esperado: un tipo YAML (`application/yaml` o `text/yaml`). **Pendiente de verificar.** Si devuelve `text/html` o `application/octet-stream`, hay que corregirlo en `documentacion.py`.

- **Comprobación de escucha:** `sudo ss -tlnp | grep 5000` debe mostrar `127.0.0.1:5000`.

## 12. Pruebas y resultados

### 12.1 Pruebas de funcionamiento (script `pruebas_api.sh`)

| # | Prueba | Código esperado | Código obtenido |
|---|---|---|---|
| 01 | Listar usuarios | 200 | 200 |
| 02 | Crear incidencia | 201 | 201 |
| 03 | Consultar incidencia | 200 | 200 |
| 04 | Modificar estado | 200 | 200 |
| 05 | Listar con filtro `status` | 200 | 200 |
| 06 | Añadir comentario | 201 | 201 |
| 07 | Listar comentarios | 200 | 200 |
| 08 | Eliminar incidencia | 204 | 204 |
| 09 | Comentarios tras borrar | 404 | 404 |
| 10 | Incidencia inexistente | 404 | 404 |
| 11 | Validación de datos | 422 | 422 |
| 12 | JSON mal formado | 400 | 400 |
| 13 | Método no permitido | 405 | 405 |
| 14 | Usuario inexistente en comentario | 422 | 422 |
| 15 | Especificación OpenAPI | 200 | 200 |
| 16 | Swagger UI | 200 | 200 |

Fecha de la ejecución de referencia: 16/11/2026 (`api_20261116_125131`).

### 12.2 Pruebas del contrato

| Comprobación | Resultado |
|---|---|
| Ejemplos presentes en peticiones y respuestas | Pendiente de confirmar |
| Cabecera `Location` documentada en los 201 | Pendiente de confirmar |
| Códigos 405, 500 y 503 documentados | Pendiente de confirmar |
| Eliminados los comentarios `SUPUESTO` | Pendiente de confirmar |
| `Content-Type` del contrato | Pendiente de confirmar |
| YAML válido (sección 9.2) | Pendiente de confirmar |

### 12.3 Código de pruebas

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
cat > pruebas_api.sh << 'EOF'
#!/usr/bin/env bash
# Ejecutamos las pruebas de la API y guardamos cada salida como evidencia.
BASE="http://127.0.0.1:5000"
EVID="../../evidencias/api_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$EVID"

# Ejecutamos una petición y guardamos cabeceras y cuerpo en un fichero.
prueba() {
    local nombre="$1"; shift
    echo ">>> $nombre"
    curl -s -i "$@" | tee "$EVID/$nombre.txt" | head -n 1
}

# --- Fase 3: funcionalidad ---
prueba 01_usuarios            "$BASE/api/users"
prueba 02_crear_incidencia    -X POST "$BASE/api/incidents" \
     -H "Content-Type: application/json" \
     -d '{"title":"Prueba script","description":"Incidencia de prueba","priority":"alta"}'

# Extraemos el ID de la incidencia creada para usarlo en el resto de pruebas.
ID=$(grep -o '"id": *[0-9]*' "$EVID/02_crear_incidencia.txt" | head -n1 | grep -o '[0-9]*$')
echo "ID de prueba: $ID"

prueba 03_consultar           "$BASE/api/incidents/$ID"
prueba 04_modificar_estado    -X PUT "$BASE/api/incidents/$ID" \
     -H "Content-Type: application/json" -d '{"status":"en_curso"}'
prueba 05_listar_filtro       "$BASE/api/incidents?status=en_curso"
prueba 06_añadir_comentario   -X POST "$BASE/api/incidents/$ID/comments" \
     -H "Content-Type: application/json" -d "{\"user_id\":1,\"comment\":\"Comentario de prueba\"}"
prueba 07_listar_comentarios  "$BASE/api/incidents/$ID/comments"
prueba 08_eliminar            -X DELETE "$BASE/api/incidents/$ID"
prueba 09_comentarios_tras_borrar "$BASE/api/incidents/$ID/comments"

# --- Fase 3: errores y validación ---
prueba 10_no_existe           "$BASE/api/incidents/9999"
prueba 11_validacion          -X POST "$BASE/api/incidents" \
     -H "Content-Type: application/json" -d '{"title":"","priority":"urgente"}'
prueba 12_json_malformado     -X POST "$BASE/api/incidents" \
     -H "Content-Type: application/json" -d 'no-es-json'
prueba 13_metodo_no_permitido -X PATCH "$BASE/api/incidents/1"
prueba 14_usuario_inexistente -X POST "$BASE/api/incidents/1/comments" \
     -H "Content-Type: application/json" -d '{"user_id":999,"comment":"x"}'

# --- Fase 4: documentación ---
prueba 15_openapi             "$BASE/api/openapi.yaml"
prueba 16_docs               "$BASE/api/docs"

echo
echo "Evidencias guardadas en: $EVID"
EOF
```

Damos permisos de ejecución

```bash
chmod +x pruebas_api.sh
```

Ejecutamos y revisamos las pruebas
```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
./pruebas_api.sh

# Directorio: ~/is-trabajo-individual/servicedesk/api
grep -H "^HTTP" ../../evidencias/api_*/*.txt
```

## 13. Logs y diagnóstico

- La salida de Gunicorn muestra cada petición y los errores de los workers en la terminal donde se ejecuta.
- Las salidas completas de las pruebas están en `evidencias/api_*/`.
- Para localizar una respuesta con error:

```bash
# Directorio: ~/is-trabajo-individual/evidencias
grep -H "^HTTP" api_*/*.txt
```

## 14. Resultados esperados y criterios

La fase se considera correcta cuando se cumplen todas estas condiciones:

- Los 16 casos de la sección 12.1 devuelven el código esperado.
- `/api/openapi.yaml` y `/api/docs` devuelven `200`.
- El contrato describe ejemplos, cabeceras `Location`, los códigos 400, 404, 405, 422, 500 y 503, y no contiene comentarios `SUPUESTO`.
- Los ejemplos de la Fase 3 en `fase03_api_rest.md` contienen salidas reales.

## 15. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `curl` a `/api/docs` devuelve la página sin estilos | Swagger UI no puede cargar sus recursos desde jsDelivr (sin Internet en el cliente). | Comprobar la conexión del navegador. El contrato sigue disponible en `/api/openapi.yaml`. |
| `yaml.safe_load` falla con `ScannerError` | Indentación o caracteres no válidos en `openapi.yaml`. | Revisar la línea que indica el error. |
| `pruebas_api.sh` no crea ID | La API no está arrancada o la creación falló. | Revisar `evidencias/api_*/02_crear_incidencia.txt`. |
| `Permission denied` al ejecutar el script | Falta el permiso de ejecución. | `chmod +x pruebas_api.sh`. |
| Prueba 06 devuelve 422 | El usuario `1` no existe en la base de datos. | Revisar `datos_prueba.sql` o cambiar el `user_id` del script. |
| Prueba 09 devuelve 200 | La cascada de comentarios no está activa. | Revisar `ON DELETE CASCADE` en `schema.sql`. |

## 16. Limpieza o reversión

- **Eliminar evidencias antiguas** (no afecta a la API):

```bash
# Directorio: ~/is-trabajo-individual/evidencias
rm -r api_20261116_125131
```

- **Restaurar el contrato anterior** (solo si se versiona en Git): `git checkout -- servicedesk/api/openapi.yaml`.
- **Eliminar las incidencias de prueba** que hayan quedado: `sudo mariadb < ~/is-trabajo-individual/servicedesk/bd/datos_prueba.sql` (vacía las tablas y recarga los datos de referencia; ver riesgos).

## 17. Riesgos y advertencias

- **`pruebas_api.sh` crea y borra una incidencia.** No ejecutarlo sobre datos que deban conservarse.
- **`datos_prueba.sql` vacía las tablas.** Solo usarlo para restaurar la referencia.
- **Swagger UI depende de jsDelivr.** Decisión aceptada en esta fase: el contrato sigue disponible sin CDN, pero la interfaz requiere salida a Internet desde el navegador. Riesgo a documentar en la memoria.
- **Sin autenticación.** La documentación describe una API abierta. Se trata en la Fase 10.
- **Evidencias con datos de prueba.** Las salidas contienen nombres de usuario y comentarios ficticios; revisar antes de incluirlas en la entrega.
- **Repositorio:** `pruebas_api.sh` no contiene secretos y puede versionarse. Las carpetas `evidencias/` deben revisarse antes de cada commit; valorar añadirlas al `.gitignore` si no forman parte de la entrega.

## 18. Evidencias para la memoria técnica

- Salida de `curl -i .../api/openapi.yaml` y `curl -i .../api/docs`.
- Salida de `grep -H "^HTTP" api_*/*.txt` con los 16 códigos.
- Fragmento de `openapi.yaml` con ejemplos y cabecera `Location`.
- Salida de la validación YAML (sección 9.2), si se ejecuta.
- Captura de Swagger UI en el navegador. Una captura desde la IP pública requiere la Fase 6 (Nginx).

## 19. Limitaciones conocidas y tareas pendientes

- Swagger UI depende de jsDelivr (ver sección 17).
- El contrato describe `PUT` con envío parcial, que se aparta del uso estricto de REST.
- Sin autenticación ni HTTPS hasta las fases 7 y 10.