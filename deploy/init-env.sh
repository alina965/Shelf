#!/bin/sh
# Run from the directory containing compose.yaml. Never replace existing credentials.
set -eu
umask 077
if [ -e .env ]; then
    echo "Keeping the existing .env"
    exit 0
fi

set -C
while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
        MESSAGING_DB_PASSWORD=|'#'*) ;;
        POSTGRES_PASSWORD=|*_DB_PASSWORD=|USER_JWT_SECRET=|*_TOKEN=)
            value=$(od -An -N32 -tx1 /dev/urandom | tr -d '[:space:]')
            [ "${#value}" -eq 64 ] || exit 1
            line="$line$value"
            ;;
    esac
    printf '%s\n' "$line"
done < .env.example > .env
echo "Created .env"
