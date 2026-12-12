FROM python:3.13-slim
COPY --from=ghcr.io/astral-sh/uv:0.12.23 /uv /usr/local/bin/uv

RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app/backend
COPY pyproject.toml uv.lock ./
RUN uv sync --locked --no-install-project
COPY main.py nearby.py pilot.py catalogue_csv.py supabase-ca.crt ./
COPY data/ ./data/
RUN useradd --system --no-create-home fixfirst

USER fixfirst
ENV FIXFIRST_REQUIRE_POSTGRES=1
EXPOSE 8000
CMD ["sh", "-c", "exec .venv/bin/python -m uvicorn main:app --host 0.0.0.0 --port \"${PORT:-8000}\""]
