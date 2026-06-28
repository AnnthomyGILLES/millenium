# syntax=docker/dockerfile:1.7

ARG UV_VERSION=0.11.7
ARG PYTHON_DIGEST=sha256:6c4dd321d176d61ea848dc8c73a4f7dbae8f70e0ee48bb411ea2f045b599fa8e

# ---------- builder ----------
FROM python:3.12-slim@${PYTHON_DIGEST} AS builder

ENV UV_VERSION=0.11.7 \
    UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    UV_PYTHON_DOWNLOADS=never \
    PATH="/root/.local/bin:${PATH}"

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/* \
    && curl -LsSf https://astral.sh/uv/install.sh | sh

WORKDIR /app

COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

COPY src/ ./src/
RUN uv sync --frozen --no-dev

# ---------- runtime ----------
FROM python:3.12-slim@${PYTHON_DIGEST} AS runtime

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PATH="/app/.venv/bin:${PATH}"

RUN groupadd --system --gid 10001 nonroot \
    && useradd --system --uid 10001 --gid nonroot --create-home --home-dir /home/nonroot nonroot

WORKDIR /app

COPY --from=builder --chown=nonroot:nonroot /app/.venv ./.venv
COPY --from=builder --chown=nonroot:nonroot /app/src ./src

USER nonroot

EXPOSE 8000

ENTRYPOINT ["uvicorn", "millenium.main:app", "--host", "0.0.0.0", "--port", "8000"]
