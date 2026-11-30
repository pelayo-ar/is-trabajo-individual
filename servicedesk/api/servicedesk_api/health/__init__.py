# Importamos Blueprint para agrupar la ruta de comprobación de estado.
from flask import Blueprint

# Creamos el blueprint health. No le asignamos prefijo, así que la ruta queda en /health.
health = Blueprint("health", __name__)

# Importamos las vistas después de crear el blueprint, para que puedan usarlo.
from . import views