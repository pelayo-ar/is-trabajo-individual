# Importamos os para leer la configuración desde variables de entorno.
import os


class Config:
    """Configuración de la API. Leemos la conexión del entorno para no guardar contraseñas en el repositorio."""

    # URL de conexión con el usuario de aplicación, nunca con el administrador de MariaDB.
    # Formato: mysql+pymysql://servicedesk_app:<CONTRASEÑA>@127.0.0.1:3306/servicedesk
    SQLALCHEMY_DATABASE_URI = os.environ.get("SERVICEDESK_DB_URI")

    SQLALCHEMY_TRACK_MODIFICATIONS = False

    # Comprobamos la conexión antes de cada uso y renovamos las conexiones antiguas,
    # para recuperarnos si MariaDB se reinicia (se estudiará en la Fase 14).
    SQLALCHEMY_ENGINE_OPTIONS = {"pool_pre_ping": True, "pool_recycle": 280}