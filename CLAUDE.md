# Ants vs Marbles for the Game.com

A port of the browser game Ants vs Marbles (`jonknibbs/PVZ-clone`, rules in its `SPEC.md`) to
the Tiger Game.com, in hand-written SM8521 assembly built with Game.com Studio's `gcs asm`.
Read `docs/plan.md` first: the port's design, the testing approach, the agents and the
milestones.

## Layout

- `src/main.s`: the game's entry file (the release cart, `out/avm.tgc`); `src/rules.s` holds
  every game constant, converted as `docs/rules.md` says.
- `tests/carts/*.s`: test entry files that set `TEST_*` constants and `.include` the game.
- `tests/scenarios/*.toml`: headless scenarios, run by `tools/check.py`.
- `tools/`: `check.py` (build and test), `peek.py` (read RAM labels after a scripted run),
  `common.py` (tool paths).
- `art/`: the source art; `docs/`: the plan, the rules table, the RAM map.
- Sibling repos: the studio `../Game.com development tooling` (gcs, the assembly guide
  `docs/assembly.md`, Starfall) and the emulator `../Game.com Recomp/emulator` (gc-cli).
  Override with `GC_STUDIO`, `GC_EMULATOR`, `GCS`, `GC_CLI`.

## Working

```
python tools/check.py                 # build, header checks, every scenario: failures + total
python tools/check.py NAME...         # the named scenarios
python tools/peek.py crumbs game_state --frames 1500 --tap 700:30:40:30   # labels first
"../Game.com Recomp/emulator/target/release/gc-cli.exe" run --cart out/avm.tgc \
    --frames 1500 --tap 700:30:40:30 --sheet out/sheet.png --every 60    # for a person
```

The BIOS launches the cart from a tap on its icon at about frame 700; the game gets its
run message about 240 frames later. Scenarios include that tap.

## Testing cheaply

- Run tests through the `test-runner` agent, not directly, when the output may be long or a
  failure needs its screenshot looked at. Read its summary, not the logs.
- Assert numbers, not pictures: scenarios check RAM by label (`ram = ["@crumbs=96"]`).
  Anything a test needs to see goes in the status block (`docs/ram.md`).
- Start tests where the mechanic is, with a test cart (`tests/carts/`), not by playing
  through menus. Keep scenarios short (hundreds of frames after launch).
- Don't open screenshots or contact sheets in the main conversation unless a person asks or
  the test-runner's description isn't enough. Use `hash =` checks only for screens meant to
  stay fixed, and bless them only after looking once.
- Every mechanic ships with a scenario that asserts it.

## Reviews

Before a commit: `test-runner` (all pass), then `asm-reviewer` on the diff. After a
milestone: `rules-checker`. Hardware questions: `hw-reference`, not reading the big docs here.

## Rules

- Clean-room: never copy Tiger code, graphics or fonts, or the leaked SDK, into this repo.
  Never copy carts or BIOS dumps here. The game's own design and rules are the user's.
- All art is redrawn for 4 shades at this size; nothing is lifted from the web game's
  canvas drawing.
- Time everything from Timer1 ticks or vblank, never instruction counts.
- Game numbers live in `src/rules.s` as named constants that match `docs/rules.md`.
- The status block's addresses never move once a scenario uses them.
- Commit with explicit paths, never `git add -A`. Don't run a formatter over the sources.
