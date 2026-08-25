#!/bin/bash
set -e

echo "Running start.sh - starting Nginx..."

systemctl enable nginx
systemctl restart nginx

echo "Nginx started."
