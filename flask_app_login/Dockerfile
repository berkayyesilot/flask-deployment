# Image voor flask_app_login (HTTPS, poort 5555)
FROM python:3.11-slim-bullseye
# bullseye (Debian 11): werkt ook met de oudere Docker in de DEVASC-VM (geen clone3/seccomp-fout)
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
# Database buiten de image: /data wordt bij docker run gekoppeld aan een volume (persistente data)
ENV APP_PORT=5555 \
    DB_PATH=/data/user.db \
    PYTHONUNBUFFERED=1
VOLUME ["/data"]
EXPOSE 5555
CMD ["python", "flask_app_login.py"]
