#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
: "${BACKUP_RECIPIENT:?Setze den öffentlichen age-Empfänger}"
target=${BACKUP_DIR:-backups}
mkdir -p -- "$target"
temp=$(mktemp "$target/.pending.XXXXXXXX")
trap 'rm -f -- "$temp"' EXIT
docker compose exec -T postgres pg_dump --format=custom -U benconnect benconnect |
  age -r "$BACKUP_RECIPIENT" -o "$temp"
test -s "$temp"
final="$target/benconnect-$(date -u +%Y%m%dT%H%M%SZ)-${temp##*.}.pgdump.age"
mv -- "$temp" "$final"
sha256sum -- "$final" > "$final.sha256"
printf 'Datenbankbackup geschrieben: %s\n' "$final"
