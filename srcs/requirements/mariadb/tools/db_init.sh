#!/bin/bash
set -e

SOCKET=/run/mysqld/mysqld.sock

if [ ! -d /var/lib/mysql/mysql ]; then
    mysql_install_db --user=mysql --datadir=/var/lib/mysql >/dev/null

    mysqld --user=mysql --datadir=/var/lib/mysql --skip-networking --socket="$SOCKET" &

    until mysqladmin --socket="$SOCKET" ping >/dev/null 2>&1; do
        sleep 1
    done

mysql --socket="$SOCKET" -u root <<EOF
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('${MYSQL_ROOT_PASSWORD}');
CREATE DATABASE IF NOT EXISTS ${MYSQL_DATABASE};
CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${MYSQL_PASSWORD}';
GRANT ALL PRIVILEGES ON ${MYSQL_DATABASE}.* TO '${MYSQL_USER}'@'%';
FLUSH PRIVILEGES;
EOF

    mysqladmin --socket="$SOCKET" -u root -p"${MYSQL_ROOT_PASSWORD}" shutdown
fi

exec mysqld --user=mysql --datadir=/var/lib/mysql --socket="$SOCKET"