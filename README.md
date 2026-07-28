*This project has been created as part of the 42 curriculum by hfalati.*

Inception

Description

Inception is a system administration project that introduces Docker and Docker
Compose by building a small, self-hosted web infrastructure from scratch. The
goal is to run a fully functional WordPress website behind a secure reverse
proxy, with a dedicated database, all isolated in their own containers and
persisted through Docker named volumes.

The stack is composed of three services:

- nginx: the only public entrypoint. It terminates TLS (v1.3) with a self-
  signed certificate and forwards dynamic requests to PHP-FPM over the
  internal Docker network.
- wordpress: runs WordPress together with php-fpm only (no nginx). It serves
  dynamic PHP content and talks to MariaDB to read/write the site data.
- mariadb: a MariaDB server that stores the WordPress database.

Two Docker named volumes persist the data on the host at
/home/hfalati/data/ (one for the database, one for the WordPress files), and a
single user-defined bridge network (inception) connects the three containers.
No bind mounts are used for the persistent storages; only Docker named volumes
bound to a host directory are allowed.

Project files

inception/
  Makefile                builds and manages the whole stack
  README.md               this file
  USER_DOC.md             end-user / administrator documentation
  DEV_DOC.md              developer documentation
  srcs/
    .env                  environment variables (git-ignored)
    docker-compose.yml    service definitions, volumes, network
    requirements/
      mariadb/
        Dockerfile
        conf/50-server.cnf
        tools/start.sh
      nginx/
        Dockerfile
        conf/nginx.conf
        tools/start.sh
      wordpress/
        Dockerfile
        conf/www.conf
        tools/start.sh

Each service has its own Dockerfile, written from a penultimate stable Debian
base image. No ready-made image is pulled besides the base OS (Alpine/Debian),
as allowed by the subject. Credentials live in srcs/.env, which is ignored by
git and only loaded through Docker Compose's env_file directive.

Instructions

Prerequisites

- A Linux virtual machine with Docker and Docker Compose v2 installed.
- The host directory /home/hfalati/data must be writable (the Makefile creates
  the needed subdirectories automatically).
- The domain hfalati.42.fr must resolve to the local IP address of the VM
  (add it to /etc/hosts, e.g. 127.0.0.1 hfalati.42.fr).

Build and run

  make        creates ~/data/{mariadb,wordpress} and runs docker compose up -d --build

Then open https://hfalati.42.fr in a browser. The self-signed certificate will
trigger a security warning - accept it to continue.

Other targets

  make down     stop and remove the containers (keeps images and data)
  make re       full rebuild: down + clean + build
  make clean    stop containers and remove the data directory
  make fclean   remove images, volumes, orphans and the data directory

Accessing WordPress

- Public site: https://hfalati.42.fr
- Admin panel: https://hfalati.42.fr/wp-admin
- Credentials are NOT stored in this repository; they live in srcs/.env on
  the machine that builds the project. See USER_DOC.md for how to manage them.

Project description

This project uses Docker to virtualize a small web stack composed of nginx,
WordPress + PHP-FPM, and MariaDB. Each service runs in its own container built
from a custom Dockerfile, all wired together by a single user-defined bridge
network (inception) and persisted by two Docker named volumes (mariadb and
wordpress) bound to /home/hfalati/data on the host.

Main design choices

- One container = one service = one Dockerfile, named after the service.
- nginx is the only published port (443/tcp, TLSv1.3) and acts as the single
  entry point. All other traffic stays on the internal bridge network.
- The WordPress volume is shared between the nginx and wordpress containers so
  nginx can serve static files and PHP-FPM can execute PHP from the same tree.
- Everything the start scripts do is idempotent (re-running them on an already
  initialised volume is a no-op), so containers can restart safely.
- All configuration values come from srcs/.env via env_file; no password is
  hard-coded in any Dockerfile.

Comparison: Virtual Machines vs Docker

A virtual machine emulates a complete operating system: its own kernel, its
own init system, its own userspace. It provides strong isolation but is heavy:
each VM ships gigabytes of disk, takes seconds to boot, and runs a full OS
even to host a single process.

Docker, by contrast, reuses the host kernel and runs each application in an
isolated container - a namespaced, cgroup-bounded process tree. Containers
share the kernel but have their own filesystem view (via layers), network
stack, and process list. They boot in milliseconds, weigh megabytes, and are
designed to run a single foreground process (the PID 1 entrypoint).

Inception uses Docker rather than a VM because:

- We need three lightweight services that start fast and share the same kernel.
- We want reproducible builds: each image is described by a Dockerfile and can
  be rebuilt identically on any machine.
- We want declarative orchestration with Docker Compose (network, volumes,
  restart policy, dependency order) instead of manual VM provisioning.

The trade-off is weaker isolation than a VM (a container escape can reach the
host kernel), so Docker is not a drop-in security replacement for a VM.

Comparison: Secrets vs Environment Variables

Environment variables are convenient and are the standard way to pass
non-sensitive runtime configuration (the domain name, the database name, the
WordPress title, the regular user's login). They are easy to read from a .env
file via Docker Compose's env_file directive and are visible to the
container's process directly.

Secrets (Docker secrets or external secret managers) are meant for sensitive
data - passwords, API keys, certificates. Unlike environment variables, a
Docker secret is mounted as a file under /run/secrets/<name> inside the
container, can have its rotation delegated to Swarm, and is not exposed in the
process environment or in docker inspect output.

Inception follows the subject's strong recommendation: non-sensitive values
live in srcs/.env as environment variables, while credentials and passwords
are kept out of version control. The .env file is git-ignored and only ever
exists on the build machine. Because a plain .env is still readable by anyone
with filesystem access to the host, an even stricter setup would move the
passwords to Docker secrets - which Inception leaves as a documented
improvement.

Comparison: Docker Network vs Host Network

With network: host, a container shares the host's entire network stack. There
is no isolation, no port mapping, and port conflicts are common. It is simple
but insecure and is explicitly forbidden by the subject.

With a user-defined bridge network (networks: - inception in
docker-compose.yml), each container gets its own network namespace. Docker's
embedded DNS lets services resolve each other by name (e.g. mariadb,
wordpress), so nginx can fastcgi_pass wordpress:9000 and WordPress can connect
to mariadb:3306 without hard-coding IPs. Only the nginx container publishes a
port to the host (443:443); the database and PHP-FPM are unreachable from
outside the bridge. This is the model Inception uses.

Comparison: Docker Volumes vs Bind Mounts

A bind mount (-v /host/path:/container/path) directly exposes a host directory
to the container. It is simple and convenient for development but has
drawbacks: the path must exist on the host, file ownership and permissions
are shared (often causing uid/gid mismatches), and the data is tightly coupled
to the host's filesystem layout.

A Docker named volume (volumes: mariadb: in the compose file) is managed by
Docker. It is independent of the host's directory structure, works on any
Docker host, and can be backed/restored with Docker-native commands. The
subject requires named volumes and forbids bind mounts for the persistent
storages.

Inception uses named volumes with the local driver and a bind device option so
that the data still ends up at a predictable host path
(/home/hfalati/data/...) - as required by the subject - while remaining
declared and managed as Docker volumes.

Resources

- Docker documentation - https://docs.docker.com/
- Docker Compose reference - https://docs.docker.com/compose/
- NGINX documentation - https://nginx.org/en/docs/
- PHP-FPM manual - https://www.php.net/manual/en/install.fpm.php
- MariaDB knowledge base - https://mariadb.com/kb/en/documentation/
- WordPress Codex - https://codex.wordpress.org/
- WP-CLI handbook - https://make.wordpress.org/cli/handbook/
- Docker best practices for writing Dockerfiles -
  https://docs.docker.com/develop/develop-images/dockerfile_best-practices/

How AI was used

AI was used to:

- Explain Docker concepts (volumes, networks, secrets, PID 1, entrypoints)
  during the learning phase, and to compare alternatives (VM vs container,
  secrets vs env vars, host vs bridge network, volumes vs bind mounts).
- Draft and review the documentation files you are currently reading
  (README.md, USER_DOC.md, DEV_DOC.md).
- Suggest edge cases to test (TLS version mismatch, MariaDB bootstrap
  idempotency, WordPress re-installation guard) and to sanity-check the
  docker-compose.yml against the subject's requirements.

All generated content was reviewed, tested against the running stack, and
rewritten where necessary so that it matches what the project actually does.
No AI-generated code was copied in without understanding it.