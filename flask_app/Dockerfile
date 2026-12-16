# Image voor flask_app (poort 5050)
# bullseye (Debian 11): werkt ook met de oudere Docker in de DEVASC-VM
FROM python:3.11-slim-bullseye
WORKDIR /app
# Eerst enkel requirements: deze laag blijft in de cache zolang requirements.txt niet wijzigt
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
# Gewone gebruiker zonder rechten: de app draait niet als root
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin appuser
USER appuser
ENV APP_PORT=5050 \
    PYTHONUNBUFFERED=1
EXPOSE 5050
# Docker controleert elke 30 s of de app nog antwoordt (status: healthy/unhealthy)
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5050/health', timeout=4)"
CMD ["python", "flask_app.py"]
