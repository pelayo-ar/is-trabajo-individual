# Importamos jsonify para devolver los errores en formato JSON.
from flask import jsonify
# Importamos HTTPException para distinguir los errores HTTP habituales de los inesperados.
from werkzeug.exceptions import HTTPException
# Importamos OperationalError para detectar cuando MariaDB no está disponible.
from sqlalchemy.exc import OperationalError

from .. import db


class ErrorApi(Exception):
    """Error controlado de la API. Permite lanzar un código HTTP con un mensaje y, opcionalmente, detalles por campo."""

    def __init__(self, codigo, mensaje, detalles=None):
        super().__init__(mensaje)
        self.codigo = codigo
        self.mensaje = mensaje
        self.detalles = detalles


def _respuesta(codigo, nombre, mensaje, detalles=None):
    # Construimos siempre el mismo formato de error para que los clientes lo traten igual.
    cuerpo = {"error": nombre, "mensaje": mensaje}
    if detalles:
        cuerpo["detalles"] = detalles
    return jsonify(cuerpo), codigo


def registrar_errores(app):
    """Registramos los manejadores de error de la aplicación."""

    # Gestionamos los errores controlados lanzados por nuestras rutas.
    @app.errorhandler(ErrorApi)
    def error_controlado(e):
        return _respuesta(e.codigo, "error_validacion" if e.codigo == 422 else "error", e.mensaje, e.detalles)

    # Devolvemos JSON también para rutas inexistentes y métodos no permitidos.
    @app.errorhandler(HTTPException)
    def error_http(e):
        return _respuesta(e.code, e.name.lower().replace(" ", "_"), e.description)

    # Si MariaDB no responde, devolvemos 503 en lugar de un 500 genérico.
    @app.errorhandler(OperationalError)
    def error_base_datos(e):
        db.session.rollback()
        app.logger.error("Fallo de conexión con la base de datos: %s", e)
        return _respuesta(503, "base_datos_no_disponible", "La base de datos no está disponible")

    # Capturamos cualquier otro fallo inesperado, lo registramos en el log y no exponemos detalles internos.
    @app.errorhandler(Exception)
    def error_inesperado(e):
        db.session.rollback()
        app.logger.exception("Error inesperado en la API")
        return _respuesta(500, "error_interno", "Error interno del servidor")