# Asset examination (20 December 2026)

Inspection used existing Godot 4.7.2 Image.load_from_file for source dimensions, and production Art.portrait/gate calls to evaluate actual extracted image alpha. No dependencies installed or production assets modified. The temporary diagnostic script was stored in ignored .godot. Godot warned that raw image loading is unsuitable in an export; that warning was caused by the diagnostic, production uses imported texture resources.

## Production image dimensions

RGBA8 bytes = width × height × 4, excludes compression, mipmaps, GPU allocation overhead, cache and copies.

| Image | Dimensions | RGBA8 bytes |
|---|---:|---:|
| family-sheet.webp | 779×498 | 1,551,768 |
| forest-dragon.png, forest-wing.png, forest-blink.png, forest-veins.png, forest-flowers.png, forest-pearl.png (each) | 330×254 | 335,280 |
| leaf.png | 35×48 | 6,720 |
| meadow.webp | 1728×219 | 1,513,728 |
| obstacle-sheet.png | 1448×1086 | 6,290,112 |
| paper.webp | 360×307 | 442,080 |
| stone-arch.png | 350×278 | 389,200 |
| valley.webp | 1728×576 | 3,981,312 |

## Mask examination

For each production cutout count pixels with .02 < alpha < .98; of those, pale RGB (r>.76, g>.70, b>.60); and pale partial pixels below 80% image height. These heuristic thresholds show residual translucent light pigment including intentional watercolor or shadow, not a defect count.

| Cutout | Size | Partly transparent | Pale partial | Bottom pale partial |
|---|---:|---:|---:|---:|
| Forest card | 263×219 | 1195 | 1195 | 855 |
| Sun | 249×219 | 2323 | 2323 | 865 |
| Flower | 266×219 | 3149 | 3149 | 862 |
| Cloud | 254×228 | 5170 | 5170 | 1033 |
| Moon | 244×228 | 2065 | 2065 | 1046 |
| Crystal | 279×228 | 2380 | 2380 | 1017 |
| Stone | 350×278 | 5919 | 2269 | 485 |
| Mushroom | 262×258 | 4749 | 4543 | 1651 |
| Branch | 308×257 | 4708 | 4631 | 2220 |
| Cloud gate | 271×256 | 8943 | 8938 | 1744 |
| Crystal gate | 253×269 | 5075 | 5067 | 1419 |

Source family sheet visibly contains standing silhouettes, pale illustrated ground shadows and warm paper. Obstacle sheet includes pale blue cloud ring and several gates with grass/shadow. Production cutouts use a color-based alpha mask; bottom residual pixels support investigation of reported foot/edge remnants.

Manual inspection of pre-existing 640×320 desktop screenshots (historical capture, no revision proof): 02-forest-hover vs 04-forest-magic shows subtle veins and flowers, small differences in wing motion, with the star count changed. 07-moon shows a standing pose airborne and a pale patch at the feet and base of the gate. The captures use varying pose/background/time, so no controlled image difference establishes magic visibility. Current windowed test reproduced screenshot creation and the same visual observations; inspected current captures are [Forest hover](forest-hover.png), [Forest at maximum magic](forest-magic.png) and [Moon flight](moon-flight.png). They show no private interface data. Android observations remain user-reported. No actual on-device display/contrast measurement.

Reproduce by running the [Dragon smoke](../../../tests/dragon_adventure_smoke.gd) windowed and viewing generated captures beneath builds/screenshots/0.7.20-dragon-adventure/. Original [concept art](../../dragon_adventure/references/) and [production art](../../../dragon_adventure/art/) in snapshot are inspectable independently.
