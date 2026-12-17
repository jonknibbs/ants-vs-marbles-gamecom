# How Ants vs Marbles on the Game.com works

An overview of the project and the cartridge it produces, for a reader who knows computers
but not this codebase or the Game.com's hardware. It starts with the whole picture and goes
down to the memory map. A glossary at the end covers the console-specific terms.

1. [The short version](#1-the-short-version)
2. [The pieces](#2-the-pieces)
3. [From text files to a cartridge](#3-from-text-files-to-a-cartridge)
4. [What happens when you switch it on](#4-what-happens-when-you-switch-it-on)
5. [Where the rules and pictures come from](#5-where-the-rules-and-pictures-come-from)
6. [Inside the ROM](#6-inside-the-rom)
7. [How we know it works](#7-how-we-know-it-works)
8. [Glossary](#8-glossary)

---

## 1. The short version

**Ants vs Marbles** is a lane-defence browser game: ants climb five lanes of a marble run,
and you drop marbles (and place items) to stop them getting out. This project ports it to the
**Tiger Game.com**, a 1997 handheld with an 8-bit Sharp SM8521 CPU, a 200x160 touch screen in
4 shades of grey, and 6 KiB of RAM free for a game.

The web game's TypeScript can't be carried across, so the game is rewritten from scratch in
hand-written SM8521 assembly. The rules, numbers and art are converted to fit.

The output is one file, `out/Ants vs Marbles (2026) (Homebrew).tgc`: a 256 KiB cartridge image, the size of a real Game.com
cart chip. It runs in the COMplete emulator (with the console's BIOS or an open stand-in) and
is meant to run on real hardware from a flash cart.

---

## 2. The pieces

| Piece | What it is | Where it lives |
|---|---|---|
| The console | SM8521 CPU, 200x160 2-bit LCD with two VRAM pages, a 13x10 touch grid, buttons, a simple sound chip, a DMA blitter, and a BIOS that shows the menu, starts carts and keeps save records | The hardware, or the emulator |
| The game's source | About 7,000 lines of SM8521 assembly, plus the rules and the art as text | `src/`, `art/` |
| The toolchain | Python generators, and Game.com Studio's assembler (`gcs asm`) | `tools/`, and the sibling repo `../Game.com development tooling` |
| The ROM | The cartridge image and its symbol file | `out/Ants vs Marbles (2026) (Homebrew).tgc`, `.sym` beside it |
| The emulator | COMplete, and its headless command-line runner `gc-cli`, which the tests drive | Sibling repo `../Game.com Recomp/emulator` |

### Why hand-written assembly?

There is no C compiler for the SM8521 in this toolchain. Game.com Studio does have a
higher-level engine, but it is a bytecode VM built for room-and-actor games (adventures,
platformers). Ants vs Marbles moves up to about 45 ants, 40 marbles and dozens of shots,
shards and crumbs every tick, at 60 ticks a second, on a CPU with about 92,600 cycles a frame.
That takes tight native loops over entity tables, and direct control of the DMA budget.
Studio's Starfall example supplied the boilerplate: the cart header, the BIOS launch protocol,
the Timer1 tick, double-buffered VRAM, the blitter, text, input, sound and saving.

---

## 3. From text files to a cartridge

The rules and the art are both kept as text. Generators turn them into assembly source
and binary data, and one assembler call per entry file links everything into a ROM.

```
  RULES                         ART                          CODE
  numbers from the web game     pictures drawn in            hand-written assembly
  (in tools/rules_gen.py)       characters (art/*.txt)       (src/game.s, src/play.s)
        |                             |                             |
   tools/rules_gen.py            tools/art.py                       |
   converts units                packs every picture                |
        |                        into one 16 KiB sheet              |
        v                             v                             |
  src/rules.s  (constants)      src/sheet.bin (pixels)              |
  src/tables.s (lookup tables)  src/sheet.s   (where each is)       |
        |                             |                             |
        +-------------+---------------+-----------------------------+
                      |
              src/main.s  (the "entry file": the list of what goes in)
                      |
              gcs asm   (Game.com Studio's assembler)
                      |
                      v
              out/Ants vs Marbles (2026) (Homebrew).tgc
              + its .sym (a map of names to addresses)
```

Step by step:

1. **The rules.** Every number in the game (how fast an ant walks, how hard a marble hits, how
   much an item costs) is written once in `tools/rules_gen.py`, in the original web game's
   units. The script converts them to the Game.com's units and writes `src/rules.s` and
   `src/tables.s`. `docs/rules.md` explains every conversion. Nobody edits the generated files
   by hand.
2. **The art.** Each sprite is a text file in `art/` where each character is one pixel: `.` is
   see-through, `o` white, `1` light grey, `2` dark grey, `3` black. `tools/art.py` packs them
   all, through `gcs img`, into `src/sheet.bin`: one 16 KiB image bank in the layout the DMA
   blitter reads (column-major, 2 bits a pixel). It also writes `src/sheet.s`, a set of
   `NAME_X/Y/W/H` constants that say where each picture sits.
3. **The code.** `src/game.s` is the frame of the game: start-up, the main loop, input, menus
   and drawing. `src/play.s` is the rules in play: ants, marbles, shots, crumbs, items.
4. **The entry file.** `src/main.s` is only 16 lines long. It switches every test option off,
   then pulls in the rules, the art, the code and the tables, and puts the sprite sheet in
   its own bank.
5. **The assembler.** `gcs asm` assembles the whole include tree in one pass and writes the
   ROM, the header and its checksums included. It also writes the `.sym` beside it, every label's
   address, which the tests and the profiler use to find things by name.

One command does all of this and then runs every test:

```
python tools/check.py
```

### Test carts

The same build makes about 50 more ROMs, one per entry file in `tests/carts/`. Each includes
the same game sources but sets the compile-time `TEST_*` switches differently: boot straight
into a level (`TEST_STATE`, `TEST_LEVEL`), replace the level's schedule with a scripted list of
spawns and drops in bank `$22` (`TEST_SCRIPT`), pre-write a save record (`TEST_SAVE`), or give
unlimited crumbs (`DEV_CASH`, in `dev.s`). A test then starts at the mechanic it checks instead
of driving the menus. The switches are recorded in the status block's `build_flags` byte, and a
scenario checks that it is 0 in the release ROM.

---

## 4. What happens when you switch it on

### Boot

1. The BIOS shows its menu, with the cart's title (`ANTMARBLE`) and icon from the header.
2. When you tap the icon, the BIOS maps the header's bank (`$20`) at `4000-5FFF` and calls `4020`
   with a message in `r2`. Message 0 means "run". Others, such as init, arrive at power-on and
   at launch, and must simply return, or the BIOS hangs.
3. `start` maps the data bank, points the Timer1 vector at the game's own handler (so the BIOS's
   tick, key repeat and auto power-off stop), clears the game's RAM, loads the save record,
   seeds the RNG from a constant, and draws the first screen.
4. Then the main loop runs until power-off.

The game is a state machine. `update` dispatches on one byte, `game_state`:

```
           +---------+   choose CAMPAIGN   +------------+  pick a level  +-------+
  boot --> |  TITLE  | ------------------> | LEVEL MENU | -------------> | INTRO |
           +---------+                     +------------+                +-------+
             ^   |  FREE PLAY or                                              |
             |   |  HOW TO PLAY                                               v
             |   +--------------------------------------------------->  +--------+
             |                                       Pause button  <--> | PLAYING| <--> PAUSED
             |                                                          +--------+
             |                              tutorial cards pause play -->  CARD
             |                                     /            \
             |                          all ants gone           an ant got through
             |                                 v                  v
             +--------------------------  +-------+          +--------+
                (after the last level)    |  WON  |          |  LOST  |
                                          +-------+          +--------+
                                             | next level's INTRO
```

Its values are 0 title, 1 playing, 2 paused, 3 won, 4 lost, 5 the level menu, 6 a level's
intro, and 7 a tutorial card (`ST_*` in `src/game.s`). Each state has its own `*_tick` routine.
Full-screen redraws (`show_state`) run outside the tick, from bank `$23`.

### Ticks and frames

The simulation and the rendering run on separate clocks, a fixed-timestep loop.

- A **tick** is one step of game logic. Timer1 interrupts at about 60.3 Hz
  (`TICK_LIMIT = 81`), and the handler (`tick_irq`) only increments `ticks`. All game time is
  counted in ticks, never in instruction counts, so the game's speed doesn't depend on how
  much the code costs.
- A **frame** is one rendered page. The main loop renders as often as it can, up to one per
  vblank.

The main loop (`main` in `src/game.s`):

```
loop:
  due = ticks - done_ticks            how many ticks have passed since we last looked?
  if due = 0: loop                    nothing to do yet
  if due > MAX_CATCH_UP (5): count the excess in `lost` and drop it
  repeat `due` times:  update          read input, run one tick of the current state
  sound_tick                          step the sound effect
  if paused: loop                     the screen stays as it is
  if it ran one tick (on time):
    render                            draw the next picture on the hidden page
    wait for the screen's vblank      the moment between two refreshes
  else (running behind):
    wait for a vblank since the flip  the page last shown is on screen now
    render                            no wait after it: the ticks need the time
  flip pages                          show the page just drawn, draw on the other next
  frames += 1
```

When a busy board makes a frame take longer than a tick, the loop catches up by running
several ticks before the next render. The game keeps its speed and loses only frame rate.
`dropped` counts ticks with no frame after them. `lost` counts ticks thrown away beyond the
5-tick catch-up cap, the only case where the game itself slows down. Both are in the status
block, so a test can assert on them.

A tick of play (`sim_tick` in `src/play.s`) runs the same 10 phases, in the same order, as the
web game's `updateGame`. The order is part of the rules: whatever moves first gets the first hit.

| Phase | What happens |
|---|---|
| 1 | The level's clock (`play_ticks`); the glove's cooldown |
| 2 | Glass shards wear down |
| 3 | The Ant Eater sweeps |
| 4 | Item cooldowns; the falling-crumb timer; scheduled ants appear |
| 5 | Marbles fall, bounce, hit ants, meet springs and ramps |
| 6 | Shooter marbles' shots fly |
| 7 | Ants climb, chew and spit, and the game checks whether one got out (lost) |
| 8 | Dead ants are removed |
| 9 | Crumbs fall and expire |
| 10 | Won, once the schedule is done and no ant is left |

### Drawing

VRAM holds two 8 KiB pages. The LCD scans one, chosen by bit 6 of `LCDC`, while the game draws
on the other. The pages flip after vblank, so a half-drawn frame is never shown.

The CPU draws almost no pixels itself. Sprites are copied by the **DMA blitter**: `blit` sets a
source rectangle in the sprite-sheet bank, a destination on the back page, a size and a palette,
then starts the transfer. With a transparent mode, pen-0 pixels are skipped. The CPU halts until
the transfer's interrupt, so each blit costs its full time, which is why DMA cost is part of
the frame budget. Both the sheet and VRAM are column-major, so the DMA's x runs down a screen
column.

Clearing a whole page every frame is too slow, so each page keeps a **dirty list** of the
rectangles drawn on it. When that page comes back two frames later, `render` blanks just those
rectangles with an opaque blit of blank pixels. It then draws, back to front: track pieces,
shots, marbles, ants, the Ant Eater, crumbs, shards, then the held marble and the cursor. The
HUD and item bar keep a cache of what they show and redraw only fields that changed. Text is
drawn by the CPU, to both pages.

---

## 5. Where the rules and pictures come from

### Converting the rules

The web game works in floating-point pixels and seconds on a 540 px lane. The port's lane is
144 px and its time is 60 ticks a second. So every along-lane distance is scaled by 4/15,
across-lane offsets by 15/100, and every time becomes `round(s x 60)` ticks.

The SM8521 is an 8-bit CPU with some 16-bit operations (`addw`, `subw`, 8x8 `mult`, 16/8
`div`) and no floating point, so everything is fixed point:

| Quantity | Format | Why |
|---|---|---|
| Ant, marble and crumb y | 8.16 (3 bytes) | 8.8 would round the slowest ant speeds by up to 6% |
| Shots, Ant Eater, shards | 8.8 | Fast enough that 8.8 is accurate |
| HP, armour | 16.8 | Kept in the original's units, so damage balance is unchanged |
| Impact damage | HP | Computed from the fall distance scaled back to original pixels |

Square roots and awkward divisions, such as a spring's launch speed, are replaced by lookup
tables that the generator computes ahead of time. RNG is a fixed-seed generator, so every run
is reproducible.

The aim is "close enough": the port should play the same, but needn't match to the last pixel
or frame. Each place it deliberately differs is listed in `docs/rules.md`.

### The screen layout

```
 x: 0       47          124           200
    +-------+-----------+-------------+   y 0
    |LEVEL 3|  .  .  .  |[Go]  50     |
    |CRUMBS |  |  |  |  |[Sh] 100 <   |   the board: 5 lanes, each exactly
    |  380  |  |  |  |  |     =====   |   one column of the touch grid
    |ANTS   |  |  |  |  |[St]  50     |
    |    7  |  |  |  |  |             |   the item bar: one item per
    |eater  |  |  |  |  |             |   touch row: icon, cost, cooldown
    |       |  exit     |             |   y 160
    +-------+-----------+-------------+
      HUD      the chute     items
```

The touch screen reports only a cell of a 13x10 grid (about 15x16 px), not a pixel. The layout
is designed around it: each lane is exactly one touch column (columns 3-7), each touch row one
drop height, and each item-bar entry one touch row. A tap therefore always resolves to one
lane at one height. Every action also has a button equivalent (d-pad cursor, A to drop, B to
cancel).

---

## 6. Inside the ROM

### Banks

The SM8521 has a 16-bit address space, and the cart is 256 KiB, so the cart is split into
8 KiB **banks**. The MMU maps a bank into each 8 KiB window of the address space (`MMU0`-`MMU4`).
The game uses two windows: `MMU2` at `4000-5FFF` for code, and `MMU3` at `6000-7FFF` for data
or overflow code.

The game's banks:

| Bank | What is on it | How it is reached |
|---|---|---|
| `$20` | The header (title, icon, program id, checksums), then the hot code: the main loop, Timer1 handler, input, rendering, and most of the simulation (`game.s`, then `play.s`) | Always at `MMU2`: the BIOS maps it there, and the Timer1 stub maps only `MMU2` |
| `$21` | Data: the font, strings, level definitions, lookup tables; and code run once a level | `MMU3`, by default |
| `$22` | A test cart's script of timed spawns and drops (test carts only) | Mapped by `script_fetch` to copy one entry out |
| `$23` | Code run outside the tick: title, menus, intros, won and lost screens, saving; with its own copy of the font | `farcall` |
| `$24`-`$25` | The sprite sheet (`sheet.bin`) | Read by the DMA, by bank number; never mapped for the CPU |
| `$26` | Tick code that reads no bank `$21` data: the Queen, the Ant Eater, shards, shots, crumbs, the Bomb's blast and Glass's shattering, removing the dead, item cooldowns, the per-lane ant lists and ranges, sorting the marbles | `farcall` |

`farcall` maps the target bank at `MMU3`, calls the routine, and maps `$21` back. Code in a
farcalled bank can't see bank `$21`'s data while it runs. That's why bank `$23` carries its
own font copy at the same address, and why the source asserts layout at assembly time: a bank
that overflows its 8 KiB, or a font that lands at the wrong address, fails the build with an
`.error`.

### The processor's view of memory

```
 0000-03FF  registers and the BIOS's working area (Timer1's vector at 0102)
 4000-5FFF  MMU2: bank $20, the code (always)
 6000-7FFF  MMU3: bank $21 data, or $23 / $26 / $22 during a farcall
 A000-BFFF  VRAM page 0   } 200x160 at 2 bits a pixel, column-major:
 C000-DFFF  VRAM page 1   } 40 bytes per screen column
 E000-E003  the BIOS's store (empty: F0 00 00 FF)
 E004-F3FB  the game's working memory
 F3FC-F3FF  the store's signature (AA AA AA AA)
 F400-F7FF  the game's working memory
 F800-FFFF  the BIOS's, including the save records
```

### The game's working memory

All live state fits in `E004-F3FB` and `F400-F7FF`, about 6 KiB. The rest of `E000-F3FF` is
the BIOS's battery-backed store (the phone book's) and its signature: the game keeps them as
an empty, signed store, or the BIOS would wipe battery RAM, every save, at the next power-on.
With data in the store at launch the game asks first. Everything is statically allocated at
assembly time; there is no heap. The full map is in
`docs/ram.md`:

- **The status block** (`E004-E023`, 32 bytes) holds the numbers the tests read: the state,
  the level, crumbs, ants alive and left, the last hit's damage, an error code, frame and tick
  counters, the buttons held, the last touch, and sound. Its addresses **never move**, so a
  test written months ago still reads the right byte.
- **Working variables** come next: the cursor, the selected item, cooldowns, the HUD's cache.
- **The entity tables** take most of the space. Each is a fixed array of fixed-size records:
  56 ants and 40 marbles of 26 bytes each, 32 shots, 20 crumbs, 32 glass shards, 24 track
  pieces, plus the dirty lists for both pages. When something dies, the game marks its record
  and closes the gap, so the order stays the original's order (it matters: a marble hits the
  first ant in the table).
- **Per-lane lists** link each lane's ants and marbles, so a collision check walks one lane
  instead of the whole board.

About 5.2 KiB of the 6 KiB is used (`ram_end` in the `.sym` file). An `.error` fails the
build if RAM would run into the BIOS's area at `F800`.

### Saving

Progress (the highest level reached) is stored through the BIOS in one of its ten
battery-backed save records, under the program id `$4156` ("AV"). The record holds a magic
byte, the level, and the level XOR a key. A record that fails the check is ignored.

### Speed budget

A frame is about 92,600 CPU cycles. The `crowd` test cart fills the board and its scenario
guards the tick's cost through `lost`. `gc-cli profile` attributes cycles to
routines using the `.sym` file. A full board is still the main performance risk, so the
remaining hardware pass is about speed and the release cart.

---

## 7. How we know it works

The test approach relies on determinism and on asserting RAM, not pixels.

**Deterministic runs.** The emulator is deterministic and the RNG has a fixed seed, so a
scripted run produces the same state every time. Tests can assert exact values ("after 300
frames, crumbs = 96") instead of tolerances.

**Tests check numbers, not pictures.** Each scenario in `tests/scenarios/` (there are about 75)
is a short TOML file. It names a test cart, how many frames to run, what taps or buttons to
press and when, and what memory should hold afterwards:

```toml
source = "tests/carts/crumbs.s"
open_bios = true
frames = 300

[[check]]
frame = 300
ram = ["@crumbs=96", "@game_state=01"]
```

`@crumbs` is looked up in the symbol file, so tests use names, not raw addresses. A few
screens that should never change (the title, for example) are also checked by a hash of the
picture.

**`tools/check.py` runs everything.** It builds every cart, checks each cartridge header, then
runs all the scenarios in parallel in the headless emulator. It prints nothing for a pass and one
line for a failure, then a total. When a test fails, it saves a screenshot of that moment.

**Two BIOSes.** Most tests use the emulator's **open BIOS**, which starts the cart at once.
The `boot-console-bios` test uses the real console's start-up, which waits for a tap on the
cartridge icon at about frame 700.

**Checked against the original.** The web game has recorded "golden" runs: exact positions and
health at set moments for each ant and marble type. Test carts recreate those setups, and the
scenarios compare the port's numbers to them (after the 4/15 scale).

**Reviewers.** AI agents defined in `.claude/agents/` each take one kind of check:

| When | Agent | Checks |
|---|---|---|
| Before a commit | `test-runner` | Every scenario passes; describes any failure's screenshot |
| Before a commit | `asm-reviewer` | The assembly diff against the hardware's rules: timing, banks, the DMA, memory, registers |
| After a commit | `test-reviewer` | That the tests are fast, exact, and would fail if the mechanic broke |
| After a milestone | `rules-checker` | That the port's rules still match the original game's |
| On demand | `hw-reference` | Answers hardware questions from the reference docs |

---

## 8. Glossary

| Term | Meaning |
|---|---|
| **Bank** | An 8 KiB slice of the cart, numbered in hex (`$20`, `$21`, ...), mapped into an address window by the MMU |
| **BIOS** | The console's built-in firmware: the cart menu, launching carts, the default tick, save records. The open BIOS is a free stand-in that launches the cart at once |
| **COMplete / `gc-cli`** | The Game.com emulator, and its headless runner used by the tests and the profiler |
| **DMA blitter** | The console's hardware rectangle copier, from an image bank to VRAM, with an optional transparent pen |
| **Dirty list** | The rectangles drawn on a VRAM page, erased when that page is next drawn |
| **Entry file** | The top-level `.s` file that sets the build switches and includes the rest (`src/main.s`, `tests/carts/*.s`) |
| **farcall** | Calls a routine in another bank by mapping it at `MMU3` for the call |
| **Fixed point (8.8, 8.16, 16.8)** | Integer bits before the point, fraction bits after |
| **`gcs`** | Game.com Studio's command-line tool: the assembler (`gcs asm`), the image packer (`gcs img`), the header checker (`gcs cartinfo`) |
| **Scenario** | One headless test: a cart, inputs over time, and expected RAM values (TOML) |
| **SM8521** | The Game.com's Sharp 8-bit CPU |
| **Status block** | `E004-E023`: the RAM fields tests read, at addresses that never move |
| **Test cart** | A ROM built from the same sources with `TEST_*` switches set |
| **Tick** | One step of game logic, about 1/60 s, counted from Timer1 |
| **Timer1** | The hardware timer whose interrupt paces the game |

For more detail: `docs/plan.md` (the design and milestones, with diagrams in `docs/diagrams/`),
`docs/rules.md` (every number and its conversion), `docs/ram.md` (the memory map), and the
studio's `docs/assembly.md` (the Game.com's hardware for programmers).
