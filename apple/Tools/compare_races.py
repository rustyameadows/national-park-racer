"""Build a standalone comparison from two default --stability capture directories."""
import argparse
import base64
import json
from pathlib import Path
import struct


def reports(directory):
    rows = json.loads((directory / "stability.json").read_text())
    return {row["code"] + row["test"]: float(row["over12"]) for row in rows}


def capture(path):
    data = path.read_bytes()
    if not data.startswith(b"\x89PNG\r\n\x1a\n") or struct.unpack(">II", data[16:24]) != (1440, 900):
        raise ValueError(f"Expected a 1440 × 900 PNG at {path}. Run without --retina.")
    return base64.b64encode(data).decode("ascii")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("before", "after", "output"):
        parser.add_argument(name, type=Path)
    args = parser.parse_args()
    runs = [args.before, args.after]
    measurements = [reports(p) for p in runs]
    images, values = {}, {}
    for code in ("YOSE", "JOTR", "OLYM"):
        for mode, frames in (("fixed", ["still-24", "still-25"]), ("moving", ["moving-0", "moving-1"])):
            key = code + mode
            values[key] = [report[key] for report in measurements]
            images[key] = [capture(p / f"{code}-{frame}.png") for p in runs for frame in frames]
    template = Path(__file__).with_name("race_comparison.html").read_text()
    page = template.replace("SUMMARY_DATA", json.dumps(values, allow_nan=False))
    args.output.write_text(page.replace("SOURCE_DATA", json.dumps(images)))


if __name__ == "__main__":
    main()
