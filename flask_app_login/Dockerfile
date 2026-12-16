# Image voor flask_app_login (HTTPS, poort 5555)
# bullseye (Debian 11): werkt ook met de oudere Docker in de DEVASC-VM
FROM python:3.11-slim-bullseye
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
# Gewone gebruiker zonder rechten; /data (database) is van die gebruiker
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin appuser \
 && mkdir -p /data && chown appuser:appuser /data
USER appuser
# Database buiten de image: /data wordt bij docker run gekoppeld aan het named volume login_data
ENV APP_PORT=5555 \
    DB_PATH=/data/user.db \
    PYTHONUNBUFFERED=1
VOLUME ["/data"]
EXPOSE 5555
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD python -c "import ssl, urllib.request; urllib.request.urlopen('https://127.0.0.1:5555/health', context=ssl._create_unverified_context(), timeout=4)"
CMD ["python", "flask_app_login.py"]
