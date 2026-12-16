"""flask_app - eenvoudige Flask microservice (toont gateway-IP, datum/tijd en versie).
Luistert op TCP 5050 (extern bereikbaar via Static PAT 50505 op router-1)."""
import datetime
import os
import socket

from flask import Flask, render_template

APP_VERSION = os.environ.get("APP_VERSION", "v1.0")
APP_PORT = int(os.environ.get("APP_PORT", "5050"))

microweb_app = Flask(__name__)


@microweb_app.route("/")
def main():
    return render_template(
        "index.html",
        datetime_now=datetime.datetime.now(),
        version=APP_VERSION,
        hostname=socket.gethostname(),
    )


@microweb_app.route("/health")
def health():
    return {"status": "ok", "app": "flask_app", "version": APP_VERSION}


if __name__ == "__main__":
    microweb_app.run(host="0.0.0.0", port=APP_PORT, debug=False)
