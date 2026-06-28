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
