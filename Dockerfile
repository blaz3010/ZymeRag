# ---- Base Stage ----
FROM python:3.12-slim AS base

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    git \
    build-essential \
    g++ \
    libgl1 \
    libglib2.0-0 \
    tesseract-ocr \
    curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy requirements and install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir --default-timeout=600 -r requirements.txt

# ---- Development Stage ----
FROM base AS development

ENV PYTHONUNBUFFERED=1 \
    PORT=8000

EXPOSE 8000

# Run with auto-reload for development
CMD ["uvicorn", "Backend.app:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]

# ---- Production Stage ----
FROM base AS production

# Copy application source code
COPY . .

# Create non-root user for security
RUN useradd --no-create-home --shell /bin/bash --uid 1000 appuser \
    && chown -R appuser:appuser /app
USER appuser

ENV PYTHONUNBUFFERED=1 \
    PORT=8000

EXPOSE 8000

# Run with gunicorn/uvicorn workers for production
CMD ["uvicorn", "Backend.app:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "4"]