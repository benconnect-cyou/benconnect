#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $# == 2 ]] || { echo "Aufruf: restore.sh DATEI AGE-IDENTITÄT" >&2; exit 1; }
archive=$1
identity=$2
: "${RESTORE_DATABASE_URL:?Setze die URL einer neuen, isolierten Wiederherstellungsdatenbank}"
[[ ${RESTORE_CONFIRM:-} == isolated-empty-database ]] || { echo "Isoliertes, leeres Ziel bestätigen." >&2; exit 1; }
sha256sum --check -- "$archive.sha256"
umask 077
dump=$(mktemp)
trap 'rm -f -- "$dump"' EXIT
age -d -i "$identity" -o "$dump" "$archive"
pg_restore --list "$dump" >/dev/null
pg_restore --exit-on-error --single-transaction --no-owner --no-privileges --dbname="$RESTORE_DATABASE_URL" "$dump"
