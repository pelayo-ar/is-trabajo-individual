# Importamos datetime solo para documentar los tipos; las fechas las gestiona la base de datos.
from . import db

# Valores admitidos por los campos ENUM de schema.sql.
PRIORIDADES = ("baja", "media", "alta", "critica")
ESTADOS = ("abierta", "en_curso", "resuelta", "cerrada")


class Usuario(db.Model):
    """Tabla 'usuarios': personas que comentan en las incidencias."""

    __tablename__ = "usuarios"

    id = db.Column(db.Integer, primary_key=True)
    name = db.Column(db.String(100), nullable=False)
    email = db.Column(db.String(255), nullable=False, unique=True)

    def to_dict(self):
        # Convertimos el objeto en un diccionario listo para jsonify().
        return {"id": self.id, "name": self.name, "email": self.email}


class Incidencia(db.Model):
    """Tabla 'incidencias': registro de cada incidencia del servicio."""

    __tablename__ = "incidencias"

    id = db.Column(db.Integer, primary_key=True)
    title = db.Column(db.String(200), nullable=False)
    description = db.Column(db.Text, nullable=True)
    priority = db.Column(db.String(20), nullable=False)
    status = db.Column(db.String(20), nullable=False)
    # Las marcas de tiempo las rellena MariaDB con CURRENT_TIMESTAMP; no las calculamos en Python.
    created_at = db.Column(db.DateTime, server_default=db.func.now())
    updated_at = db.Column(db.DateTime, server_default=db.func.now(), onupdate=db.func.now())

    def to_dict(self):
        return {
            "id": self.id,
            "title": self.title,
            "description": self.description,
            "priority": self.priority,
            "status": self.status,
            # Devolvemos las fechas en formato ISO 8601 para que cualquier cliente pueda leerlas.
            "created_at": self.created_at.isoformat() if self.created_at else None,
            "updated_at": self.updated_at.isoformat() if self.updated_at else None,
        }


class Comentario(db.Model):
    """Tabla 'comentarios': comentarios asociados a una incidencia y escritos por un usuario."""

    __tablename__ = "comentarios"

    id = db.Column(db.Integer, primary_key=True)
    incident_id = db.Column(db.Integer, db.ForeignKey("incidencias.id", ondelete="CASCADE"), nullable=False)
    user_id = db.Column(db.Integer, db.ForeignKey("usuarios.id"), nullable=False)
    comment = db.Column(db.Text, nullable=False)
    created_at = db.Column(db.DateTime, server_default=db.func.now())

    def to_dict(self):
        return {
            "id": self.id,
            "incident_id": self.incident_id,
            "user_id": self.user_id,
            "comment": self.comment,
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }