# The colour pack

`Ants vs Marbles (2026) (Homebrew).gcpack` colours the game in the
[COMplete emulator](https://github.com/jonknibbs/COMplete): each marble, ant and item in its
colour from the original browser game, on light sand. The Game.com's screen is 4 greys, so
the colour is the emulator's: the cart is unchanged and plays the same either way.

## Using it

A pack fits one build of the cart, named by its CRC: this one is for the cart built from the
same commit (`cart` on its second line). It fits the 0.4.0 release cart, `07DAD884`.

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

Never edit the `.gcpack` by hand: the tool writes it again. A new picture in `art/` needs an
`art` line, and a new routine that writes VRAM with the CPU needs `.w0`, `.w1`... labels on
its writes and a `writer` line; the check fails until they have them.
