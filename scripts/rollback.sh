#!/bin/bash
# Rollback to a previous release.
# Usage: ./rollback.sh            (lists available releases)
#        ./rollback.sh <sha>      (rolls back to given SHA)
set -euo pipefail

APP_NAME="ehi-app"
APP_DIR="/opt/$APP_NAME"

if [ $# -eq 0 ]; then
  echo "Available releases (most recent first):"
  ls -dt /opt/releases/*/ 2>/dev/null | sed 's|/opt/releases/||;s|/$||' | nl
  echo ""
  echo "Current release: $(readlink "$APP_DIR" | sed 's|/opt/releases/||')"
  echo "Usage: $0 <sha>"
  exit 0
fi

SHA=$1
TARGET="/opt/releases/$SHA"

if [ ! -d "$TARGET" ]; then
  echo "Error: release $SHA not found at $TARGET"
  exit 1
fi

echo "Rolling back to $SHA..."
ln -sfn "$TARGET" "$APP_DIR"
systemctl restart "$APP_NAME"
echo "Rolled back to $SHA"
