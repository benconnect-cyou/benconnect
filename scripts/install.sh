#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
node -e 'const [major, minor] = process.versions.node.split(".").map(Number); if (major !== 24 || minor < 11) process.exit(1)' ||
  { echo "Node.js 24.11 oder neuer innerhalb der 24er-Reihe ist erforderlich." >&2; exit 1; }
command -v pnpm >/dev/null || { echo "pnpm 10.32.1 ist erforderlich." >&2; exit 1; }
if [[ ! -f pnpm-lock.yaml ]]; then
  pnpm install --lockfile-only
fi
pnpm install --frozen-lockfile
pnpm db:generate
