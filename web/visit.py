"""Open the real PARKBOUND game in a separate Firefox profile on Linux."""
from contextlib import contextmanager
import argparse
import errno
import fcntl
import hashlib
from http.client import HTTPConnection, HTTPException
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import threading

from play_local import HOST, make_server

HERE = Path(__file__).resolve().parent
PORT = 8216
START = "joshua-tree"
URL = f"http://{HOST}:{PORT}/?park="


def same_build(folder, port):
    """sw.js contains the content stamp of the shell and GPU catalogues."""
    http = HTTPConnection(HOST, port, timeout=2)
    try:
        body = (folder / 'sw.js').read_bytes()
        http.request("GET", "/sw.js")
        response = http.getresponse()
        return response.status == 200 and bool(body) and response.read(len(body) + 1) == body
    except (OSError, HTTPException):
        return False
    finally:
        http.close()


@contextmanager
def server(folder=HERE / "game", port=PORT):
    try:
        game = make_server(folder, port)
    except OSError as err:
        if err.errno != errno.EADDRINUSE:
            raise
        if not same_build(folder, port):
            raise OSError(f"Port {port} is busy. Please close the old preview first.") from err
        yield port
    else:
        with game:
            # This marker is derived from the same package as same_build().
            game.installed_build = hashlib.sha256((folder / "sw.js").read_bytes()).hexdigest()[:8].upper()
            task = threading.Thread(target=game.serve_forever, daemon=True)
            task.start()
            try:
                yield game.server_port
            finally:
                game.shutdown()
                task.join()


def browser():
    program = shutil.which("firefox")
    # The distro wrapper can change browser defaults. Use the packaged
    # Firefox executable when the local installation is a Snap.
    installed = Path("/snap/firefox/current/usr/lib/firefox/firefox")
    if program in (None, "/usr/bin/firefox", "/snap/bin/firefox") and os.access(installed, os.X_OK):
        return str(installed)
    if not program:
        raise OSError("Install Firefox or start play_local.py --port 8216 and open the game in a WebGPU browser.")
    return program


def preference_file(profile):
    profile.mkdir(mode=0o700, exist_ok=True, parents=True)
    prefs = {
        "dom.webgpu.enabled": True,
        # Play serves the whole installed game on a stable loopback origin.
        # A previous offline worker can otherwise serve last release's GPU
        # modules on the first launch after unzipping. Leave origin storage
        # and game preferences in place. This is the game-only profile.
        "dom.serviceWorkers.enabled": False,
        "browser.shell.checkDefaultBrowser": False,
        "browser.aboutwelcome.enabled": False,
        "browser.startup.page": 0,
        "browser.startup.homepage": "about:blank",
        "browser.startup.homepage_override.mstone": "ignore",
        "datareporting.healthreport.uploadEnabled": False,
        "toolkit.telemetry.enabled": False,
    }
    text = ''.join(f'user_pref({json.dumps(name)}, {json.dumps(value)});\n'
                   for name, value in prefs.items())
    (profile / "user.js").write_text(text, encoding="utf-8")


def launch(skull=False):
    exe = browser()
    data = Path(os.getenv("XDG_DATA_HOME") or (Path.home() / ".local/share"))
    if not data.is_absolute():
        data = Path.home() / ".local/share"
    root = data / "PARKBOUND" / "WebGPU"
    root.mkdir(parents=True, mode=0o700, exist_ok=True)
    with (root / "playing").open("a") as lock:
        try:
            fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as busy:
            raise OSError("PARKBOUND is open in another window. Switch to that window to keep playing.") from busy
        profile = root / "Firefox"
        with server():
            preference_file(profile)
            address = URL + ("joshua-tree&place=skull-rock" if skull else START)
            args = [exe, "--no-remote", "--profile", str(profile), "--new-window", address]
            print("Opening PARKBOUND", address, flush=True)
            code = subprocess.call(args)
            if code:
                raise OSError(f"Firefox closed with error {code}. You can also run play_local.py --port {PORT}.")
    return 0


def show_error(message):
    print(message, file=sys.stderr)
    if (os.getenv("WAYLAND_DISPLAY") or os.getenv("DISPLAY")) and shutil.which("zenity"):
        subprocess.run(["zenity", "--warning", "--no-markup", "--title=PARKBOUND",
                        "--text=" + str(message)], check=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--skull", action="store_true", help="Select Skull Rock as your starting point")
    try:
        raise SystemExit(launch(parser.parse_args().skull))
    except OSError as error:
        show_error(error)
        raise SystemExit(1)
