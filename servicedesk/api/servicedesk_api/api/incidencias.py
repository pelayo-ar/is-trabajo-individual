# Importamos request para leer parámetros y cuerpo JSON, y jsonify para devolver respuestas.
from flask import request, jsonify

from . import api
from .. import db
from ..models import Incidencia, PRIORIDADES, ESTADOS
from .errores import ErrorApi


def leer_json():
    """Leemos el cuerpo de la petición como JSON y comprobamos que es un objeto."""
    # Usamos silent=True para no lanzar una excepción con JSON mal formado; lo tratamos nosotros.
    datos = request.get_json(silent=True)
    if not isinstance(datos, dict):
        raise ErrorApi(400, "El cuerpo de la petición debe ser un objeto JSON")
    return datos


def obtener_incidencia_o_404(incidencia_id):
    """Buscamos una incidencia por su ID y devolvemos 404 si no existe."""
    incidencia = db.session.get(Incidencia, incidencia_id)
    if incidencia is None:
        raise ErrorApi(404, f"No existe la incidencia {incidencia_id}")
    return incidencia


def validar_incidencia(datos, completa):
    """Validamos los campos recibidos.

    Si completa=True (creación), los campos obligatorios deben estar presentes y aplicamos valores por defecto.
    Si completa=False (modificación parcial), validamos solo los campos que llegan.
    """
    limpios = {}
    errores = {}

    # Comprobamos el título: obligatorio al crear y, si llega, nunca vacío.
    if completa or "title" in datos:
        titulo = datos.get("title")
        if isinstance(titulo, str) and 0 < len(titulo.strip()) <= 200:
            limpios["title"] = titulo.strip()
        else:
            errores["title"] = "Debe ser texto no vacío de hasta 200 caracteres"

    # Aceptamos descripción vacía o nula y la guardamos como cadena vacía.
    if completa or "description" in datos:
        descripcion = datos.get("description") or ""
        if isinstance(descripcion, str):
            limpios["description"] = descripcion
        else:
            errores["description"] = "Debe ser texto"

    # Comprobamos la prioridad contra los valores del ENUM; por defecto usamos 'media'.
    if completa or "priority" in datos:
        prioridad = datos.get("priority", "media")
        if prioridad in PRIORIDADES:
            limpios["priority"] = prioridad
        else:
            errores["priority"] = f"Valores admitidos: {', '.join(PRIORIDADES)}"

    # Comprobamos el estado contra los valores del ENUM; por defecto usamos 'abierta'.
    if completa or "status" in datos:
        estado = datos.get("status", "abierta")
        if estado in ESTADOS:
            limpios["status"] = estado
        else:
            errores["status"] = f"Valores admitidos: {', '.join(ESTADOS)}"

    # Si hay errores, devolvemos todos a la vez para que el cliente los corrija de una sola vez.
    if errores:
        raise ErrorApi(422, "Datos de incidencia no válidos", errores)
    return limpios


@api.get("/incidents")
def listar_incidencias():
    """Devolvemos todas las incidencias, con filtros opcionales ?status= y ?priority=."""
    consulta = Incidencia.query

    # Aplicamos el filtro por estado solo si el cliente lo pide, validando el valor.
    estado = request.args.get("status")
    if estado is not None:
        if estado not in ESTADOS:
            raise ErrorApi(422, f"Estado no válido. Valores admitidos: {', '.join(ESTADOS)}")
        consulta = consulta.filter_by(status=estado)

    # Hacemos lo mismo con la prioridad.
    prioridad = request.args.get("priority")
    if prioridad is not None:
        if prioridad not in PRIORIDADES:
            raise ErrorApi(422, f"Prioridad no válida. Valores admitidos: {', '.join(PRIORIDADES)}")
        consulta = consulta.filter_by(priority=prioridad)

    # Ordenamos por ID para obtener siempre el mismo orden.
    incidencias = consulta.order_by(Incidencia.id).all()
    return jsonify([i.to_dict() for i in incidencias])


@api.post("/incidents")
def crear_incidencia():
    """Creamos una incidencia a partir del JSON recibido y devolvemos 201 con su cabecera Location."""
    datos = validar_incidencia(leer_json(), completa=True)

    # Creamos el objeto, lo añadimos a la sesión y confirmamos la transacción.
    incidencia = Incidencia(**datos)
    db.session.add(incidencia)
    db.session.commit()

    # Devolvemos 201 Created e indicamos en Location la URL del nuevo recurso.
    return jsonify(incidencia.to_dict()), 201, {"Location": f"/api/incidents/{incidencia.id}"}


@api.get("/incidents/<int:incidencia_id>")
def consultar_incidencia(incidencia_id):
    """Devolvemos los datos de una incidencia concreta."""
    incidencia = obtener_incidencia_o_404(incidencia_id)
    return jsonify(incidencia.to_dict())


@api.put("/incidents/<int:incidencia_id>")
def modificar_incidencia(incidencia_id):
    """Modificamos los campos enviados de una incidencia. Admite envío parcial."""
    incidencia = obtener_incidencia_o_404(incidencia_id)
    datos = validar_incidencia(leer_json(), completa=False)

    # Si no llega ningún campo válido, no tiene sentido modificar nada.
    if not datos:
        raise ErrorApi(422, "No se ha indicado ningún campo válido para modificar")

    # Copiamos cada campo válido sobre el objeto.
    for campo, valor in datos.items():
        setattr(incidencia, campo, valor)
    db.session.commit()

    return jsonify(incidencia.to_dict())


@api.delete("/incidents/<int:incidencia_id>")
def eliminar_incidencia(incidencia_id):
    """Eliminamos la incidencia. Sus comentarios se borran en cascada en la base de datos."""
    incidencia = obtener_incidencia_o_404(incidencia_id)
    db.session.delete(incidencia)
    db.session.commit()

    # Devolvemos 204 No Content, sin cuerpo.
    return "", 204