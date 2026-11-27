ETEA's icons, in four packs to pick from in Settings › Bar › Icons:

- `phosphor-fill/`: [Phosphor](https://phosphoricons.com) filled, the default pack. The plain strokes (plus, cross, check, list) are in the Bold weight there, since filling would otherwise close them into a square. MIT license, see `phosphor/LICENSE.txt`.
- `phosphor/`: Phosphor outlined, Regular weight. MIT license.
- this folder itself: [Material Symbols](https://fonts.google.com/icons), Rounded style, filled. Apache 2.0 license, see `LICENSE.txt`.
- `material-light/`: Material Symbols Rounded outlined, weight 300. Apache 2.0 license.

They're all recoloured white so the shell can tint them, and carry the same names from one pack to the next. An icon missing from a pack is taken from this one.

`packs.tsv` gives each icon's name at Material and at Phosphor. To add one: the filled icon in this folder, a line in the table, then `scripts/icon-packs.py` rebuilds the other packs.
