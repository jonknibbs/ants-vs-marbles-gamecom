# The colour pack

`Ants vs Marbles (2026) (Homebrew).gcpack` colours the game in the
[COMplete emulator](https://github.com/jonknibbs/COMplete): each marble, ant and item in its
colour from the original browser game, on sand. The Game.com's screen is 4 greys, so
the colour is the emulator's: the cart is unchanged and plays the same either way.

<p>
<img src="../docs/screenshots/colour/title.png" width="32%" alt="The title in colour: a brown-red ANTS, a red VS marble, a blue MARBLES, a brown ant and a gold marble">
<img src="../docs/screenshots/colour/board.png" width="32%" alt="Level 8 in colour: a Gold, Shooter, Frost, Twin and Glass marble across the lanes, a Steel and a Bomb, and ants of five colours climbing below">
<img src="../docs/screenshots/colour/queen.png" width="32%" alt="Free play in colour: the dark-red Queen across the lanes under her red health bar, the item bar's icons in their colours">
<img src="../docs/screenshots/colour/pieces.png" width="32%" alt="Level 5 in colour: orange track pieces on the board and the item bar">
<img src="../docs/screenshots/colour/won.png" width="32%" alt="The won screen in colour: a gold YOU WIN! over a gold marble and a flattened ant">
<img src="../docs/screenshots/colour/lost.png" width="32%" alt="The lost screen in colour: a red GAME OVER over a cracked gold marble and an ant">
</p>

## Using it

A pack fits one build of the cart, named by its CRC: this one is for the cart built from the
same commit (`cart` on its second line). It fits the 0.4.0 release cart, `07DAD884`. Each
release carries its own pack beside the cart, as `Ants.vs.Marbles.2026.Homebrew.gcpack`.

- **Install:** copy it into COMplete's `colour-packs` folder named `07DAD884.gcpack` (the CRC
  on its `cart` line): `%APPDATA%\COMplete\colour-packs` on Windows,
  `~/Library/Application Support/COMplete/colour-packs` on macOS,
  `~/.config/complete-gamecom/colour-packs` on Linux, or `settings/colour-packs` beside a
  portable install. Opening the cart then loads it; the **Colour packs** setting turns packs
  off.
- **Try it:** open it with **Open...** in **Tools → Colourize...**, or
  `gc-cli run --cart <cart> --colour-pack <this pack>`.

## Changing it

[`colours.txt`](colours.txt) is the source: the colour ramps and which ramp each picture in
`art/` and each CPU drawing routine takes. After changing it, or anything in the game:

```
python tools/colour.py           # build the release cart and write the pack for it
python tools/colour.py --check   # what check.py runs: the pack is current, and every
                                 #   screen it looks at is wholly coloured
```

`python tools/colour.py --screenshots` makes the pictures above again (into
`docs/screenshots/colour/`, from the screens the check looks at; it needs Pillow). Never edit
the `.gcpack` by hand: the tool writes it again. A new picture in `art/` needs an
`art` line, and a new routine that writes VRAM with the CPU needs `.w0`, `.w1`... labels on
its writes and a `writer` line; the check fails until they have them.
