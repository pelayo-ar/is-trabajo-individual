# Importamos request y jsonify para trabajar con el JSON de las peticiones y respuestas.
from flask import request, jsonify

from . import api
from .. import db
from ..models import Comentario, Usuario
from .errores import ErrorApi
from .incidencias import leer_json, obtener_incidencia_o_404


@api.get("/incidents/<int:incidencia_id>/comments")
def listar_comentarios(incidencia_id):
    """Devolvemos los comentarios de una incidencia en orden cronológico."""
    # Comprobamos antes que la incidencia existe, para distinguir "sin comentarios" de "no existe".
    obtener_incidencia_o_404(incidencia_id)

    comentarios = (
        Comentario.query.filter_by(incident_id=incidencia_id)
        .order_by(Comentario.created_at, Comentario.id)
        .all()
    )
    return jsonify([c.to_dict() for c in comentarios])


@api.post("/incidents/<int:incidencia_id>/comments")
def crear_comentario(incidencia_id):
    """Añadimos un comentario a una incidencia, indicando el usuario que lo escribe."""
    obtener_incidencia_o_404(incidencia_id)
    datos = leer_json()

    usuario_id = datos.get("user_id")
    texto = datos.get("comment")

    # Validamos todos los campos antes de escribir nada en la base de datos.
    errores = {}
    if not isinstance(usuario_id, int) or isinstance(usuario_id, bool):
        errores["user_id"] = "Debe ser un entero"
    # Comprobamos que el usuario existe, para no insertar comentarios huérfanos.
    elif db.session.get(Usuario, usuario_id) is None:
        errores["user_id"] = "No existe ningún usuario con ese ID"

    if not isinstance(texto, str) or not texto.strip():
        errores["comment"] = "Debe ser texto no vacío"

    if errores:
        raise ErrorApi(422, "Datos de comentario no válidos", errores)

    # Creamos el comentario asociado a la incidencia indicada en la URL.
    comentario = Comentario(incident_id=incidencia_id, user_id=usuario_id, comment=texto.strip())
    db.session.add(comentario)
    db.session.commit()

    return jsonify(comentario.to_dict()), 201, {
        "Location": f"/api/incidents/{incidencia_id}/comments"
    }