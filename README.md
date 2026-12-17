# Ants vs Marbles for the Game.com

<img src="docs/social-preview.png" alt="Ants vs Marbles for the Tiger Game.com: the title screen and a game on level 8">

A port of [Ants vs Marbles](https://talkingdead.co.uk/avm/), a lane-defence game where you
drop marbles on ants climbing a marble maze, to the Tiger Game.com. It is written in SM8521
assembly and built with [Game.com Studio](https://github.com/jonknibbs/gamecom-studio)'s
assembler, and tested headless on the
[COMplete emulator](https://github.com/jonknibbs/COMplete).

<p>
<img src="docs/screenshots/title.png" width="32%" alt="The title screen: Ants vs Marbles, with an ant and a rolling marble">
<img src="docs/screenshots/level8.png" width="32%" alt="Level 8: ants chewing at marbles at the bottom of the board, two ramps above them and the item bar on the right">
<img src="docs/screenshots/queen.png" width="32%" alt="Free play: the Queen spanning all five lanes">
</p>

Status: playable in the emulator. The campaign, free play, the tutorial and sound effects are
in, and a busy board keeps its speed in the emulator. It has not yet been tried on a real
console: [docs/hardware-checks.md](docs/hardware-checks.md) lists what to check on a flash
cart, and the final release cart waits on those results. See [docs/plan.md](docs/plan.md).

## Building and testing

You need the studio and the emulator checked out beside this repo and built in release mode
(`gcs` and `gc-cli`), and Python 3.10 or later.

```
python tools/check.py      # build the carts, check their headers, run every scenario
```

The release cart is `out/Ants vs Marbles (2026) (Homebrew).tgc`.

## Playing it in the emulator

You need the cart, `Ants vs Marbles (2026) (Homebrew).tgc`, from the
[latest release](https://github.com/jonknibbs/ants-vs-marbles-gamecom/releases/latest) (or build it as
above), and the
[COMplete emulator](https://github.com/jonknibbs/COMplete): take a ready-built app for
Windows, macOS or Linux from its
[releases page](https://github.com/jonknibbs/COMplete/releases).

The console's BIOS is not included with the emulator, but you don't need it: the game runs on
the open BIOS that comes in COMplete's
[`emulator/demo/`](https://github.com/jonknibbs/COMplete/tree/main/emulator/demo) folder.

1. Download `open-internal.bin` and `open-kernel.bin` from that folder.
2. In the app, choose **File → BIOS → Load BIOS…** and pick `open-internal.bin`, then
   `open-kernel.bin`.
3. Open the cart. The title comes up at once.

If you have dumps of your own console's BIOS, you can load those instead. The console's menu
boots first: tap the cart's icon, and the title comes up a few seconds later.

### In colour

Each release also has a colour pack for COMplete, `Ants.vs.Marbles.2026.Homebrew.gcpack`:
the marbles, ants and items in their colours from the original game, on sand. It is
optional: the game plays the same without it, in the Game.com's greys.

1. Download the `.gcpack` from the same release as the cart (a pack fits only its own
   release's cart).
2. Rename it to the CRC on its second line, `cart XXXXXXXX ...`: `6C2D86D3.gcpack` for
   0.4.1.
3. Copy it into COMplete's `colour-packs` folder (create it if it isn't there):
   `%APPDATA%\COMplete\colour-packs` on Windows,
   `~/Library/Application Support/COMplete/colour-packs` on macOS,
   `~/.config/complete-gamecom/colour-packs` on Linux. Opening the cart loads it.

The pack's source and the tool that builds it are in [`colour/`](colour/); see
[colour/README.md](colour/README.md).

<p>
<img src="docs/screenshots/colour/title.png" width="32%" alt="The title in colour">
<img src="docs/screenshots/colour/board.png" width="32%" alt="Level 8 in colour: a marble of each kind and ants of five colours">
<img src="docs/screenshots/colour/queen.png" width="32%" alt="Free play in colour: the dark-red Queen and the item bar">
</p>

## Controls

The mouse is the stylus: click the screen to tap. Everything on the board can be done that
way. The keys below are the emulator's defaults.

| Game.com | Keyboard | In the game |
|---|---|---|
| Stylus | Left mouse button | Choose an item on the bar, place it in a lane at that height, collect crumbs, set a spring's strength |
| Direction pad, left and right | Left and Right arrows | Move the cursor a lane, up to the highest drop |
| Direction pad, up and down | Up and Down arrows | Previous or next item; move through menus |
| C, D | A, S | Previous or next item |
| A | Z | Place or collect at the cursor; choose in menus |
| B | X | Cancel the selection or put back what the glove holds; back in menus; quit while paused |
| Pause | Space | Pause |
| Sound | M | Mute |
