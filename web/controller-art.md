## Controller guide credits

The PARKBOUND web preview uses local copies of product photos to help players identify a controller, find its pairing button and check its controls. The yellow indicators are drawn by the game. Opening the guide does not fetch media from other sites.

| Hardware | Reference and source | Files in `ui/art/pads` |
| --- | --- | --- |
| Xbox Wireless Controller | [Microsoft Xbox, Series X and S](https://www.xbox.com/en-US/accessories/controllers/xbox-wireless-controller) | xbox.jpg, xbox-pair.jpg |
| DualSense | [Sony Interactive Entertainment, PlayStation 5](https://www.playstation.com/en-us/accessories/dualsense-wireless-controller/) | dualsense.jpg, dualsense-usb.jpg |
| DualShock 4 | [Sony Interactive Entertainment, PlayStation 4](https://www.playstation.com/en-us/accessories/dualshock-4-wireless-controller/) | dualshock.jpg, dualshock-usb.jpg |
| Nintendo Switch Pro Controller | [Nintendo Japan](https://www.nintendo.com/jp/hardware/switch/accessories/index.html) and [Nintendo US](https://www.nintendo.com/us/store/products/pro-controller/) | pro.jpg, pro-pair.jpg |
| Nintendo Switch 2 Pro Controller | [Nintendo US](https://www.nintendo.com/us/store/products/nintendo-switch-2-pro-controller-123674/) | pro2.jpg, pro2-pair.jpg |
| SN30 Pro | [8BitDo SN30 Pro Bluetooth](https://www.8bitdo.com/sn30-pro-g-classic-or-sn30-pro-sn/) | sn30.png |

The product photographs and marks belong to their respective owners. They are included for local design evaluation. Public distribution rights for these photos have not been established. The hardware manufacturers do not sponsor this project.

[Kenney Input Prompts](https://kenney.nl/assets/input-prompts) 1.5A provides the separate in-game and menu button symbols under CC0. `prompt_font.py` converts selected vectors from the original package to `park-buttons.ttf` for HTML and Godot. Run `python3 web/prompt_font.py path/to/input-prompts.zip` with fontTools installed to rebuild it.
