"""The menu's world cards (MenuScreen._world_picker): one moment of each world's play, cut from the game's own
captures (tests/capture.tscn at iphone15_2556x1179) under the HUD and scaled to the card (2x its 169 x 112 units).

    python3 tools/art/world_cards.py W1_HANG.png W2_SWIM.png
      W1_HANG: --world=1 --shots=hang (the vine over the river, the crocodile lunging)
      W2_SWIM: --world=2 --shots=swim (under the Moon Lake, the Great Ghost's hand reaching for him)
"""
import sys
from PIL import Image

SIZE = (384, 254)
CROPS = [(230, 170, 1750, 1177), (330, 170, 1853, 1179)]
OUT = ["assets/art/ui/world_1.png", "assets/art/ui/world_2.png"]

for src, box, out in zip(sys.argv[1:3], CROPS, OUT):
    im = Image.open(src).convert("RGB").crop(box).resize(SIZE, Image.LANCZOS)
    im.save(out, optimize=True)
    print(out, im.size)
