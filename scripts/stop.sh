#!/bin/bash
# BeforeInstall hook - stop nginx if running so files can be replaced cleanly
# Must not fail the deployment on the very first run, when nginx may not exist yet

if systemctl list-unit-files | grep -q nginx.service; then
  echo "Stopping Nginx (if running)..."
  systemctl stop nginx || true
else
  echo "Nginx not yet installed - skipping stop step (first deployment)."
fi
