# Controller illustrations

[Source and correction prompts](prompts.md) · [Hardware references](../../web/controller-art.md) · [Shipping WebP files](../../web/ui/art/pads/) · [Indicator placement](../../web/ui/pad-art.js)

These are the full-size, monochrome illustration masters for the pairing and controls guide introduced in [5f4d369](https://github.com/rustyameadows/national-park-racer/commit/5f4d369). Use the same angle, ink, crosshatching and contour weight across families. Place pairing targets and live button highlights in the interface. On a rear view the player's right hand appears on the left of the image.

| Controller | Front | Top | Rear |
|---|---|---|---|
| Xbox Wireless | [![Xbox Wireless front](masters/xbox-front.png)](masters/xbox-front.png) | [![Xbox Wireless top](masters/xbox-top.png)](masters/xbox-top.png) | [![Xbox Wireless back](masters/xbox-back.png)](masters/xbox-back.png) |
| DualSense | [![DualSense front](masters/ps5-front.png)](masters/ps5-front.png) | [![DualSense top](masters/ps5-top.png)](masters/ps5-top.png) | [![DualSense back](masters/ps5-back.png)](masters/ps5-back.png) |
| DualShock 4 | [![DualShock 4 front](masters/ps4-front.png)](masters/ps4-front.png) | [![DualShock 4 top](masters/ps4-top.png)](masters/ps4-top.png) | [![DualShock 4 back](masters/ps4-back.png)](masters/ps4-back.png) |
| Switch Pro | [![Switch Pro front](masters/switch-front.png)](masters/switch-front.png) | [![Switch Pro top](masters/switch-top.png)](masters/switch-top.png) | [![Switch Pro back](masters/switch-back.png)](masters/switch-back.png) |
| Switch 2 Pro | [![Switch 2 Pro front](masters/switch2-front.png)](masters/switch2-front.png) | [![Switch 2 Pro top](masters/switch2-top.png)](masters/switch2-top.png) | [![Switch 2 Pro back](masters/switch2-back.png)](masters/switch2-back.png) |
| 8BitDo Pro 3 | [![8BitDo Pro 3 front](masters/pro3-front.png)](masters/pro3-front.png) | — | — |
| 8BitDo SN30 Pro | [![8BitDo SN30 Pro front](masters/bitdo-front.png)](masters/bitdo-front.png) | [![8BitDo SN30 Pro top](masters/bitdo-top.png)](masters/bitdo-top.png) | [![8BitDo SN30 Pro back](masters/bitdo-back.png)](masters/bitdo-back.png) |

Use [the unmarked face](masters/generic-front.png) for an unknown device. Keep the [Kenney symbol font](../../web/prompt_font.py) separate from the drawings. Verify button positions against [the current controls](../../web/ui/gamepad.js) and physical hardware.

[encode.cjs](encode.cjs) contains the original grayscale conversion. With Node and sharp 0.35.6, `node art/controllers/encode.cjs` compares all 20 exports with the checked-in files in memory. Only `--write` updates the web assets. Recheck [web](../../web/ui/pad-art.js) and [Mac](../../apple/Platform/Overlay.swift) button positions after any change to the outline, crop or scale.
