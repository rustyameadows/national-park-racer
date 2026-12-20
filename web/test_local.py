"""Local launcher tests. No physical controller is opened."""
import hashlib
import http.client
import os
import struct
import sys
import tempfile
import threading
import unittest
from functools import partial
from pathlib import Path
from unittest.mock import patch

import play_local as preview
import visit


def server(game):
    return preview.ThreadingHTTPServer((preview.HOST, 0), partial(preview.Preview, directory=str(game)))


def fixture(game):
    """Reproduce the two ABS_Z/ABS_RZ endpoints on stdin, outside the page."""
    state = 0

    def sample(fd, code, data):
        bit = {0x80184542: 1, 0x80184545: 2}[code]
        return struct.pack("iiiiii", 255 if state & bit else 0, 0, 255, 0, 0, 0)

    with server(game) as s, patch.object(preview, "open_hub", lambda: os.open(os.devnull, os.O_RDONLY)), \
            patch("fcntl.ioctl", sample):
        threading.Thread(target=s.serve_forever, daemon=True).start()
        print(f"http://{preview.HOST}:{s.server_port}/", flush=True)
        for line in sys.stdin:
            state = int(line)
            assert state in (0, 1, 2, 3)
        s.shutdown()


class TestLocal(unittest.TestCase):
    def test_preview(self):
        with tempfile.TemporaryDirectory() as directory, server(directory) as s, \
                patch.object(preview, "open_hub", return_value=None) as hub:
            (Path(directory) / "index.html").write_text("<head></head>")
            threading.Thread(target=s.serve_forever, daemon=True).start()
            url = f"http://{preview.HOST}:{s.server_port}"

            def get(path, headers, status, method="GET"):
                conn = http.client.HTTPConnection(preview.HOST, s.server_port, timeout=3)
                try:
                    conn.request(method, path, headers=headers)
                    response = conn.getresponse()
                    self.assertEqual(response.status, status)
                    self.assertEqual(response.getheader("Cross-Origin-Resource-Policy"), "same-origin")
                    if path == preview.STREAM:
                        self.assertEqual(response.getheader("Cache-Control"), "no-store")
                    return response.read()
                finally:
                    conn.close()

            for path in ("/?park=joshua-tree", "/index.html"):
                self.assertIn(b"parkbound-local-hub", get(path, {}, 200))
            headers = {"Accept": "text/event-stream", "Sec-Fetch-Site": "same-origin", "Origin": url}
            get(preview.STREAM, {}, 403)
            for extra in ({"Origin": "https://example.org"}, {"Host": "localhost:80"},
                          {"Sec-Fetch-Site": "cross-site"}, {"Sec-Fetch-Site": "same-site"},
                          {"Accept": "text/html"}):
                get(preview.STREAM, headers | extra, 403)
            get(preview.STREAM, headers, 403, method="HEAD")
            self.assertIn(b"parkbound-local-motion", get("/index.html", {}, 200))
            for name in ["hub", "ps5"]:
                path = preview.MOTION + name
                for override in [{"Origin": "https://untrusted.invalid"}, {"Host": "elsewhere"},
                                 {"Sec-Fetch-Site": "same-site"}, {"Accept": "text/html"}]:
                    get(path, headers | override, 403)
                get(path, headers, 403, method="HEAD")
            for bad in ["", "../", "hub?", "test", "generic?controller=1"]:
                get(preview.MOTION + bad, headers, 404)
            hub.assert_not_called()
            get(preview.STREAM, headers, 204)
            hub.assert_called_once()
            s.shutdown()

    def test_axis_format(self):
        with patch("fcntl.ioctl", return_value=struct.pack("iiiiii", 0, -32768, 32767, 0, 0, 0)):
            with self.assertRaises(OSError):
                preview.triggers(-1)


class Visit(unittest.TestCase):
    def test_reuse_matching_export_only(self):
        with tempfile.TemporaryDirectory() as root:
            first = Path(root, "a")
            second = Path(root, "b")
            for game in (first, second):
                game.mkdir()
                (game / "index.html").write_text("<html><head></head></html>")
                (game / "sw.js").write_text("shell-" + game.name)
            with preview.make_server(first, 0) as s:
                thread = threading.Thread(target=s.serve_forever, daemon=True)
                thread.start()
                try:
                    with visit.server(first, s.server_port):
                        self.assertTrue(visit.same_build(first, s.server_port))
                    self.assertTrue(visit.same_build(first, s.server_port))
                    with self.assertRaisesRegex(OSError, "busy"):
                        with visit.server(second, s.server_port):
                            self.fail("Unrelated server accepted")
                finally:
                    s.shutdown()
                    thread.join()

    def test_local_build_stamp(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)
            (path / "index.html").write_text("<head></head>")
            for version in (b"old-map", b"new-map"):
                (path / "sw.js").write_bytes(version)
                expected = hashlib.sha256(version).hexdigest()[:8].upper()
                with visit.server(path, 0) as port:
                    conn = http.client.HTTPConnection(preview.HOST, port, timeout=3)
                    try:
                        conn.request("GET", "/?park=joshua-tree")
                        response = conn.getresponse()
                        self.assertEqual(response.status, 200)
                        page = response.read().decode()
                        self.assertIn(f'parkbound-local-build" content="{expected}"', page)
                        self.assertIn('parkbound-local-hub', page)
                    finally:
                        conn.close()

    def test_saved_data_and_profile_scope(self):
        with tempfile.TemporaryDirectory() as root:
            home = Path(root, "profile")
            visit.preference_file(home)
            (home / "storage").mkdir()
            journal = home / "storage" / "play"
            journal.write_text("saved")
            visit.preference_file(home)
            self.assertEqual(journal.read_text(), "saved")
            prefs = (home / "user.js").read_text()
            self.assertIn('"dom.webgpu.enabled", true', prefs)
            self.assertIn('"dom.serviceWorkers.enabled", false', prefs)
            self.assertEqual(list(Path(root).iterdir()), [home])

    def test_missing_export(self):
        with tempfile.TemporaryDirectory() as root:
            with self.assertRaises(FileNotFoundError):
                preview.make_server(Path(root), 0)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--fixture":
        fixture(Path(sys.argv[2]).resolve())
    else:
        unittest.main()
