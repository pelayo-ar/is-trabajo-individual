# Importamos current_app para registrar los errores en el log de la aplicación.
from flask import current_app

# Importamos SQLAlchemyError, la clase base de los errores de base de datos.
# Así capturamos también OperationalError cuando MariaDB no responde.
from sqlalchemy.exc import SQLAlchemyError

from .. import db
from . import health


@health.get("/health")
def comprobar_salud():
    """Indicamos si la API y su base de datos están operativas.

    Devolvemos 200 si la consulta de prueba termina correctamente y 503 si falla.
    """
    try:
        # Ejecutamos una consulta trivial que no lee ninguna tabla.
        # Así la comprobación solo depende de la conexión, no de que existan datos.
        db.session.execute(db.text("SELECT 1"))
    except SQLAlchemyError as e:
        # Deshacemos la transacción fallida para no dejar la sesión en mal estado.
        db.session.rollback()

        # Registramos la causa real en el log, sin devolverla al cliente.
        current_app.logger.error("Health check: base de datos no disponible: %s", e)

        # Devolvemos 503 Service Unavailable porque el servicio no puede considerarse operativo.
        return {"status": "error", "database": "error"}, 503

    # Si la consulta termina sin errores, la API y la base de datos están operativas.
    return {"status": "ok", "database": "ok"}, 200