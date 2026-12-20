# Flutter Web z Keycloakiem. Lokalny Compose wybiera etap development (HTTP),
# a domyślny etap production obsługuje HTTPS za pomocą certyfikatów z serwera.

FROM debian:trixie-slim AS build
# Wersja zgodna z pubspec.yaml (Dart ^3.14). Archiwum z oficjalnych wydań Fluttera.
ARG FLUTTER_VERSION=3.50.3
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
 && rm -rf /var/lib/apt/lists/*
RUN curl -sSfL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
      | tar -xJ -C /opt \
 && git config --global --add safe.directory /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN flutter config --no-analytics --no-cli-animations && flutter precache --web

WORKDIR /app
COPY client/pubspec.yaml client/pubspec.lock ./
RUN flutter pub get
COPY client/ .
# Na serwerze adres jest względny, lokalnie przeglądarka łączy się z Keycloakiem na porcie 8180.
ARG AUTH_MODE=keycloak
ARG API_BASE_URL=/api/
ARG KEYCLOAK_ISSUER=/auth/realms/hotel
ARG KEYCLOAK_CLIENT_ID=hotel-frontend
RUN flutter build web --release \
      --dart-define=AUTH_MODE="${AUTH_MODE}" \
      --dart-define=API_BASE_URL="${API_BASE_URL}" \
      --dart-define=KEYCLOAK_ISSUER="${KEYCLOAK_ISSUER}" \
      --dart-define=KEYCLOAK_CLIENT_ID="${KEYCLOAK_CLIENT_ID}"

FROM nginx:1.30-alpine AS web
COPY --from=build /app/build/web /usr/share/nginx/html

FROM web AS development
COPY deploy/nginx/development.conf /etc/nginx/conf.d/default.conf

FROM web AS production
COPY deploy/nginx/default.conf.template /etc/nginx/templates/default.conf.template
EXPOSE 80 443
