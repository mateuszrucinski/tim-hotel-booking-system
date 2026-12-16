#!/bin/sh
# Uruchamiany przez obraz postgres tylko przy pierwszym starcie (pusty wolumen).
# Tworzy osobne bazy i użytkowników: "keycloak" dla Keycloaka i "hotel" dla backendu (Flyway/JPA – w przyszłości).
set -eu

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres <<-EOSQL
	CREATE USER keycloak WITH PASSWORD '${KEYCLOAK_DB_PASSWORD}';
	CREATE DATABASE keycloak OWNER keycloak;
	CREATE USER hotel WITH PASSWORD '${HOTEL_DB_PASSWORD}';
	CREATE DATABASE hotel OWNER hotel;
EOSQL
