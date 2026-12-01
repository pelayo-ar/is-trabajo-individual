# Importamos json para guardar cada notificación como una línea JSON.
import json
# Importamos datetime para anotar la hora de recepción de cada alerta.
from datetime import datetime
# Importamos Path para construir la ruta del fichero de evidencias.
from pathlib import Path
# Importamos HTTPServer y BaseHTTPRequestHandler para atender las peticiones de Alertmanager.
from http.server import BaseHTTPRequestHandler, HTTPServer

# Definimos la dirección local y el fichero donde registramos las alertas recibidas.
DIRECCION = ("127.0.0.1", 5001)
FICHERO = Path("/var/lib/servicedesk-alertas/alertas.jsonl")


class ReceptorAlertas(BaseHTTPRequestHandler):
    def do_POST(self):
        # Leemos el cuerpo JSON que nos envía Alertmanager.
        longitud = int(self.headers.get("Content-Length", 0))
        cuerpo = json.loads(self.rfile.read(longitud) or b"{}")

        # Guardamos una línea por cada alerta, con la hora de recepción y su estado (firing o resolved).
        with FICHERO.open("a", encoding="utf-8") as f:
            for alerta in cuerpo.get("alerts", []):
                registro = {
                    "recibido": datetime.now().isoformat(timespec="seconds"),
                    "estado": alerta.get("status"),
                    "alerta": alerta.get("labels", {}).get("alertname"),
                    "severidad": alerta.get("labels", {}).get("severity"),
                    "resumen": alerta.get("annotations", {}).get("summary"),
                }
                f.write(json.dumps(registro, ensure_ascii=False) + "\n")

        # Respondemos 200 para que Alertmanager considere entregada la notificación.
        self.send_response(200)
        self.end_headers()

    def log_message(self, formato, *args):
        # Silenciamos el log por defecto de HTTP para no duplicar lo que ya guardamos en el fichero.
        pass


if __name__ == "__main__":
    # Arrancamos el servidor en primer plano; systemd se encargará de mantenerlo en marcha.
    HTTPServer(DIRECCION, ReceptorAlertas).serve_forever()