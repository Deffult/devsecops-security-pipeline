# =============================================================================
# DevSecOps Security Pipeline - Sample App Dockerfile
# Multi-stage, non-root, slim, healthchecked production image.
# =============================================================================

# ---------- Stage 1: Builder ----------
# Build dependencies in an isolated layer so the final image stays slim
# and does not contain build tools or caches.
FROM python:3.12-slim AS builder

WORKDIR /build

# Install OS build deps only where required, then clean apt cache immediately
# to keep this layer small (irrelevant for final image since it's discarded,
# but keeps CI build times down).
RUN apt-get update && apt-get install -y --no-install-recommends \
        gcc \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .

# Install into a local user-site directory so it can be copied wholesale
# into the final stage without pulling in the builder's OS packages.
RUN pip install --no-cache-dir --user -r requirements.txt

# ---------- Stage 2: Runtime ----------
FROM python:3.12-slim AS runtime

# Metadata labels (OCI standard) - useful for image scanning/provenance.
LABEL org.opencontainers.image.title="devsecops-sample-app" \
      org.opencontainers.image.description="Sample Flask app for the DevSecOps Security Pipeline" \
      org.opencontainers.image.licenses="MIT"

# Create a dedicated, unprivileged, non-login user/group.
# Running containers as root is a common CIS Docker Benchmark finding.
RUN groupadd --gid 1000 appgroup \
    && useradd --uid 1000 --gid appgroup --shell /usr/sbin/nologin --no-create-home appuser

WORKDIR /app

# Copy installed packages from the builder stage.
COPY --from=builder /root/.local /home/appuser/.local

# Copy application source last so dependency layers stay cached across builds.
COPY app.py .

# Ensure the non-root user owns everything it needs.
RUN chown -R appuser:appgroup /app /home/appuser/.local

# Make user-installed console scripts (gunicorn) discoverable.
ENV PATH="/home/appuser/.local/bin:${PATH}" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    APP_ENV=production \
    PORT=5000

USER appuser

EXPOSE 5000

# Docker-native health check hitting the Flask /health endpoint.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request,sys; \
    sys.exit(0) if urllib.request.urlopen('http://127.0.0.1:5000/health', timeout=3).status == 200 else sys.exit(1)"

# Gunicorn as the production WSGI server. Kept to 2 workers by default;
# tune via GUNICORN_CMD_ARGS or override CMD at deploy time.
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--access-logfile", "-", "app:app"]
