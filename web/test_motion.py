"""Offline motion tests. Inputs stay inside a temporary session or SDL virtual pad."""
from contextlib import contextmanager
import ctypes as c
import math
import os
from pathlib import Path
import select
import sys
import tempfile
import threading
from time import monotonic, sleep
import unittest
from unittest.mock import patch

import motion
import parkbound_flick as detector
import play_local


class Sensor(c.Structure):
    _fields_ = [("kind", c.c_int), ("rate", c.c_float)]


class Description(c.Structure):
    _fields_ = [("version", c.c_uint32), ("type", c.c_uint16), ("padding", c.c_uint16),
                ("vendor", c.c_uint16), ("product", c.c_uint16), ("axes", c.c_uint16),
                ("buttons", c.c_uint16), ("unused", c.c_uint16 * 3), ("nsensors", c.c_uint16),
                ("pad", c.c_uint16 * 2), ("mask", c.c_uint32), ("axis", c.c_uint32),
                ("name", c.c_char_p), ("touch", c.c_void_p), ("sensors", c.POINTER(Sensor)),
                ("callbacks", c.c_void_p * 9)]


@contextmanager
def virtual():
    # SDL 3.2+ virtual accelerometer in this process only. Do not open
    # a physical controller or change pairing in the desktop session.
    try:
        s = motion.SDL()
    except (AttributeError, OSError):
        raise unittest.SkipTest("SDL3 is not installed")
    with patch.dict(os.environ, SDL_JOYSTICK_HIDAPI="0"):
        assert s.Init(0x2000)
    lib = c.CDLL("libSDL3.so.0")
    attach = lib.SDL_AttachVirtualJoystick
    attach.argtypes, attach.restype = [c.POINTER(Description)], c.c_uint32
    desc = Description(version=c.sizeof(Description), type=1, vendor=0x054c, product=0x0ce6,
                       axes=6, buttons=16, nsensors=1, name=b"PARKBOUND virtual test",
                       sensors=c.pointer(Sensor(1, 125.)))
    device = attach(c.byref(desc))
    assert device
    lib.SDL_OpenJoystick.restype = c.c_void_p
    stick = lib.SDL_OpenJoystick(device)
    send = lib.SDL_SendJoystickVirtualSensorData
    send.restype = c.c_bool
    send.argtypes = [c.c_void_p, c.c_int, c.c_uint64, c.POINTER(c.c_float), c.c_int]

    def put(gravity):
        assert send(stick, 1, int(1e9 * monotonic()), (c.c_float * 3)(0., 9.80665 * gravity, 0.), 3)

    try:
        assert device in s.matching("ps5") or device in s.matching("ps")
        # Only ever open our own virtual instance.
        s.matching = lambda key: [device] if key == "ps5" else []
        yield s, put
    finally:
        lib.SDL_CloseJoystick(c.c_void_p(stick))
        lib.SDL_DetachVirtualJoystick(device)
        s.Quit()


def waveform(t):
    return 1. + max(0., 1. - abs(t - .030) / .030) * 1.05 - max(0., 1. - abs(t - .125) / .070) * .64


class Motion(unittest.TestCase):
    def test_gravity_independent(self):
        for hz in [50, 60, 100, 125, 250]:
            for g in [1., 9.80665, 4096., 16000.]:
                sensor = detector.Flick()
                out = []
                for i in range(hz * 4):
                    t = i / hz
                    a = g * (waveform(t - 1) + waveform(t - 1.2) + waveform(t - 2) - 2)
                    if sensor.sample(t, (a * math.cos(t), 0, a * math.sin(t))) == "flick":
                        out.append(t)
                self.assertEqual([int(t) for t in out], [1, 2], (hz, g, out))

    def test_rest_steer_rumble_slow_lift_and_single_spike(self):
        f = detector.Flick()
        for i in range(500):
            a = 1 + .09 * math.sin(i * 2) + max(0, 1 - abs(i - 170) / 60) * .24
            if i == 301:
                a = 4.
            self.assertNotEqual(f.sample(i / 100, (0, math.sin(i / 10) * a, math.cos(i / 10) * a)), "flick")
        for i in range(20):
            self.assertNotEqual(f.sample(10 + i / 125, (0, 0, waveform(i / 125))), "flick")

    def test_disambiguation(self):
        for devices, expected in [([], "absent"), ([4, 8], "ambiguous")]:
            stub = type("Stub", (), {"matching": lambda _, key: devices})()
            self.assertEqual(list(motion.SDL.events(stub, "ps5")), [expected])

    def test_private_hub(self):
        with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, XDG_RUNTIME_DIR=root):
            with motion.hub_socket() as sock:
                with self.assertRaises(OSError), motion.hub_socket():
                    self.fail()
                a = detector.GameFlick()
                with patch.object(detector, "monotonic", return_value=0) as clock:
                    for i in range(70):
                        clock.return_value = i / 100
                        a.update((0, 4096 * waveform(i / 100 - .49), 0))
                    a.close()
                items = []
                while select.select([sock], [], [], 0)[0]:
                    items.append(sock.recv(64))
                self.assertEqual(items, [b"still", b"ready", b"flick", b"ready"])
            self.assertFalse(os.path.exists(detector.address()))

    def test_sensor(self):
        with virtual() as (api, put):
            update = api.UpdateGamepads
            start = monotonic()
            def samples():
                put(waveform(monotonic() - start - .61))
                update()
            api.UpdateGamepads = samples
            states = []
            events = api.events("ps5")
            try:
                for state in events:
                    states.append(state)
                    if monotonic() - start > 1.25:
                        break
            finally:
                events.close()
            self.assertEqual(states.count("flick"), 1, states)
            self.assertIn("ready", states)


def fixture(game):
    """Drive the actual Linux game stream using a private process-local Hub."""
    with tempfile.TemporaryDirectory() as root, patch.dict(os.environ, XDG_RUNTIME_DIR=root), \
            play_local.make_server(game, 0) as server, patch.object(play_local, "open_hub", lambda: None):
        command = threading.Event()
        end = threading.Event()
        def worker():
            peer = detector.GameFlick()
            start = -1.
            while not end.wait(.008):
                if command.is_set():
                    start = monotonic()
                    command.clear()
                peer.update((0., 4096. * waveform(monotonic() - start), 0.))
            peer.close()
        thread = threading.Thread(target=worker)
        thread.start()
        threading.Thread(target=server.serve_forever, daemon=True).start()
        print(f"http://{play_local.HOST}:{server.server_port}/", flush=True)
        try:
            for line in sys.stdin:
                if line.strip() == "flick":
                    command.set()
        finally:
            end.set()
            thread.join()
            server.shutdown()


if __name__ == "__main__":
    if sys.argv[1:2] == ["--fixture"]:
        fixture(Path(sys.argv[2]))
    else:
        unittest.main()
