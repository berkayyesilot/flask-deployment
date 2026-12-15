# Image voor flask_app (poort 5050)
FROM python:3.12-slim
WORKDIR /app
# Eerst enkel requirements kopiëren: deze laag blijft in de cache zolang requirements.txt niet wijzigt
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV APP_PORT=5050 \
    PYTHONUNBUFFERED=1
EXPOSE 5050
CMD ["python", "flask_app.py"]
