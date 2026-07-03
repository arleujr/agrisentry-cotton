#!/usr/bin/env bash
set -Eeuo pipefail

[[ -f .env ]] || cp .env.example .env
[[ -f backend/.env ]] || cp backend/.env.example backend/.env
[[ -f frontend/.env.local ]] || cp frontend/.env.example frontend/.env.local

docker compose up --build -d
docker compose ps

echo "Frontend: http://localhost:5173"
echo "Swagger:  http://localhost:8000/docs"
