# millenium

[![CI](https://github.com/AnnthomyGILLES/millenium/actions/workflows/ci.yml/badge.svg)](https://github.com/AnnthomyGILLES/millenium/actions/workflows/ci.yml)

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
2. A deliberately broken commit fails CI — verify by push a throwaway branch with an injected type error and observing the `quality` job go red.

## Architecture

See `docs/superpowers/specs/2026-06-28-phase0-scaffolding-design.md` for the Phase 0 design and `docs/adr/` for decisions.
