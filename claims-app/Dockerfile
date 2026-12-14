# ==========================================
# STAGE 1: Builder
# ==========================================
 
FROM python:3.12-slim-bookworm AS builder
 
# Prevent Python from generating .pyc files
ENV PYTHONDONTWRITEBYTECODE=1
 
# Prevent Python output buffering
ENV PYTHONUNBUFFERED=1
 
WORKDIR /build
 
# Install build dependencies only in builder stage
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
&& rm -rf /var/lib/apt/lists/*
 
# Create an isolated Python environment
RUN python -m venv /opt/venv
 
# Ensure virtual environment binaries are used
ENV PATH="/opt/venv/bin:$PATH"
 
# Copy dependency file first for better caching
COPY requirements.txt .
 
# Install Python dependencies
RUN pip install --no-cache-dir --upgrade pip setuptools wheel \
&& pip install --no-cache-dir -r requirements.txt
 
 
# ==========================================
# STAGE 2: Runtime
# ==========================================
 
FROM python:3.12-slim-bookworm AS runtime
 
# Python runtime settings
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH"
 
WORKDIR /app
 
# Create a dedicated non-root user and group
RUN groupadd --system appgroup \
&& useradd --system \
       --gid appgroup \
       --home-dir /app \
       --no-create-home \
       --shell /usr/sbin/nologin \
       appuser
 
# Copy installed dependencies from builder
COPY --from=builder /opt/venv /opt/venv
 
# Copy application source code
COPY --chown=appuser:appgroup ./app /app/app
 
# Switch to non-root user
USER appuser:appgroup
 
# Application port
EXPOSE 8000
 
# Start FastAPI application
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "2"]