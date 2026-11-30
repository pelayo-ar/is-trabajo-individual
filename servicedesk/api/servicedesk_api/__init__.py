# Importamos Flask para construir la aplicación y SQLAlchemy para acceder a MariaDB.
from flask import Flask
from flask_sqlalchemy import SQLAlchemy

from config import Config

# Creamos el objeto db sin asociarlo todavía a ninguna aplicación.
# Así los modelos pueden importarlo antes de que exista la app.
db = SQLAlchemy()


def create_app():
    """Construye la aplicación Flask con su configuración, la base de datos y las rutas."""
    # Creamos la aplicación y cargamos la configuración desde config.py.
    app = Flask(__name__)
    app.config.from_object(Config)

    # Comprobamos que la URL de la base de datos existe; sin ella la API no puede funcionar.
    if not app.config["SQLALCHEMY_DATABASE_URI"]:
        raise RuntimeError("Falta la variable de entorno SERVICEDESK_DB_URI")

    # Asociamos la base de datos a la aplicación.
    db.init_app(app)

    # Registramos los manejadores de error que devuelven siempre JSON.
    from .api.errores import registrar_errores
    registrar_errores(app)

    # Registramos el blueprint de la API bajo /api, de modo que las rutas queden como /api/incidents.
    from .api import api as api_blueprint
    app.register_blueprint(api_blueprint, url_prefix="/api")

    # Registramos el blueprint de la interfaz web en la raíz, para que la página quede en "/".
    # Como la interfaz y la API comparten origen, el navegador no necesita CORS.
    from .interfaz import interfaz as interfaz_blueprint
    app.register_blueprint(interfaz_blueprint)

    # Registramos las métricas sin prefijo, para que el endpoint quede en /metrics.
    from .metricas import metricas as metricas_blueprint
    app.register_blueprint(metricas_blueprint)

    # Registramos el blueprint de comprobación de estado en la raíz, para que quede en "/health".
    from .health import health as health_blueprint
    app.register_blueprint(health_blueprint)

    return app