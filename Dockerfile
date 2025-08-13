# ---------------------
# Stage 1: PHP Dependencies
# ---------------------
FROM composer:2.7 AS php_deps
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --prefer-dist --no-scripts --no-autoloader --no-interaction

# ---------------------
# Stage 2: Node Dependencies (React/Vite build)
# ---------------------
FROM node:20-alpine AS node_deps
WORKDIR /app

# Copy dependency manifests
COPY package.json package-lock.json ./

# Install JS dependencies
RUN npm ci

# Copy all frontend-related files
COPY resources ./resources
COPY vite.config.* ./
COPY tailwind.config.* ./
COPY postcss.config.* ./

# Run build (Vite output goes to /app/public/build)
RUN npm run build

# ---------------------
# Stage 3: Application
# ---------------------
FROM php:8.3-fpm-alpine AS app

WORKDIR /var/www

# Install required system dependencies & PHP extensions
RUN apk add --no-cache \
    git curl libzip-dev zip \
    libpng-dev jpeg-dev libwebp-dev freetype-dev \
    icu-dev libxml2-dev postgresql-dev mariadb-dev oniguruma-dev \
    nginx linux-headers \
 && docker-php-ext-install -j$(nproc) \
    pdo_mysql pdo_pgsql zip exif pcntl bcmath gd intl soap sockets opcache

# Install Composer
COPY --from=composer:2.7 /usr/bin/composer /usr/bin/composer

# Copy PHP dependencies
COPY --from=php_deps /app/vendor ./vendor

# Copy Node build output into Laravel public folder
COPY --from=node_deps /app/public/build ./public/build

# Copy application code
COPY . .

# Optimize autoload
RUN composer dump-autoload --optimize

# Set permissions for Laravel
RUN chown -R www-data:www-data storage bootstrap/cache \
 && chmod -R 775 storage bootstrap/cache

EXPOSE 9000
CMD ["php-fpm"]
