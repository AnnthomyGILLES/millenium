# ADR-0000: Toolchain baseline

- **Status:** Accepted
- **Date:** 2026-06-28
- **Phase:** 0

## Context

Phase 0 establishes the toolchain every later phase inherits. Several choices have non-obvious tradeoffs, and several others were revised during implementation when reality contradicted the original plan. This ADR records the decisions as built, including the revisions.

## Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Package manager | `uv` 0.11.7 (project mode) | Fast resolution, single tool for venv + deps + lock. `uv run` makes Makefile targets self-describing — no manual activation. |
| Build backend | `hatchling` | Required for `uv sync` to install the `millenium` project into the venv. Added during Task 1 when the initial `pyproject.toml` omitted `[build-system]` and the package failed to import. |
| Linter/formatter | `ruff` 0.15.20 (rule set: E, F, W, I, N, UP, B, S, ANN, RUF) | Replaces flake8 + isort + black + pyupgrade in one fast tool. `D` (docstrings) deferred — not a Phase 0 concern. `TAN` (f-string debugging) removed during Task 2 — selector not present in ruff 0.15 stable. |
| Type checker tiering | `pyproject.toml` per-module overrides + `mypy_path = "src"` + `py.typed` marker | Single source of truth. `strict = true` on `millenium.services.*` and `millenium.repositories.*`; lenient elsewhere. `mypy_path` and the PEP 561 `py.typed` marker were added during Task 3 to stop mypy resolving imports to the installed wheel (which lacks the marker) and reporting spurious `[import-untyped]` errors. Override is dormant in Phase 0 — the two packages don't exist yet — and activates the moment they do. |
| Secrets scanner | `gitleaks` | Git-history aware, fast, broadly adopted. |
| Test framework | `pytest` + `pytest-asyncio`, markers `unit`/`integration`/`e2e` | `--strict-markers` + `-m unit` selection requires tests to carry the marker; `test_health_returns_ok` carries `@pytest.mark.unit`. |
| Logging | `structlog` (JSON renderer outside `local`, console in `local`) | Correlation-ID middleware deliberately deferred to Phase 1 per the spec. `merge_contextvars` wired now so Phase 1 only adds the middleware. |
| Container runtime stage | `python:3.12-slim`, explicit non-root user (uid 10001) | Multi-stage build; builder and runtime share the same base so the venv's python symlinks resolve. See "Container base revision" below. |
| Base image pinning | Digest-pinned `FROM` lines; `uv.lock` pins Python deps | `uv.lock` committed (not gitignored). Automated digest bumping (Dependabot/Renovate) deferred to Phase 10. |
| CI | GitHub Actions, direct invocation of ruff/mypy/pytest | `pyproject.toml` is the single source of truth; CI runs tools directly rather than via `pre-commit-ci`. No untrusted input (issue titles, PR bodies, commit messages) appears in any `run:` step. |
| Python version | `>=3.12,<3.13` | Mature support across LiteLLM, LangGraph, async SQLAlchemy 2, Docling. Upper cap intentional — Docling/torch-adjacent deps may lag on 3.13; widen in a later phase after validation. |

## Container base revision (plan correction)

The original Phase 0 design and plan specified `gcr.io/distroless/python3-debian12:nonroot` as the runtime base, chosen for the smallest practical attack surface (no shell, no package manager).

During Task 6 implementation this was found to be unworkable:

1. **Version mismatch.** `gcr.io/distroless/python3-debian12` ships Python **3.11** (Debian 12 / Bookworm's default python3). This project requires Python 3.12. There is no official distroless python3.12 image — distroless follows each Debian release's default python3, and Bookworm's is 3.11.
2. **Venv non-portability.** Even ignoring the version mismatch, a `.venv` built in `python:3.12-slim` (python at `/usr/local/bin/python3.12`) is not portable to a different base where python lives at a different path. The venv's `bin/python` symlink breaks and uvicorn cannot start (observed: container exits 255, no logs).

Reverted to `python:3.12-slim` for both builder and runtime stages, with an explicit `nonroot` user (uid 10001) created in the runtime. This satisfies the cross-cutting requirement (multi-stage, non-root, digest-pinned). The smoke test confirms it serves `/health` correctly.

### Revisit path for distroless

If a smaller runtime surface is later worth the effort, the viable approaches are:

- Wait for / switch to a Debian release whose default python3 is 3.12+ (Debian 13 Trixie ships 3.12), then use `gcr.io/distroless/python3-debian13:nonroot`.
- Use `uv pip install --target /app/deps` (no venv) and run via the distroless image's `/usr/bin/python3` with `PYTHONPATH=/app/deps`. Avoids venv-symlink portability entirely at the cost of a slightly different install workflow.
- Build a custom distroless-style image with python 3.12 baked in.

Defer the decision to a phase where image size or attack surface becomes a measured constraint, not a premature one.

## Consequences

- A shell is present in the production image (python:3.12-slim includes `/bin/sh`). This is the accepted tradeoff for using the same base as the builder and keeping the venv portable. The `nonroot` user limits privilege; Phase 9 (security) may further restrict via a read-only filesystem, dropped capabilities, and seccomp.
- The mypy strict tier is a forward contract; it does not bite until `services/` or `repositories/` is created. The first file added to either package must satisfy `mypy --strict`.
- Digest pinning means base-image and action updates are manual until Phase 10 wires automated bumping.
- `hatchling` is a build-time dependency; it is pulled automatically via `[build-system] requires` and is not a runtime dep.

## Alternatives considered

- **Poetry / Hatch (as project manager):** rejected — `uv` already chosen by the roadmap.
- **Full Python image (`python:3.12`) as final stage:** rejected — larger than necessary; `slim` is sufficient and smaller.
- **Alpine final stage:** rejected — musl libc breaks wheels for Docling/torch-adjacent libs expected in Phase 2.
- **`pre-commit-ci` for cloud hooks:** rejected — duplicates config; direct CI invocation keeps `pyproject.toml` as the single source of truth.
