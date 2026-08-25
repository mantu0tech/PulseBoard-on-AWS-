#!/bin/bash
set -e

echo "Running validate.sh - checking site health..."

sleep 3

STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/)

if [ "$STATUS" -eq 200 ]; then
  echo "ValidateService PASSED - site returned HTTP $STATUS"
  exit 0
else
  echo "ValidateService FAILED - site returned HTTP $STATUS"
  exit 1
fi
