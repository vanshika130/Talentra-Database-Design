# Talentra Database - Enterprise Operations Makefile

.PHONY: up down reset logs psql verify

up:
	docker compose up -d

down:
	docker compose down

reset:
	docker compose down -v && docker compose up -d

logs:
	docker compose logs -f talentra-postgres

psql:
	docker exec -it talentra-postgres psql -U talentra_admin -d talentra

verify:
	docker exec -i talentra-postgres psql -U talentra_admin -d talentra < db/03_queries/profile_verification_and_search.sql
