"""
DevSecOps Security Pipeline - Sample Application
==================================================
A minimal, production-ready Flask API used as the target application
for the security pipeline. It exposes three endpoints and is designed
to run behind Gunicorn inside a hardened, non-root Docker container.

Endpoints:
    GET /        -> Welcome message
    GET /health  -> Liveness/readiness probe (used by Docker HEALTHCHECK)
    GET /info    -> Basic application metadata

Author: DevSecOps-Security-Pipeline contributors
License: MIT
"""

import os
import platform
from datetime import datetime, timezone

from flask import Flask, jsonify

# Application factory pattern keeps the app testable and import-safe.
app = Flask(__name__)

# Application metadata sourced from environment variables where possible,
# with safe fallbacks so the app never crashes due to missing config.
APP_NAME = os.getenv("APP_NAME", "devsecops-sample-app")
APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
APP_ENV = os.getenv("APP_ENV", "production")


@app.route("/", methods=["GET"])
def index():
    """Root endpoint. Returns a simple welcome payload."""
    return jsonify(
        {
            "message": "Welcome to the DevSecOps Security Pipeline sample app",
            "service": APP_NAME,
            "status": "ok",
        }
    ), 200


@app.route("/health", methods=["GET"])
def health():
    """
    Health check endpoint.

    Used by:
      - Docker HEALTHCHECK instruction
      - Kubernetes liveness/readiness probes (if deployed there)
      - CI/CD smoke tests after deployment
    """
    return jsonify(
        {
            "status": "healthy",
            "timestamp": datetime.now(timezone.utc).isoformat(),
        }
    ), 200


@app.route("/info", methods=["GET"])
def info():
    """Returns non-sensitive build/runtime metadata for observability."""
    return jsonify(
        {
            "app_name": APP_NAME,
            "version": APP_VERSION,
            "environment": APP_ENV,
            "python_version": platform.python_version(),
        }
    ), 200


@app.errorhandler(404)
def not_found(_error):
    """Custom JSON 404 handler instead of leaking Flask's default HTML page."""
    return jsonify({"error": "Not Found", "status": 404}), 404


@app.errorhandler(500)
def server_error(_error):
    """Custom JSON 500 handler; avoids leaking stack traces to clients."""
    return jsonify({"error": "Internal Server Error", "status": 500}), 500


if __name__ == "__main__":
    # Local development entrypoint only.
    # In production the app is served by Gunicorn (see Dockerfile CMD).
    debug_mode = os.getenv("FLASK_DEBUG", "false").lower() == "true"
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "5000")), debug=debug_mode)
