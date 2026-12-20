"""Loopback-only PARKBOUND preview. Usage: python3 web/play_local.py web/dist"""
import argparse
from contextlib import closing
import io
import os
import select
import struct
import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HOST = "127.0.0.1"
STREAM = "/_parkbound/hub-triggers"
MOTION = "/_parkbound/flick/"


def open_hub():
    """Open only the known virtual Game Controller Hub, never a physical pad."""
    import fcntl

    for path in Path("/sys/class/input").glob("event[0-9]*"):
        fd = None
        try:
            if (path / "device/phys").read_text().strip() != "game-controller-hub/input0":
                continue
            fd = os.open("/dev/input/" + path.name, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW)
            # Recheck the opened device in case the input number was reused.
            name = fcntl.ioctl(fd, 0x80404506, bytes(64)).split(b"\0", 1)[0]
            phys = fcntl.ioctl(fd, 0x80404507, bytes(64)).split(b"\0", 1)[0]
            identity = struct.unpack("HHHH", fcntl.ioctl(fd, 0x80084502, bytes(8)))
            if (name == b"Game Controller Hub" and phys == b"game-controller-hub/input0"
                    and identity == (6, 0, 0, 1)):
                return fd
        except OSError:
            pass
        if fd is not None:
            os.close(fd)
    return None


def triggers(fd):
    """Read current ABS_Z and ABS_RZ only. Never read or grab the event queue."""
    import fcntl

    def pressed(code):
        value, minimum, maximum = struct.unpack_from("iii", fcntl.ioctl(fd, 0x80184540 + code, bytes(24)))
        if (minimum, maximum) != (0, 255):
            raise OSError("Unexpected Hub trigger range")
        return int(value >= 128)

    return pressed(2) | (pressed(5) << 1)


class Preview(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def list_directory(self, path):
        self.send_error(404)

    def send_head(self):
        host = f"{HOST}:{self.server.server_port}"
        if self.headers.get("Host") != host:
            self.send_error(403)
            return None
        if sys.platform == "linux" and (self.path == STREAM or self.path.startswith(MOTION)):
            self.stream_local(host)
            return None
        path = Path(self.translate_path(self.path)).resolve()
        if not path.is_relative_to(self.directory):
            self.send_error(404)
            return None
        # Only this launcher opts into the fallback. Static exports and the
        # hosted site contain no opt-in and never contact a local endpoint.
        if sys.platform == "linux" and self.path.split("?")[0] in ("/", "/index.html"):
            data = (Path(self.directory) / "index.html").read_bytes()
            mark = f'<meta name="parkbound-local-hub" content="{STREAM}">'
            mark += f'<meta name="parkbound-local-motion" content="{MOTION}">'
            stamp = getattr(self.server, "installed_build", None)
            if stamp:
                mark += f'<meta name="parkbound-local-build" content="{stamp}">'
            data = data.replace(b"</head>", mark.encode() + b"\n</head>", 1)
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            return io.BytesIO(data)
        return super().send_head()

    def stream_motion(self, family):
        import motion
        if family != "hub" and family not in motion.FAMILIES:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        try:
            events = (motion.hub_events(self.connection) if family == "hub" else
                      motion.direct_events(self.connection, family))
            with closing(events):
                for event in events:
                    self.wfile.write(b"data: " + event.encode("ascii") + b"\n\n")
        except OSError:
            return

    def stream_local(self, host):
        # Require a same-origin EventSource. Reject navigations, frames,
        # other sites, other local ports and DNS rebinding.
        if (self.command != "GET" or self.headers.get("Accept") != "text/event-stream"
                or self.headers.get("Sec-Fetch-Site") != "same-origin"
                or self.headers.get("Origin", f"http://{host}") != f"http://{host}"):
            self.send_error(403)
            return
        if self.path.startswith(MOTION):
            self.stream_motion(self.path[len(MOTION):])
            return
        fd = open_hub()
        if fd is None:
            self.send_response(204)
            self.end_headers()
            return
        try:
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Connection", "close")
            self.end_headers()
            self.close_connection = True
            previous = None
            # Browser disconnect or closing the Hub terminates this stream.
            # Send a single two-bit state only when it changes.
            while True:
                state = triggers(fd)
                if state != previous:
                    self.wfile.write(f"data: {state}\n\n".encode())
                    previous = state
                if select.select([self.connection], [], [], 0.008)[0]:
                    return
        except OSError:
            return
        finally:
            os.close(fd)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store" if self.path == STREAM or self.path.startswith(MOTION) else "no-cache")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("X-Frame-Options", "SAMEORIGIN")
        super().end_headers()


class LocalServer(ThreadingHTTPServer):
    # The service worker and GPU loader can arrive on the same cold launch.
    request_queue_size = 64


def make_server(game, port):
    game = Path(game).resolve()
    if not (game / "index.html").is_file():
        raise FileNotFoundError("Missing PARKBOUND export in " + str(game))
    return LocalServer((HOST, port), partial(Preview, directory=str(game)))


def serve(game, port):
    game = game.resolve()
    if not (game / "index.html").is_file():
        raise SystemExit("Pass a PARKBOUND game export directory.")
    with make_server(game, port) as server:
        print(f"Local PARKBOUND  http://{HOST}:{server.server_port}/?park=joshua-tree", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game", type=Path, nargs="?", default=Path(__file__).with_name("game"))
    parser.add_argument("--port", type=int, default=8196)
    args = parser.parse_args()
    serve(args.game, args.port)
