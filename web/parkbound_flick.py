"""Optional Explore action for the same user's PARKBOUND session on Linux.

No system service, pairing changes, logs, or motion samples on the wire.
This standalone module is shared with PARKBOUND's SDL gamepad reader.
"""
from math import hypot, isfinite
import os
import socket
from stat import S_ISDIR, S_ISSOCK
from time import monotonic


class Flick:
    """Gravity-relative short impulse with a neutral rearm and rebound guard."""

    def __init__(self):
        self.last = self.start = self.rest = self.edge = None
        self.g = self.previous = 0.
        self.ready = self.armed = False
        self.deadline = 0.

    def sample(self, now, accel):
        # Magnitude is independent of grip and raw controller units. A pure
        # rotation at rest leaves it at one gravity, even upside down.
        if self.last is not None and not (0 <= now - self.last <= .125):
            self.__init__()
        self.last = now
        if not accel or len(accel) != 3:
            return None
        value = hypot(*accel)
        if not isfinite(value) or value <= .0001:
            return None
        if not self.ready:
            if self.start is None or abs(value - self.g) > .105 * self.g:
                self.start = now
                self.g = value
            self.g += (value - self.g) * .14
            if now - self.start < .32:
                return "still"
            self.ready = self.armed = True
            self.previous = 1.
            return "ready"
        a = value / self.g
        diff = a - self.previous
        self.previous = a
        if abs(a - 1) < .14:
            self.g += .015 * (value - self.g)
            if self.rest is None:
                self.rest = now
            if now - self.rest >= .105 and now >= self.deadline:
                self.armed = True
            self.edge = None
        else:
            self.rest = None
        # Require a quick ramp and two samples, not a single corrupt spike.
        # Cool down through the negative recoil before arming a second trick.
        if self.armed and a > 1.24:
            if self.edge is None and diff > .075:
                self.edge = now
            if self.edge is not None:
                dt = now - self.edge
                if dt > .095:
                    self.armed = False
                    self.edge = None
                elif .004 <= dt and a >= 1.50:
                    self.armed = False
                    self.edge = None
                    self.deadline = now + .32
                    return "flick"
        return "ready"


def address():
    """Use only a private, owned desktop runtime directory."""
    root = os.environ.get("XDG_RUNTIME_DIR", "")
    if not os.path.isabs(root):
        return None
    try:
        info = os.lstat(root)
        if not S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            return None
        name = os.path.join(root, "parkbound-flick-1.sock")
        return name if len(os.fsencode(name)) < 108 else None
    except OSError:
        return None


class GameFlick:
    """An idle Hub checks for a local opt-in at most twice a second."""

    def __init__(self):
        self.peer = None
        self.check = self.heartbeat = 0.
        self.state = None
        self.detector = None

    def close(self):
        if self.peer is not None:
            self.peer.close()
        self.peer = self.state = self.detector = None

    def update(self, accel):
        now = monotonic()
        try:
            if self.peer is None:
                if now < self.check:
                    return
                self.check = now + .5
                path = address()
                if not path:
                    return
                info = os.lstat(path)
                if not S_ISSOCK(info.st_mode) or info.st_uid != os.getuid():
                    return
                self.peer = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
                self.peer.setblocking(False)
                self.peer.connect(path)
                self.detector = Flick()
            state = self.detector.sample(now, accel)
            if state and (state != self.state or now >= self.heartbeat):
                self.peer.send(state.encode("ascii"))
                self.state = state
                self.heartbeat = now + .40
        except (OSError, TypeError, ValueError, OverflowError):
            # A closing or stalled game must never interrupt normal input.
            self.close()
            self.check = now + .5
