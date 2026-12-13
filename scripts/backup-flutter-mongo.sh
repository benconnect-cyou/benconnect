#!/usr/bin/env bash
set -euo pipefail

backup_dir=/var/backups/benconnect-flutter
install -d -m 0700 "$backup_dir"
archive="$backup_dir/mongo-$(date -u +%Y%m%dT%H%M%SZ).archive.gz"
temporary=$(mktemp "$backup_dir/.mongo-XXXXXXXX.gz")
avatar_archive="${archive/mongo-/avatars-}"
avatar_temporary=$(mktemp "$backup_dir/.avatars-XXXXXXXX.gz")
trap 'rm -f "$temporary" "$avatar_temporary"' EXIT

docker exec benconnect-flutter-mongo-1 sh -c \
  'mongodump --quiet --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db grouply --archive --gzip' \
  > "$temporary"
gzip -t "$temporary"
chmod 0600 "$temporary"
mv "$temporary" "$archive"
docker cp benconnect-flutter-web-1:/app/flutter_app/docs/uploads/avatars - | gzip > "$avatar_temporary"
gzip -t "$avatar_temporary"
chmod 0600 "$avatar_temporary"
mv "$avatar_temporary" "$avatar_archive"
find "$backup_dir" -maxdepth 1 -type f -name 'mongo-*.archive.gz' -mtime +7 -delete
find "$backup_dir" -maxdepth 1 -type f -name 'avatars-*.archive.gz' -mtime +7 -delete
