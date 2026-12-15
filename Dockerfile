# syntax=docker/dockerfile:1

# ---------- Étape 1 : on installe les dépendances dans un environnement isolé ----------
FROM python:3.12-slim AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /build
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# On copie d'abord requirements.txt seul : tant qu'il ne change pas,
# Docker réutilise cette couche en cache (build beaucoup plus rapide).
COPY requirements.txt .
RUN pip install -r requirements.txt

# ---------- Étape 2 : l'image finale, sans les outils de build ----------
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH"

# Utilisateur non-root avec un UID numérique (Kubernetes peut alors vérifier runAsNonRoot)
RUN useradd --uid 10001 --user-group --no-create-home --shell /usr/sbin/nologin appuser

WORKDIR /app
COPY --from=builder /opt/venv /opt/venv
COPY --chown=10001:10001 app/ app/
COPY --chown=10001:10001 models/ models/

USER 10001:10001
EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=3s --start-period=20s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health', timeout=2)" || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
