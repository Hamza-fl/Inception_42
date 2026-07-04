FROM php:8.2-fpm

RUN apt-get update && apt-get install -y \
  wget \
  tar \
  && docker-php-ext-install \
  mysqli \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /var/www/html

COPY conf/www.conf /usr/local/etc/php-fpm.d/
COPY tools/setup_wordpress.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/setup_wordpress.sh

EXPOSE 9000

ENTRYPOINT ["/usr/local/bin/setup_wordpress.sh"]