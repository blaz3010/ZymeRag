# syntax=docker/dockerfile:1.7

# ======================================================================
# Stage 1: builder - compiles/installs Python deps into a relocatable venv.
# Build tools live ONLY here and never reach the final image.
# ======================================================================
FROM python:3.12-slim-bookworm AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential g++ git \
    && rm -rf /var/lib/apt/lists/*

RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:${PATH}"

# CPU-only torch/torchvision: avoids ~3GB of CUDA libraries (VPS has no GPU).
# Installed first so requirements.txt (torch>=2.0.0, docling, sentence-transformers)
# sees them as already satisfied and never pulls the CUDA wheels from PyPI.
RUN pip install --default-timeout=600 torch torchvision \
        --index-url https://download.pytorch.org/whl/cpu

COPY requirements.txt .
RUN pip install --default-timeout=600 -r requirements.txt \
    && find /opt/venv -type d -name __pycache__ -prune -exec rm -rf {} + \
    && find /opt/venv -name "*.pyc" -delete


# ======================================================================
# Stage 2: runtime - slim base with only runtime system libs + Chromium.
# ======================================================================
FROM python:3.12-slim-bookworm AS runtime

ENV PATH="/opt/venv/bin:${PATH}" \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PORT=8081 \
    HOME=/home/appuser \
    HF_HOME=/app/.cache/huggingface \
    CRAWL4_AI_BASE_DIRECTORY=/app/.cache/crawl4ai \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    TOKENIZERS_PARALLELISM=false

RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg libgl1 libglib2.0-0 libatomic1 tesseract-ocr tesseract-ocr-eng curl util-linux \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /opt/venv /opt/venv

# Chromium only (crawl4ai + the Playwright fallback both use chromium).
# --with-deps installs the exact OS libraries Chromium needs.
RUN playwright install --with-deps chromium \
    && rm -rf /var/lib/apt/lists/* /root/.cache

# Non-root user; cache/data dirs pre-created with correct ownership.
RUN useradd --create-home --shell /bin/bash --uid 1000 appuser \
    && mkdir -p /app/Data /app/.cache/huggingface /app/.cache/crawl4ai \
    && chown -R appuser:appuser /app /home/appuser

WORKDIR /app

# Starts as root only to fix ownership of mounted volumes (the cause of the
# crawl4ai "directory"/permission error), then drops to appuser.
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
# sed strips Windows CRLF line endings, which would otherwise break the shebang
RUN sed -i 's/\r$//' /usr/local/bin/docker-entrypoint.sh \
    && chmod +x /usr/local/bin/docker-entrypoint.sh
ENTRYPOINT ["docker-entrypoint.sh"]

EXPOSE 8081


# ======================================================================
# Development target (code is bind-mounted by docker-compose.dev.yml)
# ======================================================================
FROM runtime AS development
CMD ["uvicorn", "Backend.app:app", "--host", "0.0.0.0", "--port", "8081", "--reload"]


# ======================================================================
# Production target (default - must stay the LAST stage)
# ======================================================================
FROM runtime AS production
COPY --chown=appuser:appuser . .
CMD ["uvicorn", "Backend.app:app", "--host", "0.0.0.0", "--port", "8081", "--workers", "1", "--proxy-headers", "--forwarded-allow-ips", "*"]