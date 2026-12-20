#!/bin/sh
# Run from the directory containing compose.yaml. Never replace existing credentials.
set -eu
umask 077

generate_token() {
    value=$(od -An -N32 -tx1 /dev/urandom | tr -d '[:space:]')
    [ "${#value}" -eq 64 ] || return 1
    printf '%s' "$value"
}

if [ -e .env ]; then
    for key in CATALOG_USER_TOKEN COLLECTION_USER_TOKEN COLLECTION_CATALOG_TOKEN CATALOG_COLLECTION_TOKEN; do
        if ! grep -Eq "^[[:blank:]]*(export[[:blank:]]+)?${key}[[:blank:]]*=" .env; then
            value=$(generate_token)
            printf '\n%s=%s\n' "$key" "$value" >> .env
            printf 'Added %s to .env\n' "$key"
        fi
    done
    echo "Keeping the existing .env"
    exit 0
fi

set -C
while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
        MESSAGING_DB_PASSWORD=|'#'*) ;;
        POSTGRES_PASSWORD=|*_DB_PASSWORD=|USER_JWT_SECRET=|*_TOKEN=)
            value=$(generate_token)
            line="$line$value"
            ;;
    esac
    printf '%s\n' "$line"
done < .env.example > .env
echo "Created .env"
