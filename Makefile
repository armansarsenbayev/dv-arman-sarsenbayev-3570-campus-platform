.PHONY: venv test lint fmt shellcheck tf-fmt gitleaks check build up down logs

# Python 3.12 (WSL has 3.14, which breaks psycopg-binary): system python3.12 or one installed by uv
PY ?= $(shell command -v python3.12 2>/dev/null || $(HOME)/.local/bin/uv python find 3.12 2>/dev/null)

venv:
	$(PY) -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt

test:
	.venv/bin/pytest -q

lint:
	.venv/bin/ruff check . && .venv/bin/ruff format --check .

fmt:
	.venv/bin/ruff format . && .venv/bin/ruff check --fix .
	terraform fmt -recursive infra

shellcheck:
	@files=$$(git ls-files '*.sh' '*.sh.tftpl' | grep -v '\.tftpl$$'); [ -z "$$files" ] || shellcheck $$files

tf-fmt:
	@[ ! -d infra ] || terraform fmt -check -recursive infra

gitleaks:
	gitleaks detect --source . --config .gitleaks.toml --redact --exit-code 1

# run before every commit
check: lint test shellcheck tf-fmt gitleaks

build:
	docker build --provenance=false -t campus-app:dev .

up:
	docker compose up --build -d

down:
	docker compose down

logs:
	docker compose logs -f app
