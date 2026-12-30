#!/usr/bin/env bash
set -euo pipefail

# Cleanly stops and uninstalls Pause.app from /Applications on macOS.
# Pass --reset-data to also delete saved preferences and counts.

APP_PATH="/Applications/Pause.app"
BUNDLE_ID="app.pause.reminder"

if pgrep -x "Pause" >/dev/null 2>&1; then
  echo "Stopping Pause..."
  pkill -x "Pause" || true
  sleep 1
fi

if [[ -d "${APP_PATH}" ]]; then
  rm -rf "${APP_PATH}"
  echo "Removed ${APP_PATH}."
else
  echo "${APP_PATH} not found."
fi

if [[ "${1:-}" == "--reset-data" ]]; then
  defaults delete "${BUNDLE_ID}" >/dev/null 2>&1 || true
  echo "Cleared preferences for ${BUNDLE_ID}."
fi

echo "Uninstall complete."
