FROM debian:bookworm-slim AS web
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils && rm -rf /var/lib/apt/lists/*
RUN git clone --branch 3.50.2 --depth 1 https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:$PATH" CI=true
WORKDIR /src
COPY frontend/pubspec.yaml frontend/pubspec.lock ./
RUN flutter pub get --enforce-lockfile
COPY frontend/lib ./lib
COPY frontend/web ./web
COPY frontend/assets ./assets
ARG SUPABASE_URL
ARG SUPABASE_PUBLISHABLE_KEY
RUN flutter build web --release --no-pub --no-wasm-dry-run --no-web-resources-cdn \
    --dart-define="SUPABASE_URL=$SUPABASE_URL" \
    --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY"

FROM python:3.13-slim
COPY --from=ghcr.io/astral-sh/uv:0.12.23 /uv /usr/local/bin/uv
WORKDIR /app/backend
COPY backend/pyproject.toml backend/uv.lock ./
RUN uv sync --locked --no-install-project
COPY backend/main.py backend/nearby.py backend/pilot.py backend/catalogue_csv.py backend/supabase-ca.crt ./
COPY backend/data ./data
COPY --from=web /src/build/web /app/frontend/build/web
RUN useradd --system --no-create-home fixfirst && chown fixfirst /app/backend
USER fixfirst
EXPOSE 8000
CMD ["sh", "-c", "exec .venv/bin/python -m uvicorn main:app --host 0.0.0.0 --port \"${PORT:-8000}\""]
