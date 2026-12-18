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
    PORT=8081 \
    HOME=/app/.cache/crawl4ai \
    CRAWL4_AI_BASE_DIRECTORY=/app/.cache/crawl4ai

EXPOSE 8081

CMD ["uvicorn", "Backend.app:app", "--host", "0.0.0.0", "--port", "8081", "--reload"]

# ---- Production Stage ----
FROM base AS production

COPY . .

# Create application user with a home directory plus model & crawl4ai cache dirs
RUN useradd --create-home --shell /bin/bash --uid 1000 appuser \
    && mkdir -p /app/.cache/huggingface /app/.cache/crawl4ai \
    && chown -R appuser:appuser /app /home/appuser

ENV PYTHONUNBUFFERED=1 \
    PORT=8081 \
    HOME=/home/appuser \
    HF_HOME=/app/.cache/huggingface \
    CRAWL4_AI_BASE_DIRECTORY=/app/.cache/crawl4ai

USER appuser

EXPOSE 8081

CMD ["uvicorn", "Backend.app:app", "--host", "0.0.0.0", "--port", "8081", "--workers", "1"]