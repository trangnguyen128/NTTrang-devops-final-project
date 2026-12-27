#!/usr/bin/env bash
set -euo pipefail
umask 077

# Validate image tag
if [[ $# -ne 1 || ! $1 =~ ^sha-[0-9a-f]{12}-(b[0-9]+|gha[0-9]+-a[0-9]+)$ ]]; then
    echo "Invalid image tag"
    exit 1
fi

NEW_TAG="$1"

cd /home/ubuntu/projects/NTTrang-devops-final-project

# Prevent concurrent deployments
exec 9>"$HOME/.capstone-deploy.lock"
flock -n 9

# Get the currently running version
OLD_BACKEND=$(docker inspect --format '{{.Config.Image}}' \
    "$(docker compose ps -q backend)")

OLD_FRONTEND=$(docker inspect --format '{{.Config.Image}}' \
    "$(docker compose ps -q frontend)")

OLD_TAG="${OLD_BACKEND##*:}"

if [[ "$OLD_BACKEND" != "trangnguyen128/capstone-mern-backend:$OLD_TAG" ||
      "$OLD_FRONTEND" != "trangnguyen128/capstone-mern-frontend:$OLD_TAG" ]]; then
    echo "Current image versions do not match"
    exit 1
fi

echo "Current version: $OLD_TAG"
echo "New version: $NEW_TAG"

# Verify .env is ignored and prepare version file
git check-ignore -q .env
test ! -L .env

TMP_ENV=$(mktemp .env.deploy.XXXXXX)
trap 'rm -f "$TMP_ENV"' EXIT

if [[ -f .env ]]; then
    awk '!/^[[:space:]]*(export[[:space:]]+)?APP_IMAGE_TAG[[:space:]]*=/' \
        .env > "$TMP_ENV"
fi

printf '\nAPP_IMAGE_TAG=%s\n' "$NEW_TAG" >> "$TMP_ENV"

# Download new images from Docker Hub
APP_IMAGE_TAG="$NEW_TAG" docker compose pull backend frontend

# Deploy function
deploy() {
    APP_IMAGE_TAG="$1" docker compose up -d \
        --no-build --no-deps --pull never \
        --wait --wait-timeout 120 backend frontend
}

# Basic health check
health_check() {
  local attempt status

  for attempt in {1..6}; do
    echo "Health check attempt $attempt/6"

    if ! curl -fsS --connect-timeout 3 --max-time 5 \
      -o /dev/null http://127.0.0.1:3000/; then
      echo "Frontend check failed"

    elif ! status=$(curl -sS --connect-timeout 3 \
      --max-time 5 -o /dev/null -w '%{http_code}' \
      http://127.0.0.1:8000/); then
      echo "Backend connection failed"

    elif [[ ! "$status" =~ ^[234][0-9]{2}$ ]]; then
      echo "Backend unexpected HTTP status: $status"

    elif ! curl -fsS --connect-timeout 5 --max-time 10 \
      -o /dev/null https://mern.nguyentrangdevops.com; then
      echo "Website HTTPS check failed"

    else
      echo "All health checks passed"
      return 0
    fi

    if (( attempt < 6 )); then
      sleep 2
    fi
  done

  return 1
}

# Deploy and rollback if necessary
if deploy "$NEW_TAG" && health_check && mv "$TMP_ENV" .env; then
    echo "Deployment successful: $NEW_TAG"
else
    echo "Deployment failed. Rolling back to $OLD_TAG"

    if deploy "$OLD_TAG" && health_check; then
        echo "Rollback successful"
    else
        echo "Rollback failed. Manual intervention required."
    fi

    exit 1
fi