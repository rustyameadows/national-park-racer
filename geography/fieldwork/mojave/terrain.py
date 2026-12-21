#!/usr/bin/env python3
"""Read the pinned 3DEP sparse cache safely. Check every in-mask metre or export a clipped DEM."""
from __future__ import annotations

import argparse
from contextlib import ExitStack
import json
from math import ceil, floor
from pathlib import Path
from tempfile import NamedTemporaryFile

import numpy as np
import rasterio
from rasterio.features import geometry_mask
from rasterio.transform import from_origin
from rasterio.windows import Window

BASE = Path(__file__).resolve().parent
REGIONS = json.loads((BASE / "worlds.json").read_text())["regions"]
CATALOGUE = json.loads((BASE / "rasters.json").read_text())
STEP = 1024


class Heights:
    """One-metre, north-up DEM windows from a private cache. Use after restore.py --check."""

    def __init__(self, cache, region):
        self.world = REGIONS[region]
        self.cache = Path(cache).resolve()
        self.sources = []
        self.stack = ExitStack()
        by_id = {r["key"]: (name, r) for name, r in CATALOGUE.items()
                 if name.startswith(region + "/") and r["kind"] == "h"}
        self.inputs = [by_id[key] for key in self.world["readOrder"]]
        self.shape = {"type": "Polygon", "coordinates": [self.world["mask_EN_m"]]}

    def __enter__(self):
        try:
            for name, rec in self.inputs:
                path = (self.cache / name).resolve()
                if self.cache not in path.parents or path.stat().st_size != rec["bytes"]:
                    raise ValueError(f"Check input {path}")
                ds = self.stack.enter_context(rasterio.open(path))
                xmin, _, _, ymax = rec["bbox"]
                level = rec["level0"]
                if (ds.crs.to_epsg() != 26911 or list(ds.shape[::-1]) != level["size"]
                        or list(ds.block_shapes[0][::-1]) != level["block"]
                        or not ds.transform.almost_equals(from_origin(xmin, ymax, 1, 1), precision=0.001)):
                    raise ValueError(f"Unexpected georeferencing or block size for {path}")
                self.sources.append((rec, ds))
        except BaseException:
            self.stack.close()
            raise
        return self

    def __exit__(self, *exc):
        self.sources.clear()
        return self.stack.__exit__(*exc)

    def window(self, west, north, width, height, clip=True):
        """Pixel (i,j) is centred at E=west+j+0.5, N=north-i-0.5. Outside the mask returns NaN."""
        if not all(isinstance(a, int) for a in (west, north, width, height)) or min(width, height) <= 0:
            raise ValueError("Use integer-metre corner and positive integer dimensions.")
        if not self.sources:
            raise RuntimeError("Use Heights inside a with block.")
        inside = (geometry_mask([self.shape], (height, width), from_origin(west, north, 1, 1), invert=True)
                  if clip else np.ones((height, width), dtype=bool))
        data = np.full((height, width), np.nan, dtype="float32")
        if not inside.any():
            return data
        for rec, ds in self.sources:
            x0, y0, x1, y1 = rec["bbox"]
            if west >= x1 or west + width <= x0 or north <= y0 or north - height >= y1:
                continue
            tw, th = rec["level0"]["block"]
            # Each tuple identifies a verified, contiguous run of compressed blocks.
            for row, first, stop in rec["level0"]["rows"]:
                x = max(west, x0 + first * tw)
                y = min(north, y1 - row * th)
                w = min(west + width, x1, x0 + stop * tw) - x
                h = y - max(north - height, y0, y1 - (row + 1) * th)
                if w < 1 or h < 1:
                    continue
                selection = np.s_[north-y:north-y+h, x-west:x-west+w]
                target = data[selection]
                need = inside[selection] & np.isnan(target)
                if not need.any():
                    continue
                values = ds.read(1, window=Window(x - x0, y1 - y, w, h))
                valid = need & (values > -500) & (values < 9500)
                target[valid] = values[valid]
        if clip and np.any(inside & ~np.isfinite(data)):
            raise ValueError(f"Missing terrain near {west} E, {north} N. Restore and check all 1 m ranges.")
        return data


def audit(cache, region, output=None):
    world = REGIONS[region]
    points = world["mask_EN_m"]
    xmin, xmax = floor(min(p[0] for p in points)), ceil(max(p[0] for p in points))
    ymin, ymax = floor(min(p[1] for p in points)), ceil(max(p[1] for p in points))
    cells, low, high = 0, float("inf"), float("-inf")
    expected = world["heightAudit"]
    tmp = None
    if output:
        output = Path(output).expanduser().resolve()
        if output.exists() or BASE in output.parents or output.suffix.lower() != ".tif":
            raise ValueError("Choose a new .tif file in an existing scratch directory.")
    try:
        with Heights(cache, region) as data, ExitStack() as stack:
            if output:
                with NamedTemporaryFile(dir=output.parent, suffix=".tif", delete=False) as stub:
                    tmp = Path(stub.name)
                dst = stack.enter_context(rasterio.open(
                    tmp, "w", driver="GTiff", width=xmax-xmin, height=ymax-ymin, count=1,
                    crs="EPSG:26911", transform=from_origin(xmin, ymax, 1, 1), dtype="float32",
                    nodata=-9999.0, tiled=True, blockxsize=512, blockysize=512, compress="deflate",
                    predictor=3, BIGTIFF="IF_SAFER"))
                dst.update_tags(SOURCE="USGS 3DEP, see rasters.json", VERTICAL="NAVD88 metres",
                                MASK="PARKBOUND fictional game area")
            for y in range(ymax, ymin, -STEP):
                for x in range(xmin, xmax, STEP):
                    w, h = min(xmax-x, STEP), min(y-ymin, STEP)
                    values = data.window(x, y, w, h)
                    ok = np.isfinite(values)
                    cells += int(ok.sum())
                    if ok.any():
                        low = min(low, float(np.nanmin(values)))
                        high = max(high, float(np.nanmax(values)))
                    if output:
                        values[~ok] = -9999.0
                        dst.write(values, 1, window=Window(x-xmin, ymax-y, w, h))
            measured = (cells, round(low, 3), round(high, 3))
            wanted = (expected["inMaskCentres"], expected["low"][2], expected["high"][2])
            if measured != wanted:
                raise ValueError(f"{region}: expected {wanted}, observed {measured}")
        if output:
            output.hardlink_to(tmp)
        print(f"{region}: {cells:,} cells, {low:.3f} to {high:.3f} m NAVD88, complete", flush=True)
    finally:
        if tmp:
            tmp.unlink(missing_ok=True)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--cache", type=Path, required=True)
    p.add_argument("--region", choices=list(REGIONS))
    p.add_argument("--output", type=Path, help="New private GeoTIFF when one region is selected.")
    args = p.parse_args()
    if args.output and not args.region:
        p.error("--output requires exactly one --region")
    for k in [args.region] if args.region else REGIONS:
        audit(args.cache, k, args.output)
