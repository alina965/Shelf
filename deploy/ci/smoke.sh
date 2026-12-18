#!/usr/bin/env bash
# Run against an isolated copy of the exact bundle that will be uploaded.
set -euo pipefail
cd "${1:?Pass the test bundle directory}"
export COMPOSE_PROJECT_NAME="shelf-smoke-$$-$RANDOM" GATEWAY_PORT=0
compose=(docker compose -p "$COMPOSE_PROJECT_NAME" -f compose.yaml -f compose.override.yaml)

cleanup() {
    if (( $? != 0 )); then
        "${compose[@]}" ps -a || true
    fi
    "${compose[@]}" down -v --timeout 5
}

check_http() {
    local path=$1 expected=$2 status
    for ((attempt=1; attempt<=45; attempt++)); do
        status=$(curl --silent --max-time 5 --output /dev/null --write-out '%{http_code}' "$base$path" || true)
        if [[ $status == "$expected" ]]; then
            echo "$path -> $status"
            return
        fi
        sleep 2
    done
    echo "Expected HTTP $expected from $path, got $status" >&2
    return 1
}

check_stack() {
    "${compose[@]}" up -d --no-build --pull never
    "${compose[@]}" exec -T nginx nginx -t
    base="http://$("${compose[@]}" port nginx 8080)"
    check_http /healthz 200
    check_http '/api/v1/users?q=shelf' 200
    check_http /api/v1/moderation/catalog-submissions 401
    check_http /api/v1/catalog/categories 200
    check_http /api/v1/users/00000000-0000-0000-0000-000000000001/collections 200
    check_http /api/v1/communities 200
    check_http /internal/auth/introspect 404

    for pair in user:users moderation:catalog_review_audit catalog:categories collection:collections community:communities; do
        echo "Checking schema for ${pair%:*}"
        "${compose[@]}" exec -T postgres psql -X -v ON_ERROR_STOP=1 -U postgres \
            -d "${pair%:*}_db" -c "SELECT 1 FROM public.${pair#*:} LIMIT 0" >/dev/null
    done
}

"${compose[@]}" config --quiet
trap cleanup EXIT
check_stack
echo "Checking repeat deployment with existing database volumes"
"${compose[@]}" down --timeout 5
check_stack
