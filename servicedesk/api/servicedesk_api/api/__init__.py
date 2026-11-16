# Importamos Blueprint para agrupar las rutas de la API.
from flask import Blueprint

# Creamos el blueprint que registra la factoría bajo el prefijo /api.
api = Blueprint("api", __name__)

# Importamos los módulos de rutas después de crear el blueprint, para que puedan usarlo.
from . import incidencias, comentarios, usuarios, documentacion  # noqa: E402,F401