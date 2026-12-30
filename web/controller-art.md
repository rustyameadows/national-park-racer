## PARKBOUND controller illustrations

The guide contains original monochrome illustrations made with OpenAI ImageGen. Each of six models has a front, top and rear drawing. An unlabeled face stands in for an unidentified controller. The Mac picker also has a front view of the 8BitDo Pro 3. The diagrams simplify small details and omit the brands’ logos. They are visual aids. They do not imply hardware certification or manufacturer endorsement.

The [full-resolution PNGs, illustration notes and export recipe](../art/controllers/README.md) are preserved with the game. The guide uses local WebP files. It makes no remote image requests. For placement of controls and seams we consulted the following references.

| Model | Reference material |
| --- | --- |
| Xbox Wireless Controller | [Xbox Series X and S](https://www.xbox.com/en-US/accessories/controllers/xbox-wireless-controller) |
| DualSense | [PlayStation 5](https://www.playstation.com/en-us/accessories/dualsense-wireless-controller/) and [back diagram](https://www.playstation.com/en-us/support/hardware/troubleshoot-dualsense/) |
| DualShock 4 | [PlayStation 4](https://www.playstation.com/en-us/accessories/dualshock-4-wireless-controller/) and [back diagram](https://www.playstation.com/en-us/support/hardware/troubleshoot-dualshock-4/) |
| Nintendo Switch Pro Controller | [Nintendo controller diagrams](https://www.nintendo.com/au/support/articles/nintendo-switch-pro-controller-diagram/), [product views](https://www.nintendo.com/us/store/products/pro-controller/) and [Nintendo Japan](https://www.nintendo.com/jp/hardware/switch/accessories/index.html) |
| Nintendo Switch 2 Pro Controller | [Nintendo product views](https://www.nintendo.com/us/store/products/nintendo-switch-2-pro-controller-123674/) |
| 8BitDo Pro 3 (Mac) | [8BitDo Pro 3](https://www.8bitdo.com/pro3/), [front view](https://shop.8bitdo.com/cdn/shop/files/18_1c059893-dbd1-4158-937b-4725a6d2992a.jpg) and [button diagram](https://download.8bitdo.com/Manual/Controller/Pro3/8BItDo-Pro-3-Bluetooth-Gamepad-for-EN.pdf#page=2) |
| SN30 Pro | [8BitDo SN30 Pro](https://www.8bitdo.com/sn30-pro-g-classic-or-sn30-pro-sn/), [product views](https://shop.8bitdo.com/products/8bitdo-sn30-pro-bluetooth-gamepad) and [iFixit guide to the back panel](https://documents.cdn.ifixit.com/pdf/ifixit/guide_124090_en.pdf#page=3) |

The game draws the pairing markers and live indicators separately. From the top or back, the player’s right trigger appears on the left of the drawing.

[Kenney Input Prompts](https://kenney.nl/assets/input-prompts) 1.5A provides the separate in-game and menu button symbols under CC0. `prompt_font.py` converts selected vectors from the original package to `park-buttons.ttf` for HTML and Godot. Run `python3 web/prompt_font.py path/to/input-prompts.zip` with fontTools installed to rebuild it.
