#!/usr/bin/env bash
set -euo pipefail
k3d cluster create nexus --agents 2 --k3s-arg '--disable=traefik@server:*'
for service in inventory order; do
  docker build --build-arg SERVICE="$service-api" -t "nexus/$service:dev" services
done
docker build -t nexus/frontend:dev services/frontend
k3d image import -c nexus nexus/inventory:dev nexus/order:dev nexus/frontend:dev
