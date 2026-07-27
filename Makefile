COMPOSE = docker compose -f srcs/docker-compose.yml
DATA    = ~/data

all:
	mkdir -p $(DATA)/mariadb
	mkdir -p $(DATA)/wordpress
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down --remove-orphans

re: fclean all

clean: down
	sudo rm -rf $(DATA)

fclean:
	$(COMPOSE) down --rmi local -v --remove-orphans
	sudo rm -rf $(DATA)

.PHONY: all down re clean fclean
