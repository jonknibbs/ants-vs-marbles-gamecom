# Hardware checks on a flash cart

The emulator can't settle these: when the screen's page switch takes effect, where the touch
screen's cells really are, and whether a save survives a real power cycle. Everything else is
covered by the scenarios. Each check below says what to do, what you should see, and what a
failure would mean for the code. Write what you saw in the sheet at the end.

## Before you start

- **Put two carts on the flash cart**, one at a time if it holds one:
  - the release cart, `out/Ants vs Marbles (2026) (Homebrew).tgc`;
  - the busy-board cart, `out/carts/crowd.tgc` (build both with `python tools/check.py`).
- **Back up the console's phone book** if you care about it. If the BIOS's store holds any
  entries, the game shows a warning at launch, and pressing A there erases them (check 1).
- **Fresh batteries**: a power-off mid-check is a false result.
- **A stopwatch** (a phone is fine), for check 2.
- Start from no save of ours if you can: check 4 needs to see level 2 open up. If the High
  Score list already shows "ANT MARBLES", note its level before you start.

## 1. Launch, and the store warning

1. Turn the console on, tap the cart's icon in the menu.
2. If the phone book has entries: a screen says playing will erase them. Press **B**. You
   should be back at the console's menu, with nothing erased. Launch again, and this time
   press **A** only if the backup is done (it empties the store and plays).
3. The title should come up a few seconds after the tap: ANTS VS MARBLES, the ant and the
   rolling marble, and the menu rows.

Failure: no title, a blank or garbled screen, or a crash back to the menu. Note what showed
and for how long.

## 2. Game speed and the idle power-off

The game counts time in Timer1 ticks, set for 60.3 a second by the emulator's clock model.
If the timer runs at another rate on a real console, every speed and cooldown is off by the
same factor, and the idle power-off (18,000 ticks) shows it plainly.

1. On the title, touch nothing and press nothing. Start the stopwatch when you let go.
2. The console should turn itself off (the screen goes blank) at about **4:58.5**
   (18,000 ticks at 60.3 a second; at exactly 60 it would be 5:00).
3. Press **Power**: the console's own start-up and menu should come back.

Note the time to the second. Anything from 4:57 to 5:01 is a pass (the stopwatch can't do
better, and the rate in either case is as close as the timer can be set). A long way off
means the Timer1 setup (`TICK_SELECT`, `TICK_LIMIT` in `game.s`) doesn't give about 60 ticks
a second on hardware: note the time exactly, since the right `TICK_LIMIT` follows from it.

## 3. The Power button

1. Launch the game and start a level (level 1 is fine).
2. Mid-play, press **Power**. The console should turn off at once.
3. Press **Power** again: the console's start-up and menu, as from cold.

Failure: Power does nothing in the game, or the console comes back up hung or garbled.

## 4. The save through a power cycle

Our save record lives in battery RAM. The emulator can't keep battery RAM through a power
cycle, so this has only been checked one indirect way.

1. Launch the game. **CAMPAIGN**, then level 1: the tutorial's first card appears (if it doesn't,
   the tutorial was already done on this console). Press **B** to skip it; level 1 starts.
2. Win level 1 (every ant of the level dead).
3. Turn the console off with **Power**, wait 10 seconds, turn it on.
4. In the console's menu, open the **High Score** list: it should show **ANT MARBLES** with
   **2**.
5. Launch the game and choose **CAMPAIGN**: levels 1 and 2 should be open, the rest locked.
6. Choose level 1: it should start at once, with no tutorial card.

Failure: the level menu shows only level 1, the tutorial card comes back, or the High Score
list has no entry or a garbled one. Note which. Also note whether the phone book survived.

## 5. Quitting to the console's menu

1. On the title, choose **QUIT**: the console's menu should come back.
2. Launch again: the title, as in check 1.
3. On the title, press **Menu**: the console's menu again.
4. Wait about 3 seconds, then press **Power**: the console should turn off as usual (the
   console ignores Power for a moment after a cart returns).

Failure: a hang on quitting, a second launch that fails, or Power not working afterwards.

## 6. The touch screen's cells

The game treats the touch screen as a grid of 13 columns by 10 rows, one lane a column, one
drop height a row. Where the cells lie comes from the emulator's best guess, which may be
wrong. In play, with nothing selected, a tap only moves the cursor, so it shows which cell
the console read.

1. Start a level. Press **B** until nothing on the item bar is selected (no `<` marker).
2. For each of the board's four lines between lanes, tap **just left** of the line, then
   **just right**, about halfway down. The cursor should jump to the lane on the side you
   tapped each time.
3. Do the same at the board's outer edges: just inside the left edge (lane 0), just inside
   the right edge (lane 4).
4. Tap high and low in one lane: near the top of the chute, the cursor goes to the highest
   drop; near the bottom, the lowest. It moves in steps of 16 px (one touch row).
5. On the item bar to the right, tap near the top and the bottom of each item's row: the
   tap should select that item, not its neighbour.

Expected lane edges in screen pixels (x from the screen's left edge, 200 px wide):

| Lane | x | Centre |
|---|---|---|
| 0 | 47-61 | 54 |
| 1 | 62-76 | 69 |
| 2 | 77-92 | 84 |
| 3 | 93-107 | 100 |
| 4 | 108-123 | 115 |

Failure: taps near one side of a line land in the wrong lane, or a bar tap selects the item
above or below. Note which line, which side, and roughly how far from the line. A shift of a
few pixels only moves the lane-centre table and the board's lines (`docs/plan.md`, Risks:
Touch grid edges). The game's rules don't change.

## 7. Tearing on a busy board

The game draws each frame on a hidden page and then switches pages (LCDC bit 6). On a busy
board it now switches as soon as the page is drawn, not waiting for the screen's refresh.
The emulator only switches at the next refresh. If the real console switches mid-refresh
instead, a busy board will show the top of one frame over the bottom of the last for a
frame now and then.

1. Put `crowd.tgc` on the flash cart and launch it. It starts straight into a busy board:
   a swarm of ants in every lane and 30 Gold marbles falling onto them.
2. Watch for about a minute, especially while the marbles fall in the first seconds. Look
   for a frame with a horizontal break: sprites cut across a line, the top part a step
   ahead of the bottom.
3. Then launch the release cart, start level 1, and watch the quiet board for comparison.

Failure: breaks on the busy board. Note how often (once in a while, or every second or
so) and whether they also show on the quiet board (they shouldn't: a board on time waits
for the refresh before switching). The fix is to wait for the refresh before every switch,
at some cost in speed on busy boards (`docs/plan.md`, milestone 9, "no wait after drawing").

## 8. Sound and the busy board's speed (quick)

- In level 1 place a marble, and lose or win a level: each makes its sound. Press **Sound**:
  quiet; again: sound back.
- On `crowd.tgc`, does the game feel steady, or does it stutter or slow down? The emulator
  says it keeps full speed there, but only real hardware shows it.

## Results sheet

| Check | Result | Notes (times, which line or side, how often) |
|---|---|---|
| 1. Launch, store warning | | |
| 2. Idle power-off at about 4:58.5 | | time: |
| 3. Power button | | |
| 4. Save through a power cycle | | High Score list shows: |
| 5. Quit to the menu | | |
| 6. Touch cells: lanes | | |
| 6. Touch cells: heights and bar | | |
| 7. Tearing on a busy board | | how often: |
| 8. Sound, busy-board speed | | |

Console model (original or Pocket Pro) and the flash cart used:
