FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --prefer-dist --no-interaction --no-scripts --no-progress

FROM php:8.3-fpm-bookworm
RUN apt-get update \
    && apt-get install -y --no-install-recommends ffmpeg nginx libicu-dev \
    && docker-php-ext-install opcache intl \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/nginx/sites-enabled/default

COPY docker/php.ini /usr/local/etc/php/conf.d/app.ini
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY docker/entrypoint.sh /entrypoint.sh
COPY --from=vendor /app/vendor /app/vendor
COPY . /app
WORKDIR /app
RUN chmod +x /entrypoint.sh \
    && mkdir -p var/cache var/log var/tmp \
    && chown -R www-data:www-data var

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD php -r "exit(str_contains((string)@file_get_contents('http://127.0.0.1:8080/api/health'), 'ok')?0:1);"
ENTRYPOINT ["/entrypoint.sh"]
