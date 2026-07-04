#!/bin/bash

SOCKET=/run/mysqld/mysqld.sock

DB_ROOT_PWD=$(cat /run/secrets/db_root_password)
DB_USER_PWD=$(cat /run/secrets/db_password)

mysql_install_db --user=mysql --datadir=/var/lib/mysql

mysqld --user=mysql --datadir=/var/lib/mysql --skip-networking --socket="$SOCKET" &

until mysqladmin --socket="$SOCKET" ping; do
    sleep 1
done

mysql --socket="$SOCKET" -u root <<EOF
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('${DB_ROOT_PWD}');
CREATE DATABASE ${MYSQL_DATABASE};
CREATE USER '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_USER_PWD}';
GRANT ALL PRIVILEGES ON ${MYSQL_DATABASE}.* TO '${MYSQL_USER}'@'%';
FLUSH PRIVILEGES;
EOF

mysqladmin --socket="$SOCKET" -u root -p"${DB_ROOT_PWD}" shutdown

exec mysqld --user=mysql --datadir=/var/lib/mysql --socket="$SOCKET"