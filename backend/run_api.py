import os
from pathlib import Path

import uvicorn


def load_settings():
    allowed = {
        "DATABASE_URL", "SUPABASE_URL", "SUPABASE_PUBLISHABLE_KEY",
        "GOOGLE_PLACES_API_KEY", "FIXFIRST_BRANCH_OFFERS_FILE",
    }
    env_file = Path(__file__).resolve().parents[1] / ".env"
    if env_file.is_file():
        for line in env_file.read_text(encoding="utf-8-sig").splitlines():
            key, separator, value = line.partition("=")
            key = key.strip()
            if separator and key in allowed and value.strip():
                value = value.strip()
                if len(value) >= 2 and value[0] in "\"'" and value[-1] == value[0]:
                    value = value[1:-1]
                os.environ.setdefault(key, value)


def main():
    load_settings()
    uvicorn.run("main:app", host="127.0.0.1", port=8000)


if __name__ == "__main__":
    main()
