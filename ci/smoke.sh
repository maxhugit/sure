#!/usr/bin/env bash
set -euo pipefail
image=$1
net=sure-test-$RANDOM-$$
trap 'docker rm -fv "$net-pg" "$net-redis" >/dev/null 2>&1 || true; docker network rm "$net" >/dev/null 2>&1 || true' EXIT
docker network create --internal "$net" >/dev/null
docker run -d --network "$net" --name "$net-pg" -e POSTGRES_PASSWORD=temporary postgres:16-alpine
docker run -d --network "$net" --name "$net-redis" redis:7-alpine
for i in {1..30}; do docker exec "$net-pg" pg_isready -U postgres && break; sleep 1; done
docker run --rm --network "$net" -e DB_HOST="$net-pg" -e DB_PORT=5432 -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=temporary -e POSTGRES_DB=sure_check \
  -e REDIS_URL="redis://$net-redis:6379/0" -e SELF_HOSTED=true -e SECRET_KEY_BASE="$(openssl rand -hex 64)" \
  -v "$PWD/ci/render.rb:/tmp/render.rb:ro" "$image" bash -ec 'bin/rails db:prepare && bin/rails runner /tmp/render.rb'
