import errno
import json
import socket
import webbrowser
from urllib.request import urlopen

import uvicorn

from run_api import load_settings


def is_fixfirst(url: str) -> bool:
    try:
        with urlopen(f"{url}/openapi.json", timeout=1) as response:
            schema = json.load(response)
    except (OSError, ValueError):
        return False
    return (
        isinstance(schema, dict)
        and isinstance(schema.get("info"), dict)
        and schema["info"].get("title") == "FixFirst"
        and "/api/v1/variants" in (schema.get("paths") or {})
    )


def serve() -> int:
    load_settings()
    host = "127.0.0.1"
    for port in range(8000, 8010):
        url = f"http://{host}:{port}"
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
            if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
                listener.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
            try:
                listener.bind((host, port))
            except OSError as error:
                if error.errno not in (errno.EADDRINUSE, errno.EACCES) and (
                    getattr(error, "winerror", None) not in (10048, 10013)
                ):
                    raise
                if is_fixfirst(url):
                    print(f"FixFirst is already running at {url}", flush=True)
                    try:
                        webbrowser.open(url)
                    except (webbrowser.Error, OSError):
                        pass
                    return 0
                continue

            print(f"Open FixFirst in your browser at {url}", flush=True)
            config = uvicorn.Config("main:app", host=host, port=port)
            server = uvicorn.Server(config)
            server.run(sockets=[listener])
            return 0 if server.started else 1

    print("Ports 8000 through 8009 are busy. Free one port and run FixFirst again.")
    return 1


if __name__ == "__main__":
    raise SystemExit(serve())
