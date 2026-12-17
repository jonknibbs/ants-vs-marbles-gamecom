# Lessons from the port

What porting Ants vs Marbles to the Game.com in hand-written SM8521 assembly taught, as of
milestone 9, release 0.4.1 and the untested gaps closed (2026-12-17): what to keep doing in the next project, the hardware's traps, and
what the studio could take over. `docs/plan.md` is the design; this is the hindsight.

## What worked

- **Tests that answer in one line of text.** `tools/check.py` prints nothing for a pass, one
  line for a failure and a total. Scenarios assert RAM by label (`@crumbs=96`) in a status
  block whose addresses never move. With a deterministic emulator and a fixed seed, they
  assert exact values. Most of the speed of the whole project came from this.
- **Test carts, not menus.** A five-line entry file sets the `TEST_*` constants and includes
  the game: start in level N with C crumbs and a scripted list of spawns and drops. A
  mechanic is tested in a few hundred frames. The release cart's `build_flags` check proves
  every test switch is off. `DEV_CASH` gives a playable debug cart for trying items by hand.
- **Golden traces from the original.** Running the web game's own code (`tools/golden.mts`)
  to record exact states, and comparing the port with them (`tools/golden.py`), caught
  conversion mistakes that reading the code would not. Most mechanics matched the first
  time they ran. Two things made it work:
  - Record the random generator's state after each run's setup, so both sides start from
    the same state.
  - Write each tolerance down (one tick, only within `SCHED_NEAR` of a whole one) rather
    than loosen a check until it passes.
- **One rules table, generated constants.** `docs/rules.md` feeds `tools/rules_gen.py`,
  which writes `src/rules.s` and `src/tables.s`. Every unit conversion (the 4/15 scale,
  seconds to ticks, 8.8 against 8.16 fixed point) is made once and in one place, and the
  rules-checker has a single table to compare against the original.
- **Art as text.** `art/*.txt`, one character a pixel in 4 shades, is packed by
  `tools/art.py` and `gcs img`. It can be diffed and drawn by an agent, and `--check` catches
  stale generated files.
- **A fixed review loop with cheap agents:**
  - `test-runner` (haiku) before each commit, so logs and pictures stay out of the main
    conversation;
  - `asm-reviewer` on each diff;
  - `test-reviewer` after each commit, prompted by a hook;
  - `rules-checker` after each milestone.

  Applying the reviewers' fixes as their own commits keeps the history readable. It doubles
  the commits, but the test-reviewer kept finding assertions too weak to fail.
- **Probes before scenarios.** `tools/peek.py` prints a few labels after a scripted run in
  one line, so a new scenario's exact values come from a handful of probes, not from
  screenshots. Most scenarios in milestones 8 and 9 were written that way.
- **An untested list at the end of every milestone.** Each milestone wrote down the rules
  it hadn't tested yet, so they could be closed later as a batch, four in all, each with
  its own cart. A rules-checker pass over the whole port afterwards still found six more,
  none of them in any list: run it once more after the lists are done.
- **Test the edges, not just the middle.** For each reach rule, one ant exactly at the
  distance and one 1/256 px inside (1/65536 for 8.16 values) pins whether the compare is
  strict. Pairs 1/256 px apart likewise pin a rule like "the first ant in the table, not the
  nearest". The original's recorded runs never land on an edge, but a script can.
- **Poke what play can't reach.** `OP_POKE` in the test script sets a value no level produces
  (a Bomb's HP to 200 so no ant breaks it before its fuse, armor to 5, a slow on a
  jumper). It reaches states the golden runs couldn't, such as the emerging Queen's window
  or a pack of 9 mites chewing.
- **A table that fills up is tested by the table after it.** With every slot full, assert the
  count and that the next table in RAM (`drops` after `shots`) is still zero: an overrun
  fails there.
- **Pin the tick, not just the frame.** Ticks and frames are not one to one: a heavy tick
  spans two frames, and the BIOS's frames can run two ticks. A check at a frame where the
  tick is half done reads half a state. Put `play_ticks` in each check so a scenario says
  which tick it reads, and move a check that lands mid-tick to the next frame.
- **Check a table once against its formula.** A generated table (the spring's 532 speeds)
  is compared with the original's formula once, entry by entry. One scenario per entry would
  be slower and prove less. Its clamps for rows that play can't reach are written down as
  unreachable rather than tested.
- **Close enough.** When an exact match would cost a lot (spawns a tick early, bars only
  over damaged ants), take the close version, record it in `docs/rules.md` under the
  differences, and move on.

## The hardware's traps

- **Code space runs out before the CPU does.** Bank `$20` (the code run every frame) filled
  up several times. The code run once a level moved to `$21`, test scripts to `$22`, and the
  screens outside the tick to `$23` behind `farcall` (with their own copy of the font). Plan
  the banks on day one: every frame, once a level, once a screen.
- **Don't run code from MMU4:** the BIOS's clock interrupt may remap it without restoring it.
- **Extended RAM is slow:** 11 to 15 cycles a byte against 4 for zero page or registers.
  Hot variables belong in zero page.
- **Measure, don't guess.** `gc-cli profile` reads the `.sym` and gives cycles by routine.
  Stubbing a routine out changes what the board does. The `crowd` board went from 117k
  cycles a tick (whole-table scans) to about 80k with per-lane lists, a kept sort order and
  whole-pixel pre-tests. Every feature adds to the tick (one type test in the wrong place
  cost 20 lost ticks), so re-run `crowd` at every milestone.
- **Time from Timer1 or vblank only.** The simulation stays at 60 Hz; drawing drops frames.
  Sound too: effects step their notes by Timer1 ticks, so a note keeps its length when ticks
  bunch up after a slow screen.
- **The BIOS owns more RAM than its docs say.** The studio's guide gave `E000-F7FF` to the
  game, but `E000-F3FB` is the BIOS's own store (the phone book's, it seems), signed at
  `F3FC`. If the chain or the signature is broken at power-on, the BIOS clears all battery
  RAM, every game's save records with it. Clearing our RAM from `E000` wiped every save at
  the next power cycle. Two checks would have caught it on day one: tracing the BIOS's
  power-on in the emulator, and dumping what commercial carts write (seven of them write
  nothing in `E000-F7FF`).
- **Replacing the BIOS's tick means doing its jobs.** Our Timer1 handler took over from the
  BIOS's, and with it went the BIOS's key scan: Power did nothing and the idle power-off
  never came. Both had to be rebuilt by hand (`power_off` jumping into the BIOS's own
  power-off, an idle count in `read_input`). List what a BIOS handler does before replacing
  it.
- **Keep everything you change in the BIOS's state, from the start.** The exit service
  (`6E`) hung, so quitting returns from the cart's entry instead, which works only because
  `start` keeps everything it changes: the Timer1 vector and bank, the timer, the interrupt
  enables, LCDC, MMU3, the stack. The BIOS's restart after power-off doesn't set the Timer1
  vector again either, so it has to be put back first.
- **The BIOS shows other things' data.** Its High Score list reads every save record's data
  as a name ending in `$01` and a score: our first record showed as "º◄X". Shape a record
  for every place the BIOS shows it.
- **Plan the save format for growth.** The record changed layout twice (a name for the High
  Score list, then a bit for the tutorial). Each time the reader has to accept the old
  layouts, and old carts reject the new ones. Leave spare room and a version in the first
  layout.
- **Some things the emulator can't test.** It can't keep battery RAM through a power cycle,
  when LCDC bit 6 latches is unknown, and the touch grid's edges are unconfirmed. Write each
  gap down where its test would be, and check it once by another route (gc-core's
  `set_battery_ram`) until real hardware can.
- **Fit the game's grid to the touch grid.** One lane per touch column and one drop height
  per touch row means a tap always means one thing. The emulator's 13x10 mapping is still
  to be checked on hardware.

## Worth carrying to the next project

- The status block, RAM-label scenarios and `tools/peek.py` for one-off probes.
- Test carts with a small script interpreter (timed spawns, drops, cursor moves, and a
  poke for any byte).
- An untested list per milestone, and edge scenarios (exactly at a limit and just inside)
  for every distance and table size.
- A golden-trace harness, whenever a reference implementation exists.
- A rules table that generates the constants.
- The five agents (`.claude/agents/`) and the post-commit hook (`.claude/settings.json`).
- Few scenarios through the menus. Most start at their mechanic with a test cart; the few
  that walk the release cart's menus all broke when level 1 began opening the tutorial
  first (five of them), which is the right number to have to fix.
- Scenarios under the console's BIOS for anything the BIOS takes part in (saving, Power,
  quitting, its store): the open BIOS doesn't have those parts.
- The plan's shape: why this route, the design on one page, the testing approach, numbered
  milestones split into parts, and risks with measured numbers.

## For the studio

Most of `tools/` is general and was written from scratch. It is proposed as a phase of the
studio's own plan (`../Game.com development tooling/docs/plan.md`, phase 21). In order of
value:

1. **`gcs test`**: build every entry file, run `cartinfo`, run the scenarios in parallel,
   say nothing for a pass. It would also fix the `cart` path that `gc-cli check` joins to
   the ROM folder.
2. **`gcs peek`**: run headless and print labels from the `.sym`.
3. **A status block and scenario template** in the assembly guide and Starfall.
4. **Text art in `gcs img`**: take the `@WxH` character format and write the sheet and its
   constants, with `--check`.
5. **A rules generator**: a table of named numbers with units, turned into `.equ` constants
   and lookup tables, with 8.8 and 8.16 helpers.
6. **Each bank's free bytes on every build**, and a clear error naming the bank that
   overflowed.
7. **A frame budget check**: `gc-cli profile --budget`, and a lost-ticks counter in Starfall.
8. **`gcs new asm`**: a project with CLAUDE.md, the agents, the hook, a test cart, a status
   block, and stubs of the plan, rules and RAM map.
9. **A release-flags convention**: a `BUILD_FLAGS` byte and a check that every test and
   developer switch is off.
10. **A golden-trace skeleton**, the shape of `tools/golden.py`: compare a trace with RAM
    snapshots within stated tolerances.
11. **The battery RAM map, corrected**: `E000-F3FB` and `F3FC-F3FF` are the BIOS's store and
    its signature, not the game's. Already planned as the studio's phase 22 (the engine's
    RAM around the store; Starfall moved).
12. **A BIOS-state helper in the guide and Starfall**: keep what a cart changes at launch
    and put it back to quit (return from the entry: the studio's plan has games exit
    through service `6E`, which hung for this cart) or for the BIOS's power-off (Power and
    the idle timer), with the BIOS's tick's jobs (Power, idle power-off) redone in the
    game's own tick.
