FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

# Tesseract (OCR) + libs needed by opencv-headless / Pillow
RUN apt-get update && apt-get install -y --no-install-recommends \
        tesseract-ocr \
        ca-certificates \
        libgl1 \
        libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY . .

# Render/Railway inject $PORT. start.sh optionally seeds demo data, then runs gunicorn.
RUN sed -i 's/\r$//' start.sh && chmod +x start.sh
CMD ["./start.sh"]
