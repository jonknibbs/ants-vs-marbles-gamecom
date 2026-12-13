# Ants vs Marbles for the Game.com

A port of [Ants vs Marbles](https://talkingdead.co.uk/avm/), a lane-defence game where you
drop marbles on ants climbing a marble maze, to the Tiger Game.com. It is written in SM8521
assembly and built with [Game.com Studio](https://github.com/jonknibbs/gamecom-studio)'s
assembler, and tested headless on the COMplete emulator.

<p>
<img src="docs/screenshots/title.png" width="32%" alt="The title screen: Ants vs Marbles, with an ant and a rolling marble">
<img src="docs/screenshots/level8.png" width="32%" alt="Level 8: ants chewing at marbles at the bottom of the board, two ramps above them and the item bar on the right">
<img src="docs/screenshots/queen.png" width="32%" alt="Free play: the Queen spanning all five lanes">
</p>

Status: playable in the emulator. The campaign, free play, the tutorial and sound effects are
in. Still to come is the hardware pass: speed on a full board (a busy one still drops ticks)
and the final release cart. See [docs/plan.md](docs/plan.md).

## Building and testing

You need the studio and the emulator checked out beside this repo and built in release mode
(`gcs` and `gc-cli`), and Python 3.10 or later.

```
python tools/check.py      # build the carts, check their headers, run every scenario
```

The release cart is `out/avm.tgc`.

## Playing it in the emulator

To play the built cart in a window, run the emulator's desktop app (`gc-desktop`, built
alongside `gc-cli`). It needs the console BIOS, which it looks for in `$GC_ROM_DIR` or the
`Roms` folder of the `Game.com Recomp` repo:

```
cd "../Game.com Recomp/emulator"
target/release/gc-desktop.exe --cart "../../Ants vs Marbles Game.com/out/avm.tgc"
```

The console BIOS boots first: tap the cart's icon on its screen to start the game, and the
title comes up a few seconds later. `check.py` rebuilds `out/avm.tgc`, so run it first if
you have changed the source.
