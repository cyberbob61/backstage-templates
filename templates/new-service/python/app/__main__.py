import os
import signal
import threading

from .server import create_server

port = int(os.environ.get("PORT", "8080"))
server = create_server(port)

# Kubernetes sends SIGTERM and waits for running requests to finish.
signal.signal(signal.SIGTERM, lambda *_: threading.Thread(target=server.shutdown).start())

print(f"Listening on {port}", flush=True)
server.serve_forever()
