#!/usr/bin/env bash
# Assemble only the runtime files. Build contexts and local credentials stay out.
set -euo pipefail
cd "$(dirname "$0")/.."
dest=${1:?Pass a new output directory}
: "${SHELF_REGISTRY:?}" "${SHELF_VERSION:?}"
mkdir "$dest"
mkdir "$dest"/{env,migrations,nginx,postgres}
cp compose.yaml .env.example init-env.sh init-env.ps1 README.md "$dest/"
cp env/empty.env "$dest/env/"
cp nginx/{nginx,server.local,proxy,messaging.disabled}.conf "$dest/nginx/"
cp postgres/init.sql "$dest/postgres/"
for service in user moderation; do
    cp "../UserAndModerationService/$service-service/migrations/000001_init.sql" "$dest/migrations/$service.sql"
done

{
    echo 'services:'
    for service in user moderation catalog collection community; do
        printf '  %s:\n    image: %s/%s:%s\n    platform: linux/amd64\n' "$service" "$SHELF_REGISTRY" "$service" "$SHELF_VERSION"
    done
} > "$dest/compose.override.yaml"
