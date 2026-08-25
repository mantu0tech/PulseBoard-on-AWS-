#!/bin/bash
set -e

echo "Running install.sh - configuring Nginx..."

# Ensure nginx is installed (idempotent)
if ! command -v nginx &> /dev/null; then
  apt-get update -y
  apt-get install -y nginx
fi

# Point nginx default site to our deployed app folder
cat > /etc/nginx/sites-available/default << 'EOF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/www/pulseboard;
    index index.html;

    server_name _;

    location / {
        try_files $uri $uri/ =404;
    }
}
EOF

echo "Nginx configuration updated."
