# Phase 0 — Scaffolding Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up the empty shell of the `millenium` RAG service — a repo that lints, type-checks, tests green, and builds a Docker image — plus the toolchain contract every later phase inherits. Produces no RAG functionality.

**Architecture:** `uv` project mode with a `src/millenium/` layout. Single source of truth (`pyproject.toml`) drives ruff, tiered mypy, and pytest. Minimal FastAPI app exposes a stub `/health` endpoint (real aggregated health arrives in Phase 1). Multi-stage Dockerfile builds with `python:3.12-slim` then runs on distroless non-root. GitHub Actions runs lint -> typecheck -> unit -> docker build on every push/PR.

**Tech Stack:** Python 3.12, uv, FastAPI, uvicorn, pydantic-settings, structlog, ruff, mypy, pytest, pre-commit, gitleaks, Docker (multi-stage, distroless), GitHub Actions.

**Source spec:** `docs/superpowers/specs/2026-06-28-phase0-scaffolding-design.md`

## Global Constraints

- Package name is `millenium` (import path `millenium.*`). Do not rename.
- `requires-python = ">=3.12,<3.13"` — verbatim.
- `uv.lock` IS committed; `.venv/` is NOT.
- Every Makefile target uses `uv run` prefix — no manual venv activation anywhere.
- mypy tiering: global `strict = false`, override to `strict = true` for `millenium.services.*` and `millenium.repositories.*` (even though those packages don't exist yet — forward contract).
- No empty future-phase directories are created (no `services/`, `routers/`, `repositories/`, etc.). Only what Phase 0's file list specifies.
- Logging correlation ID is NOT wired in Phase 0 (deferred to Phase 1 per spec).
- Conventional Commits for every commit. One branch per phase: `phase-0/scaffolding`.
- Root `main.py` (PyCharm template) is deleted in Task 1.
- `.omo/` is tooling state — gitignored, never committed.

---

## File Structure

Files created or modified by this plan (each has one clear responsibility):

| Path | Responsibility | Task |
|---|---|---|
| `pyproject.toml` | Single source of truth: project metadata + ruff + mypy + pytest + uv groups | 1, 2 |
| `.gitignore` | Exclude Python/uv/tooling artifacts; keep `uv.lock` | 1 |
| `.env.example` | Document env vars (APP_NAME, ENV) for local dev | 1 |
| `uv.lock` | Pinned dependency lockfile (committed) | 1 |
| `src/millenium/__init__.py` | Package marker | 1 |
| `src/millenium/config.py` | `pydantic-settings.Settings` (minimal: app_name, env) | 3 |
| `src/millenium/logging.py` | `structlog.configure` (JSON in prod, console in local) | 3 |
| `src/millenium/main.py` | FastAPI `create_app()` + stub `GET /health` | 3 |
| `tests/__init__.py` | Test package marker | 2 |
| `tests/unit/__init__.py` | Unit-test package marker | 2 |
| `tests/conftest.py` | Shared fixtures (`client`, `log_capture`) | 3 |
| `tests/unit/test_health.py` | The one test: `/health` returns 200 `{"status":"ok"}` | 3 |
| `Makefile` | `setup/lint/format/typecheck/test/test-all/start/stop/docker/ci-smoke` targets | 4 |
| `.pre-commit-config.yaml` | ruff + mypy + gitleaks + hygiene hooks | 5 |
| `Dockerfile` | Multi-stage: slim builder -> distroless non-root runtime | 6 |
| `.dockerignore` | Exclude non-image artifacts | 6 |
| `.github/workflows/ci.yml` | quality job + docker job | 7 |
| `.github/pull_request_template.md` | PR checklist | 7 |
| `README.md` | Setup + commands + CI badge | 7 |
| `docs/adr/0000-toolchain-baseline.md` | Record toolchain + distroless decisions | 8 |

**Deleted:** root `main.py` (PyCharm template).

---

## Task 1: Initialize uv project and runtime dependencies

**Files:**
- Create: `pyproject.toml`
- Create: `src/millenium/__init__.py`
- Create: `.env.example`
- Modify: `.gitignore` (extend PyCharm default)
- Delete: `main.py` (root PyCharm template)
- Produces: `uv.lock`, `.venv/`

**Interfaces:**
- Produces: a valid `pyproject.toml` with `[project]` and `[tool.uv]` sections that later tasks extend.

- [ ] **Step 1: Create the branch**

```bash
git checkout -b phase-0/scaffolding
```

- [ ] **Step 2: Write `pyproject.toml`**

Create `pyproject.toml` with this exact content (tooling sections come in Task 2):

```toml
[project]
name = "millenium"
version = "0.1.0"
description = "Production-grade RAG system"
requires-python = ">=3.12,<3.13"
dependencies = [
    "fastapi>=0.115",
    "uvicorn[standard]>=0.32",
    "pydantic-settings>=2.5",
    "structlog>=24.4",
]

[tool.uv]
default-groups = []

[dependency-groups]
dev = [
    "ruff>=0.7",
    "mypy>=1.13",
    "pre-commit>=4.0",
]
test = [
    "pytest>=8.3",
    "pytest-asyncio>=0.24",
    "httpx>=0.27",
]
```

- [ ] **Step 3: Create the package marker**

Create `src/millenium/__init__.py`:

```python
"""millenium — production-grade RAG system."""
```

- [ ] **Step 4: Extend `.gitignore`**

Append these entries to the existing `.gitignore` (keep PyCharm's content above):

```gitignore
# Python / uv
.venv/
.mypy_cache/
.ruff_cache/
.pytest_cache/
*.egg-info/
dist/
build/
.coverage
coverage.xml

# Env
.env
.env.local

# Tooling state
.omo/
```

Note: `uv.lock` is intentionally NOT ignored — it must be committed.

- [ ] **Step 5: Create `.env.example`**

```env
APP_NAME=millenium
ENV=local
# Each phase appends its own keys below. No real secrets in this file.
```

- [ ] **Step 6: Delete the PyCharm template `main.py`**

```bash
git rm main.py
```

- [ ] **Step 7: Sync dependencies and generate the lockfile**

```bash
uv sync --all-extras --all-groups
```

Expected: creates `.venv/` and `uv.lock`; prints "Installed N packages" with no errors.

- [ ] **Step 8: Verify the lockfile exists and the package imports**

```bash
test -f uv.lock && uv run python -c "import millenium; print(millenium.__doc__)"
```

Expected: prints `millenium — production-grade RAG system.` with exit code 0.

- [ ] **Step 9: Commit**

```bash
git add pyproject.toml uv.lock .gitignore .env.example src/millenium/__init__.py
git status   # confirm main.py deletion is staged
git commit -m "feat(init): initialize uv project with runtime deps"
```

---

## Task 2: Configure ruff, mypy (tiered), and pytest

**Files:**
- Modify: `pyproject.toml` (append `[tool.ruff]`, `[tool.mypy]`, `[tool.pytest.ini_options]`)
- Create: `tests/__init__.py`, `tests/unit/__init__.py`

**Interfaces:**
- Produces: the tooling contract (`[tool.*]` sections) that Task 3 onward must satisfy.

- [ ] **Step 1: Append tooling sections to `pyproject.toml`**

Add at end of `pyproject.toml`:

```toml
[tool.ruff]
target-version = "py312"
line-length = 100
src = ["src"]

[tool.ruff.lint]
select = ["E", "F", "W", "I", "N", "UP", "B", "S", "TAN", "ANN", "RUF"]

[tool.ruff.lint.per-file-ignores]
"tests/**" = ["ANN", "S101"]

[tool.ruff.format]
preview = false

[tool.mypy]
python_version = "3.12"
files = ["src"]
strict = false
explicit_package_bases = true

[[tool.mypy.overrides]]
module = ["millenium.services.*", "millenium.repositories.*"]
strict = true

[tool.pytest.ini_options]
testpaths = ["tests"]
asyncio_mode = "auto"
addopts = "-ra --strict-markers"
markers = [
    "unit: fast, isolated unit tests",
    "integration: tests touching external services (DB, OpenSearch, etc.)",
    "e2e: end-to-end request-path tests",
]
```

- [ ] **Step 2: Create test package markers**

Create `tests/__init__.py` (empty file — package marker only):

```python
```

Create `tests/unit/__init__.py` (empty file — package marker only):

```python
```

- [ ] **Step 3: Verify ruff runs clean**

```bash
uv run ruff check . && uv run ruff format --check .
```

Expected: "All checks passed!" and "N files left unchanged" with exit code 0.

- [ ] **Step 4: Verify mypy runs**

```bash
uv run mypy src
```

Expected: "Success: no issues found in 0 source files" (or similar) with exit code 0. The strict override is dormant until `services/` or `repositories/` exist.

- [ ] **Step 5: Verify pytest discovers nothing cleanly**

```bash
uv run pytest
```

Expected: "no tests ran" with exit code 5 (no tests yet — acceptable for this task; Task 3 adds the first test).

- [ ] **Step 6: Commit**

```bash
git add pyproject.toml tests/
git commit -m "feat(tooling): configure ruff, tiered mypy, and pytest"
```

---

## Task 3: FastAPI app with stub `/health` (TDD)

**Files:**
- Create: `src/millenium/config.py`
- Create: `src/millenium/logging.py`
- Create: `src/millenium/main.py`
- Create: `tests/conftest.py`
- Create: `tests/unit/test_health.py`

**Interfaces:**
- Consumes: `pyproject.toml` tooling config (Task 2), package init (Task 1).
- Produces: `millenium.main:app` (the ASGI app `uvicorn` imports), `millenium.main:create_app()`, `millenium.config.settings`.

- [ ] **Step 1: Write the failing test**

Create `tests/unit/test_health.py`:

```python
import pytest
from fastapi.testclient import TestClient

from millenium.main import app


@pytest.mark.unit
def test_health_returns_ok() -> None:
    response = TestClient(app).get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
uv run pytest -m unit -v
```

Expected: FAIL — `ModuleNotFoundError: No module named 'millenium.main'`.

- [ ] **Step 3: Write `src/millenium/config.py`**

```python
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "millenium"
    env: str = "local"


settings = Settings()
```

- [ ] **Step 4: Write `src/millenium/logging.py`**

```python
import logging
import sys

import structlog

from millenium.config import settings


def configure_logging() -> None:
    renderer: structlog.types.Processor
    if settings.env == "local":
        renderer = structlog.dev.ConsoleRenderer()
    else:
        renderer = structlog.processors.JSONRenderer()

    structlog.configure(
        processors=[
            structlog.contextvars.merge_contextvars,
            structlog.processors.add_log_level,
            structlog.processors.TimeStamper(fmt="iso"),
            renderer,
        ],
        wrapper_class=structlog.make_filtering_bound_logger(logging.INFO),
        logger_factory=structlog.PrintLoggerFactory(file=sys.stderr),
        cache_logger_on_first_use=True,
    )
```

Note: correlation-ID middleware is deferred to Phase 1 per spec. `merge_contextvars` is wired now so Phase 1 only needs to add the middleware that sets the contextvar.

- [ ] **Step 5: Write `src/millenium/main.py`**

```python
from fastapi import FastAPI

from millenium.config import settings
from millenium.logging import configure_logging


def create_app() -> FastAPI:
    configure_logging()
    app = FastAPI(title=settings.app_name, version="0.1.0")

    @app.get("/health")
    async def health() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
```

- [ ] **Step 6: Create `tests/conftest.py`**

```python
from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient

from millenium.main import app


@pytest.fixture
def client() -> Iterator[TestClient]:
    with TestClient(app) as c:
        yield c
```

- [ ] **Step 7: Run the test to verify it passes**

```bash
uv run pytest -m unit -v
```

Expected: PASS — `tests/unit/test_health.py::test_health_returns_ok PASSED`, 1 passed.

- [ ] **Step 8: Verify lint, format, and typecheck are all clean**

```bash
uv run ruff check . && uv run ruff format --check . && uv run mypy src
```

Expected: all three succeed with exit code 0.

- [ ] **Step 9: Commit**

```bash
git add src/millenium/ tests/conftest.py tests/unit/test_health.py
git commit -m "feat(app): add FastAPI app with stub /health endpoint"
```

---

## Task 4: Makefile

**Files:**
- Create: `Makefile`

**Interfaces:**
- Produces: `make` targets that wrap every common dev action via `uv run`.

- [ ] **Step 1: Write `Makefile`**

Use literal TABS (not spaces) before each recipe line — Make requires tabs.

```make
.PHONY: setup lint format typecheck test test-all start stop docker ci-smoke

setup:        ## Install deps + pre-commit hooks
	uv sync --all-extras --all-groups && pre-commit install

lint:         ## ruff check
	uv run ruff check .

format:       ## ruff format (write)
	uv run ruff format .

typecheck:    ## mypy on src/
	uv run mypy src

test:         ## unit tests only
	uv run pytest -m unit

test-all:     ## all tests
	uv run pytest

start:        ## run the API with reload
	uv run uvicorn millenium.main:app --reload

stop:         ## stop the API
	pkill -f "uvicorn millenium.main" || true

docker:       ## build dev image
	docker build -t millenium:dev .

ci-smoke:     ## locally mirror CI checks
	uv run ruff check . && uv run ruff format --check && uv run mypy src && uv run pytest -m unit
```

- [ ] **Step 2: Verify the core targets work**

```bash
make lint && make typecheck && make test
```

Expected: all three succeed; `make test` reports 1 passed.

- [ ] **Step 3: Commit**

```bash
git add Makefile
git commit -m "feat(make): add Makefile with uv-driven dev targets"
```

---

## Task 5: Pre-commit hooks

**Files:**
- Create: `.pre-commit-config.yaml`

**Interfaces:**
- Produces: a `.pre-commit-config.yaml` whose hooks read config from `pyproject.toml` (single source of truth).

- [ ] **Step 1: Write `.pre-commit-config.yaml`**

Resolve current stable revs at execution time. These are reasonable starting points — verify against each repo's latest tag before committing:

```yaml
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v5.0.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-toml
      - id: check-added-large-files
      - id: mixed-line-ending

  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.7.4
    hooks:
      - id: ruff
        args: [--fix]
      - id: ruff-format

  - repo: local
    hooks:
      - id: mypy
        name: mypy (src/)
        entry: uv run mypy src
        language: system
        files: ^src/
        types: [python]
        pass_filenames: false

  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.21.2
    hooks:
      - id: gitleaks
```

To verify the latest revs before committing:

```bash
git ls-remote --tags https://github.com/astral-sh/ruff-pre-commit | tail -5
git ls-remote --tags https://github.com/gitleaks/gitleaks | tail -5
git ls-remote --tags https://github.com/pre-commit/pre-commit-hooks | tail -5
```

Pin to the latest stable tag shown. If a newer tag exists, substitute it.

- [ ] **Step 2: Install hooks**

```bash
uv run pre-commit install
```

Expected: `pre-commit installed at .git/hooks/pre-commit`.

- [ ] **Step 3: Run pre-commit across all files**

```bash
uv run pre-commit run --all-files
```

Expected: all hooks pass (or `ruff`/`ruff-format` make one auto-fix pass then pass on a re-run). If any hook reports a real issue, fix the source and re-run.

- [ ] **Step 4: Commit**

```bash
git add .pre-commit-config.yaml
git commit -m "feat(pre-commit): add ruff, mypy, gitleaks, hygiene hooks"
```

---

## Task 6: Multi-stage Dockerfile

**Files:**
- Create: `Dockerfile`
- Create: `.dockerignore`

**Interfaces:**
- Produces: a `millenium:dev` image whose entrypoint is `uvicorn millenium.main:app`, running as non-root from a distroless final stage.

- [ ] **Step 1: Resolve current base-image digests**

Run these and capture the `sha256:...` values:

```bash
docker buildx imagetools inspect python:3.12-slim --format '{{.Manifest.Digest}}'
docker buildx imagetools inspect gcr.io/distroless/python3-debian12:nonroot --format '{{.Manifest.Digest}}'
```

Use the printed digests in Step 2. Re-resolve and update whenever the base is bumped.

Also confirm the current uv version:

```bash
curl -s https://pypi.org/pypi/uv/json | python -c "import sys,json; print(json.load(sys.stdin)['info']['version'])"
```

- [ ] **Step 2: Write `Dockerfile`**

Substitute the digests and uv version from Step 1:

```dockerfile
# syntax=docker/dockerfile:1.7

ARG UV_VERSION=<paste-uv-version-from-step-1>
ARG PYTHON_DIGEST=<paste-python-3.12-slim-digest>
ARG DISTROLESS_DIGEST=<paste-distroless-digest>

# ---------- builder ----------
FROM python:3.12-slim@${PYTHON_DIGEST} AS builder

ENV UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    UV_PYTHON_DOWNLOADS=never

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/* \
    && curl -LsSf https://astral.sh/uv/${UV_VERSION}/install.sh | sh

ENV PATH="/root/.local/bin:${PATH}"

WORKDIR /app

COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

COPY src/ ./src/
RUN uv sync --frozen --no-dev

# ---------- runtime ----------
FROM gcr.io/distroless/python3-debian12:nonroot@${DISTROLESS_DIGEST} AS runtime

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

WORKDIR /app

COPY --from=builder /app/.venv ./.venv
COPY --from=builder /app/src ./src

EXPOSE 8000

ENTRYPOINT [".venv/bin/uvicorn", "millenium.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

- [ ] **Step 3: Write `.dockerignore`**

```dockerignore
.git
.github
.idea
.omo
.venv
__pycache__
.mypy_cache
.ruff_cache
.pytest_cache
docs
tests
*.md
.env
.env.local
.gitignore
.pre-commit-config.yaml
Dockerfile
.dockerignore
```

- [ ] **Step 4: Build the image**

```bash
make docker
```

Expected: build completes; final line prints a digest for `millenium:dev`.

- [ ] **Step 5: Smoke-test the container**

```bash
docker run --rm -d -p 8000:8000 --name millenium-smoke millenium:dev
sleep 2
curl -sf http://localhost:8000/health | grep '"status":"ok"'
docker stop millenium-smoke
```

Expected: `grep` matches; exit code 0.

- [ ] **Step 6: Commit**

```bash
git add Dockerfile .dockerignore
git commit -m "feat(docker): multi-stage build, distroless non-root runtime"
```

---

## Task 7: GitHub Actions CI, PR template, README

**Files:**
- Create: `.github/workflows/ci.yml`
- Create: `.github/pull_request_template.md`
- Create: `README.md`

**Interfaces:**
- Produces: CI that runs lint -> typecheck -> unit -> docker-build on every push/PR to `main`.

- [ ] **Step 1: Write `.github/workflows/ci.yml`**

```yaml
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  quality:
    name: lint + typecheck + unit
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v4

      - name: Install uv
        uses: astral-sh/setup-uv@v3
        with:
          enable-cache: true
          cache-dependency-glob: uv.lock

      - name: Sync dependencies
        run: uv sync --frozen --all-extras --all-groups

      - name: Ruff check
        run: uv run ruff check .

      - name: Ruff format check
        run: uv run ruff format --check .

      - name: mypy
        run: uv run mypy src

      - name: pytest (unit)
        run: uv run pytest -m unit

  docker:
    name: docker build
    needs: quality
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v4

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      - name: Build image
        uses: docker/build-push-action@v6
        with:
          context: .
          push: false
          tags: millenium:ci
          cache-from: type=gha
          cache-to: type=gha,mode=max
```

- [ ] **Step 2: Write `.github/pull_request_template.md`**

```markdown
## Summary

<!-- 1-3 sentences: what and why. -->

## Checklist

- [ ] Branch is `phase-N/...` per roadmap
- [ ] Conventional commit used (`feat:`, `fix:`, `docs:`, etc.)
- [ ] `make ci-smoke` passes locally
- [ ] ADR added/updated if a non-trivial decision was made (`docs/adr/NNNN-*.md`)
- [ ] New behavior covered by a test (unless pure config/docs)
- [ ] No secrets committed; `.env.example` only documents keys
```

- [ ] **Step 3: Write `README.md`**

Until a GitHub remote exists, omit the CI badge line. After pushing, add it (substitute `<OWNER>`):

```markdown
# millenium

Production-grade RAG system. Phase 0: scaffolding.

## Quick start

```bash
make setup     # install deps + pre-commit hooks
make test      # run unit tests
make start     # run the API (http://localhost:8000)
```

## Common commands

| Command          | Action                              |
|------------------|-------------------------------------|
| `make setup`     | Install deps + pre-commit hooks     |
| `make lint`      | `ruff check`                        |
| `make format`    | `ruff format` (writes)              |
| `make typecheck` | `mypy src`                          |
| `make test`      | unit tests only                     |
| `make test-all`  | all tests                           |
| `make docker`    | build `millenium:dev`               |
| `make ci-smoke`  | mirror CI checks locally            |

## Exit criteria (Phase 0)

1. `make test` is green on a fresh clone.
2. A deliberately broken commit fails CI — verify by pushing a throwaway branch with an injected type error and observing the `quality` job go red.

## Architecture

See `docs/superpowers/specs/2026-06-28-phase0-scaffolding-design.md` for the Phase 0 design and `docs/adr/` for decisions.
```

After the GitHub remote exists, add this line immediately under the title:

```markdown
[![CI](https://github.com/<OWNER>/millenium/actions/workflows/ci.yml/badge.svg)](https://github.com/<OWNER>/millenium/actions/workflows/ci.yml)
```

- [ ] **Step 4: Verify CI config locally**

```bash
make ci-smoke
```

Expected: ruff check, ruff format check, mypy, pytest all pass; exit code 0.

- [ ] **Step 5: Commit**

```bash
git add .github/ README.md
git commit -m "feat(ci): GitHub Actions workflow, PR template, README"
```

---

## Task 8: ADR-0000 and exit-criteria verification

**Files:**
- Create: `docs/adr/0000-toolchain-baseline.md`

**Interfaces:**
- Produces: the on-record rationale for the toolchain choices (required by the spec's cross-cutting ADR rule).

- [ ] **Step 1: Write `docs/adr/0000-toolchain-baseline.md`**

```markdown
# ADR-0000: Toolchain baseline

- **Status:** Accepted
- **Date:** 2026-06-28
- **Phase:** 0

## Context

Phase 0 establishes the toolchain every later phase inherits. Several choices have non-obvious tradeoffs worth recording.

## Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Package manager | `uv` (project mode) | Fast resolution, single tool for venv + deps + lock. `uv run` makes Makefile targets self-describing — no manual activation. |
| Linter/formatter | `ruff` (rule set: E,F,W,I,N,UP,B,S,TAN,ANN,RUF) | Replaces flake8 + isort + black + pyupgrade in one fast tool. `D` (docstrings) deferred — not a Phase 0 concern. |
| Type checker tiering | `pyproject.toml` per-module overrides | Single source of truth. `strict = true` on `millenium.services.*` and `millenium.repositories.*`; lenient elsewhere. Override is dormant in Phase 0 (those packages don't exist yet) — contract activates the moment they do. |
| Secrets scanner | `gitleaks` | Git-history aware, fast, broadly adopted. |
| Container final stage | `gcr.io/distroless/python3-debian12:nonroot` | No shell, no package manager, non-root by default — smallest practical attack surface. |
| Base image pinning | Digest-pinned `FROM` lines | `uv.lock` pins Python deps; image digests pin the OS layer. Automated bumping (Dependabot/Renovate) deferred to Phase 10. |
| CI | GitHub Actions, direct invocation | `pyproject.toml` is the single source of truth; CI runs ruff/mypy/pytest directly rather than via `pre-commit-ci`. |
| Python version | `>=3.12,<3.13` | Mature support across LiteLLM, LangGraph, async SQLAlchemy 2, Docling. Upper cap intentional — Docling/torch-adjacent deps may lag on 3.13; widen in a later phase after validation. |

## Consequences

- No shell in the production image: debugging requires a separate debug image built from the builder stage. Acceptable tradeoff for surface reduction.
- The mypy strict tier is a forward contract; it does not bite until `services/` or `repositories/` is created. The first file added to either package must satisfy `mypy --strict`.
- Digest pinning means base-image updates are manual until Phase 10 wires automated bumping.

## Alternatives considered

- **Poetry / Hatch:** rejected — `uv` already chosen by the roadmap.
- **Full Python image (`python:3.12`) as final stage:** rejected — larger attack surface, includes shell and package manager we don't need.
- **Alpine final stage:** rejected — musl libc breaks wheels for Docling/torch-adjacent libs expected in Phase 2.
- **`pre-commit-ci` for cloud hooks:** rejected — duplicates config; direct CI invocation keeps `pyproject.toml` as the single source of truth.
```

- [ ] **Step 2: Commit**

```bash
git add docs/adr/0000-toolchain-baseline.md
git commit -m "docs(adr): toolchain baseline (ADR-0000)"
```

- [ ] **Step 3: Verify Phase 0 exit criteria (manual)**

Criterion 1 — fresh-clone green path:

```bash
make ci-smoke
```

Expected: exit code 0 (ruff check, ruff format check, mypy, pytest all pass).

Criterion 2 — broken commit fails CI. On a throwaway branch:

```bash
git checkout -b verify-ci-fails
# Edit src/millenium/main.py: change the return type annotation to cause a mypy error,
# or flip the assertion in tests/unit/test_health.py to a failing one.
git commit -am "verify: intentionally broken"
git push origin verify-ci-fails
# Open a PR; observe the quality job go red. Then close the PR without merging and delete the branch.
git checkout phase-0/scaffolding
git branch -D verify-ci-fails
```

Expected: the PR's `quality` job is red. This confirms the gate works. Do not merge the broken branch.

---

## Self-Review (run before handoff)

### Spec coverage

| Spec section / requirement | Covered by |
|---|---|
| `uv init`, `pyproject.toml` | Task 1 |
| Pre-commit: ruff, mypy, gitleaks | Task 5 |
| CI: lint -> typecheck -> unit -> docker build | Task 7 |
| Makefile: setup/lint/format/test/start/stop | Task 4 (plus typecheck/test-all/docker/ci-smoke) |
| Empty FastAPI app, `/health` -> `{"status":"ok"}`, typed | Task 3 |
| One test | Task 3 (Step 1) |
| `make test` green on fresh clone | Task 8, Step 3 (criterion 1) |
| Deliberately broken commit fails CI | Task 8, Step 3 (criterion 2) |
| mypy tiering on services/repositories | Task 2 (override dormant, contract in place) |
| `.env.example` current | Task 1 |
| Conventional commits, one branch per phase | Global Constraints + Task 1 (branch) |
| `/api/v1/...` versioning | Not applicable — no routers in Phase 0 (spec section 12) |
| ADR for non-trivial choices | Task 8 (ADR-0000) |
| Docker: multi-stage, non-root, pinned digests | Task 6 |
| Cost circuit breaker | Not applicable — no LLM calls in Phase 0 (spec section 12) |

No spec requirement is uncovered.

### Placeholder scan

- Dockerfile digests: resolved via a concrete command (`docker buildx imagetools inspect ...`) in Task 6 Step 1 — an instruction, not a placeholder.
- `UV_VERSION`: resolved via a concrete PyPI query in Task 6 Step 1.
- Pre-commit revs: concrete starting versions + a verification command (`git ls-remote --tags`) in Task 5 Step 1.
- CI badge `<OWNER>`: explicit instruction to add after the GitHub remote exists; badge omitted until then. Acceptable — the README is functional without it.

No `TBD`, `TODO`, "implement later", or undescribed steps.

### Type consistency

- `Settings.app_name: str`, `Settings.env: str` — used consistently in `main.py` (`title=settings.app_name`) and `logging.py` (`settings.env`).
- `create_app() -> FastAPI` — defined in Task 3, imported by `tests/conftest.py` (Task 3) and referenced by `uvicorn millenium.main:app` (Makefile Task 4, Dockerfile Task 6, CI Task 7).
- `test_health_returns_ok()` — name consistent across Task 3 reference and plan.
- `make test` runs `pytest -m unit`; the test carries `@pytest.mark.unit` — selection works (this was the self-review fix applied to the spec).

No type/name drift.

---

## Execution Handoff

Plan complete and saved to `docs/superpowers/plans/2026-06-28-phase0-scaffolding.md`.

**Two execution options (per writing-plans skill):**

1. **Subagent-Driven (recommended)** — dispatch a fresh subagent per task, review between tasks, fast iteration.
2. **Inline Execution** — execute tasks in this session using executing-plans, batch execution with checkpoints.

**Which approach?**
