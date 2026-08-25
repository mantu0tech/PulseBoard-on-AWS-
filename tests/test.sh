#!/bin/bash
# Simple smoke tests for PulseBoard static site
# Exits non-zero if any check fails, which will fail the CodeBuild stage

set -e

echo "Running PulseBoard tests..."

FILES=("index.html" "style.css" "script.js")

for f in "${FILES[@]}"; do
  if [ ! -f "$f" ]; then
    echo "FAIL: Missing required file -> $f"
    exit 1
  else
    echo "PASS: Found $f"
  fi
done

# Basic HTML sanity check - must contain <html> and </html>
if ! grep -q "<html" index.html || ! grep -q "</html>" index.html; then
  echo "FAIL: index.html does not look like valid HTML"
  exit 1
else
  echo "PASS: index.html structure looks valid"
fi

# Basic JS sanity check - must contain function keyword
if ! grep -q "function" script.js; then
  echo "FAIL: script.js does not contain any function"
  exit 1
else
  echo "PASS: script.js contains JS logic"
fi

echo "All tests passed."
