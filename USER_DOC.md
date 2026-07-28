User Documentation

This document is written for an end user or administrator of the Inception
project. It assumes no knowledge of Docker; it only explains what the stack
does, how to start/stop it, how to access the site, where the credentials live,
and how to verify everything is healthy.

1. What this project provides

Inception runs a personal WordPress website inside Docker containers. From the
user's point of view there is a single website:

  Service     What it gives the user
  WordPress   The actual website (public pages + admin panel)
  MariaDB     The database that stores the site's content and users
  nginx       The front door: handles HTTPS and routes traffic securely

Only one port is exposed to the outside world: 443 TCP (HTTPS). Everything
else (MariaDB, PHP-FPM) lives on an internal Docker network and is not
reachable from the host.

The website content and database are persistent: stopping or rebuilding the
containers does not erase your posts, your users, or your settings.

2. Requirements

- A Linux machine (the project is designed for a VM at 42) with:
    - Docker Engine
    - Docker Compose v2 (docker compose ...)
- The hostname hfalati.42.fr resolving to the machine's local IP. On the
  machine itself you can add to /etc/hosts:
    127.0.0.1   hfalati.42.fr
- A free TCP port 443 on the host.

3. Starting and stopping the project

All commands are run from the root of the project (the folder that contains
the Makefile).

Start the stack

  make

This will:
  1. Create the data folders ~/data/mariadb and ~/data/wordpress if they do
     not already exist.
  2. Build the three Docker images (nginx, wordpress, mariadb).
  3. Start the containers in the background (-d, detached).

The first run can take a few minutes because the images are built from scratch
and WordPress is downloaded.

Stop the stack

  make down

The containers are stopped and removed, but the images and the data in ~/data/
are kept. The site can be brought back up with make.

Full rebuild

  make re

Equivalent to make down, make clean, then make. Useful after editing
Dockerfiles or configuration.

Delete everything (data included)

  make fclean      removes images + volumes + data

Warning: make fclean and make clean delete the contents of ~/data/. Your
WordPress site, including all posts and the database, will be lost. Back up
~/data/ first if you want to keep it.

4. Accessing the website

Public site

Open a browser at:
  https://hfalati.42.fr

The certificate is self-signed, so the browser will display a security
warning. This is expected. Click "Advanced" then "Proceed to hfalati.42.fr".
The connection still uses TLSv1.3; only the certificate is not signed by a
public authority.

Administration panel

  https://hfalati.42.fr/wp-admin

Log in with the administrator account defined in srcs/.env (see section 5).

5. Locating and managing credentials

Credentials are never committed to the repository. They live in a single file
on the build machine:

  srcs/.env

This file is ignored by git (see .gitignore). It contains the following
variables, which you can change before the first make:

  DOMAIN_NAME=hfalati.42.fr

  # MariaDB
  MYSQL_DATABASE=wordpress_db
  MYSQL_USER=wp_user
  MYSQL_PASSWORD=<change me>
  MYSQL_ROOT_PASSWORD=<change me>

  # WordPress
  WP_TITLE=Inception
  WP_ADMIN_USER=owner
  WP_ADMIN_PASSWORD=<change me>
  WP_ADMIN_EMAIL=admin@gmail.com

  WP_USER=bob
  WP_USER_PASSWORD=<change me>
  WP_USER_EMAIL=bob@gmail.com
  WP_USER_ROLE=author

Important rules:

- The admin username must not contain admin or Administrator
  (case-insensitive). The default "owner" complies.
- After the first successful make, changing a password in .env will not
  retroactively change it inside WordPress/MariaDB (those values are only used
  during the initial bootstrap). To rotate a password afterwards, change it
  from wp-admin or from a MariaDB session.
- Never commit the real .env. The git-ignored template is the only file that
  should ever be shared.

6. Checking that services are running

Quick status

  docker compose -f srcs/docker-compose.yml ps

You should see three containers, all Up:

  NAME        IMAGE       STATUS      PORTS
  mariadb     mariadb     Up
  wordpress   wordpress   Up          0.0.0.0:443->443/tcp
  nginx       nginx       Up

One-liner summary

  docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'

Logs

Per service:

  docker logs nginx
  docker logs wordpress
  docker logs mariadb

Follow live:

  docker logs -f nginx

Functional check

  curl -k https://hfalati.42.fr/

A successful response returns the WordPress homepage HTML (status 200 OK).
The -k flag tells curl to accept the self-signed certificate.

Where the data lives

  What                On the host
  MariaDB database    /home/hfalati/data/mariadb/
  WordPress files     /home/hfalati/data/wordpress/

These directories are created automatically by make. Do not delete them unless
you want to wipe the site (use make clean or make fclean for that).

7. Troubleshooting

  Symptom                                       Likely cause / fix
  Browser can't connect on 443                  Check docker ps shows nginx with 0.0.0.0:443->443/tcp.
  curl returns 502 Bad Gateway                  PHP-FPM not ready. Run docker logs wordpress.
  WordPress says "Error establishing a          MariaDB still starting. Run docker logs mariadb.
  database connection"
  Port 443 already in use                        Another web server is running on the host. Stop it first.
  make builds but the site is blank             First-time install still running. Wait ~30s and refresh.
  hfalati.42.fr does not resolve                Add 127.0.0.1 hfalati.42.fr to /etc/hosts.