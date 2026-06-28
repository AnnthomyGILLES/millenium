# Phase 0 — Scaffolding & Dev Environment (Design Spec)

- **Status:** Draft, awaiting user review
- **Date:** 2026-06-28
- **Scope:** Phase 0 of the Production-Grade RAG System (requirements v2)
- **Parent spec:** `Production-Grade RAG System — Requirements v2` (the 12-phase roadmap)
- **Decomposition note:** The roadmap is a 12-phase system, too large for a single spec. Per its own rule ("each phase = one branch, one PR"), each phase gets its own spec -> plan -> implementation cycle. This document covers **Phase 0 only**.

---

## 1. Purpose

A repo that enforces good habits **before any feature exists.** Phase 0 produces no RAG functionality. It produces a green-path empty shell that lints, type-checks, tests green, and builds a Docker image — plus the toolchain contract that every later phase inherits.

**Non-negotiable exit criteria (from roadmap):**

1. `make test` green on a fresh clone.
2. A deliberately broken commit fails CI.

## 2. Non-Goals (deferred to owning phase)

Everything not listed in sections 3-6 is out of scope. Specifically **not** in Phase 0:

- PostgreSQL, OpenSearch, Redis, Ollama (Phase 1)
- Aggregated `/health` checking downstream services (Phase 1)
- `LLMProvider` / `Retriever` Protocols beyond forward-compatible placement (Phase 1 defines them)
- Ingestion, chunking, embeddings, BM25, hybrid search (Phases 2-4)
- RAG pipeline, LiteLLM, Langfuse (Phase 5)
- Observability stack, caching, rate limiting (Phase 6)
- LangGraph agentic loop (Phase 7)
- RAGAS / eval harness (Phase 8)
- Security guardrails, auth, PII redaction (Phase 9)
- Deployment, rollback drill (Phase 10)

Phase 0 = the empty shell + the toolchain contract.

## 3. Foundational Decisions (locked during brainstorm)

| # | Decision | Choice | Rationale |
|---|---|---|---|
| D1 | Project / package name | `millenium` | Matches working dir; `production-rag/` in roadmap was illustrative. Import path: `import millenium`. |
| D2 | Python version | 3.12 (`requires-python = ">=3.12,<3.13"`) | Mature support across LiteLLM, LangGraph, FastAPI, async SQLAlchemy 2, Docling. |
| D3 | Logging library | `structlog` | JSON/console renderer switch, processor chain, first-class context binding for the Phase-1 correlation-ID work. |
| D4 | `mypy --strict` tiering mechanism | `pyproject.toml` per-module overrides | One source of truth; strict on `millenium.services.*` + `millenium.repositories.*`, lenient elsewhere. |
| D5 | Secrets scanner | `gitleaks` | Git-history aware, fast, broadly adopted. |
| D6 | Docker base image family | `python:3.12-slim` (builder) -> `gcr.io/distroless/python3-debian12:nonroot` (runtime), pinned by digest | No shell in prod image, smallest practical attack surface. |
| D7 | CI host + provider | GitHub + GitHub Actions | Matches roadmap's `.github/workflows/ci.yml`. |
| D8 | Scaffolding depth | Minimal — Phase 0 list only | Empty packages are introduced by their owning phase, not pre-created. |
| D9 | `uv` mode | Project mode (`[project]` + `[tool.uv]`), `uv run` in every Makefile target | Self-describing targets, no manual venv activation. |
| D10 | Logging correlation ID | **Deferred to Phase 1** | Roadmap says "from Phase 1". Phase 0 only configures structlog's renderer/format. |

## 4. Repository Layout (end of Phase 0)

```
millenium/
├── .github/
│   ├── pull_request_template.md
│   └── workflows/ci.yml
├── .gitignore                        # extended for Python tooling
├── .pre-commit-config.yaml
├── Dockerfile
├── Makefile
├── README.md                         # setup / lint / test / start / stop + CI badge
├── pyproject.toml                    # single source of truth: project + ruff + mypy + pytest + uv
├── uv.lock                           # committed, not gitignored
├── .env.example                      # APP_NAME, ENV=local
├── src/millenium/
│   ├── __init__.py
│   ├── main.py                       # FastAPI app + GET /health
│   ├── config.py                     # pydantic-settings Settings (minimal)
│   └── logging.py                    # structlog.configure (no correlation ID yet)
├── tests/
│   ├── __init__.py
│   ├── conftest.py                   # TestClient fixture + structlog capture fixture
│   └── unit/test_health.py           # the one test
└── docs/
    ├── adr/0000-toolchain-baseline.md
    └── superpowers/specs/2026-06-28-phase0-scaffolding-design.md  # this file
```

The existing PyCharm-template `main.py` at repo root is **deleted** and replaced by `src/millenium/main.py`.

No `src/millenium/{routers,services,repositories,models,schemas,evaluation}/`, no `jobs/`, no `tests/{integration,e2e}/` are created in Phase 0. Each is introduced by the phase that owns it.

## 5. Toolchain Contract

### 5.1 `pyproject.toml`

**`[project]`**

- `name = "millenium"`
- `version = "0.1.0"`
- `requires-python = ">=3.12,<3.13"`
- Runtime dependencies (Phase 0 only): `fastapi`, `uvicorn[standard]`, `pydantic-settings`, `structlog`.

**`[tool.uv]`** — dev/test dependency groups:

- `dev` group: `ruff`, `mypy`, `pre-commit`.
- `test` group: `pytest`, `pytest-asyncio`, `httpx` (for FastAPI `TestClient` transport).
- `gitleaks` is installed via the pre-commit hook definition (Go binary), **not** as a Python package.

**`[tool.ruff]`**

- `target-version = "py312"`
- `line-length = 100`
- `src = ["src"]`
- Select rules: `E`, `F`, `W`, `I`, `N`, `UP`, `B`, `S`, `TAN`, `ANN`, `RUF`.
  (`D` docstring enforcement deferred — not a Phase 0 concern.)
- Exclude: `.venv`, `.git`, `__pycache__`, `.*_cache`, `build`, `dist`.

**`[tool.mypy]`**

- `python_version = "3.12"`
- `files = ["src"]`
- Global default: lenient (`strict = false`).
- Per-module override:

  ```toml
  [[tool.mypy.overrides]]
  module = ["millenium.services.*", "millenium.repositories.*"]
  strict = true
  ```

  This override is in place from day 1 even though `services/` and `repositories/` do not yet exist — the contract is real the moment those packages arrive.

**`[tool.pytest.ini_options]`**

- `testpaths = ["tests"]`
- `asyncio_mode = "auto"`
- `addopts = "-ra --strict-markers"`
- Registered markers: `unit`, `integration`, `e2e`.

### 5.2 Makefile

Every target is self-describing via `uv run` — no manual `source .venv/bin/activate` required.

```make
.PHONY: setup lint format typecheck test test-all start stop docker ci-smoke

setup:      ## Install deps + pre-commit hooks
	uv sync --all-extras && pre-commit install

lint:       ## ruff check
	uv run ruff check .

format:     ## ruff format (write)
	uv run ruff format .

typecheck:  ## mypy on src/
	uv run mypy src

test:       ## unit tests only
	uv run pytest -m unit

test-all:   ## all tests
	uv run pytest

start:      ## run the API with reload
	uv run uvicorn millenium.main:app --reload

stop:       ## stop the API
	pkill -f "uvicorn millenium.main" || true

docker:     ## build dev image
	docker build -t millenium:dev .

ci-smoke:   ## locally mirror CI checks
	uv run ruff check . && uv run ruff format --check && uv run mypy src && uv run pytest -m unit
```

### 5.3 Pre-commit (`.pre-commit-config.yaml`)

Hooks (all pinned by rev/sha):

- **ruff** via the `astral-sh/ruff-pre-commit` mirror repo (pinned rev): `- ruff check --fix`, `- ruff format`.
- **mypy** as a local `language: system` hook, `entry: uv run mypy src`, `files: ^src/`, `pass_filenames: false`. Scoping is by the `files` regex, not by positional args.
- **gitleaks** via `gitleaks/gitleaks` repo (pinned rev): `--staged` + repo scan on commit.
- Standard hygiene (`pre-commit/pre-commit-hooks`, pinned rev): `trailing-whitespace`, `end-of-file-fixer`, `check-yaml`, `check-toml`, `check-added-large-files`, `mixed-line-ending`.

Single source of truth stays `pyproject.toml` — the ruff and mypy hooks read their config from there, not from `.pre-commit-config.yaml`.

### 5.4 `.gitignore` (extensions over PyCharm default)

Add: `.venv/`, `.mypy_cache/`, `.ruff_cache/`, `.pytest_cache/`, `*.egg-info/`, `dist/`, `build/`, `.env`, `.env.local`, `coverage.xml`, `.coverage`.

Note: `uv.lock` is **not** ignored — it is committed for reproducible installs.

### 5.5 `.env.example`

```
APP_NAME=millenium
ENV=local
# Each phase appends its own keys below. No real secrets in this file.
```

## 6. Application Code

### 6.1 `src/millenium/config.py`

Minimal `pydantic-settings.Settings`:

```python
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env", env_file_encoding="utf-8", extra="ignore"
    )

    app_name: str = "millenium"
    env: str = "local"


settings = Settings()
```

Each later phase extends `Settings` with its own fields (DB DSN, OpenSearch URL, LLM provider config, etc.).

### 6.2 `src/millenium/logging.py`

`structlog.configure` with a processor chain. Renderer is `JSONRenderer` when `settings.env != "local"`, else `ConsoleRenderer` for readable dev output. **No correlation-ID processor in Phase 0** — that arrives with Phase 1's middleware. Nothing in the `/health` path actually logs; this module only makes structured logging available to later code.

### 6.3 `src/millenium/main.py`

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

Phase 1 replaces the `/health` body with the aggregated downstream-health version (DB + OpenSearch). Phase 0's stub is intentional.

### 6.4 `tests/conftest.py`

- `client` fixture returning `fastapi.testclient.TestClient(app)` (sync — fine for Phase 0; async fixtures come with Phase 1's DB work).
- `log_capture` fixture wrapping `structlog`'s capture for future use.

### 6.5 `tests/unit/test_health.py`

The one required test. It carries the `@pytest.mark.unit` marker so `pytest -m unit` (used by `make test`) selects it; without the marker, the `--strict-markers` + `-m unit` combination would silently skip it.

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

## 7. Docker

Multi-stage, non-root, pinned digests.

**Stage `builder`** (`python:3.12-slim@sha256:<digest>`):

1. Install pinned `uv` (Astral's official installer, version pinned in Dockerfile).
2. Copy `pyproject.toml` + `uv.lock`.
3. `uv sync --frozen --no-dev --no-install-project` — runtime deps only, no test/lint tooling, no install of the project itself yet.
4. Copy `src/`.
5. `uv sync --frozen --no-dev` — now install the project into the venv.

**Stage `runtime`** (`gcr.io/distroless/python3-debian12:nonroot@sha256:<digest>`):

1. Copy `.venv/` from builder.
2. Copy application source.
3. `USER nonroot`.
4. `ENTRYPOINT [".venv/bin/uvicorn", "millenium.main:app", "--host", "0.0.0.0", "--port", "8000"]`.

**`.dockerignore`**: `.venv`, `.git`, `tests`, `__pycache__`, `.mypy_cache`, `.ruff_cache`, `.pytest_cache`, `.idea`, `.omo`, `.env`, `docs`, `*.md`.

**Pinning policy:** exact digests in both `FROM` lines. Automated bumping (Dependabot/Renovate) is out of scope for Phase 0; noted in ADR-0000 as future work.

`make docker` builds `millenium:dev`. No push, no deploy.

## 8. CI (`.github/workflows/ci.yml`)

Triggers: `push` and `pull_request` on `main`.

**Job `quality`** (`ubuntu-24.04`):

1. `actions/checkout@v<N>` (pinned).
2. `astral-sh/setup-uv@v<N>` (pinned), with cache enabled.
3. `uv sync --frozen --all-extras`.
4. `uv run ruff check .`
5. `uv run ruff format --check`
6. `uv run mypy src`
7. `uv run pytest -m unit`

**Job `docker`** (`ubuntu-24.04`, `needs: quality`):

1. `actions/checkout@v<N>`.
2. `docker build -t millenium:ci .` — validates the image compiles. No push, no deploy.

CI runs checks **directly** (not via `pre-commit-ci`). `pyproject.toml` is the single source of truth; pre-commit remains a local-DX convenience. README carries a CI status badge.

## 9. ADR-0000 — Toolchain Baseline

A short ADR recording the non-obvious choices: `uv` project mode, ruff rule set, mypy tiering via per-module overrides, **distroless final stage** (the one decision with a real operational tradeoff — no shell in prod — worth being on record), and the digest-pinning policy. Other ADRs listed in the roadmap (ADR-001 OpenSearch vs pgvector vs Qdrant, etc.) belong to their owning phases, not Phase 0.

## 10. Exit-Criteria Verification

| Roadmap exit criterion | How Phase 0 satisfies it |
|---|---|
| `make test` green on a fresh clone | `git clone ... && make setup && make test` -> `test_health_returns_ok` passes. Documented in README. |
| A deliberately broken commit fails CI | Verified manually: inject a type error or failing assertion on a throwaway branch, push, observe the `quality` job go red. The *capability* is what's verified — no pre-baked broken commit lives in `main`. |

## 11. Testing Strategy for Phase 0

Phase 0 ships exactly one test (`test_health_returns_ok`). The roadmap's broader testing doctrine (golden-set retrieval correctness, idempotent ingestion, every prompt-injection path) applies starting Phase 2 onward; none of it is reachable from Phase 0's empty shell. The testing *infrastructure* (pytest config, markers, fixtures, `TestClient`) is what Phase 0 establishes.

## 12. Cross-Cutting Requirements (Phase 0 applicability)

| Roadmap cross-cutting requirement | Phase 0 status |
|---|---|
| Type hints on public functions + tiered `mypy --strict` | **Active** — `[tool.mypy]` overrides configured from day 1. |
| Test what matters, not a coverage % | **Honored** — no vanity coverage target; the one test exists because `/health` is the only behavior. |
| `ruff check` + `ruff format --check` clean in CI | **Active.** |
| CI pipeline lint->typecheck->unit->...->build | **Partial** — lint->typecheck->unit->docker-build. Integration/eval/build-image gates come online in later phases. |
| Structured logging with correlation ID through every layer | **Partial** — structlog configured; correlation-ID middleware explicitly deferred to Phase 1 per roadmap. |
| Config via `pydantic-settings`, `.env.example` current | **Active.** |
| Conventional commits, one branch per phase, PR template | **Active** — `.github/pull_request_template.md` added; branch naming `phase-0/...`. |
| `/api/v1/...` versioning | **Not yet** — no endpoints exist beyond `/health`; versioning arrives with the first real router (Phase 3). |
| ADR for every non-trivial choice | **Active** — ADR-0000 (toolchain baseline). |
| Docker: multi-stage, non-root, pinned digests | **Active.** |
| Cost circuit breaker | **N/A** — no LLM calls in Phase 0. Wiring arrives in Phase 5. |

## 13. Risks & Mitigations

| Risk | Mitigation |
|---|---|
| `uv.lock` not committed -> non-reproducible setup | `.gitignore` does **not** exclude `uv.lock`; it is committed. CI uses `uv sync --frozen`. |
| distroless final stage breaks debugging (no shell) | Documented in ADR-0000; builder stage retained for debugging images when needed. |
| `requires-python = ">=3.12,<3.13"` blocks Python 3.13 adopters | Intentional — Docling/torch-adjacent deps may lag; widen in a later phase after validation. |
| mypy strict override on non-existent packages is silently a no-op | Verified by a later phase's first `services/` file — `make typecheck` will then enforce strict mode on it. Noted in ADR-0000. |
| Digest pinning creates maintenance burden | Accepted tradeoff; automated bumping deferred to Phase 10 (deployment) when there's a real cadence to attach it to. |

## 14. Open Items

None. All Phase 0 decisions are captured in section 3.

---

**Next step after user approval of this spec:** invoke the `writing-plans` skill to produce the implementation plan (step-by-step, with verification) that turns this design into the Phase 0 branch.
