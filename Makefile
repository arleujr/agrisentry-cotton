.PHONY: up down logs ps migrate seed test test-frontend test-backend clean

up:
	docker compose up --build -d

down:
	docker compose down

logs:
	docker compose logs -f --tail=200

ps:
	docker compose ps

migrate:
	docker compose run --rm migrate

seed:
	docker compose run --rm seed

test: test-frontend test-backend

test-frontend:
	cd frontend && npm ci && npm run check

test-backend:
	cd backend && python -m pip install -e ".[dev]" && pytest -q && ruff check app tests

clean:
	docker compose down -v --remove-orphans
