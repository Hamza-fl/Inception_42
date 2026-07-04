FROM debian:bullseye

RUN apt-get update && \
    apt-get install -y \
      php7.4-fpm \
      php7.4-mysql \
      php7.4-cli \
      php7.4-curl \
      php7.4-mbstring \
      php7.4-xml \
      wget \
      tar \
      netcat-openbsd \
      less \
    && rm -rf /var/lib/apt/lists/*

RUN wget -q https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar -O /usr/local/bin/wp && \
    chmod +x /usr/local/bin/wp

WORKDIR /var/www/html

COPY conf/www.conf /etc/php/7.4/fpm/pool.d/
COPY tools/setup_wordpress.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/setup_wordpress.sh

EXPOSE 9000

ENTRYPOINT ["/usr/local/bin/setup_wordpress.sh"]