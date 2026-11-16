# Importamos jsonify para devolver la lista de usuarios en JSON.
from flask import jsonify

from . import api
from ..models import Usuario


@api.get("/users")
def listar_usuarios():
    """Devolvemos los usuarios disponibles. Los necesitamos para indicar quién escribe un comentario."""
    usuarios = Usuario.query.order_by(Usuario.id).all()
    return jsonify([u.to_dict() for u in usuarios])