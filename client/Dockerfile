# Buduje Flutter Web w trybie Keycloak i serwuje go przez nginx (HTTPS + reverse proxy do API i Keycloaka).
# Budowanie z katalogu głównego repo (patrz docker-compose.prod.yml):
#   docker build -f client/Dockerfile .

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
# Issuer względny: aplikacja dopina go do własnego adresu (np. https://hotel.example.com/auth/realms/hotel),
# więc jeden obraz działa pod dowolną domeną.
RUN flutter build web --release \
      --dart-define=AUTH_MODE=keycloak \
      --dart-define=KEYCLOAK_ISSUER=/auth/realms/hotel \
      --dart-define=KEYCLOAK_CLIENT_ID=hotel-frontend

FROM nginx:1.30-alpine
COPY deploy/nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 80 443
