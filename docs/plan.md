# Ants vs Marbles for the Game.com: plan

A port of Ants vs Marbles (the browser game, `jonknibbs/PVZ-clone`, rules in its `SPEC.md`)
to the Tiger Game.com, written by hand in SM8521 assembly with Game.com Studio's assembler
(`gcs asm`) and tested headless on the COMplete emulator (`gc-cli`).

## The port in pictures

As of milestone 6 (`docs/diagrams/*.svg`, drawn by hand: update them when what they show
changes).

**Build and test.** Rules and art are text that tools turn into generated assembly; one
`gcs asm` call per entry file builds the release cart and each test cart, and scenarios
assert RAM by label.

![Build and test pipeline](diagrams/build-test.svg)

**Memory.** Bank `$20` holds the code run every frame, bank `$21` the data and the code run
once a level; extended RAM starts with the status block, which never moves.

![Code banks](diagrams/banks.svg) ![Extended RAM](diagrams/ram.svg)

**Screen.** Each lane is one touch column and each touch row one drop height.

![Screen layout](diagrams/screen.svg)

**The tick.** Timer1 paces the game at 60 Hz; drawing follows when there is time.

![One game tick](diagrams/tick.svg)

**Reviews.** The agents around every commit, and the rules-checker after each milestone.

![Review loop](diagrams/reviews.svg)

## Why assembly, not the studio engine

The studio engine is a bytecode VM built for room-and-actor games (adventure, platformer,
shooter). Ants vs Marbles needs up to about 45 ants, 40 marbles, shots, shards and crumbs
moving at once, with per-entity physics and damage. That needs tight loops over entity tables
in native code and our own control of the DMA budget, which is what the assembly route
(`docs/assembly.md` in the studio repo, the Starfall example) gives. Starfall is the template
for the boilerplate: the header, the BIOS launch messages, the Timer1 tick, double-buffered
VRAM, the DMA blitter, the text, the input, the sound and the save.

## Close enough is the goal

The port does not have to match the original exactly. The hardware is different (the screen,
the touch grid, the frame rate, the CPU), so a rule, a speed or a picture that is close to the
original and plays the same is fine. When an exact match would take a lot of work (a cleverer
routine, a workaround for the hardware, a long hunt for the last few pixels or frames), take
the close version, note the difference in `docs/rules.md`, and move on. Spend the effort on
what a player would notice; the tests still assert exact values, but of the port's own
numbers, not the original's.

## The port in one page

**Screen (200x160, 4 shades).**

```
 x: 0       47          124           200
    +-------+-----------+-------------+   y 0    touch row 0: above the chute
    |LEVEL 3|  .  .  .  |[Go]  50     |   y 16   the chute's top (stored y 32)
    |CRUMBS |  |  |  |  |[Sh] 100 <   |  board: 5 lanes, one touch column each
    |  380  |  |  |  |  |     =====   |  (columns 3-7, x 47-123, 77 px wide)
    |ANTS   |  |  |  |  |[St]  50     |  lane length 144 px (540 x 4/15) = rows 1-9
    |    7  |  |  |  |  |             |  items: a column right of the board, one a
    |eater  |  |  |  |  |             |  touch row (columns 8-12): icon, cost, '<'
    |glove  |  |  |  |  |             |  if selected, the cooldown bar under it
    |       |  exit     |             |   y 160  the exit, the screen's bottom edge
    +-------+-----------+-------------+
```

**Lanes on the touch grid.** The stylus reads as a 13x10 grid. Each lane is exactly one
touch column, and each touch row is one drop height, so a tap always means one lane and one
height and the lanes are where the cells are. The emulator maps a pixel to a cell as
`column = x x 13 / 200` and `row = y / 16`, so the columns are 15 or 16 px wide:

| Lane | Touch column | x | Width | Centre |
|---|---|---|---|---|
| 0 | 3 | 47-61 | 15 | 54 |
| 1 | 4 | 62-76 | 15 | 69 |
| 2 | 5 | 77-92 | 16 | 84 |
| 3 | 6 | 93-107 | 15 | 100 |
| 4 | 7 | 108-123 | 16 | 115 |

The rules use one lane width, `LANE_W = 15` (across-lane scale `x 15/100`), and the drawing
takes each lane's centre from a table, so the 1 px differences only show in where the lines
are drawn. The chute runs from y 16 to y 160 (touch rows 1-9; `BOARD_SCREEN_Y = 16`,
`SCREEN_DY = 16`), so the exit is at the screen's bottom edge and the hills are not drawn
below it. Row 0 is above the chute: crumbs fall in from it, and a tap there drops nothing.

**Scale.** Board distances are the original's times 4/15 (540 px to 144 px). Positions are
fixed point in screen pixels: 8.16 for ants, marbles and crumbs, 8.8 for faster things (shots,
the Ant Eater), because 8.8 rounds the slowest ant speeds by up to 6%; `docs/rules.md`
gives the units. Every speed, acceleration, range and spacing in the SPEC
is converted once, in `docs/rules.md`, and the code takes its numbers from there as named
constants (`src/rules.s`). Damage stays in the original's units: impact damage is computed
from the fall distance scaled back to original pixels (`mass x dist x 15/4 / 100`), so the
balance does not change.

**Time.** One game tick per Timer1 interrupt, 60 Hz, never from instruction counts (studio
rule). Seconds in the SPEC become tick counts. If drawing cannot keep 60 Hz with a full
board, the simulation stays at 60 Hz and the screen draws every second tick.

**Controls.** The stylus does what the mouse does: tap an item, tap a lane at a height (the
touch cell's lane, at the middle of its row),
tap a crumb, tap a spring to set its strength. With buttons: Left and Right move a cursor a
lane and up to the highest drop, on touch row 1 (a tap moves it down), Up and Down (and C and D) select the previous and next item, A
drops or collects, B cancels, and Pause pauses. The glove and the Ant Eater are items at the end
of the bar, so they need no buttons of their own. The cursor collects crumbs it passes over.

**Look.** New pixel art, drawn for 4 shades at this size, in `art/` (PNG or Aseprite). The
seven marble types are told apart by pattern and icon, not colour. The ant types are told
apart by size, shade and silhouette. Nothing is copied from the web game's canvas drawing;
it is all redrawn small.

**Saves.** Campaign progress, the tutorial flag and settings go in a battery-RAM save record
under our own program id.

**Size.** A 256K cart to start, 512K if the art needs it.

## Testing that is cheap in tokens

The rule: an agent learns whether something works from one line of text, not from a
screenshot or a log.

1. **`python tools/check.py`** builds every cart, runs `gcs cartinfo` on it (both security
   checks), then runs every scenario in `tests/scenarios/` with `gc-cli check`. It prints
   nothing for a scenario that passes and one line for one that fails, then a one-line
   total. About 2 s for each scenario; they run in parallel.
2. **RAM assertions, not pictures.** A scenario's checks name RAM labels: `ram =
   ["@crumbs=96", "@game_state=03"]`. The runner looks the labels up in the cart's `.sym` file.
   Game state that tests need lives in a fixed **status block** at the start of extended RAM
   (`docs/ram.md`): state, level, crumbs, ant counts, the last impact damage, an error code.
3. **Test carts.** `tests/carts/*.s` are five-line files that set constants and `.include`
   the game: start straight in level N, with C crumbs, this RNG seed, this scripted spawn
   list, debug mode on. Scenarios then test one mechanic in a few hundred frames instead of
   playing through menus. The release cart is built with every test constant off, and a
   scenario checks that.
4. **Determinism.** The emulator is deterministic and the RNG is seeded from a constant,
   so a scripted run gives the same numbers every time and can assert exact values.
5. **Pictures only on failure.** A failing check writes `out/fail/<scenario>_<frame>.png`.
   Only the test-runner agent looks at it, and it reports back in a few lines. Framebuffer
   hashes (`hash =`) are used sparingly, for screens that are meant to stay the same (title,
   HUD), and are blessed only after someone has looked at the contact sheet once.
6. **One-off probes.** `python tools/peek.py LABEL... --frames N [--press ...]` runs
   headless and prints the labels' values, using `gc-cli dump`. `tools/sheet.py` makes a
   contact sheet when a person wants to see a run.
7. **Golden traces from the original.** The web game's `tests/fixtures/gameplay-baseline.json`
   (seed 123456) records exact states for scripted setups: each ant type's emergence and
   climb in lane 2 (snapshots at 0, 0.2, 1 and 3.6 s), each marble dropped in lane 0 from
   y=150 onto a basic ant at y=450 with 3000 HP (snapshots at 0.05, 1, 3, 6 and 12 s), and
   each campaign level's spawn queue and unlocks. Each one becomes a test cart and a
   scenario here. HP is in the same units, so it is compared exactly, give or take one
   tick's damage. Positions are compared after the 4/15 scale, to a pixel. The
   `rules-checker` agent uses the same file.
8. **Real-hardware timing.** Performance scenarios set `dma_timing = true` so the DMA costs
   what it does on hardware, and assert that the frame budget held: the game counts its
   dropped frames in the status block.

## Numbers that are only in the original's code

`SPEC.md` leaves these out. They went into `docs/rules.md` in milestone 1, from
`src/game/{marbles,ants,combat,simulation,game}.ts`:

- Shots travel at 300 px/s and hit an ant within 18 px (30 for the Queen). A shooter fires
  once 1.4 s have passed and an ant is below it.
- Falling crumbs: 40 px/s, worth 25, last 10 s. The first comes at 4 s, then every 7 s plus
  up to 3 s (3.5 plus up to 1.5 in the campaign). A Gold marble's crumb falls 25 px at 60 px/s.
- A marble rests 30 px above the exit. A ramp slides it across a lane in 0.35 s. Track pieces
  trigger within 16 px, only while the marble moves down and is not held up, and once until
  it leaves.
- Spring: launch speed `-sqrt(2 x GRAVITY x max(40, max(60, y - MIN_DROP_Y + 10) x strength
  / 4))`. On the Game.com that is a lookup table, not a square root.
- Jumper: leaps 1.6 x marble spacing in 0.6 s. Digger: burrows 1.4 s and 170 px, twice.
  Spitter: 12 damage, then poison of 7 HP/s for 4 s, every 2 s (the first after 1 to 2 s).
- Packs emerge 0.22 s apart. The Ant Eater is first ready at 20 s.
- Campaign schedule: ants from 5 s, `floor((end - 5) / gap)` of them, gaps jittered by 0.8
  to 1.2. A level's new ant types appear only after 35% of its ants.

## Agents

In `.claude/agents/`:

| Agent | Model | Job |
|---|---|---|
| `test-runner` | haiku | Runs `tools/check.py` (or the scenarios named), returns the failing lines, and for each failure looks at its PNG and describes it in a sentence. Keeps logs and pictures out of the main conversation. |
| `asm-reviewer` | sonnet | Reviews a diff of `src/` against the hardware rules: timing from Timer1 only, banks and MMU, the BIOS call ABI, the DMA and its budget, the RAM map, the status block, register clobbers, 8.8 overflow. Read-only. |
| `rules-checker` | sonnet | Compares the port's behaviour and constants (`docs/rules.md`, `src/rules.s`, the scenarios) with the original's `SPEC.md` and source. Reports drift, numbers converted wrongly and mechanics with no scenario. Read-only. |
| `test-reviewer` | sonnet | After each commit, reviews its tests and the test tools: mechanics with no scenario, assertions too weak to fail, scenarios slower or longer than they need, picture checks that should be RAM checks, noisy output. Proposes exact changes. Read-only. |
| `hw-reference` | haiku | Answers hardware and BIOS questions from the emulator repo's docs, with citations. Read-only. |

Before a commit: `test-runner`, then `asm-reviewer` on the diff. After each commit:
`test-reviewer`. After each milestone: `rules-checker`.

## Milestones

Each one ends with its scenarios passing and a review.

0. **Scaffolding** (done with this plan): the repo, the plan, the agents, `tools/check.py`
   checked end to end against Starfall.
1. **Tooling gaps** (done). A `gcs img` command in the studio repo that turns a PNG or Aseprite
   file into an image bank to `.incbin` (the library code exists: `to_pens`,
   `ImageBank::to_bank`). `tools/peek.py`. The rules table, `docs/rules.md`, with every
   SPEC number converted.
2. **Boot skeleton** (done). Header, launch messages, Timer1 tick, page flip, text, buttons and
   stylus, the state machine (title, play, paused, won, lost), the status block. Tests: it
   boots under both BIOSes, the title shows, A starts a game, Pause pauses. Mechanic
   scenarios run on the open BIOS, which needs no launch tap, so each is under 300 frames.
3. **One lane of play** (done). The board, the basic ant (spawn, climb, emerge), the Shooter, drop
   physics, impact damage, shots, chewing, marble death, losing. Tests: a drop from a known
   height on a known ant leaves exact HP; a shot hits; an unopposed ant ends the game. Also
   in: every ant type's numbers and packs (art later), Frost shots and the slow, armor,
   queueing, the table-full errors, and a script cart format (`TEST_SCRIPT`: timed `OP_ANT`,
   `OP_MARBLE`, `OP_END`) that starts each mechanic's scenario where it happens. Drop,
   chew, armor and climb numbers were checked against an independent Python model of the
   fixed-point rules. The sim walks per-lane lists (see Risks, CPU budget). Not done yet:
   the 60 Hz golden trace from the original's code (`docs/rules.md`, Golden traces), which
   moves to milestone 4.
4. **Economy** (done). Falling crumbs, collecting them, costs, cooldowns, the HUD, Gold.
   Level 1 and 2 of the campaign playable. The 14 item-bar icons are drawn (`art/i_*.txt`).
   - Done: the 60 Hz golden trace. `tools/golden.mts` runs the original's code (a clone at `b7ae664`, whose own
     tests pass) in campaign level 1 at a 1/60 s step and writes
     `tests/fixtures/golden-60hz.json`: each ant type's climb in lane 2 (basic, fast, tank,
     armored, red, swarm) at ticks 1, 12, 60 and 216, and Gold, Shooter and Frost dropped
     onto a 3000 HP basic ant at ticks 1, 60, 180, 360 and 720. Test carts gained `OP_HP`
     (set an ant's HP) and `OP_SNAP` (copy the first records to `snaps[]`, past the RAM
     boot clears). `tools/golden.py` makes a port cart for each run, reads `snaps[]` and
     reports the differences beyond the tolerances (positions to a pixel, HP to one tick's
     chewing); `check.py` runs it as the check `golden`. All 9 runs (39 snapshots) match:
     positions within 0.05 px, slow timers within a tick.
   - Done: lanes on the touch grid (see the screen above). `LANE_W` 15 (`tools/rules_gen.py`
     regenerates the across-lane constants), `SCREEN_DY` 16, `BOARD_X` 47 and `BOARD_W` 77,
     a lane-centre table (`lane_cx`), a tap's lane as its column - 3 and nothing for row 0.
     `tap-grid` taps each lane's edge pixels and five rows.
   - Done: crumbs. The falling-crumb timer, crumbs falling (8.16) and lasting 600 ticks
     once landed, the Gold's crumb every 600 ticks, and collecting: a tap on a crumb's touch
     cell (row 0 too), or the cursor in its lane within 8 px. The golden trace's crumb run
     matches the original exactly (spawn ticks, x, fall, landing, life); scenarios `crumbs`
     and `full`. `OP_SNAP` now copies the board at the end of its tick.
   - Done: costs and cooldowns. A level starts with its crumbs and unlocked items
     (`CAMPAIGN`; the marbles only until the track pieces exist); buying checks the cooldown, then the cost, places, pays and starts the
     cooldown; the item stays selected (the original deselects it); C and D pick items, B deselects. Scenarios `place`, `unlocks`.
   - Done: the campaign schedule. `level_init` builds it (`build_sched`) and phase 4 spawns
     from it, a lane drawn for each; a new game mixes the frame count into the seed. The
     golden trace's schedules for levels 1, 2, 5 and 10 match the original exactly (tick,
     type, lane of every spawn); scenario `sched`.
   - Done: the HUD and the item bar. The bar is a column right of the chute, one item a
     touch row (18 x 16 icons): its cost (drawn light when the crumbs are short), '<' on the
     selected item, and a cooldown bar that shrinks to nothing. A tap on a row selects its
     item, or deselects it. The HUD shows the level, the crumbs and the ants to come; both
     are drawn on both pages by the CPU, only where they changed. Scenario `bar`; `crumbs`
     checks the light costs. Ten rows hold every item until the track pieces arrive; past
     ten, the bar will need to scroll (milestone 6). The glove and the Ant Eater come in
     milestone 5.
   - Done: the economy's golden checks. `econ` buys through the player's path (`OP_BUY`)
     in level 3: costs, a refusal while cooling down and one when short, crumbs and every
     cooldown compared at ten ticks; `start` compares every level's crumbs, items, glove and
     Ant Eater with the `CAMPAIGN` records. The original's float countdown makes 5 s, 8 s,
     2 s and 25 s cooldowns a tick longer (301, 481, 121, 1501); the port keeps whole ticks
     (docs/rules.md, Where the port differs).
   - Done: the won screen moves on: A or a tap starts the next level, and after level 10
     goes back to the title (a lost game goes back to the title). Scenarios `won-next`,
     `won-ninth`, `won-last`.
   - Done: levels 1 and 2 played through on taps alone, from the fixed seed (`level1`,
     `level2`): Shooters dropped onto climbing ants, crumbs collected to pay for them, and
     the win's tick, kills and crumbs left checked exactly.
   - Done: `rules-checker`: no number drifts from the original. Gaps carried forward: the
     costs and cooldowns of Frost, Twin, Bomb and Glass are checked when each is built
     (milestone 5); the schedule goldens cover levels 1, 2, 5 and 10 and `CAMPAIGN_HP` is
     checked for levels 1 and 2 only: milestone 7 (ants and waves) extends both. A buy
     refused by a full marble table charges nothing: `full-buy`.
5. **Marbles** (done). Steel, Frost (slow), Twin, Bomb (blast area), Glass (shards); queueing
   behind a blocked marble; the glove; the Ant Eater. Health bars over damaged ants and
   marbles, as the original draws them (a thin bar at this size; `crowd` checks the cost).
   Each new marble gets a golden run (`tools/golden.mts` drops it on the 3000 HP ant), and
   the jumper, spitter and boss get climbs when they arrive.
   - Done: Steel. The original gives it no code of its own (50 crumbs, 900 HP, 15 s, mass
     8), so its golden runs drop it on the 3000 HP basic ant and on an armored ant: the
     impact goes to HP and the armor stays 150 (only shots shed armor). Steel's long chew
     shows the basic ant's rounded bite (85/256 HP a tick, 0.0013 short): `golden.py`
     allows 0.002 HP a tick on marble HP. Queueing was done in milestone 3 (`queue`).
   - Done: Frost. Its shots and slow came in milestone 3 (`frost`) and its drop run in
     milestone 4; `econ_frost` buys it in level 4 through the player's path and matches
     the original's crumbs and cooldowns. `golden.mts` builds an economy run for any level
     (`econRun`), so each new marble adds one.
   - Done: the Twin. It fires as the Shooter does, and again T_TWIN2 (10) ticks later, ant
     or not, the countdown run first as the original's `updateMarbleAbility` does.
     `drop_twin` (snapshots 93-95 around the second shot) and `econ_twin` (level 8)
     match; `twin` fires the second shot into an emptied lane. `crowd` is at the edge of the frame budget: the countdown checked on every
     marble, not only Twins, cost 20 lost ticks there, so it sits behind the type test.
   - Done: the Bomb (`explode`). Its fuse burns while it touches an ant; chewed to death
     first, it explodes before it goes (a fuse of 0 marks it as exploded). The blast kills
     every ant out of the hill within one lane and D_BOMB_Y, not digging, and takes
     DMG_QUEEN_BOMB off the Queen in any lane. Golden runs `drop_bomb`, `bomb_reach` (a new
     kind, `board`: ants and items listed in the trace, built the same way by both tools)
     and `econ_bomb` (level 6) match; scenario `bomb`. Not yet tested: the fuse (in the
     original the 1 HP Bomb is always chewed away first, except by an ant that does not
     chew: the spitter's run, milestone 7), and the Queen and digging cases (milestone 7).
   - Done: Glass (`shatter`, `update_shards`). It shatters as it lands (on the rest line or
     on an ant) into 8 shards that age, cut every ant in reach by DPT_SHARD a tick (the Queen
     in any lane) and wear by as much; a shard goes when its life or wear runs out. The
     drop, board and economy runs now record the generator's state after their setup, and
     the port's carts start from it, so the shards fall where the original's do: `drop_glass`,
     `glass_rest` and `econ_glass` (level 7) match shard for shard; scenario `glass`. The
     shatter is checked in `ability` (only a Glass pays for it): checked before every move,
     it cost `crowd` 20 lost ticks. Not yet tested: a shard worn out before its life ends, the
     Queen cut in any lane, emerging and traversing ants skipped (milestones 7 and 8), and a
     full shard table (`ERR_SHARDS_FULL`). `crowd` has no shards: a board full of them is
     milestone 9's to measure.
   - Bank `$20` ran out with Glass: the code run once a level (`level_init`, `build_sched`,
     `copy_bytes`) and the test carts' script moved to bank `$21`, which stays mapped.
   - Done: the Ant Eater (`eater_tick`, `call_eater`, `draw_eater`). The glove and the Ant
     Eater are the bar's last rows (`IT_GLOVE`, `IT_EATER`: no cost, their cooldowns in
     `ITEM_CD` and `cooldowns`). A tap on its row calls it (C or D and A too); it sweeps up from
     Y_EATER_START at V_EATER, eats every ant whose y plus D_EATER_REACH passes its own, in the
     hill too, and is gone past Y_EATER_END, its cooldown frozen until then. Drawn in every
     lane (`art/eater.txt`). Golden run `eater_sweep` (five ants eaten on the original's
     ticks); every golden snapshot now also compares its y and both tools' cooldowns, and
     the original's runs can no longer be won (a far spawn), as the port's are not.
     Scenario `eater`: calls refused while cooling and while out, the bar and button paths,
     an ant eaten while emerging, and the reach trap at the sweep's end. Not yet tested:
     the Queen's bite once a sweep (milestone 8).
   - Done: the glove, changed by the user's choice (docs/rules.md, Where the port differs):
     no switching on. A tap on a marble picks it up (`tap_marble`: the nearest in the lane
     within D_GLOVE_MARBLE), whatever is selected; while the glove cools the tap does
     nothing, so a tap on a marble never spends crumbs. The marble is held off the board in
     `held_rec` (`purge_marbles` takes it off the table mid-input) and drawn on the cursor;
     the next tap or A puts it down falling, as a new marble, so it deals drop damage where
     the original's rolls in harmlessly; it keeps its HP, ability timer, fuse and poison. B
     puts it back as it was; T_GLOVE starts on a put-down and is frozen while held. The
     glove's row on the bar (`LV_GLOVE`, now unlocked) shows its cooldown, and A with it
     selected picks up at the cursor. No golden run: the original's glove behaves
     differently. Scenarios `glove` (a drop matching a script-placed Shooter's, the timer
     and fuse kept, a refused tap, the frozen cooldown, B, the buttons), `glove-many` (the
     middle of three marbles picked up: table, `order[]` and lane lists) and `glove-full`
     (B and a put-down refused with the table full: ERR_MARBLES_FULL, still held);
     `eater-button` calls the Ant Eater with D and A. The test carts' `SNAP_SLOTS` went
     from 6 to 5 to make room in RAM; `DIRTY_MAX` gained the held marble. Not yet tested:
     poison kept (no ant poisons until the spitter, milestone 7). Not yet: picking up track
     pieces (milestone 6).
   - Done: health bars (`put_ant`, `put_marble`, `draw_bar`) over damaged ants out of the
     hill (8 px) and damaged marbles of more than 1 HP (10 px), 2 px tall; the original
     draws them over every ant (docs/rules.md, Where the port differs). A bar is not listed
     to erase: the sprite's rectangle grows up over it, so `DIRTY_MAX` stays a byte. The
     damage test runs before the drawing, so an undamaged sprite costs only it. Scenario
     `bars`. Cost: rendering went from 11.7% to 15.1% of the CPU in `crowd` (30 chewed
     Golds), and its lost ticks from 45 to 67; `level1` and `level2` are won a tick earlier,
     their frame-timed taps landing a tick sooner. Milestone 9 owes `crowd` its 0. Worst case: a
     bar is one more blit for each damaged sprite, up to 96 (56 ants, 40 marbles) on top of
     the listed ones.
   - Done: the developers' switch, `DEV_CASH` (the user's request): set in every entry
     file, 0 in `main.s` and the test carts, and bit 3 of `BUILD_FLAGS`, so the release
     cart's `build_flags` check proves it off. On, each level starts with `DEV_CRUMBS`
     (9999) and buying costs nothing; cooldowns still run. `tests/carts/dev.s` is the
     release game with it on (`out/carts/dev.tgc`); scenario `dev-cash`. The original has a
     sandbox mode with infinite crumbs (v1.1.0, already in `b7ae664`): not ported.
   - Done: `rules-checker`: no number drifts from the original and every conversion holds;
     Frost's, the Twin's, the Bomb's and Glass's costs and cooldowns are checked by their
     economy goldens, closing milestone 4's gap. Fixed from it in `docs/rules.md`: the tap
     order after the glove's redesign, the glove's 481-tick float cooldown, the shard table
     limit, the shard cut's 0.45%, and DEV_CASH among the differences. Carried forward,
     untested: the Bomb's fuse, a Bomb or shards against an armored ant, the blast's edges,
     a Glass shattering in a queue and a queued Bomb's fuse, a shard worn out before its
     life ends, `ERR_SHARDS_FULL`, a second Frost hit and Frost on armor, the glove's reach
     exactly at `D_GLOVE_MARBLE` and a crumb under a marble's tap, and a Steel's bar. All
     since tested (milestone 9, the untested gaps).
6. **Track pieces.** Ramps, spring (four strengths), boost, ring, the spacing rule.
   - Done: the pieces (`pieces`, 24 of 5 bytes; `place_piece`, `piece_ok`, `track_tick`,
     `on_piece`, `draw_pieces` in `play.s`), unlocked as the campaign gives them
     (`UNLOCK_NOW` gone), drawn from `art/piece.txt` opaque under everything each frame. A
     marble meets the first piece in its lane within `D_TRIGGER` while moving down and not
     blocked, and re-arms past `D_REARM` or in another lane; the spring's speed comes from
     the `SPRING_V` table, a ramp moves the marble a lane at once and its picture eases
     back (`M_XOFF`). Golden runs (`track_*`: a boost, springs of strength 4, 2 and 1, both
     ramps, a ring then a spring of strength 3; `econ_spring`, `econ_boost`, `econ_ring`)
     match the original at every snapshot; scenarios `track` (placed on a piece, the
     trigger's edge, the boost's speed and fall bonus, the ramp's slide, spacing),
     `track-full` (`ERR_PIECES_FULL`) and `track-glove`. Taps on pieces are the user's
     choice (docs/rules.md, Where the port differs): a tap cycles a spring, or picks up any
     other piece; the glove's row picks up a spring; A with nothing selected cycles the
     spring at the cursor. The item bar scrolls (`bar_top`, arrows at its ends; levels 7 on
     have more than 10 items and tools): scenario `bar-scroll`. Cost: `crowd`'s lost ticks
     from 67 to 70 (the marble tick tests `n_pieces`; the bar's scroll check). Space: bank
     `$20` ends at `5CD5`; bank `$21` at `7A0A` (release) and `7C78` (test carts); a test
     cart's RAM ends at `F7F4`, 12 bytes under the BIOS's `F800`. Not yet tested then: a spring
     at strength 3 alone, a boosted marble meeting a second boost, the glove's reach for a
     piece exactly at `D_GLOVE_PIECE`, a held piece's slot in the order two pieces are
     tried, a boosted marble through a
     spring or ring, a marble put down by the glove on a piece, a blocked marble beside
     one, ramps sending a marble back and forth, the spring table's ends, and a rising
     marble over a boost or ramp. All since tested (milestone 9, the untested gaps). Worst case: pieces are drawn
     opaque every frame, one blit each, up to 24 more blits (not yet measured with a
     crowd). After a ramp the lane lists are rebuilt only at the end of the marble phase, so
     marbles later that tick still see the moved marble in its old lane's list.
6.5. **Up and Down select.** (the user's request) Up and Down step through the bar's items
   and tools as C and D do; the cursor's height is moved only by a tap (the user's choice
   over B + Up/Down or C/D for height). Its first height stays 100 px.
   - Done: `play_input`; `CURSOR_STEP` gone. Scenario `pick-updown` (one step for a held
     Up, both wraps and the bar's scroll, B then Down picking the item last placed, the
     cursor's height kept); `crumbs` now brings the cursor onto crumbs by lane (one 8 px
     off collected, one 9 px off left).
   - Done: a level menu (the user's request): the title goes to `ST_MENU` (`menu_tick`,
     `draw_menu`), "LEVEL 1" to "LEVEL 10" a touch row each with '>' at `menu_pick`; all
     ten open (no saves yet). Up and Down wrap, A or a tap on a row starts that level (the
     seed's mix moved here from the title), B goes back; it opens at the last level played.
     The font gained '>'. Test cart `menu.s` (`TEST_STATE` 5); scenario `menu`;
     `start-a`, `start-tap` and `boot-console-bios` go through it. Drawing the menu drops 9
     ticks (about 120 characters through `put_char`); harmless on a still screen.
   - Done: the selected item's name in the HUD under the ants count (`item_names`,
     `hud_name`, `name_step`), two lines of 7, drawn a character a frame (`name_pos`) after
     the selection changes: all 14 in one frame cost a frame on busy boards. Scenario
     `item-name`; `bar`'s hash re-blessed with SHOOTER. VRAM reads as 0 to scenario checks
     (the emulator's peek), so both are checked by RAM and one hash each. Re-timed: `track`
     (frame 8 runs long, so tick 2 is checked at tick 3), `glove-full` (the slow full board
     takes a frame more to pick up); `glove-many`'s list heads are RAM addresses, 3 bytes on.
   - Done: Left and Right move the cursor up to the highest drop (`Y_DROP_MIN`, where a tap
     on touch row 1 puts it), and a level starts there (the user's request), so button drops
     start from the top, on the grid. Script op `OP_CURSOR` parks it for the golden crumbs
     run at lane 2, y 100, where it was. Scenario `lr-top`; `crumbs`' last crumb now comes
     to the cursor by a tap; `bar`'s and `item-name`'s hashes re-blessed (the cursor at the
     top).
7. **Ants and waves.** Fast, tank, jumper, armored, spitter, red, swarm, boss; the wave
   schedule; the ten campaign levels with intro screens; saving progress. Already in from
   milestone 3: every type's numbers, packs and armor, and the schedule spawning them (the
   boss too). In parts:
   - Done: 7.1 Ant art (`art/a_*.txt`, `spr_ant`): fast 8x10, tank 13x16, jumper 9x11,
     armored 11x13, spitter 10x12, red 17x20, boss 18x22 (the original's sizes against
     the basic ant's 10x12; red and boss spill into the next lane, as there), swarm 8x8
     (0.55 would be 6 px, under a health bar's 8). The mite, digger and Queen keep the
     basic ant's until milestone 8. Scenario `ant-art` (each type's w and h in the erase
     list, one hash). `crowd` unchanged at 70 lost ticks (its ants are swarm); a mixed
     crowd is 7.8's.
   - Done: 7.2 Jumper (`jump_start`, `jump_tick`; emergence's interpolation shared as
     `lerp_y`, `lerp_end`). Blocked by its first marble, it leaps `D_JUMP` over `T_JUMP`
     ticks (`JUMP_EASE`), doing nothing else, not even the lose check; contact and shards
     already skipped `AF_TRAVERSE`, and shots and the blast still hit it. Drawn `JUMP_ARC`
     px higher; no shadow (docs/rules.md, Where the port differs). Golden: the jumper's
     climb, `jump_shooter` (a Shooter at rest leapt, its shot hitting mid-leap) and
     `jump_glass` (a Glass falls through the leaping jumper and shatters; its shards skip
     it). Scenario `jump` (the arc in the erase list; a second Steel chewed, not leapt).
     Space: bank `$20` ends at `5F05`, 251 bytes left: 7.3 moves code to bank `$21` first
     (`TABLES_END` `7BC9` in the release cart).
   - Done: room for 7.3. `buy`, `item_cost`, `item_bit` and `place_item` moved to bank
     `$21` (bank `$20` ends at `5DA0`, 608 bytes left); test scripts moved to bank `$22`
     at `6000`, read an entry at a time by `script_fetch` (bank `$20`, mapping MMU3 around
     the copy). Bank `$21` ends at `7D2E` in the release cart (722 bytes left) but `7FB5`
     in a test cart (75 left: the script runner lives there), so new code goes in `$20`.
   - Done: 7.3 Spitter and poison (`spit`; poison at the top of `marble_tick`). With no
     marble in reach to chew, a spitter with one within `D_SPIT` stops; its timer counts
     down only then, and at 0 it spits: `DMG_SPIT`, the poison restarted at `T_POISON`, the
     timer at `T_SPIT`. The first spit is `T_SPIT_FIRST + 1 + rand` ticks, the ticks the
     original's 1 + rand s takes. Golden: the spitter's climb, `spit_rest` (spits on a
     resting Steel, poison), `spit_chew` (the timer runs only while a falling Steel is in
     range, then stops while it chews), `spit_bomb` (a spit takes a Bomb's 1 HP and it
     explodes); every board run now seeds before its setup (`seed0`) and compares spit
     timers, and every run marble poison. Scenario `spit` (the spit, poison's damage and
     end, the timer stopped with no target, the glove keeping poison while held). The
     Bomb's fuse stays untested: in the original an ant that touches it always chews its
     1 HP away first, a spitter included (it spits only from range, and a spit takes the
     1 HP too). `crowd` 70 -> 71 lost ticks. Bank `$20` ends at `5DFA` (518 bytes left;
     `5E25` in a test cart).
   - Done: 7.4 Boss and level 10's finale. The schedule already put the boss 240 t after
     the loop (golden `sched` 10: tick 2679), `CAMPAIGN_HP` scaled its HP and the win
     check waits for every ant: no new code in the game. Golden: the boss's climb (level
     1's 825 HP, its emergence and speed), matching first time. Test op `OP_SCHED_TAIL`
     (keep the schedule's last k ants, moved earlier) in bank `$20`; test cart `finale.s`
     and scenario `finale`: level 10's last loop ant and the boss, the jumper dead but no
     win while the boss is still to come, the boss spawning with 1950 HP and the schedule
     done, no win while it lives, the win the tick it dies. Release cart unchanged; a test
     cart's bank `$21` ends at `7FC0` (64 bytes left), bank `$20` at `5E5C`.
   - Done: 7.5 Every level checked. The schedule goldens cover levels 1 to 10, and the
     `start` golden compares every level's `CAMPAIGN_HP` row with the HP the original's
     `spawnAnt` gives each campaign type there: all match. Three spawns (levels 6, 8, 9)
     come a tick early: the original times each within 0.016 tick past a whole tick, and
     the port's 16.8 sum (1/256-tick gaps, truncated random part) runs up to 0.036 tick
     off. Kept, as close enough (docs/rules.md, Where the port differs); the trace now
     records each spawn's exact time and `golden.py` allows a tick early only less
     than `SCHED_NEAR` (0.04) past a whole tick. No game code changed.
   - Done: 7.6 Intro screens and quitting. The menu and the won screen start a level at
     its intro (`intro_level`, `ST_INTRO`): the board made first, as the original's
     `startGame` does, then "LEVEL n: NAME", the tip, and a row for each new item (icon,
     name, cost, a line), the glove, the Ant Eater and each new ant, in the original's
     words cut to fit; A or a tap plays (`play_level`), B goes back to the menu at the
     level. `tools/rules_gen.py` writes the text and rows (`INTRO_LEVELS`) from `LEVELS`, so
     they follow the unlocks. Paused, B quits to the level menu (`to_menu`; "B QUIT" under
     "PAUSED"). A test cart's `TEST_STATE` ST_PLAY still starts at once (`start_level`).
     The intro is the first code in a bank of its own: bank `$23`, at MMU3 by `farcall`
     (`draw_intro`), its data after its code (`tables.s` ends there); the font moved to the
     start of bank `$21` and bank `$23` holds a copy at the same address (`font_glyphs`),
     so `put_char` works under either. Scenarios `intro` (level 5's four rows, one hash,
     B and a tap) and `quit` (a restarted level is fresh, one hash); `start-a`, `start-tap`,
     `boot-console-bios`, `menu`, `menu-a`, `won-next`, `won-ninth` and `dev-cash` pass
     through the intro. Drawing it drops 10 ticks, harmless on a still screen. Space: bank
     `$20` ends at `5EAB` in a test cart (340 bytes left), bank `$21` at `7FC7` (57 left),
     bank `$23` at `69F4` (5.5 KiB left): new screens go there.
   - Done: 7.7 Saving progress. A win opens the next level (`reached`, status block `E018`;
     `unlock_next`), and the menu locks the rest (the user's choice): levels past `reached`
     are drawn light, Up and Down wrap over the open ones, a tap on a locked row does
     nothing. The BIOS's record for `PROGRAM_ID` ($4156) keeps it: `save_level` calls
     service 4C only when `reached` grows (on the win, before the won screen), and writes
     `SAVE_MAGIC`, the level and the level XOR `SAVE_KEY`; boot's `load_save` scans the
     table itself (4C would make a record) and takes only a valid level 1-10. A test cart's
     `TEST_LEVEL` counts as reached, and `DEV_CASH` opens every level and never saves. New
     `TEST_SAVE` (in every entry file, `build_flags` bit 4): boot writes a record first, as a
     game played before would, its check byte wrong with $80. Scenarios `save-win` (the
     record made by the BIOS call, the won screen after it), `save-keep` (no write when
     nothing new opens), `save-bad` (a wrong check byte ignored), `menu` (the locks, from a
     loaded save of 6); `dev-cash` and `start-tap` check `reached`. Not tested: a power cycle
     on the console's BIOS (gc-cli keeps no battery RAM between runs: the load path is
     tested through `TEST_SAVE`), a saved level out of range, and the record pushed out by
     ten other games. `intro-rows` moved to `menu-open.s` (every level open). Space: bank `$20`
     ends at `5F1D` (release) and `5F7F` (test carts: 129 bytes left); 7.8's and later code
     goes elsewhere.
   - Done: 7.8 `rules-checker`: no number or mechanic drifted. Two small differences
     written into docs/rules.md (the HUD's ants count is the ants still to spawn; the lose
     test ignores y's 8.16 fraction byte) and one slip fixed (level 10's longest schedule
     has the boss, not the Queen). Hazard for 8: `ant_tick` reads `ANT_SPDC` only, 0 for the
     mite, digger and Queen. Test cart `crowd-mix.s` and scenario `crowd-mix`: two swarm
     packs and fifteen singles of every other campaign type against 30 Golds lose 64
     ticks by frame 300, under `crowd`'s 71 (swarms in every lane), which stays the worst
     case; the mix's chewers break 5 Golds by then. Not tested (the checker's list; golden runs cover the climbs, schedules, leap
     and spit timing): armor running out (the next shot on HP), Frost on armor, a bomb,
     shard or the Ant Eater on an armored ant or the boss, the chew rates of fast, tank,
     armored, red, swarm and boss, an emerging ant's immunity to shots, bombs, shards and
     drops, marbles meeting a pack, the boss's chew, `load_save` with a level out of
     range, `unlock_next` at level 10 (`reached` and the record unchanged), and
     `build_sched` past `SCHED_SLOTS` (unreachable at today's gaps).
   Watch the banks: past 7.3, the boss, intro screens and saving need a bank of their own.
   Not MMU4 for code: the BIOS's clock interrupt (IE1 bit 4) may remap it without restoring
   it. A code bank at MMU3 reached by `farcall` (its code then can't read bank `$21`), or
   moving read-only data to MMU4 (mapped before each read), are the ways out.
8. **Free play.** Mite, digger, the Queen spanning all lanes; the tutorial; sound effects.
   The climb uses the campaign speeds (`ANT_SPDC`) today: free play needs `SPD_*` (and
   `ANT_SPDC` is 0 for the mite, digger and Queen). The Queen takes no random numbers at
   spawn and emerges over `T_EMERGE_Q` with `EASE108`; `spawn_ant` does neither yet.
   In parts: 8.1 room, 8.2 free play (a main menu, the schedule, the speeds), 8.3 the mite
   and the digger, 8.4 the Queen, 8.5 the tutorial, 8.6 sound effects, 8.7 `rules-checker`.
   - Done: 8.1 Room. The title, the level menu, the won and lost screens (`draw_state`, a
     `farcall` from `show_state`) and boot's `load_save` and `test_save` moved to bank `$23`
     with their strings and the title's pictures (`s_level23` is the menu's copy of
     "LEVEL"). A new bank `$26` (banks `$24-$25` are the sheet) holds tick code that reads
     no bank `$21` data, by `farcall`: first the test carts' `run_snaps` and `copy_bytes`.
     Space: bank `$20` ends at `5DCD` (release; 563 bytes left) and `5E37` (test carts);
     bank `$21` at `7CC1` (release) and `7EA8` (test carts, 344 left).
   - Done: 8.2 Free play. The title is the main menu (`title_tick`, `title_mark`,
     `title_pick`): CAMPAIGN (the level menu), FREE PLAY and HOW TO PLAY. Free play and the
     tutorial are `CAMPAIGN` records 11 and 12 (`LEVEL_FREE`, `LEVEL_TUTOR`, generated with
     their `CAMPAIGN_HP` rows), started at once with no intro; `lv_flags` keeps the level's
     `LV_*`: `LV_FREE` picks `ANT_SPD`, free play's crumb interval and `build_free` (69
     types a byte each in `sched`, times in `FREE_SCHEDULE`, an extra marked by bit 15, the
     Queen last); `LV_TUTOR` has no schedule or falling crumbs. Paused, B quits them to the
     title; a win goes to the title. Test op `OP_CLOCK` sets `play_ticks`. Golden: `start`
     now has free play's and the tutorial's starts (crumbs, items, tools, every type's HP)
     and `free_sched` three seeds' schedules (every spawn's tick and type), all matching
     once `FREE_SCHEDULE` held the original's spawn updates rather than rounded times.
     Scenarios `free` (the record, schedule types and times, speed, crumb interval),
     `title-menu`, `won-free`; `boot-open-bios`'s hash re-blessed with the menu (it drops a
     tick drawing it); `full` checks tick 3 a frame later (its long tick 3 ran past frame
     15). The Queen spawns as an ordinary ant until 8.4. Space: bank `$20` ends at `5EC3`
     (release), `5F2D` (test carts: 211 bytes left); bank `$21` at `7DBF` and `7FB6` (73 bytes left).
   - Done: 8.3 The mite and the digger. Art: the mite 6x6 (two frames; its packs of 9 were
     in from milestone 3), the digger 10x12 with pale claws, and `art/dig.txt`, the mound
     drawn in a digger's place while it digs (`spr_dig`). A digger blocked by a marble with
     digs left burrows (`dig_start`): D_DIG up (to Y_DIG_TOP at most) over T_DIG ticks
     (`dig_tick`: t / T_DIG of the way, by `div32`), at its end on tick 84 and walking from
     86, as the original's float progress; marbles, shots, bombs and shards pass it while it
     digs (their tests were in already). Golden: `climb_free` (mite, digger, in a free-play
     game: `freeGame`, the port's LEVEL_FREE) and `dig_steel` (a board run in free play),
     matching. New test op `OP_POKE` (one byte of RAM). Scenarios `dig` (a shot passing a
     digging digger, the end of the dig, the second dig, chewing with none left, the mound
     in the erase list) and `ant-art` (both sprites; hash re-blessed). Cost: `crowd` 71 ->
     72 lost ticks (each chewing ant's digger test). Space: bank `$20` ends at `5F48`
     (release) and `5FB2` (test carts: 78 bytes left), bank `$21` at `7DC3` and `7FC8`: the
     Queen goes in bank `$26`, and more tick code moves there first.
   - Done: 8.4 The Queen. Room first: `update_shards` (bank `$20`) and `eater_tick` (`$21`)
     moved to bank `$26`, called by `farcall`. She spawns in lane 2 with no random numbers
     and emerges over T_EMERGE_Q (EASE108), at its end on tick 108 and out on 109.
     `lane_ants` puts her at the end of every lane's list, so contact, `ant_below`, shots and
     drops meet her in every lane unchanged (shots with her window, `D_SHOT_HIT_Q`).
     `queen_tick` (bank `$26`): she chews in every lane, stands still while she does, climbs
     at SPD_QUEEN otherwise, and broods (`brood`: three swarm babies, four random numbers
     each) when her timer, T_BROOD + 1 as the original's float, runs out and there are fewer
     than ANTS_MAX ants; the babies climb that tick (r15 grows). Art: `art/a_queen.txt`
     (71 x 77, two frames, her head 19 rows down: `QUEEN_DY`) and `art/bar_queen.txt`, her
     45 px bar, always shown out of the hill. Golden: `climb_free` queen, `queen_chew`,
     `queen_shot`, `queen_eater`, matching (`golden.py` skips the spit timer the original
     sets to 1 s, unused, for her and her brood). Scenario `queen` (the brood now and after
     waiting for room, its same-tick climb, her sprite and bar). `crowd` 70, `crowd-mix` 64
     lost ticks. Space: bank `$20` ends at `5F03` (release) and `5F6D` (test carts: 146
     bytes left), bank `$21` at `7D34` and `7F39`, bank `$26` at `62A8` and `6353`.
   - Done: 8.5 The tutorial. HOW TO PLAY makes the tutorial's board and shows its first
     card (`ST_CARD`, `draw_card` in bank `$23` through `show_state`; the six cards' text in
     `CARD_TEXT`). A or a tap goes on (`tut_next`), B skips to level 1's intro (`tut_done`).
     Card 2 spawns the ant in `TUT_LANE`, card 4 drops the lasting crumb (`tut_card`); after
     cards 2-4 play runs until `tut_check` (after each tick) sees the step done. The step
     lives in `sched` (the tutorial has none); step 4 waits for its crumb to be collected. Room: `EASE108` and the
     Queen's emergence (`queen_emerge`) moved to bank `$26`. Scenarios `tutorial` (from the
     title to level 1, a card hashed), `free-crumb` (free play's crumb interval on a quiet
     board, moved out of `free`, whose busy board runs two ticks in frames that move with the
     code), `title-menu` (HOW TO PLAY's first card, B to level 1). Not done: saving that the
     tutorial is done, and level 1 opening it first (docs/rules.md).
   - Done: 8.6 Sound effects (the port's own: the original has none). `play_sfx` (bank `$20`,
     callable from any bank) asks for an effect, the highest of a tick winning;
     `sound_tick` (bank `$26`, once a pass of the main loop, after its ticks) handles the
     Sound button (mute, `sfx_mute`), starts the effect asked for (a square wave in channel
     0's wave RAM) and steps its notes (`sfx_notes`: a tone on channel 0 or noise on channel
     2) by the Timer1 ticks since its last pass, so a note keeps its length when ticks
     bunch up after a slow screen; an effect counts from its start. Effects: place, crumb,
     kill, Ant Eater, bomb, lose, win. The state is in the status block (`E019-E01E`).
     Scenarios assert `sfx` where each event is already tested (`place`, `full-buy`,
     `crumbs`, `drop-damage`, `eater-button`, `bomb`, `lose`, `won-next`) and
     `sound-mute`, `sound-unmute` (the Sound button, mid-effect too); `place`, `bomb` and
     `eater-button` read the chip's registers through an effect and after it (`bomb` and
     `lose` to its end), `eater-button` that a lower effect leaves a higher one playing,
     and `tutorial` that an effect asked for during a slow screen still lasts its length.
     The tones were checked once in a WAV (`gc-cli run --audio`). Bank `$20` has about 170
     bytes left: the next code for it should go to `$26` or `$23`.
   - Done: 8.7 `rules-checker`: no constant drift, no wrong conversion, no undocumented
     difference. Its untested rules got golden runs: `climb_free` for every type (free play's
     speeds), `queen_emerge_eater`, `queen_frost`, `queen_glass`, `queen_bomb_far` and
     `dig_bomb`; docs/rules.md's golden list, stale health-bar line and
     "Not yet converted" updated. Left untested then: a mite's chewing (a pack of 9 can't
     be placed on a board), shots passing the Queen while she emerges (no board makes a
     Shooter fire at her then), and the tutorial's campaign speeds (the campaign's branch).
     All since tested by scenarios (milestone 9, the untested gaps).
9. **Hardware pass.** Full-board performance with `dma_timing`; the open BIOS and the
   console's BIOS; size and banks tidied; a release cart.
   - Done: the banks tidied. `explode`, `shatter`, `update_shots`, `update_drops`,
     `remove_ants`, `collect` and `cool_down` moved from bank `$20` to `$26` (by `farcall`;
     `collect` returns Z, which `farcall`'s `pop MMU3` keeps): bank `$20` went from 70 bytes
     left in the fullest test cart to about 0.9 KiB. Bank `$21` is left as it is (Risks, Code
     space).
   - Done: the cart's icon (`art/icon.txt`, 64x64: the title's ant and marble face to face
     in a frame). The BIOS draws a cart's own icon only in its chooser with carts in both
     slots (the studio's `docs/CONTEXT.md`, Icon); the one-cart menu shows its own Cartridge
     icon. `tools/art.py` packs it into the sprite sheet and `.icon bank(sheet), ICON_X,
     ICON_Y` (a new directive in the studio's assembler) points the header at it: byte `0x0E`
     the image bank (`$12`), `0x0F-0x10` its x and y. `tools/common.py`'s build checks it in
     every cart's `gcs cartinfo`. Looked at once in the chooser (`gc-cli run --cart2`).
   - Done: release 0.2.0 (tag `0.2.0` on `3044712`, `out/avm.tgc` attached to the GitHub
     release): the cart's icon and the contact and sort speed-ups (`crowd` drops 40 ticks
     where it dropped 46, `crowd-mix` 27 where it dropped 50). All 79 scenarios passed on
     it. Not yet tried on real hardware. Left for this milestone: more speed (`crowd` is
     still owed its 0), the hardware checks (when LCDC bit 6 latches, the touch grid's
     edges), and saving that the tutorial is done (8.5).
   - Done: quit to the BIOS (the user's request; other Game.com games do it). QUIT is the
     title's 4th row (the user's choice: the scene moved up 16 px, the rows now touch rows
     6-9), and Menu on the title quits too. The BIOS's "exit to BIOS" service, `6E`, hung
     when tried (in a loop near kernel `26F1`, with interrupts off), so `quit_bios` returns
     from the cart's entry instead, as the BIOS called it: `start` keeps what it changes
     (the Timer1 vector and bank, TM1C/TM1D, IE0/IE1, LCDC, MMU3 and the stack pointer),
     and `quit_bios` puts it all back, silences the sound and returns. The system menu comes
     back, the BIOS's tick and its Power button work again (it ignores Power for 100-150
     frames after a cart returns, as just after it starts), and the cart launches again
     from a clean start. `quit-bios` and `quit-menu-power` (console BIOS) check all of it;
     dropping the vector, the timer, the QUIT row or Menu fails them. The restores of
     IE0/IE1 and LCDC are not checked: the BIOS's values match ours there. Paused, B still
     goes to the level menu and the title; no quit from there.
   - Done: keep the BIOS's battery RAM. Found under the console's BIOS (2026-12-16) by tracing
     its code in the emulator: `E000-F3FB` is the BIOS's store (the phone book's, it seems:
     the code is in the Phone Book's kernel bank), a chain from `E000` of `F0`-tagged entries
     ending in `FF` (`F0 00 00 FF` empty), signed `AA AA AA AA` at `F3FC`. At power-on
     (kernel `4BE7`, the walk at `5685`) the BIOS keeps battery RAM only if both are whole,
     and otherwise clears it all, the save records at `FC60` too. Our boot cleared
     `E000-F44A`, so a power cycle after any game wiped every save, ours included; seven
     commercial carts tried write nothing in `E000-F7FF`. Now (the user's choices) the
     status block moved to `E004` and our RAM is `E004-F3FB` and `F400-F7FF` (`shots`,
     `drops`, `shards`, `pieces`, `sched` past the signature; test carts' `SNAP_SLOTS` 5 to
     4 for room), and boot writes the empty store and its signature after its clear, so they
     are whole whatever happens. With data in the store at launch (`store_check`, bank
     `$23`, registers only, before boot writes anything) a screen says playing erases it: A
     empties it and plays, B returns from the cart's entry to the BIOS's menu. New
     `TEST_SAVE` bit `$40` puts an entry in the store at launch (`test_store`). Scenarios
     `store-warn` and `store-back` (the console's BIOS, the warning and the menu hashed);
     `boot-console-bios` checks the store in play. Not tested end to end: a power cycle
     (`gc-cli` can't keep battery RAM through one; checked once with gc-core's
     `set_battery_ram`, which warm-boots with our record kept when those bytes are whole).
     The studio's guide said `E000-F7FF` is the game's, and its engine and Starfall use
     `E000`: the studio's to fix.
   - Done: the Power button. Our Timer1 handler replaces the BIOS's tick, whose key scan
     sends Power (key code `$88`, kernel `5538`) to its power-off, so Power did nothing in
     our game. Now `read_input` sends a new Power press to `power_off`, which jumps to the
     BIOS's own power-off, kernel `26C5` at MMU1 (`26B7` is the shell's way in, after
     telling the app with message 2): sound and interrupts off, waits for Power to be let
     go, the LCD off, `stop` until Power, then the BIOS starts again (its stack, its RAM at
     `0080-00FF` and `0130-0197`, its timers) with battery RAM as it was. Its restart
     doesn't set the Timer1 vector, so `start` keeps the BIOS's (`bios_t1`,
     `bios_t1_bank`) and `power_off` puts them back first. Under the open BIOS, which has
     no power-off, the bytes at `26C5` aren't the console's BIOS's and Power does nothing.
     Scenarios `power-cycle` (the console's BIOS: win level 1, off, on, launch again, the
     save kept; fails without the vector put back) and `power-open` (fails without the
     check).
   - Done: the idle power-off (the user's choice: 5 minutes). The BIOS's own (its countdown
     at `0165`, by its tick) can't run while our tick replaces it, so `read_input` counts
     the ticks with nothing held or touched (`idle_t`) and calls `power_off` at `IDLE_OFF`
     (5 x 60 x `TICKS_PER_S`); any button or touch clears the count. Under the open BIOS
     `power_off` returns and the count starts again. Tested without the wait: the
     `idle-off` cart's script winds the count to 100 ticks short. Scenarios `idle-off`
     (the console's BIOS: the LCD off, the BIOS's vector back), `idle-open` and
     `idle-press` (the open BIOS: the count's limit, and a press clearing it). A full
     5 minutes was run once (off at frame 18,845 on the title, launched at about 940).
   - Done: our name in the BIOS's High Score list. It lists every save record, reading the
     record's data as a name ending in `$01` (11 characters at most: a 12th draws a mark
     over the score), then a score, text ending in 0, drawn right-aligned (found by writing
     records and looking). Ours showed as "º◄X" (our check byte, level and check value).
     Now `save_level` writes `ANT MARBLES`, `$01`, the level reached as two characters
     (the score column: " 2" to "10"), 0, then our three bytes at `SAVE_AT`; `load_save`
     reads 0.2.0's layout too, so a save made before keeps its levels. `TEST_SAVE` `$20 +
     n` writes a record in the old layout (`test_save`, from a template now). Scenarios
     `save-win` (the whole record), `save-old` (0.2.0's record read); `save-keep`,
     `save-bad`, `won-free`, `won-last`, `power-cycle` read the new offsets. Looked at
     once in the list under the console's BIOS: "ANT MARBLES 2".
   - Done: release 0.3.0 (tag `0.3.0` on `385f0be`, `out/avm.tgc` attached to the GitHub
     release): the BIOS's battery RAM kept (the store left whole, the warning when it holds
     data), the Power button and the idle power-off, and our name and level in the High
     Score list; 0.2.0's saves still load. All 90 scenarios passed on it. Not yet tried on
     real hardware. Left for this milestone: more speed (`crowd` is still
     owed its 0), the hardware checks (when LCDC bit 6 latches, the touch grid's edges, and
     now the BIOS's power-off and store on a real console), and saving that the tutorial is
     done (8.5).
   - Done: saving that the tutorial is done (left from 8.5), as the original's
     `tutorialDone`: finishing or skipping it (`tut_done`) sets `tut_seen` (status block
     `E023`) and, the first time, writes our record (`save_level`) with `SAVE_TUTOR` (`$80`)
     in its level byte, which the check byte covers; `load_save` reads it back (in 0.2.0's
     layout too, which never has it). Until then level 1 in the level menu opens the
     tutorial (`menu_tick`, `tut_start`), whose finish or skip leads into level 1 as before.
     `DEV_CASH` counts it done; `TEST_SAVE` `$10` writes a record with it (levels now
     `$0F`). Saves from 0.2.0 and 0.3.0 keep their levels with the tutorial not done; a
     record with the bit reads as no save in 0.3.0's cart (its level byte over 10).
     Scenario `tutorial-first` (the release cart: level 1 opens the card, B saves `81`/`DB`,
     level 1 then starts at once); `tutorial` and `tutorial-skip` check the save,
     `intro-rows` (`menu-open`, now `TEST_SAVE $1A`) the bit read back, `save-old` and
     `save-bad` its absence. `start-a`, `start-tap` and `boot-console-bios` (the console's
     service 4C writing the record) now skip the tutorial on the way to level 1.
   - Done: marbles bounce off the rest line (the user's change, 2026-12-16; docs/rules.md,
     Where the port differs). A marble at `Y_REST` that no ant or held-up marble stops
     bounces (`bounce`, `marble_tick`) at `-V_BOUNCE`, generated by `tools/rules_gen.py` as
     the least speed that reaches `Y_DROP_MIN` as the cart steps it; it rises through
     everything, falls again with its fall distance from the top, its boost lost. The rest
     line no longer holds marbles, so they no longer stack there. `TEST_SCRIPT` 2 keeps the
     original's rest line: the golden runs' carts use it (76 runs, 0 differences), and so do
     nine test carts that only need a marble held still (`chew`, `glove`, `glove-full`,
     `glove-many`, `jump`, `spit`, `queue`, `queue-level`, `sort-unhold`). Scenario `bounce`
     (replaces `stack`): the bounce's speed and the top it reaches, the boost cleared, a
     marble rising through an ant and landing on it from the top. `level1` and `level2` are
     still won on the same ticks with the same taps, with fewer Shooters bought. Cost:
     bouncing marbles move every tick, so `sort_marbles` runs every tick; 28 Golds bouncing
     on an empty board (`--dma-timing`, 900 frames) lose 8 ticks against 3 with the rest
     line, a case `crowd` (marbles on ants) does not cover.
   - Done: the Ant Eater off (the user's choice, 2026-12-16; docs/rules.md, Where the port
     differs): `EATER_ON = False` in `tools/rules_gen.py` leaves `LV_EATER` out of every
     level and free play, and level 3's intro row and tip. Its code stays, checked by the
     golden runs that call it. Scenarios `eater` and `eater-button` (calling it from the
     bar and with A) and the `eater` cart are removed, to come back from git with it;
     `sound-mute` moved to the bomb cart. The bar has one row fewer: `bar`, `bar-scroll`,
     `item-name` (GLOVE where ANT / EATER was; new `item-name-ramp` checks a two-line name, RIGHT / RAMP), `place`,
     `pick-updown`, `unlocks`, `track-glove`, `free`, `title-menu`, `intro-rows` and
     `quit` follow; `unlocks`, `place` and `free` fail if it is unlocked again. Hashes in
     `bar`, `item-name` and `quit` re-blessed after looking.
   - Done: the won and lost screens prettied up (the user's request, 2026-12-16), in the
     title's style (the user's choice): a big word (`art/e_win.txt` YOU WIN! in MARBLES'
     glassy letters, `art/e_over.txt` GAME OVER in ANTS' dark ones), the original's heading
     (LEVEL n COMPLETE!, CAMPAIGN COMPLETE! after level 10, YOU DEFENDED THE MAZE! after free
     play, THE ANTS BROKE THROUGH!), and the title's ground line: won, the marble rolling
     away from a flattened ant (`art/e_flat.txt`) among crumbs; lost, a cracked marble
     (`art/e_crack.txt`) and the ant walking off with a crumb. `title_anim` runs on both
     screens (the marble alone or the ant alone); `draw_title`'s ground and picture loops
     became `draw_ground` and `draw_pics`. The drawing takes a tick, so the sounds start a
     tick later (`lose` moved by a frame). Hashes blessed after looking: `won-next`,
     `won-last`, `won-free`, `lost-to-title` (one per heading; and a second, 8 ticks on, for
     the ant's next frame).
   - Done: no wait after drawing when the game runs behind. On a busy board 4 ticks and a
     drawing (about 71k cycles a tick, 77k a drawing) took just over 4 frames, and the loop
     then waited most of a 5th for vblank before flipping: 15-20% of the time, and a tick
     lost every 5 frames. Now, when the loop ran more than one tick, it flips as soon as the
     page is drawn and waits only before the next drawing, for a vblank since that flip
     (IR0 bit 0, cleared at the flip): by then the ticks have usually taken longer than a
     frame, so there is no wait at all. With one tick (on time) it draws, waits and flips
     as before, so light screens keep their timing. There is no vblank interrupt a cart can
     take (the console's BIOS has no RAM vector for it), so the flip can't wait for vblank
     in an interrupt. The emulator reads LCDC bit 6 only at vblank, so the flip shows from
     the next vblank on; if real hardware switches pages mid-frame instead, a busy board
     may tear for a frame where it flips (a hardware check). If it switches only at vblank,
     as the emulator does, a pass on time after one behind draws on the page still shown
     until then; but so did every pass before this change (it flipped just after a vblank
     and drew straight on), so the loop has always assumed a switch at once. Waiting for
     that vblank there too costs a frame each time and kept light screens running behind
     (tried: 41 scenarios moved). `crowd` loses 3 ticks where
     it lost 40, `crowd-mix` 6 where it lost 27. Scenarios started on a slow first tick run
     a tick ahead of their frames after it: `bars`, `dig-top`, `free`, `glass`, `queen`
     and `quit` check a frame earlier, `ant-art` and `queen` a later tick (`queen`'s hash
     re-blessed after looking), and the quits' frame counts are a frame higher.
   - Done: `MAX_CATCH_UP` 4 to 5 (the user's choice, 2026-12-17): a busy board runs up to 5
     ticks before a drawing, not 4, so it keeps its speed where it drew a frame and dropped
     a tick. `crowd` loses 0 ticks where it lost 3 and `crowd-mix` 2 where it lost 6, for
     2 or 3 frames fewer drawn in 300 (a busy board already drew about one frame in 4).
     Both still fail with the wait after drawing put back (5 and 14). `intro`, `quit`,
     `start-a` and `tutorial` run a tick further by a late check. `check.py` takes
     `hi(label)` and `lo(label)` as values: `quit-bios` checks the Timer1 vector against
     `tick_irq`, not its address as bytes, which moved with any change to `game.s`.
   - Done: the untested gaps, part 1 (the marbles' carried-forward list). The spitter
     chews too (`DPT_SPITTER`), so no ant leaves a 1 HP Bomb to its fuse; `bomb-fuse` pokes
     a Bomb's HP to 200 instead. Scenarios (each with its own cart): `bomb-fuse` (the fuse
     burns only while touching an ant and explodes after 48 ticks of it; a Bomb queued on a
     Steel keeps its whole fuse), `shard-wear` (a shard poked onto an armored ant that
     stands chewing: 384 cuts wear out its 90 HP with 1401 ticks of life left, the ant's
     armor untouched), `shards-full` (five Glasses at once: 32 shards kept, lane 4's lost,
     `ERR_SHARDS_FULL`), `frost-armor` (12 off the armor, none off HP, still slowing; the
     second hit sets the slow back to 180). The glove keeping poison was already in `spit`.
   - Done: the untested gaps, part 2 (the rest of the marbles' list). Scenarios, each with
     its own cart: `bomb-edges` (a resting Bomb whose HP is poked to 0 explodes before the
     ants put out that tick move: in its lane, ants exactly `D_BOMB_Y` above and below
     survive and ants 1/65536 px inside die; level with it, the ants one lane away die,
     an armored one too, and those two lanes away survive), `glass-queue` (a Glass queued
     on a Steel, touching no ant, shatters the first tick it is held up), `glove-reach` (A
     with the glove picks up a marble exactly `D_GLOVE_MARBLE` from the cursor and not one
     1/256 px further; a tap on a cell holding a crumb and a marble takes only the crumb),
     `bars-marble` (a chewed Steel has a bar, a chewed 1 HP Bomb never has one).
   - Done: the untested gaps, part 3 (the track pieces' list). Scenarios, each with its
     own cart: `track-chain` (two boosts: the bonus added twice, `V_BOOST` kept; a ring
     paying 2 to a boosted marble, still boosted; a spring of strength 3 launching a
     boosted marble at the original formula's speed, still boosted, which then rises past
     the boost without meeting it and meets it falling; ramps sending a marble from lane 3
     to 4, back and to 4 again, and it rising past a ramp after its bounce) and
     `track-hold` (the glove takes a piece nearer than `D_GLOVE_PIECE` by 1/256 px and not
     at it; a marble falls through a held boost's place unboosted; the boost put back keeps
     its slot; a marble put down on a boost starts on it and re-arms past `D_REARM`; a
     marble held up on an ant never meets a boost beside it; a piece picked up and put
     back keeps its slot, so in a tie for the glove, 6 px from two rings 12 px apart, it
     is still the first of equals). Two pieces are never both within a marble's
     `D_TRIGGER` (the spacing rule keeps them `D_PIECE_GAP` apart, more than twice it), so
     the order only shows in the glove's reach. The spring table's ends:
     the row clamps in `track_tick` can't be reached (springs lie in the drop range, so a
     marble meets one at y 36.27 to 164.27, rows 0 to 128); all 532 entries, the end rows
     included, were checked once against the original's formula worked out apart from
     `rules_gen.py`: no difference. A golden run of a strength-3 spring alone needs the web
     game's trace; `track-chain` checks one against the formula instead.
   - Done: the untested gaps, part 4 (milestone 8's list). The golden runs couldn't place a
     mite pack or time a shot at the emerging Queen, but a test cart's script can.
     Scenarios, each with its own cart: `mite-chew` (a pack of 9 chews a Steel 9 x
     `DPT_MITE` a tick, then 8 x once its drop kills one), `queen-shot` (a shot fired by a
     wound-up Shooter passes through the emerging Queen's window untouched and hits the
     ant below her) and `tutor-speed` (the tutorial's basic and fast ants climb at
     `SPDC_*`, not free play's `SPD_*`, with level 1's HP). Every untested list in this
     plan is now covered, but for the hardware checks.
   - Done: the untested gaps, part 5 (the rules-checker's list after part 4: no number had
     drifted, but some rules had no scenario). Scenarios, each with its own cart:
     `armor-out` (once its armor runs out, an armored ant takes damage to its HP),
     `first-ant` (a shot and a drop hit the ant first in the table, not the nearest, when
     two are in reach), `reach-edges` (a shot exactly `D_SHOT_HIT` away misses and one
     1/256 px inside hits; the same for a spitter at `D_SPIT` and a shard at `SHARD_RX` and
     `SHARD_RY`), `queen-window` (the same for a shot at the Queen, `D_SHOT_HIT_Q`),
     `shots-full` (with 32 shots out a Shooter's shot is dropped and the drops table after
     `shots` is untouched) and `jump-lose` (a jumper past `Y_LOSE` loses only once it lands
     and walks; a slowed jumper leaps at the same speed). Still untested: the Ant Eater's
     rules (it is off; its scenarios come back from git with it) and `Y_BROOD_MAX` (no
     brood can climb that far before it hatches).

## Risks

- **CPU budget.** A frame is 92.6k cycles (5.53 MHz, `gc-cli profile` measures where they
  go), and an extended-RAM access costs 11-15 cycles. In milestone 3 a busy board (25 ants,
  30 marbles: `tests/carts/crowd.s`) took 117k cycles a tick when every check scanned whole
  tables; per-lane lists, a kept sort order and whole-pixel pre-tests brought it to about
  80k, with drawing about 49k a drawn frame. Milestone 9's tuning took it to about 71k a
  tick and 77k a drawing at its busiest; with no wait after drawing when behind and up to
  5 ticks a drawing, it loses none in 300 frames, and `crowd-mix` 2 (`lost` in the status
  block; `crowd.toml` holds the baseline).
  Next steps, measured with the profiler: hot variables in zero page or registers (4-cycle
  access), and fewer pair tests (ants and marbles sorted by y in each lane).
  Every milestone adds work to the tick: re-run `crowd` and the profiler at each one.
- **Code space.** Bank `$20` (`4000-5FFF`, always mapped) holds the hot code; since
  milestone 9's tidy it ends at about `5BF4` in the release cart and `5C68` at most in a test
  cart (about 0.9 KiB left). Bank `$21` (`6000-7FFF`, mapped unless a `farcall` maps another)
  holds the data and the code run once a level or from it; it ends at about `7D62` in the
  release cart but `7F72` in a test cart (142 bytes left: `run_script`), and its code can't
  move, as it reads bank `$21` tables or is called from bank `$21` code, which can't
  `farcall`. New code goes to bank `$26` (tick code reading no bank `$21` data, about 5.5 KiB
  left) or `$23` (screens outside the tick, with their own font, about 4 KiB left), called by
  `farcall`. Every bank's end is guarded by an `.error`.

- **DMA budget.** About 120 sprites plus their erases per frame may not fit in a 60 Hz
  frame. Measure in milestone 3 with `gc-cli profile`; the fallbacks are drawing at 30 Hz,
  smaller erase rectangles, and drawing ants and shots with the CPU.
- **Touch grid edges.** The lane table above uses the emulator's pixel-to-cell mapping, which
  its own source calls tentative. If real hardware puts the column edges elsewhere, only the
  lane-centre table and the board's lines move, because the rules use `LANE_W` alone. Check
  it in the hardware pass by tapping each column's edges on a real console.
- **Readability.** Twelve items and eleven ant types at this size in 4 shades. Draw the art
  early (milestone 3) and look at it in the emulator, not only in an editor.
- **RAM.** 6 KiB of extended RAM (`E000-F7FF`) for every table. About 2 KiB is planned
  (`docs/ram.md`, written in milestone 2).
- **Cart paths in scenarios.** `gc-cli check` joins a scenario's `cart` to the ROM folder,
  so the runner rewrites it to an absolute path. If the emulator changes that, the runner
  breaks first and says so.
