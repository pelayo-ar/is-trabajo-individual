# Importamos Path para localizar openapi.yaml respecto a este fichero, sin depender del directorio de trabajo.
from pathlib import Path

# Importamos send_from_directory para servir el YAML y Response para la página de Swagger UI.
from flask import send_from_directory, Response

from . import api

# Calculamos la carpeta servicedesk/api, donde está openapi.yaml.
RAIZ_API = Path(__file__).resolve().parents[2]

# Página mínima que carga Swagger UI
PAGINA_SWAGGER = """<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <title>ServiceDesk API</title>
  <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/swagger-ui-dist@5.17.14/swagger-ui.css">
</head>
<body>
  <div id="swagger-ui"></div>
  <script src="https://cdn.jsdelivr.net/npm/swagger-ui-dist@5.17.14/swagger-ui-bundle.js"></script>
  <script>
    // Cargamos la especificación OpenAPI servida por esta misma API.
    window.onload = () => {
      SwaggerUIBundle({ url: "/api/openapi.yaml", dom_id: "#swagger-ui" });
    };
  </script>
</body>
</html>"""


@api.get("/openapi.yaml")
def especificacion_openapi():
    """Devolvemos el contrato de la API en formato OpenAPI."""
    return send_from_directory(RAIZ_API, "openapi.yaml", mimetype="application/yaml")


@api.get("/docs")
def documentacion_swagger():
    """Devolvemos la interfaz Swagger UI para explorar y probar la API desde el navegador."""
    return Response(PAGINA_SWAGGER, mimetype="text/html")