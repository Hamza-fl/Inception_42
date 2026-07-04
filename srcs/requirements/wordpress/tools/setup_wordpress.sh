#!/bin/bash

WP_PATH="/var/www/html"
DB_PWD=$(cat /run/secrets/db_password)
WP_ADMIN_PWD=$(sed -n '1p' /run/secrets/wp_credentials)
WP_USER_PWD=$(sed -n '2p' /run/secrets/wp_credentials)

until nc -z mariadb 3306; do
    sleep 1
done

if [ ! -f "$WP_PATH/wp-config.php" ]; then
    wget -q https://wordpress.org/latest.tar.gz -O /tmp/wordpress.tar.gz
    tar -xzf /tmp/wordpress.tar.gz -C /tmp
    rm /tmp/wordpress.tar.gz
    cp -rn /tmp/wordpress/* "$WP_PATH"
    rm -rf /tmp/wordpress

    cat > "$WP_PATH/wp-config.php" << EOF
<?php
define('DB_NAME', '${WORDPRESS_DB_NAME}');
define('DB_USER', '${WORDPRESS_DB_USER}');
define('DB_PASSWORD', '${DB_PWD}');
define('DB_HOST', '${WORDPRESS_DB_HOST}');
define('DB_CHARSET', 'utf8');
define('DB_COLLATE', '');

\$table_prefix = '${WORDPRESS_TABLE_PREFIX:-wp_}';

define('WP_DEBUG', false);

if ( !defined('ABSPATH') )
    define('ABSPATH', __DIR__ . '/');

require_once ABSPATH . 'wp-settings.php';
EOF
fi

wp core install \
    --url="https://${DOMAIN_NAME}" \
    --title="${WP_TITLE}" \
    --admin_user="${WP_ADMIN_USER}" \
    --admin_password="${WP_ADMIN_PWD}" \
    --admin_email="${WP_ADMIN_EMAIL}" \
    --skip-email \
    --allow-root \
    --path="$WP_PATH"

wp user create "${WP_USER}" "${WP_USER_EMAIL}" \
    --role=editor \
    --user_pass="${WP_USER_PWD}" \
    --allow-root \
    --path="$WP_PATH"

find "$WP_PATH" -type d -exec chmod 750 {} \;
find "$WP_PATH" -type f -exec chmod 640 {} \;
chown -R www-data:www-data "$WP_PATH"

exec php-fpm7.4 -F