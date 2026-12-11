# RAM map

Extended RAM, `E000-F7FF` (6 KiB), is the game's. `F800-FFFF` is the BIOS's (save records at
`FC60-FEDF`), and `0100-03FF` too, apart from the Timer1 vector at `0102` and its bank at `A6`.
The labels are in `src/game.s`, under "RAM". `start` clears `E000` up to `ram_end`.

## The status block, `E000-E01F`

What scenarios read (`ram = ["@game_state=01"]`). **A field's address never changes once a
scenario uses it:** add fields in the spare bytes, never in between. Words are big-endian.

| Address | Label | Bytes | Holds |
|---|---|---|---|
| `E000` | `game_state` | 1 | 0 title, 1 play, 2 paused, 3 won, 4 lost (`ST_*`) |
| `E001` | `screen` | 1 | the last screen drawn in full: 0 none, 1 title, 2 board, 3 won, 4 lost (`SCR_*`) |
| `E002` | `level` | 1 | campaign level, 1-10 |
| `E003` | `crumbs` | 2 | crumbs, binary (milestone 4) |
| `E005` | `ants_alive` | 1 | ants on the board (milestone 3) |
| `E006` | `ants_left` | 1 | ants still to come this level (milestone 3) |
| `E007` | `ants_killed` | 1 | (milestone 3) |
| `E008` | `last_damage` | 2 | the last impact's damage, in the original's HP (milestone 3) |
| `E00A` | `error` | 1 | 0, or an `ERR_*` code for a state the game should never reach |
| `E00B` | `build_flags` | 1 | a bit for each `TEST_*` constant not at its release value: bit 0 `TEST_STATE`, bit 1 `TEST_LEVEL`. 0 in the release cart |
| `E00C` | `play_ticks` | 2 | ticks run in play this level; stops while paused |
| `E00E` | `frames` | 2 | pages shown, one per frame drawn; wraps |
| `E010` | `dropped` | 2 | ticks run with no frame drawn after them (the main loop catching up); stops at `FFFF` |
| `E012` | `pad` | 1 | buttons held: Up Down Left Right Menu Pause Sound A, bits 0-7 |
| `E013` | `pad2` | 1 | B C Power D, bits 0-3; the stylus down, bit 7 |
| `E014` | `touch_col` | 1 | the last touch grid cell touched: column 0-12 (about 15 px each) |
| `E015` | `touch_row` | 1 | row 0-9 (about 16 px each) |
| `E016-E01F` | | 10 | spare |

`dropped` counts every frame the game fell behind, a screen change included: clearing both
VRAM pages takes about 4 ticks.

## Working RAM, `E020-`

| Label | Bytes | Holds |
|---|---|---|
| `ticks` | 1 | counted by the Timer1 handler, wrapping |
| `done_ticks` | 1 | ticks the main loop has run the logic for |
| `due` | 1 | ticks left to run this frame |
| `back_page` | 1 | the VRAM page being drawn, 0 or 1; the LCD shows the other |
| `pad_new`, `pad2_new` | 2 | buttons that went down this tick |

The entity tables (about 2 KiB, plan "Risks") come with milestone 3.
