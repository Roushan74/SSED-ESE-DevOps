#!/usr/bin/env bash
set -e

REGISTRY="$1:5000"

sudo docker network create app-net

sudo docker run -d --name postgres \
  --network app-net \
  --restart unless-stopped \
  --env-file "$HOME/taskflow.env" \
  -v "$HOME/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
  -v taskflow-db:/var/lib/postgresql/data \
  postgres:16-alpine

sudo docker run -d --name redis \
  --network app-net \
  --restart unless-stopped \
  redis:7-alpine

until sudo docker exec postgres sh -c 'pg_isready -U "$POSTGRES_USER"'; do
  sleep 3
done

sudo docker run -d --name backend \
  --network app-net \
  --restart unless-stopped \
  --env-file "$HOME/taskflow.env" \
  "$REGISTRY/ssed-backend:1.0.0"

sudo docker run -d --name frontend \
  --network app-net \
  --restart unless-stopped \
  -p 80:80 \
  "$REGISTRY/ssed-frontend:1.0.0"
