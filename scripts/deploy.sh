#!/usr/bin/env bash
# Publish site/ to the NGINX web root for rclone.micutu.com.
# Static files only: no reload is needed for content changes.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)/site/"
DEST="/var/www/rclone.micutu.com/"

[ -f "${SRC}index.html" ] && [ -f "${SRC}privacy.html" ] || { echo "site/ is incomplete" >&2; exit 1; }

sudo install -d -o root -g root -m 0755 "$DEST"
sudo rsync -rt --delete --delete-excluded --exclude='.*' \
  --chown=root:root --chmod=D0755,F0644 \
  "$SRC" "$DEST"

echo "Deployed to $DEST"
