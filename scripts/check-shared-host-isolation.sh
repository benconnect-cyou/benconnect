#!/usr/bin/env bash
set -euo pipefail

# Run on the shared nginx host before and after a BenConnect deployment.
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
beeps_http=/etc/nginx/sites-enabled/beeps-http
beeps_https=/etc/nginx/sites-enabled/beeps-https
benconnect_config=/etc/nginx/sites-enabled/benconnect-preview
classroom_config=/etc/nginx/sites-enabled/benconnect-classrooms

for config in "$beeps_http" "$beeps_https" "$benconnect_config"; do
  if [[ ! -f "$config" ]]; then
    echo "Missing active nginx config: $config" >&2
    exit 1
  fi
done

if ! grep -Fq 'server_name beeps.finders.page;' "$beeps_http" ||
   ! grep -Fq 'server_name beeps.finders.page;' "$beeps_https" ||
   ! grep -Fq 'proxy_pass http://127.0.0.1:31876;' "$beeps_https"; then
  echo 'Beeps nginx host or upstream changed' >&2
  exit 1
fi

if ! grep -Fq 'server_name benconnect.cyou;' "$benconnect_config" ||
   ! grep -Fq 'proxy_pass http://127.0.0.1:31900;' "$benconnect_config"; then
  echo 'BenConnect nginx host or upstream changed' >&2
  exit 1
fi

if grep -Eq 'beeps\.finders\.page|127\.0\.0\.1:31876' \
  "$benconnect_config" "$repo_root/infrastructure/nginx/benconnect.conf"; then
  echo 'BenConnect nginx config refers to the Beeps host or upstream' >&2
  exit 1
fi

if [[ -f "$classroom_config" ]]; then
  if ! grep -Fq 'server_name klassen.benconnect.cyou *.klassen.benconnect.cyou;' "$classroom_config" ||
     ! grep -Fq 'proxy_pass http://127.0.0.1:31900;' "$classroom_config" ||
     grep -Eq 'beeps\.finders\.page|127\.0\.0\.1:31876' "$classroom_config"; then
    echo 'Classroom nginx config overlaps with Beeps or uses the wrong upstream' >&2
    exit 1
  fi
fi

pages_config=/etc/nginx/sites-enabled/benconnect-pages
if [[ -f "$pages_config" ]]; then
  if ! grep -Fq 'server_name *.pages.finders.page;' "$pages_config" ||
     ! grep -Fq 'proxy_pass http://127.0.0.1:31900;' "$pages_config" ||
     grep -v '^[[:space:]]*#' "$pages_config" | grep -Eq 'beeps\.finders\.page|127\.0\.0\.1:31876|default_server'; then
    echo 'Tutor pages nginx config overlaps with Beeps or uses the wrong upstream' >&2
    exit 1
  fi
fi

nginx -t
curl --fail --silent --show-error --output /dev/null --max-time 10 \
  --resolve beeps.finders.page:443:127.0.0.1 https://beeps.finders.page/
curl --fail --silent --show-error --output /dev/null --max-time 10 \
  http://127.0.0.1:31876/
curl --fail --silent --show-error --output /dev/null --max-time 10 \
  --resolve benconnect.cyou:443:127.0.0.1 https://benconnect.cyou/

if [[ -f "$classroom_config" ]]; then
  classroom_status=$(curl --silent --show-error --output /dev/null --write-out '%{http_code}' \
    --max-time 10 --resolve unknown-class-isolation-check.klassen.benconnect.cyou:443:127.0.0.1 \
    https://unknown-class-isolation-check.klassen.benconnect.cyou/)
  if [[ "$classroom_status" != 404 ]]; then
    echo "Unknown classroom host returned $classroom_status instead of 404" >&2
    exit 1
  fi
fi

echo 'Shared-host isolation check passed: Beeps, BenConnect and classrooms use separate hosts and the expected upstreams.'
