# Importamos la factoría de la aplicación.
from servicedesk_api import create_app

# Creamos la aplicación que Gunicorn cargará como lanzar:app.
app = create_app()