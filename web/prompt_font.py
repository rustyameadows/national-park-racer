"""Regenerate the shared Godot/browser font from Kenney Input Prompts 1.5A.

Optional: python web/prompt_font.py path/to/input-prompts.zip (fontTools).
The build consumes the checked-in subset and never downloads anything.
Source: https://kenney.nl/assets/input-prompts (CC0). Each row is in
physical order, independent of the player's layout and button bindings.
"""
from pathlib import Path
import sys
from xml.etree import ElementTree
from zipfile import ZipFile
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

# E100/E120/E140/E160: face, shoulders, triggers, menu, stick clicks,
# D-pad, sticks, controller silhouette. PS4 shares the PS5 face buttons.
rows = [
    ("Xbox Series", "xbox_", "button_a button_b button_x button_y lb rb lt rt button_view button_menu ls rs", "controller_xboxseries"),
    ("Nintendo Switch", "switch_", "button_b button_a button_y button_x button_l button_r button_zl button_zr button_minus button_plus stick_l_press stick_r_press", "controller_switch_pro"),
    ("PlayStation Series", "playstation_", "button_cross button_circle button_square button_triangle trigger_l1 trigger_r1 trigger_l2 trigger_r2 !playstation5_button_create !playstation5_button_options button_l3 button_r3", "controller_playstation5"),
    ("Nintendo Switch", "switch_", "buttons_down buttons_right buttons_left buttons_up button_l button_r button_zl button_zr button_minus button_plus stick_l_press stick_r_press", "controller_switch_pro"),
]


def build(src):
    blank = TTGlyphPen(None).glyph()
    glyphs, metrics, cmap = {".notdef": blank}, {".notdef": (1000, 0)}, {}
    for row, (folder, prefix, names, shell) in enumerate(rows):
        names = names.split() + ["dpad_up", "dpad_down", "dpad_left", "dpad_right", "stick_l", "stick_r", "!" + shell]
        if row == 1:
            names += ["!Nintendo Wii/controller_wii_classic", "!Nintendo Switch 2/controller_switch_pro"]
        if row == 2:
            names += ["!controller_playstation4", "!playstation4_button_share", "!playstation4_button_options",
                      "!playstation3_button_select", "!playstation3_button_start"]
        for i, name in enumerate(names):
            stem = name[1:] if name.startswith("!") else prefix + name
            group, stem = stem.split("/") if "/" in stem else (folder, stem)
            tree = ElementTree.fromstring(src.read(f"{group}/Vector/{stem}.svg"))
            paths = [e.get("d") for e in tree.findall(".//{*}path")]
            bounds = BoundsPen(None)
            for d in paths:
                parse_path(d, bounds)
            x0, y0, x1, y1 = bounds.bounds
            scale = min(1050 / (y1-y0), 1550 / (x1-x0))
            width = round((x1-x0) * scale + 85)
            pen = TTGlyphPen(None)
            adapter = TransformPen(pen, (scale, 0, 0, -scale, 42-x0*scale, 358+(y0+y1)*scale/2))
            for d in paths:
                parse_path(d, adapter)
            code = 0xE100 + 32 * row + i
            key = "uni%04X" % code
            cmap[code] = key
            glyphs[key] = pen.glyph()
            metrics[key] = (width, 42)
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=910, descent=-205)
    fb.setupNameTable({"familyName": "Parkbound Buttons", "styleName": "Regular", "psName": "ParkboundButtons",
                       "copyright": "Kenney Input Prompts 1.5A. CC0. Adapted for PARKBOUND."})
    fb.setupOS2(sTypoAscender=910, sTypoDescender=-205, usWinAscent=910, usWinDescent=205)
    fb.setupPost()
    fb.setupHead(created=3760128000, modified=3760128000)
    fb.font.recalcTimestamp = False
    fb.save(Path(__file__).parent / "ui/art/park-buttons.ttf")


if __name__ == "__main__":
    with ZipFile(sys.argv[1]) as inputs:
        build(inputs)
