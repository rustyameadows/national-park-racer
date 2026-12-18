"""Pair the existing half-second lift test with the same boost policy as casual.

All regular trials use the original input script. This extra series changes
only the *test driver* in its own copies, allowing it to spend as casual does.
"""
from pathlib import Path
import sys

import sample
import pair
import pace95
import pace98

DRIVER = ("tests/race_runs.gd", '(style=="casual" or style=="save_lap"',
          '(style in ["casual","lift"] or style=="save_lap"')


def stamp():
    return sample.digest([Path(__file__), *(Path(m.__file__) for m in (pair,pace95,pace98))])


def enable():
    if "lift" not in sample.STYLES:
        sample.STYLES.append("lift")


if __name__=="__main__":
    folder=Path(sys.argv[1])
    for addon in (pair,pace95,pace98):
        marker=folder/(addon.__name__+".sha256")
        if not marker.exists() or marker.read_text()!=addon.stamp():
            raise RuntimeError("Run the full trials before adding brief lifts")
        addon.enable()
    marker=folder/"lift.sha256"
    if marker.exists() and marker.read_text()!=stamp():
        raise RuntimeError("Lift test changed. Run in a fresh directory.")
    marker.write_text(stamp())
    enable()
    for _,_,steps in sample.SCENARIOS.values():
        steps.append(DRIVER)
    sys.argv.extend(["--styles","lift"])
    sample.main()
