Developer Documentation

This document is written for a developer who wants to understand how
Inception is structured, set it up from scratch, build and run it, manage the
containers and volumes, and know where the data lives.

1. Project layout

  inception/
    Makefile                       orchestrates docker compose
    README.md                      high-level description + comparisons
    USER_DOC.md                    end-user documentation
    DEV_DOC.md                     this file
    srcs/
      .env                         environment variables (git-ignored)
      docker-compose.yml           service definitions
      requirements/
        mariadb/
          Dockerfile
          .dockerignore
          conf/50-server.cnf       MariaDB server config
          tools/start.sh           bootstrap + exec mysqld
        nginx/
          Dockerfile
          .dockerignore
          conf/nginx.conf          server block (TLS, fastcgi)
          tools/start.sh           generates self-signed cert + exec nginx
        wordpress/
          Dockerfile
          .dockerignore
          conf/www.conf            php-fpm pool (listen 0.0.0.0:9000)
          tools/start.sh           wp-cli install + exec php-fpm

Every service has its own Dockerfile. No prebuilt image is pulled besides the
Debian base (allowed by the subject).

2. Environment from scratch

2.1 Prerequisites

- Linux VM with Docker Engine and Docker Compose v2.
- The host path /home/hfalati/data must be writable (the Makefile creates the
  subdirectories, but the parent must exist).
- The hostname hfalati.42.fr must resolve to the local IP. Add to /etc/hosts:
    echo "127.0.0.1 hfalati.42.fr" | sudo tee -a /etc/hosts

2.2 The .env file

srcs/.env is NOT in the repository (git-ignored). Copy the template below into
srcs/.env and fill in real values before the first build:

  DOMAIN_NAME=hfalati.42.fr

  # MariaDB
  MYSQL_DATABASE=wordpress_db
  MYSQL_USER=wp_user
  MYSQL_PASSWORD=change_me
  MYSQL_ROOT_PASSWORD=change_me_root

  # WordPress
  WP_TITLE=Inception
  WP_ADMIN_USER=owner            must NOT contain admin/Admin/administrator
  WP_ADMIN_PASSWORD=change_me_admin
  WP_ADMIN_EMAIL=admin@gmail.com

  WP_USER=bob
  WP_USER_PASSWORD=change_me_bob
  WP_USER_EMAIL=bob@gmail.com
  WP_USER_ROLE=author

Docker Compose loads this file via env_file: - .env and forwards every variable
to the container's environment, where the various start.sh scripts read them.

2.3 Secrets handling

Credentials live only in srcs/.env, which is listed in .gitignore. The
Dockerfiles never hard-code passwords. As an optional hardening step (subject
"strongly recommends"), you can migrate credentials to Docker secrets mounted
under /run/secrets/ and adjust the start.sh scripts accordingly.

3. Build and launch

3.1 Make targets

  Target       Effect
  make         Create ~/data/{mariadb,wordpress}, build, up -d.
  make down    Stop and remove containers; keep images and data.
  make re      Rebuild from scratch (fclean all-style).
  make clean   down and delete ~/data.
  make fclean  down --rmi local -v and delete ~/data.

Example full cycle:

  git clone <repo> inception && cd inception
  cp /path/to/template srcs/.env     fill it in
  make

3.2 What make actually does

  mkdir -p ~/data/mariadb ~/data/wordpress
  docker compose -f srcs/docker-compose.yml up -d --build

The --build flag forces Docker to (re)build the three images from their
Dockerfiles. Container start order is enforced by depends_on:

  mariadb -> wordpress -> nginx

4. docker-compose.yml structure

  services:
    mariadb:
      build: requirements/mariadb
      container_name: mariadb
      volumes: [mariadb:/var/lib/mysql]
      networks: [inception]
      env_file: [.env]
      restart: always

    wordpress:
      build: requirements/wordpress
      container_name: wordpress
      volumes: [wordpress:/var/www/html]
      networks: [inception]
      env_file: [.env]
      depends_on: [mariadb]
      restart: always

    nginx:
      build: requirements/nginx
      container_name: nginx
      ports: ["443:443"]            the ONLY published port
      volumes: [wordpress:/var/www/html]   shared, so it can serve static
      networks: [inception]
      env_file: [.env]
      depends_on: [wordpress]
      restart: always

  volumes:
    mariadb:    { driver: local, driver_opts: { type: none, o: bind,
                  device: /home/hfalati/data/mariadb } }
    wordpress: { driver: local, driver_opts: { type: none, o: bind,
                  device: /home/hfalati/data/wordpress } }

  networks:
    inception: { driver: bridge }

Key points relevant to a developer:

- The wordpress named volume is mounted in two containers (nginx and
  wordpress) so nginx can serve static files and wordpress's PHP-FPM can
  execute PHP from the same directory.
- The two volumes are still named Docker volumes (the subject forbids bind
  mounts for these storages). The local driver + device: option places them
  on the host at /home/hfalati/data/..., as the subject requires.
- No network: host, no links:, no --link. Only the user-defined bridge
  inception is used, so services resolve each other by name (e.g. mariadb,
  wordpress).
- restart: always makes containers self-heal on crash (subject requirement).

5. Per-service internals

5.1 nginx

- Base image: penultimate stable Debian.
- tools/start.sh generates a self-signed x509 certificate for $DOMAIN_NAME
  (RSA 2048, 365 days) into /etc/nginx/ssl/, then exec "$@" ... which runs
  nginx -g 'daemon off;' so nginx stays in the foreground as PID 1 (no
  tail -f / sleep infinity hack).
- conf/nginx.conf is a single server block:
    listen 443 ssl
    ssl_protocols TLSv1.3  (subject allows 1.2 or 1.3; we use 1.3)
    root /var/www/html  (the shared WordPress volume)
    try_files $uri $uri/ /index.php?$args  to honour pretty permalinks
    location ~ \.php$ { fastcgi_pass wordpress:9000; ... }

5.2 wordpress

- Base image: penultimate stable Debian.
- Installs php-fpm, php-mysql, curl, mysql-client and the WP-CLI phar.
- conf/www.conf listens on 0.0.0.0:9000 (required so nginx in another
  container can reach it over the bridge network).
- tools/start.sh is idempotent:
    1. Downloads WordPress only if wp-login.php is missing.
    2. Generates wp-config.php only if it is missing.
    3. Waits for MariaDB via wp db check.
    4. Installs WordPress (wp core install) only if wp core is-installed
       returns false.
    5. Creates the second (non-admin) user.
    6. exec "$@" runs php-fpm8.2 -F so the FPM master stays PID 1.

5.3 mariadb

- Base image: penultimate stable Debian.
- conf/50-server.cnf sets bind-address = 0.0.0.0, skip-name-resolve, and the
  utf8mb4 charset.
- tools/start.sh is idempotent:
    1. Initialises the data directory with mysql_install_db if empty.
    2. Starts mysqld in the background.
    3. Waits for mysqladmin ping.
    4. Creates the database, the application user, grants, and sets root's
       password.
    5. Shuts the bootstrap instance down cleanly.
    6. exec "$@" runs mysqld --user=mysql in the foreground as PID 1.

6. Useful commands

Containers

  # Status
  docker compose -f srcs/docker-compose.yml ps

  # Start / stop / rebuild
  make                                   start
  make down                              stop
  make re                                rebuild

  # Inspect a running container
  docker exec -it nginx sh
  docker exec -it wordpress sh
  docker exec -it mariadb mariadb -u root -p

Images

  docker images | grep -E 'mariadb|wordpress|nginx'
  docker compose -f srcs/docker-compose.yml down --rmi local

Logs

  docker logs <container>
  docker logs -f <container>             follow
  docker compose -f srcs/docker-compose.yml logs -f

Network

  docker network ls | grep inception
  docker network inspect inception       shows connected containers + IPs

Volumes

  docker volume ls | grep -E 'mariadb|wordpress'
  docker volume inspect srcs_mariadb
  docker volume inspect srcs_wordpress

7. Data persistence

  Container                Container path       Host path                            Docker volume
  mariadb                  /var/lib/mysql       /home/hfalati/data/mariadb/          mariadb
  wordpress & nginx        /var/www/html        /home/hfalati/data/wordpress/        wordpress

Because the volumes use the local driver with o: bind and a fixed device:, the
data lands on the host's filesystem at the path the subject requires
(/home/<login>/data/...), but is still declared and managed as a Docker named
volume (so the subject's "no bind mounts" rule is respected - the bind happens
inside the volume definition, not in docker-compose.yml's service block).

How data survives

- make down: containers and network are removed, but both volumes stay. A
  subsequent make re-attaches them and the site is back exactly as it was.
- make re: same - only the images are rebuilt; the volumes are reused.
- make clean / make fclean: the ~/data directory is deleted, so the volumes
  become empty on the next start (the MariaDB bootstrap and WordPress install
  will run again).

Backing the data up

  # MariaDB (logical dump)
  docker exec mariadb mariadb-dump -u root -p wordpress_db > backup.sql

  # WordPress files
  tar -czf wp-files.tgz -C /home/hfalati/data/wordpress .

8. Restart behaviour

The subject says containers must restart in case of a crash. The compose file
uses restart: always, so:

- If a container's process exits with any code, Docker restarts it.
- If the Docker daemon is restarted, the containers come back too.

The four policies available in docker-compose are:

- no           default, never auto-restart
- on-failure   only restart if the container exits with a non-zero (error) code
- unless-stopped   always restart, except if you manually stopped it
- always       always restart, even after a manual stop, even after a host reboot

Switching to unless-stopped keeps the auto-restart on crash but respects a
manual make down / docker stop. The current always is valid per the subject
but slightly more aggressive.

9. Common developer tasks

Change the domain

  1. Edit DOMAIN_NAME in srcs/.env.
  2. Update server_name accordingly (or rely on env substitution in the nginx
     start script).
  3. Update /etc/hosts so the new name resolves locally.
  4. make re.

Regenerate the self-signed certificate

The certificate lives inside the nginx container's writable layer; it is
recreated on every make by tools/start.sh. To force renewal before the
365-day expiry, simply rebuild the nginx image:

  docker compose -f srcs/docker-compose.yml build nginx
  docker compose -f srcs/docker-compose.yml up -d nginx

Add a new service (e.g. bonus)

  1. Create srcs/requirements/<service>/{Dockerfile,conf,tools}.
  2. Add a block in srcs/docker-compose.yml with the same networks: [inception]
     and env_file: [.env].
  3. Re-run make.
  4. Document the new port in USER_DOC.md (bonus services may publish extra
     ports to the host).