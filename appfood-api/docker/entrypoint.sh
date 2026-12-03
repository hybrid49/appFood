#!/bin/sh
set -eu
mkdir -p /app/var/cache /app/var/log /app/var/tmp
chown -R www-data:www-data /app/var
php-fpm -D
exec nginx -g 'daemon off;'
