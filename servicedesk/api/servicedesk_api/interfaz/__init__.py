# Importamos Blueprint para agrupar las rutas de la interfaz web.
# Importamos send_from_directory para devolver la página principal como fichero estático.
from pathlib import Path

from flask import Blueprint, send_from_directory

# Calculamos la carpeta static de este módulo, sin depender del directorio de trabajo.
CARPETA_STATIC = Path(__file__).resolve().parent / "static"

# Creamos el blueprint sin prefijo: la página queda en "/" y los ficheros en "/static/...".
# Usamos /recursos y no /static para no chocar con la ruta estática que Flask registra por defecto.
interfaz = Blueprint("interfaz", __name__, static_folder=str(CARPETA_STATIC), static_url_path="/recursos")

@interfaz.get("/")
def pagina_principal():
    """Devolvemos la página de la interfaz. El JavaScript consume después la API en /api."""
    return send_from_directory(CARPETA_STATIC, "index.html")