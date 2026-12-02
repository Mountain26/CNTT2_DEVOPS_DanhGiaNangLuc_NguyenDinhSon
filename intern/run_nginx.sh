#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
docker rm -f trang-gioi-thieu >/dev/null 2>&1 || true
docker run -d \
  --name trang-gioi-thieu \
  --restart unless-stopped \
  -p 8082:80 \
  -v "${SCRIPT_DIR}/site:/usr/share/nginx/html:ro" \
  nginx:1.27-alpine
