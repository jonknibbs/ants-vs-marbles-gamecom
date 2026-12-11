# Ants vs Marbles for the Game.com

A port of [Ants vs Marbles](https://talkingdead.co.uk/avm/), a lane-defence game where you
drop marbles on ants climbing a marble maze, to the Tiger Game.com. It is written in SM8521
assembly and built with [Game.com Studio](https://github.com/jonknibbs/gamecom-studio)'s
assembler, and tested headless on the COMplete emulator.

Status: planning. See [docs/plan.md](docs/plan.md).

## Building and testing

You need the studio and the emulator checked out beside this repo and built in release mode
(`gcs` and `gc-cli`), and Python 3.10 or later.

```
python tools/check.py      # build the carts, check their headers, run every scenario
```

The release cart is `out/avm.tgc`.
