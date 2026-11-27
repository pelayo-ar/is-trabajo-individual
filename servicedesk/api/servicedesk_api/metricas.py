# Importamos time para medir cuánto tarda cada petición.
import time

# Importamos Blueprint para agrupar el endpoint de métricas y los hooks, g para guardar el inicio de cada petición y request para leer los datos de la petición actual.
from flask import Blueprint, Response, g, request

# Importamos las herramientas de prometheus_client para definir las métricas y exponerlas en formato de texto.
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    Counter,
    Gauge,
    Histogram,
    generate_latest,
)

metricas = Blueprint("metricas", __name__)

# Definimos las métricas a nivel de módulo para que se registren una sola vez.
# Usamos la plantilla de la ruta (por ejemplo /incidents/<int:incidencia_id>) y no la URL real,
# para que los IDs no generen una serie nueva por cada incidencia.
PETICIONES = Counter(
    "servicedesk_http_requests_total",
    "Peticiones HTTP recibidas por ServiceDesk",
    ["method", "endpoint", "status"],
)
ERRORES = Counter(
    "servicedesk_http_errors_total",
    "Respuestas HTTP de error (4xx y 5xx) de ServiceDesk",
    ["method", "endpoint", "status"],
)
DURACION = Histogram(
    "servicedesk_http_request_duration_seconds",
    "Duración de las peticiones HTTP de ServiceDesk en segundos",
    ["endpoint"],
)
# Indicamos que la aplicación está en ejecución. Si el proceso cae, Prometheus lo detecta con up y no con este valor.
ESTADO = Gauge("servicedesk_app_up", "1 cuando la aplicación está en ejecución")
ESTADO.set(1)


@metricas.before_app_request
def antes_de_peticion():
    # Guardamos el instante de inicio para calcular la duración al terminar la petición.
    g.inicio = time.perf_counter()


@metricas.after_app_request
def despues_de_peticion(respuesta):
    # No contamos las consultas de /metrics, para que el scrape de Prometheus no infle las cifras de la aplicación.
    if request.path == "/metrics":
        return respuesta

    # Si la ruta no existe, Flask no asigna plantilla; la agrupamos bajo "no_encontrada".
    endpoint = request.url_rule.rule if request.url_rule else "no_encontrada"
    metodo = request.method
    codigo = str(respuesta.status_code)

    # Contamos la petición y, si el código es de error, también la contamos como error.
    PETICIONES.labels(metodo, endpoint, codigo).inc()
    if respuesta.status_code >= 400:
        ERRORES.labels(metodo, endpoint, codigo).inc()

    # Registramos cuánto ha tardado la petición.
    if "inicio" in g:
        DURACION.labels(endpoint).observe(time.perf_counter() - g.inicio)

    return respuesta


@metricas.get("/metrics")
def exponer_metricas():
    # Devolvemos todas las métricas en el formato que entiende Prometheus.
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)