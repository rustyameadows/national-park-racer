"""Consent-gated local gamepad motion, Linux only. No profiles or raw data kept."""
from contextlib import contextmanager, suppress
import ctypes as c
import errno
import os
import select
import socket
import stat
import subprocess
import sys
from time import monotonic, sleep

from parkbound_flick import Flick, address

FAMILIES = ("switch", "switch2", "ps4", "ps5", "ps", "xbox", "bitdo", "generic")
EVENTS = {"still", "ready", "flick", "absent", "unsupported", "ambiguous", "missing", "nodata"}


@contextmanager
def hub_socket():
    """Only the foreground game that explicitly requested motion listens."""
    path = address()
    if not path:
        raise OSError("Private runtime directory unavailable")
    with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as receiver:
        try:
            receiver.bind(path)
        except OSError as err:
            if err.errno != errno.EADDRINUSE:
                raise
            info = os.lstat(path)
            if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.getuid():
                raise
            # Recover a stale datagram socket after a crash. Never evict a
            # live window. Nothing is written to the other listener.
            with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as probe:
                if probe.connect_ex(path) != errno.ECONNREFUSED:
                    raise
            os.unlink(path)
            receiver.bind(path)
        try:
            yield receiver
        finally:
            with suppress(FileNotFoundError):
                os.unlink(path)


def hub_events(connection):
    with hub_socket() as sock:
        while True:
            readable = select.select([sock, connection], [], [], 1.65)[0]
            if connection in readable:
                return
            if not readable:
                yield "absent"
                continue
            packet = sock.recv(6)
            if packet in (b"still", b"ready", b"flick"):
                yield packet.decode("ascii")


class SDL:
    """The installed SDL3 gamepad backend. Open only the selected family."""
    def __init__(self):
        lib = c.CDLL("libSDL3.so.0")
        def bind(name, result, *args):
            method = getattr(lib, "SDL_" + name)
            method.restype = result
            method.argtypes = args
            setattr(self, name, method)
        b, i, u, p = c.c_bool, c.c_int, c.c_uint32, c.c_void_p
        bind("Init", b, u)
        bind("Quit", None)
        bind("GetGamepads", c.POINTER(u), c.POINTER(i))
        bind("free", None, p)
        bind("GetGamepadVendorForID", c.c_uint16, u)
        bind("GetGamepadProductForID", c.c_uint16, u)
        bind("GetGamepadTypeForID", i, u)
        bind("GetGamepadNameForID", c.c_char_p, u)
        bind("OpenGamepad", p, u)
        bind("CloseGamepad", None, p)
        bind("GamepadConnected", b, p)
        bind("GamepadHasSensor", b, p, i)
        bind("SetGamepadSensorEnabled", b, p, i, b)
        bind("GetGamepadSensorData", b, p, i, c.POINTER(c.c_float), i)
        bind("SetGamepadEventsEnabled", None, b)
        bind("SetJoystickEventsEnabled", None, b)
        bind("UpdateGamepads", None)

    def matching(self, family):
        count = c.c_int()
        ids = self.GetGamepads(c.byref(count))
        try:
            matches = []
            for n in range(count.value if ids else 0):
                key = ids[n]
                if b"Game Controller Hub" in (self.GetGamepadNameForID(key) or b""):
                    continue
                kind = self.GetGamepadTypeForID(key)
                vendor = self.GetGamepadVendorForID(key)
                if vendor == 0x2dc8:
                    group = "bitdo"
                elif vendor == 0x057e and self.GetGamepadProductForID(key) == 0x2069:
                    group = "switch2"
                elif vendor == 0x057e or kind in (7, 8, 9, 10):
                    group = "switch"
                elif kind in (4, 5, 6) or vendor == 0x054c:
                    group = {5: "ps4", 6: "ps5"}.get(kind, "ps")
                elif vendor == 0x045e or kind in (2, 3):
                    group = "xbox"
                else:
                    group = "generic"
                if (group == family or family == "generic" or
                        (family == "ps" and group.startswith("ps")) or
                        (family == "switch" and group == "switch2")):
                    matches.append(key)
            return matches
        finally:
            if ids:
                self.free(ids)

    def events(self, family, stop=None):
        targets = self.matching(family)
        if not targets:
            yield "absent"
            return
        if len(targets) > 1:
            yield "ambiguous"
            return
        pad = self.OpenGamepad(targets[0])
        if not pad:
            yield "absent"
            return
        sensor = None
        try:
            # Accelerometer or an accelerometer in one half of a Joy-Con pair.
            for kind in (1, 3, 5):
                if self.GamepadHasSensor(pad, kind) and self.SetGamepadSensorEnabled(pad, kind, True):
                    sensor = kind
                    break
            if sensor is None:
                yield "unsupported"
                return
            self.SetGamepadEventsEnabled(False)
            self.SetJoystickEventsEnabled(False)
            xyz = (c.c_float * 3)()
            trigger = Flick()
            last = None
            deadline = monotonic() + 2
            refresh = 0.
            while self.GamepadConnected(pad):
                self.UpdateGamepads()
                now = monotonic()
                if self.GetGamepadSensorData(pad, sensor, xyz, 3) and any(xyz):
                    deadline = now + 1.5
                    state = trigger.sample(now, xyz)
                    if state and (last != state or now >= refresh):
                        last = state
                        refresh = now + .4
                        yield state
                if now > deadline:
                    yield "nodata"
                    return
                if stop is not None:
                    if select.select([stop], [], [], .006)[0]:
                        return
                else:
                    sleep(.006)
            yield "absent"
        finally:
            if sensor is not None:
                self.SetGamepadSensorEnabled(pad, sensor, False)
            self.CloseGamepad(pad)


def read_sdl(family):
    # SDL initialization and updates stay on one main thread and away
    # from the game server. Never initialize a window or audio device.
    try:
        api = SDL()
        if not api.Init(0x2000):  # SDL_INIT_GAMEPAD
            yield "missing"
            return
    except (OSError, AttributeError):
        yield "missing"
        return
    try:
        yield from api.events(family, sys.stdin)
    finally:
        api.Quit()


def direct_events(connection, family):
    if family not in FAMILIES:
        return
    with subprocess.Popen([sys.executable, "-B", "-s", __file__, family],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, bufsize=0) as child:
        try:
            while True:
                ready = select.select([child.stdout, connection], [], [], 3.5)[0]
                if connection in ready:
                    return
                if not ready:
                    yield "nodata"
                    return
                line = child.stdout.readline(32)
                if not line:
                    return
                event = line.strip().decode("ascii", "ignore")
                if event in EVENTS:
                    yield event
        finally:
            if child.poll() is None:
                # EOF tells the worker to disable sensing, close the pad
                # and shut SDL down on the thread that initialized it.
                child.stdin.close()
                try:
                    child.wait(.85)
                except subprocess.TimeoutExpired:
                    child.kill()


if __name__ == "__main__" and len(sys.argv) == 2 and sys.argv[1] in FAMILIES:
    for message in read_sdl(sys.argv[1]):
        print(message, flush=True)
