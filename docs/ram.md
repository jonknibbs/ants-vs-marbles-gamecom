# RAM map

Extended RAM, `E000-F7FF` (6 KiB), is the game's. `F800-FFFF` is the BIOS's (save records at
`FC60-FEDF`), and `0100-03FF` too, apart from the Timer1 vector at `0102` and its bank at `A6`. Our save record is one of
the BIOS's ten: the id `4156`, the BIOS's byte, then `SAVE_MAGIC` (`A7`), the level reached
and that level XOR `SAVE_KEY` (`5A`); `src/game.s`, "saving progress". Scenarios check
`FC60-FC65` by address: the BIOS's table, not the status block, so the BIOS decides where
records sit (4C puts ours first).
The labels are in `src/game.s`, under "RAM". `start` clears `E000` up to `ram_end`.

## The status block, `E000-E01F`

What scenarios read (`ram = ["@game_state=01"]`). **A field's address never changes once a
scenario uses it:** add fields in the spare bytes, never in between. Words are big-endian.

| Address | Label | Bytes | Holds |
|---|---|---|---|
| `E000` | `game_state` | 1 | 0 title, 1 play, 2 paused, 3 won, 4 lost, 5 the level menu, 6 a level's intro (`ST_*`) |
| `E001` | `screen` | 1 | the last screen drawn in full: 0 none, 1 title, 2 board, 3 won, 4 lost, 5 the level menu, 6 a level's intro (`SCR_*`) |
| `E002` | `level` | 1 | campaign level, 1-10; 11 free play (`LEVEL_FREE`), 12 the tutorial (`LEVEL_TUTOR`) |
| `E003` | `crumbs` | 2 | crumbs, binary (milestone 4) |
| `E005` | `ants_alive` | 1 | ants on the board (milestone 3) |
| `E006` | `ants_left` | 1 | ants still to come this level (milestone 3) |
| `E007` | `ants_killed` | 1 | (milestone 3) |
| `E008` | `last_damage` | 2 | the last impact's damage, in the original's HP (milestone 3) |
| `E00A` | `error` | 1 | 0, or an `ERR_*` code for a state the game should never reach |
| `E00B` | `build_flags` | 1 | a bit for each `TEST_*` constant not at its release value: bit 0 `TEST_STATE`, bit 1 `TEST_LEVEL`, bit 2 `TEST_SCRIPT`, bit 3 `DEV_CASH`. 0 in the release cart |
| `E00C` | `play_ticks` | 2 | ticks run in play this level; stops while paused |
| `E00E` | `frames` | 2 | pages shown, one per frame drawn; wraps |
| `E010` | `dropped` | 2 | ticks run with no frame drawn after them (the main loop catching up); stops at `FFFF` |
| `E012` | `pad` | 1 | buttons held: Up Down Left Right Menu Pause Sound A, bits 0-7 |
| `E013` | `pad2` | 1 | B C Power D, bits 0-3; the stylus down, bit 7 |
| `E014` | `touch_col` | 1 | the last touch grid cell touched: column 0-12 (about 15 px each) |
| `E015` | `touch_row` | 1 | row 0-9 (about 16 px each) |
| `E016` | `lost` | 2 | ticks skipped because the main loop fell more than `MAX_CATCH_UP` behind: the game ran slow. 0 means full speed |
| `E018` | `reached` | 1 | the last level open in the level menu, 1-10: from the save record at boot, raised by a win (and saved), at least a test cart's `TEST_LEVEL`; 10 with `DEV_CASH` |
| `E019` | `sfx` | 1 | the sound effect playing (`SFX_*`, 1-7 in order: place, crumb, kill, Ant Eater, bomb, lose, win), 0: none |
| `E01A` | `sfx_req` | 1 | the highest effect asked for (`play_sfx`) since `sound_tick`'s last pass, 0: none |
| `E01B` | `sfx_note` | 1 | the playing effect's next note: an offset in `sfx_notes` (3 bytes a note) |
| `E01C` | `sfx_t` | 1 | Timer1 ticks left in its note |
| `E01D` | `sfx_mute` | 1 | bit 0: muted (the Sound button toggles it); bit 6: the Sound button held at the last pass |
| `E01E` | `sfx_seen` | 1 | `ticks` at `sound_tick`'s last pass |
| `E01F` | | 1 | spare |

`dropped` counts every frame the game fell behind, a screen change included: clearing both
VRAM pages takes about 4 ticks.

## Working RAM, `E020-`

The variables are listed, with what each holds, in `src/game.s` under "RAM"; addresses come
from the `.sym` file, so scenarios name them by label. The big tables, at the end:

| Label | Bytes | Holds |
|---|---|---|
| `ants` | 56 x 26 | the ants, in spawn order (`A_*` in `game.s`); `n_ants` in use |
| `marbles` | 40 x 26 | the marbles, in placement order (`M_*`); `n_marbles` |
| `shots` | 32 x 4 | shots (`S_*`); `n_shots` |
| `cooldowns` | 14 x 2 | ticks until each item (by `IT_*`) can be bought again, then the glove's (`IT_GLOVE`) and the Ant Eater's (`IT_EATER`), the bar's tools; `unlocked` holds the level's items as bits, `selected` the item A or a tap buys (`SEL_NONE`, $FF: nothing) and `last_sel` the one C, D, Up or Down picks first; `menu_pick` is the level menu's level (1-10) |
| `sched` | 20 x 4 | the level's schedule (`SC_*`): the whole tick after which each ant comes, its type, and its lane ($FF until it spawns); `n_sched` in it, `sched_i` the next to come (`ants_left` is the difference), `sched_done` once all have come. `sched_t`, `sched_seen`, `sched_rec` are `build_sched`'s. In free play (`lv_flags`, the level's `LV_*`, has `LV_FREE`) it holds instead a type a byte for each of the `FREE_N` (69) spawns, their times in `FREE_SCHEDULE`. The tutorial (no schedule) keeps its step in its first byte (`tut_step`) |
| `eater_y` | 2 | the Ant Eater's stored y (8.8) while it sweeps; 0 when it is not out |
| `ant_max`, `listed`, `bar_f` | 24, 1, 1 | health bars: each ant type's whole HP at spawn in this level (`level_init`, from `ant_hp`); `put_sprite` sets `listed` when it lists what it drew; `bar_f` is the last bar's filled px, for tests |
| `held`, `held_rec`, `held_k` | 1, 26, 1 | `held` is 1 while the player holds a marble picked up with the glove, 2 a track piece; the marble's record (as `marbles`), off the board until it is put down or back; the piece's index in `pieces` (it keeps its slot, marked `P_HELD`) |
| `bar_items` | 14 | the item bar's items: the unlocked ones in `IT_*` order, then the tools; `n_bar` of them, `BAR_ROWS` (10) shown from `bar_top`, one a touch row. The `hud_*` bytes hold what the HUD and the bar's rows show now (`hud_crumbs`, `hud_left`, `hud_name` the item whose name is shown and `name_pos` its next character to draw, 14 when done, and each row's `hud_dim` 0 or 2, 4 for a tool, `hud_mark` and `hud_cd`, the cooldown bar's width), so that only changes are drawn; $FF means not drawn yet |
| `drops` | 20 x 12 | crumbs, falling or landed, oldest first (`DR_*`); `n_drops`. `next_crumb` counts the ticks to the next falling one; `dr_new` is where a new one is built |
| `shards` | 32 x 9 | Glass shards (`SH_*`): lane, x from the lane's centre (8.8), y (8.8), life in ticks, wear (8.8); `n_shards`. `sh_k` and `sh_x` are `shatter`'s |
| `pieces` | 24 x 5 | track pieces, in placement order (`P_*`): type (`IT_SPRING`-`IT_RING`, bit 7 `P_HELD` while held), lane, y (8.8), spring strength; `n_pieces`. Drawn opaque each frame, under everything else, never listed in `dirty`. A marble's `M_PIECE` is the index + 1 of the piece it last met (0: re-armed), `M_XOFF` its drawn offset after a ramp (8.8, signed) |
| `order` | 40 | marble indexes, lowest first (largest y; equal y by index). Kept from tick to tick and re-sorted in place, so it costs about one compare a marble |
| `a_head`, `m_head` | 10 each | each lane's first ant and marble: lists linked through each record's `A_NEXT` / `M_NEXT` word (24-25), so a check walks one lane. Made again only when they change (`lanes_stale`) |
| `remap` | 40 | old marble index to new while dead marbles are removed |
| `a_ymin`, `a_ymax` | 5 each | `remap`'s first 10 bytes, in phase 5 before `purge_marbles` uses it: each lane's lowest and highest ant y, whole px (`ant_spans`), so `contact_ants` skips a lane out of reach |
| `q_last`, `q_prev` | 10 each | `remap`'s next 20 bytes, in phase 5 too: each lane's last held marble so far (its address, 0: none) and the last before it at another y (`queue_note`), for `contact_queue` |
| `dirty`, `dirty1` | 186 x 4 each | the rectangles drawn on VRAM page 0 and page 1, erased two frames later; `dirty_n`. Room for every ant, marble, shot, crumb and shard, the Ant Eater in each lane, and the cursor at once |
| `snap_n`, `snaps`, `script_e` | 1, 5 x 188, 6 | test carts only (`TEST_SCRIPT`), past `ram_end` so boot does not clear them: `OP_SNAP`'s copies, taken at the end of their tick, of `n_ants`, `n_marbles`, the first 2 ants, the first marble, the first 2 shots, `n_drops`, the first 4 crumbs, `crumbs`, `cooldowns` (the tools' too), `n_shards`, the first 2 shards and `eater_y`, for `tools/golden.py`. Slots past the live counts hold stale bytes. `level_init` zeroes `snap_n`. `script_e`: `script_fetch`'s copy of the script entry at `script_ptr`, out of bank `$22` |

A table keeps its records packed: one that dies gets $FF in its first byte and the table is
compacted, so the order is the original's (spawn and placement order matter: a drop or a shot
hits the first ant in table order). Check the `.sym` file's `ram_end` for the space used (about 5.2 KiB of the 6 KiB `E000-F7FF` in milestone 6: `ram_end` `F446`; a test cart's
`script_e` ends at `ram_top` `F7FD`, 3 bytes short of the BIOS's `F800`).

Scenarios read a record's fields by label and offset, such as `@ants+7` for the first ant's
HP (16.8: `+7`, `+8`, `+9`) and `@marbles+2` for the first marble's y (8.16). Records are 26
bytes, so the second ant's HP is `@ants+33`.
