; ANTS VS MARBLES for the Game.com: the game itself.
;
; Not assembled on its own. An entry file (src/main.s, the release cart, or a test cart in
; tests/carts/) sets the TEST_* constants, then includes rules.s, sheet.s, this file,
; play.s and tables.s, in that order, and the sprite sheet (sheet.bin) in bank $24
; (`.include` paths are relative to the entry file). play.s's code continues this
; file's code in bank $20 (code20_end); tables.s continues its data in bank $21
; (data21_end), then puts the intro's data in bank $23 after this file's code there
; (code23_end); a test script has bank $22. Every TEST_* must be set, in each of them:
;
;   TEST_STATE   the state the game boots into: ST_TITLE in the release cart; ST_PLAY starts
;                level TEST_LEVEL straight away; ST_WON and ST_LOST show those screens
;   TEST_LEVEL   the level ST_PLAY starts (1-10); 1 in the release cart
;   TEST_SAVE    0 in the release cart; 1-10: boot first writes a save record of that level
;                reached into the BIOS's table, as a game played before would have left it
;                (test_save); $80 + n: the same with a wrong check byte, to be ignored;
;                $20 + n: the record in 0.2.0's layout (our three bytes first, no name),
;                $A0 + n the same with a wrong check byte; $10 (with the new layout): the
;                record says the tutorial is done (SAVE_TUTOR);
;                $40 (with or without those): the BIOS's store holds an entry at launch, as
;                the phone book might leave it (test_store), so store_check asks first
;   TEST_SCRIPT  1: the entry file defines `test_script` (after tables.s, at `.bank $22`,
;                `.org $6000`), a list of timed spawns and drops that replaces the level's
;                schedule (play.s, run_script; script_fetch maps it at MMU3 to read it);
;                2: the same, with the original's rest line (marbles stop there, no bounce:
;                marble_tick), for the golden runs' carts (tools/golden.py)
;
; and DEV_CASH, the developers' switch: 1 starts each level with DEV_CRUMBS crumbs and buying
; costs nothing (cooldowns still run), to try any item in the emulator. 0 in the release
; cart and the test carts; tests/carts/dev.s is the release game with it on (out/carts/dev.tgc).
;
; The boilerplate (header, launch messages, Timer1 tick, page flip, DMA, text, input) follows
; the studio's Starfall example (docs/assembly.md in the studio repo).
;
; Register use: every routine may change r0-r9 unless its comment says otherwise; r10-r15
; are kept, except that text drawing (put_string, the text macro and the draw_* screens)
; moves rr10 and rr12, and put_num (so draw_board) uses r14 and r15.

; ================================================================= the cart header
        .title "ANTMARBLE"      ; the name on the BIOS menu (9 characters at most)
        .program_id PROGRAM_ID
        .chip 256K
        .icon bank(sheet), ICON_X, ICON_Y       ; the picture on the BIOS's two-cart chooser

; ================================================================= constants
; --- the screen
SCREEN_W = 200
SCREEN_H = 160
VRAM0 = $A000                   ; VRAM page 0; page 1 is $2000 higher, at $C000
VRAM_END = $E000
PAGE1 = $2000                   ; VRAM page 1 - page 0
COLUMN = 40                     ; VRAM bytes in a screen column (160 rows, 4 pixels a byte)
LINE_BYTE = %10101010           ; four pixels of pen 2: the board's edges
CHAR_W = 6                      ; a character's cell: 5 columns and a gap, 8 rows

; --- the layout (docs/plan.md): crumbs and HUD, the chute's 5 lanes, the item bar
BOARD_X = 47                    ; the chute's first column: touch column 3's first
BOARD_W = 77                    ; touch columns 3-7 (docs/plan.md, Lanes on the touch grid)
BAR_X = BOARD_X + BOARD_W       ; the item bar's first column (124)
PAUSED_X = BOARD_X + (BOARD_W - 6 * CHAR_W) / 2   ; "PAUSED", centred in the chute
PAUSED_Y = 76
PAUSED_QUIT_Y = PAUSED_Y + 8    ; "B QUIT" under it: B leaves the level for the level menu
; The item bar: a column right of the chute, one item a touch row (y = row x 16), in IT_*
; order. Each row: the icon, the cost (light when the crumbs are short), '<' if selected,
; and under the cost a bar that shrinks as the cooldown runs out. With more items than
; rows, the bar scrolls (bar_top) to keep the selected item in view, with a row to spare
; past it, and an arrow at the top or bottom row's end says there is more that way.
BAR_COL0 = 8                    ; the bar's first touch column (columns 8-12)
BAR_ROWS = 10                   ; items shown at once: every touch row
BAR_ICON_X = BAR_X + 2
BAR_COST_X = BAR_X + 23         ; 3 digits
BAR_MARK_X = BAR_COST_X + 3 * CHAR_W + 2
BAR_CD_X = BAR_COST_X
BAR_CD_W = 48                   ; the cooldown bar's full width
BAR_CD_BYTE = %00101000         ; rows 13 and 14 of the row's last byte, pen 2
BAR_ARROW_X = BAR_X + 66        ; the scroll arrows, at the first and last rows' ends
ARROW_UP = 35                   ; '#' in the font: the bar's up arrow
ARROW_DOWN = 36                 ; '$': its down arrow
; The HUD, left of the chute: the level, the crumbs and the ants still to come.
HUD_X = 4
HUD_CRUMBS_Y = 36               ; the number; its label 8 above
HUD_LEFT_Y = 60
HUD_NAME_Y = 84                 ; the selected item's name, two lines of 7 characters
; The level menu (draw_menu): "LEVEL n" in touch row n - 1, '>' before the one picked.
MENU_X = 76
MENU_MARK_X = MENU_X - 2 * CHAR_W
MENU_HELP_X = 148
; The title's menu (title_tick): CAMPAIGN, FREE PLAY, HOW TO PLAY and QUIT in touch rows 6-9,
; under the pictures, '>' before the one at title_pick.
TITLE_ROW0 = 6                  ; the first one's touch row
TITLE_ROWS = 4
TITLE_Y = TITLE_ROW0 * 16 + 4   ; its text's y
TITLE_X = 67
TITLE_MARK_X = TITLE_X - 2 * CHAR_W
TITLE_CAMPAIGN = 0              ; title_pick
TITLE_FREE = 1
TITLE_TUTOR = 2
TITLE_QUIT = 3                  ; back to the BIOS's menu (quit_bios); Menu too, on the title
; lv_flags' bits (LV_* in rules.s): free play, the tutorial
LVB_FREE = 3
LVB_TUTOR = 4
        .if ((1 << LVB_FREE) != LV_FREE) | ((1 << LVB_TUTOR) != LV_TUTOR)
        .error "LVB_FREE, LVB_TUTOR must be LV_FREE's and LV_TUTOR's bits"
        .endif

; --- game states (status block: game_state)
ST_TITLE = 0
ST_PLAY = 1
ST_PAUSED = 2
ST_WON = 3
ST_LOST = 4
ST_MENU = 5
ST_INTRO = 6                    ; a level's intro (draw_intro), its board made, before play
ST_CARD = 7                     ; a tutorial card (draw_card), play paused under it

; --- screens (status block: screen): the last one drawn in full
SCR_NONE = 0
SCR_TITLE = 1
SCR_BOARD = 2
SCR_WON = 3
SCR_LOST = 4
SCR_MENU = 5
SCR_INTRO = 6

; --- error codes (status block: error); 0 = none
ERR_NONE = 0
ERR_ANTS_FULL = 1               ; an ant could not spawn: the table was full
ERR_MARBLES_FULL = 2            ; a marble could not be placed: the table was full
ERR_DROPS_FULL = 3              ; a crumb could not fall: the table was full
ERR_SHARDS_FULL = 4             ; a shard could not fly: the table was full
ERR_PIECES_FULL = 5             ; a track piece could not be placed: the table was full

; --- the board on screen: screen y = stored y - SCREEN_DY (the chute's top at row 16, touch
; row 1's top; the exit at row 160, the screen's bottom edge)
SCREEN_DY = 16
TAP_COL0 = 3                    ; the touch grid column of lane 0
CURSOR_START = Y_DROP_MIN       ; the cursor's first y, stored 8.8: the highest drop, where
                                ; a tap on touch row 1 and Left and Right put it

; The schedule (SC_*): SCS bytes an ant, in spawn order, made when the level starts.
SC_T = 0                        ; word: it spawns on the first tick after this one
SC_TYPE = 2                     ; AT_*
SC_LANE = 3                     ; drawn when it spawns ($FF until then)
SCS = 4
SCHED_SLOTS = 20

; --- the selection, and the level's record in CAMPAIGN (tables.s): CP_* offsets
SEL_NONE = $FF                  ; selected: nothing
CP_CRUMBS = 0                   ; word: starting crumbs
CP_END = 2                      ; word: the schedule stops at this tick
CP_GAP80 = 4                    ; word: gap x 0.8, 1/256 ticks
CP_GAP40 = 6                    ; word: gap x 0.4, 1/256 ticks (times rand)
CP_FORCED = 9                   ; the new type is forced from this ant (0-based) on
CP_NEW = 10                     ; the level's new type (AT_*), $FF none
CP_FLAGS = 11                   ; LV_*
CP_ITEMS = 12                   ; word: unlocked items, a bit for each IT_*
CP_SIZE = 14

; --- the tables in RAM. Each record's first byte is $FF while it waits to be removed.
; Ants (A_*): AS bytes each, in spawn order.
A_TYPE = 0                      ; AT_*
A_LANE = 1
A_X = 2                         ; 8.8, signed: across from the lane's centre (packs, brood)
A_Y = 4                         ; 8.16 stored y: whole px, then a 16-bit fraction
A_HP = 7                        ; 16.8
A_ARMOR = 10                    ; whole HP
A_FLAGS = 11                    ; AF_*
A_T = 12                        ; word: ticks into emergence (negative: waiting) or a traversal
A_FROM = 14                     ; 8.8 stored y: where emergence or a traversal starts
A_TO = 16                       ; and ends
A_SLOW = 18                     ; ticks of Frost slow left
A_SPIT = 19                     ; ticks to the next spit
A_DIGS = 20                     ; digs left
A_FLASH = 21                    ; ticks of flash left
A_BROOD = 22                    ; word: the Queen's brood timer
A_NEXT = 24                     ; word: the next ant in its lane (play.s, lane_ants), 0: none
AS = 26
AF_EMERGE = 0
AF_TRAVERSE = 1
AF_DIG = 2                      ; the traversal is a dig
AF_JUMPED = 3
AF_EATEN = 4                    ; the Queen: bitten by this sweep of the Ant Eater
ANT_SLOTS = 56
; Marbles (M_*): MS bytes each, in placement order.
M_TYPE = 0                      ; IT_* (0-6)
M_LANE = 1
M_Y = 2                         ; 8.16 stored y
M_VY = 5                        ; 8.16 px a tick, signed (negative: rising)
M_HP = 8                        ; 16.8
M_DIST = 11                     ; 16.8 px fallen since it last started falling
M_FLAGS = 14                    ; MF_*
M_T = 15                        ; word: ticks since it last fired (or made a crumb)
M_TWIN = 17
M_FUSE = 18
M_POISON = 19
M_PIECE = 20                    ; the track piece it last met (index + 1; 0: none), which it
                                ; does not meet again until it re-arms (play.s, track_tick)
M_XOFF = 21                     ; word, 8.8 signed: sliding across from the lane's centre
                                ; after a ramp (drawn only)
M_NEXT = 24                     ; word: the next marble in its lane (lane_marbles), 0: none
MS = 26
MF_FALL = 0                     ; falling: it deals drop damage when it lands on an ant
MF_BOOST = 1
MF_HELD = 2                     ; held up: on an ant, or queued behind a held-up marble
MF_TOUCH = 3                    ; on an ant
MARBLE_SLOTS = 40
; Shots (S_*): SS bytes each.
S_LANE = 0
S_Y = 1                         ; 8.8 stored y
S_ICE = 3                       ; 1: from a Frost
SS = 4
SHOT_SLOTS = 32
; Crumbs (DR_*): DRS bytes each, oldest first: falling crumbs and the Gold marbles'.
DR_X = 0                        ; screen x, whole px ($FF: waiting to be removed)
DR_LANE = 1                     ; the lane whose touch column holds DR_X: where it is collected
DR_Y = 2                        ; 8.16 stored y
DR_TY = 5                       ; 8.16 stored y where it lands
DR_V = 8                        ; 0.16 px a tick while falling
DR_LIFE = 10                    ; word: ticks left once landed
DRS = 12
DROP_SLOTS = 20
BAR_H = 2                       ; health bars (play.s, draw_bar): px tall,
BAR_GAP = 1                     ; and px above the sprite
QUEEN_LANE = 2                  ; the Queen's own lane, the middle one (spawn_ant, queen_tick)
QUEEN_DY = 19                   ; the Queen's head (her y): rows down her sprite (draw_ants)
CRUMB_REACH = 8                 ; the cursor collects a crumb in its lane within this many px
; Glass shards (SH_*): SHS bytes each, oldest first (play.s, shatter and update_shards).
SH_LANE = 0                     ; $FF: worn out, waiting to be removed
SH_X = 1                        ; 8.8, signed: across from the lane's centre
SH_Y = 3                        ; 8.8 stored y
SH_LIFE = 5                     ; word: ticks left
SH_WEAR = 7                     ; word: HP it may still deal, in 1/256 HP
SHS = 9
SHARD_SLOTS = 32                ; four Glasses' shards: one shatters at most every CD_GLASS
; Track pieces (P_*): PSZ bytes each, in placement order. None is ever taken off the table:
; the glove holds one where it is (P_HELD set), so an index names a piece all level long.
P_TYPE = 0                      ; IT_SPRING..IT_RING; bit P_HELD: held by the glove (off the
P_LANE = 1                      ; board; its lane and y stay as they were until put down)
P_Y = 2                         ; word: 8.8 stored y
P_STR = 4                       ; a spring's strength, 1-4 (placed at 4)
PSZ = 5
P_HELD = 7
PIECE_SLOTS = 24
; Rectangles drawn on each page, to erase two frames later: x, y, w, h. Room for every
; sprite at once (each ant, marble, shot, crumb and shard, the Ant Eater in each lane, and
; the cursor, and the held marble: a buy can fill the table while one is held), so none is
; ever dropped.
DIRTY_MAX = ANT_SLOTS + MARBLE_SLOTS + SHOT_SLOTS + DROP_SLOTS + SHARD_SLOTS + LANES + 2
.if DIRTY_MAX > 255
        .error "DIRTY_MAX must fit a byte"
.endif

; --- the test script (TEST_SCRIPT): 6-byte entries, tick (word), op, three arguments
OP_ANT = 1                      ; type, lane, stored y (0: from the hill)
OP_MARBLE = 2                   ; item, lane, stored y (whole px); free, no cooldown
OP_HP = 3                       ; ant index, HP high byte, low byte (whole HP)
OP_SNAP = 4                     ; at its tick's end, copy the board's first records to snaps[]
                                ; (run_script waits at it: list it after its tick's other ops)
OP_SEED_H = 5                   ; the generator's top two bytes, high first
OP_SEED_L = 6                   ; its low two bytes
OP_CRUMB = 7                    ; lane, stored y (whole px): a crumb landed there, life full
OP_CRUMB_T = 8                  ; next_crumb = high byte, low byte ($FFFF: none for 18 min)
OP_CRUMBS = 9                   ; the crumb count = high byte, low byte
OP_SCHED = 10                   ; build the level's schedule now, from the generator as it is
OP_SCHED_N = 11                 ; keep only the schedule's first n ants (n <= n_sched)
OP_BUY = 12                     ; item, lane, stored y (whole px): selected and the cursor
                                ; set now, A pressed for the next tick's input (buy)
OP_COOL = 13                    ; item (IT_GLOVE, IT_EATER too), high byte, low byte: its
                                ; cooldown set to that many ticks
OP_STR = 14                     ; piece index, strength: a spring's strength set (OP_MARBLE
                                ; places a track piece as it does a marble)
OP_CURSOR = 15                  ; lane, stored y (whole px): the cursor moved there
OP_SCHED_TAIL = 16              ; k, high byte, low byte: keep only the schedule's last k
                                ; ants, moved to its front, each that many ticks earlier
OP_CLOCK = 17                   ; high byte, low byte: play_ticks set (a free-play spawn's time
                                ; comes without the minutes before it)
OP_POKE = 18                    ; address high byte, low byte, value: one byte of RAM set (a
                                ; timer wound on, say)
OP_END = $FF                    ; the schedule is done once its tick comes

; --- drawing
        .if (BLANK_W < A_QUEEN_W) | (BLANK_H < A_QUEEN_H + BAR_GAP + BAR_H)
        .error "art/blank.txt: smaller than the Queen's erase rectangle (render)"
        .endif
DMC_OPAQUE = $83                ; DMA from an image bank to VRAM, every pen copied
DMC_TRANSPARENT = $82           ; the same, pen 0 left out
PALETTE = $E4                   ; DMPL: pens 0-3 map to themselves
SHEET_BANK = bank(sheet) / 2    ; DMBR counts 16 KiB image banks: two 8 KiB memory banks

; --- build flags (status block: build_flags): one bit for each TEST_* that differs from
; the release cart. The release cart must have 0, and a scenario checks that.
BUILD_FLAGS = (TEST_STATE != ST_TITLE) | ((TEST_LEVEL != 1) << 1) | ((TEST_SCRIPT != 0) << 2) | ((DEV_CASH != 0) << 3) | ((TEST_SAVE != 0) << 4)
DEV_CRUMBS = 9999                ; DEV_CASH: the crumbs each level starts with
        .if (TEST_STATE == ST_PAUSED) | (TEST_STATE > ST_MENU)
        .error "TEST_STATE: ST_TITLE, ST_PLAY, ST_WON, ST_LOST or ST_MENU"
        .endif
        .if (TEST_LEVEL < 1) | (TEST_LEVEL > LEVEL_TUTOR)
        .error "TEST_LEVEL: 1-10, LEVEL_FREE (11) or LEVEL_TUTOR (12)"
        .endif
        .if ((TEST_SAVE & $0F) > 10) | (((TEST_SAVE & $BF) != 0) & ((TEST_SAVE & $0F) == 0)) | ((TEST_SAVE & $30) == $30)
        .error "TEST_SAVE: 0, 1-10, $80 + 1-10 or $20 + 1-10, $10 or not (not with $20), and $40 or not"
        .endif

; --- timing: Timer1 ticks 60 times a second
TICK_SELECT = $81               ; TM1C: Timer1 on, prescaler selection 1
TICK_LIMIT = 81                 ; TM1D: 60.3 Hz in the emulator's clock model
IDLE_OFF = 5 * 60 * TICKS_PER_S  ; ticks with nothing held or touched before power_off (the
                                ; BIOS's own auto power-off can't run: our tick replaces its)
MAX_CATCH_UP = 4                ; logic ticks run per frame at most
IE0_RUN = $00                   ; LCDC (vblank) and DMA requests are polled, not taken
IE1_RUN = $50                   ; Timer1 (our tick) and the clock timer (the BIOS's clock)

; --- input bits in `pad` (U D L R Menu Pause Sound A) and `pad2` (B C Power D, touch)
PAD_UP = 0
PAD_DOWN = 1
PAD_LEFT = 2
PAD_RIGHT = 3
PAD_MENU = 4
PAD_PAUSE = 5
PAD_SOUND = 6
PAD_A = 7
PAD2_B = 0
PAD2_C = 1
PAD2_POWER = 2
PAD2_D = 3
PAD2_TAP = 7

; --- sound effects (sound_tick, in bank $26), in order: of two at once, the later plays
SFX_PLACE = 1                   ; a marble or piece bought
SFX_CRUMB = 2                   ; a crumb collected
SFX_KILL = 3                    ; ants finished
SFX_EATER = 4                   ; the Ant Eater called
SFX_BOMB = 5                    ; a bomb goes off
SFX_LOSE = 6                    ; GAME OVER
SFX_WIN = 7                     ; LEVEL CLEAR
SFX_LEVEL = 22                  ; a tone's level, 0-31 (a sine: softer than a square's)
SFX_NOISE_LEVEL = 12            ; noise is a full-height square: kept low
; a tone is 5 MHz / (32 x (n - 1)) Hz for a time constant n
NOTE_G3 = 798
NOTE_C4 = 598
NOTE_E4 = 475
NOTE_G4 = 400
NOTE_C5 = 300
NOTE_E5 = 238
NOTE_G5 = 200
NOTE_A5 = 179
NOTE_C6 = 150
; noise shifts at 5 MHz / (n - 1): a fast rate is a shrill hiss, a slow one a low crackle
NOISE_HISS = $100
NOISE_RUMBLE = $900

; --- the BIOS
SVC_GATE = $20F1                ; system calls: pushw rr6; mov r7, #service; jmp SVC_GATE
SVC_SAVE = $4C                  ; find or make the save record for the id in rr0
RECORDS = $FC60                 ; the BIOS's 10 save records, 64 bytes each, shared by
RECORD_COUNT = 10               ; every game, most recently used first
RECORD_SIZE = 64
RECORD_DATA = 3                 ; the id (a word) and a byte of the BIOS's, then 61 of ours
PROGRAM_ID = $4156              ; our record's id ('AV'), in the header too
; Our record's data (save_level, load_save): SAVE_MAGIC, the level reached (1-10, with
; SAVE_TUTOR once the tutorial is done), and that byte XOR SAVE_KEY. A new record's data is
; not cleared, so anything else is no save.
SAVE_MAGIC = $A7
SAVE_TUTOR = $80                ; in the level's byte: the tutorial finished or skipped
SAVE_NAME_LEN = 11              ; the BIOS's High Score list shows a record's data as a name
SAVE_AT = SAVE_NAME_LEN + 4     ; ending in $01, then a score, text ending in 0: ours is the
                                ; level reached; our three bytes come after (save_level)
SAVE_KEY = $5A
IRQ_TAIL = $2142                ; how a Timer1 handler returns (restores MMU2, iret)
TIMER1_VECTOR = $0102           ; the RAM vector the BIOS's Timer1 stub calls through
TIMER1_BANK = $A6               ; and the memory bank it maps at MMU2 first

; ================================================================= RAM
; Extended RAM, E000-FFFF, is battery-backed. E000-F3FB is the BIOS's store (the phone book's,
; it seems): a chain from E000 of F0-tagged entries ending in FF, F0 00 00 FF when empty;
; F3FC-F3FF hold its signature, AA AA AA AA. At power-on the BIOS keeps battery RAM only if
; the signature and the chain are whole, and clears all of it, every save record too, if not.
; So the game leaves E000-E003 and F3FC-F3FF as an empty store with its signature (boot
; writes them; with data in the store it asks first: store_check) and uses E004-F3FB and
; F400-F7FF. F800- is the BIOS's. Labels here only name addresses. docs/ram.md is the map.
STORE = $E000                   ; the BIOS's store: F0 00 00 FF, empty
STORE_SIG = $F3FC               ; its signature: AA AA AA AA
        .org $E004
ram_start:
; --- the status block: what tests read, at fixed addresses. Never move or reorder a
; field once a scenario uses it; add new ones in the spare bytes at the end.
STATUS = $E004
STATUS_SIZE = 32
game_state:  .ds 1              ; E004 ST_*
screen:      .ds 1              ; E005 SCR_*: the last screen drawn in full
level:       .ds 1              ; E006 campaign level 1-10; LEVEL_FREE, LEVEL_TUTOR
crumbs:      .ds 2              ; E007 binary, big-endian
ants_alive:  .ds 1              ; E009 ants on the board
ants_left:   .ds 1              ; E00A ants still to come this level
ants_killed: .ds 1              ; E00B
last_damage: .ds 2              ; E00C the last impact's damage, in the original's HP
error:       .ds 1              ; E00E ERR_*
build_flags: .ds 1              ; E00F BUILD_FLAGS: 0 in the release cart
play_ticks:  .ds 2              ; E010 ticks run in play this level; stops while paused
frames:      .ds 2              ; E012 pages shown (one per frame drawn), wrapping
dropped:     .ds 2              ; E014 ticks run with no frame drawn after them, at most FFFF
pad:         .ds 1              ; E016 buttons held: U D L R Menu Pause Sound A (bits 0-7)
pad2:        .ds 1              ; E017 B C Power D (bits 0-3), touch (bit 7)
touch_col:   .ds 1              ; E018 the last cell of the touch grid touched (0-12)
touch_row:   .ds 1              ; E019 (0-9)
lost:        .ds 2              ; E01A ticks skipped, more than MAX_CATCH_UP behind (the game ran slow), at most FFFF
reached:     .ds 1              ; E01C the last level open in the level menu, 1-10 (saved)
sfx:         .ds 1              ; E01D the sound effect playing (SFX_*), 0: none
sfx_req:     .ds 1              ; E01E the effect asked for this tick (the highest SFX_*), 0: none
sfx_note:    .ds 1              ; E01F the playing effect's next note, an offset in sfx_notes
sfx_t:       .ds 1              ; E020 ticks left in its note
sfx_mute:    .ds 1              ; E021 bit 0: muted; bit 6: the Sound button held at the last pass
sfx_seen:    .ds 1              ; E022 `ticks` at sound_tick's last pass
tut_seen:    .ds 1              ; E023 1 once the tutorial is finished or skipped (saved), else 0
        .if $ > STATUS + STATUS_SIZE
        .error "the status block is full"
        .endif
        .org STATUS + STATUS_SIZE
; --- working variables, anywhere
ticks:       .ds 1              ; counted by the Timer1 handler
done_ticks:  .ds 1              ; ticks the main loop has run the logic for
due:         .ds 1              ; ticks left to run this frame; then the ticks it ran
back_page:   .ds 1              ; the VRAM page being drawn (0 or 1); the other is shown
pad_new:     .ds 1              ; pressed since the last tick
pad2_new:    .ds 1
lost_flag:   .ds 1              ; set during a tick: the game is lost (or won) after it
won_flag:    .ds 1
sched_done:  .ds 1              ; 1: no more ants will come this level
script_ptr:  .ds 2              ; the next test script entry (0: none)
rng:         .ds 4              ; the random number generator's seed
cursor_lane: .ds 1
cursor_y:    .ds 2              ; stored y, 8.8
selected:    .ds 1              ; the item A or a tap places (SEL_NONE: nothing)
last_sel:    .ds 1              ; the item last placed, which C, D, Up or Down picks first
menu_pick:   .ds 1              ; the level menu's level, 1-10
unlocked:    .ds 2              ; this level's items, a bit for each IT_* (CP_ITEMS)
lv_flags:    .ds 1              ; this level's LV_* (CP_FLAGS): LVB_FREE, LVB_TUTOR
cooldowns:   .ds 2 * N_BAR_ITEMS ; ticks until each item can be placed again, then the
                                ; glove's and the Ant Eater's (the bar's tools)
eater_y:     .ds 2              ; the Ant Eater's stored y, 8.8, while it sweeps; 0: not out
held:        .ds 1              ; the glove holds: 0 nothing, 1 a marble (in held_rec), 2 a
held_rec:    .ds MS             ; track piece (held_k); the held marble's record, off the board
held_k:      .ds 1              ; the held piece's index
ant_max:     .ds 2 * (AT_QUEEN + 1) ; each ant type's whole HP at spawn in this level (health
                                ; bars), from ant_hp: right while spawn_ant's HP all comes from it
listed:      .ds 1              ; put_sprite: not 0 once it has listed what it drew
bar_f:       .ds 1              ; the last health bar's filled px (for tests)
n_bar:       .ds 1              ; the item bar: its items, the unlocked ones in IT_* order
bar_items:   .ds N_BAR_ITEMS
bar_top:     .ds 1              ; the item in the bar's first row (scrolled past BAR_ROWS)
hud_crumbs:  .ds 2              ; what the HUD shows now ($FF..: redraw), to draw changes only
hud_left:    .ds 1
hud_name:    .ds 1              ; the item whose name the HUD shows (SEL_NONE: none)
name_pos:    .ds 1              ; its next character to draw, 0-13 (14: all drawn)
hud_dim:     .ds BAR_ROWS       ; each bar row: its cost drawn light (2) or not (0), a tool (4),
hud_mark:    .ds BAR_ROWS       ; selected (1) or not,
title_pick = hud_mark           ; the title's menu: TITLE_* (hud_mark is free outside play)
title_t = walk_frame            ; the title's animation: ticks (draw_ants's outside the title)
tut_step = sched                ; the tutorial's step (play.s, tutorial: it has no schedule)
hud_cd:      .ds BAR_ROWS       ; its cooldown bar's width
hud_row:     .ds 1              ; hud_update's row and item
hud_item:    .ds 1
text_dim:    .ds 1              ; put_char: 0 pen 3, 2 pen 1
num_buf:     .ds 5              ; put_u16's digits
arg_item:    .ds 1              ; place_item's arguments
arg_lane:    .ds 1
arg_y:       .ds 2
sp_type:     .ds 1              ; spawn_ant's working values
sp_lane:     .ds 1
sp_count:    .ds 1
sp_k:        .ds 1
bios_t1:     .ds 2              ; the BIOS's Timer1 vector, put back by power_off
script_k:    .ds 1              ; run_script: the first ant OP_ANT spawned
script_y:    .ds 1
        .if TEST_SCRIPT
script_buy:  .ds 1              ; OP_BUY: 1 presses A for play_input once
        .endif
walk_frame:  .ds 1              ; draw_ants: 0, or 8 for the second walk frame
n_ants:      .ds 1
n_marbles:   .ds 1
n_shots:     .ds 1
n_drops:     .ds 1
n_shards:    .ds 1
n_pieces:    .ds 1
next_crumb:  .ds 2              ; ticks to the next falling crumb
dr_new:      .ds DRS            ; add_drop's new crumb, built here
sh_k:        .ds 1              ; shatter: shards still to make
sh_x:        .ds 2              ; shatter: the shard's x, drawn before its y
n_sched:     .ds 1              ; ants in this level's schedule
sched_i:     .ds 1              ; the next to spawn
sched_t:     .ds 3              ; build_sched: the spawn time, 16.8 ticks
sched_seen:  .ds 1              ; build_sched: the level's new type has been scheduled
sched_rec:   .ds 2              ; build_sched: the level's CAMPAIGN record
dirty_n:     .ds 2              ; rectangles drawn on page 0, page 1
ants:        .ds ANT_SLOTS * AS
marbles:     .ds MARBLE_SLOTS * MS
order:       .ds MARBLE_SLOTS   ; marble indexes, lowest first (play.s, sort_marbles)
lanes_stale: .ds 1              ; bit 0: the ants' lane lists need making again; bit 1: the marbles'; bit 2: order[] may be out of order
a_head:      .ds 2 * LANES      ; each lane's first ant (its address, 0: none), table order
m_head:      .ds 2 * LANES      ; each lane's first marble, in order[]'s order
remap:       .ds MARBLE_SLOTS   ; update_marbles: old marble index -> new ($FF: gone)
a_ymin = remap                  ; phase 5 until purge_marbles, which then uses remap: each
a_ymax = remap + LANES          ;   lane's lowest ant y, whole px ($FF: none), and highest
q_last = remap + 2 * LANES      ; phase 5 too: each lane's last held marble so far (its
q_prev = remap + 4 * LANES      ;   address, 0: none), and the last before it at another
        .if 6 * LANES > MARBLE_SLOTS    ;   y, for contact_queue (queue_note); a_ymin and
        .error "a_ymin, a_ymax, q_last and q_prev need 6 * LANES bytes of remap"
        .endif                  ;   a_ymax are for contact_ants (ant_spans)
dirty:       .ds DIRTY_MAX * 4  ; page 0's
dirty1:      .ds DIRTY_MAX * 4  ; page 1's, straight after
bios_t1_bank: .ds 1             ; and its bank
bios_mmu3:   .ds 1              ; quit_bios: the rest of what start changed, as the BIOS had
bios_sp:     .ds 2              ;   it (the stack pointer as it called our entry)
bios_ie0:    .ds 1
bios_ie1:    .ds 1
bios_tm1c:   .ds 1
bios_tm1d:   .ds 1
bios_lcdc:   .ds 1
idle_t:      .ds 2              ; read_input: ticks with nothing held or touched
ram_end:                        ; boot clears STORE..ram_end and high_start..high_end
        .if TEST_SCRIPT
; OP_SNAP's copies, for comparing with the original's trace: n_ants, n_marbles, the first
; SNAP_ANTS ants, the first marble, the first two shots, n_drops, the first SNAP_DROPS
; crumbs, the crumb count, every item's and tool's cooldown, n_shards and the first
; SNAP_SHARDS shards, then eater_y. SNAP_SLOTS a run: tools/golden.py runs a cart again for more. Past ram_end, so a test cart boots in the same time as the release cart;
; level_init zeroes snap_n.
SNAP_ANTS = 2
SNAP_DROPS = 4
SNAP_SHARDS = 2
SNAP_SIZE = 2 + SNAP_ANTS * AS + MS + 2 * SS + 1 + SNAP_DROPS * DRS + 2 + 2 * N_BAR_ITEMS + 1 + SNAP_SHARDS * SHS + 2
SNAP_SLOTS = 4
        .if SNAP_SIZE > 255
        .error "SNAP_SIZE must fit a byte"
        .endif
snap_n:      .ds 1
snaps:       .ds SNAP_SLOTS * SNAP_SIZE
script_e:    .ds 6              ; script_fetch: a copy of the entry at script_ptr, out of bank $22
        .endif
        .if ram_end + 3 > STORE_SIG
        .error "boot's clear would reach the BIOS's signature"
        .endif
ram_top:
        .if ram_top > STORE_SIG
        .error "out of extended RAM below the BIOS's signature"
        .endif
; --- past the signature, F400-F7FF
        .org $F400
high_start:
shots:       .ds SHOT_SLOTS * SS
drops:       .ds DROP_SLOTS * DRS
shards:      .ds SHARD_SLOTS * SHS
pieces:      .ds PIECE_SLOTS * PSZ
sched:       .ds SCHED_SLOTS * SCS
high_end:
        .if high_end + 3 > $F800        ; the clear writes up to 3 bytes past it
        .error "out of extended RAM"
        .endif

; ================================================================= bank $20: code
; The BIOS maps the header's bank at MMU2, 4000-5FFF, and calls 4020 with a message in r2.
; The code stays here; the Timer1 handler must (the BIOS's stub maps only MMU2).
        .bank $20
        .org $4020
entry:  cmp r2, #0              ; 0: run. 3 (init) comes at power-on and again at launch:
        br z, start             ; return from it, and from anything else, or the BIOS hangs
        ret

start:  di
        push MMU3               ; the BIOS's, should we go back to it (store_check's B)
        mov MMU3, #bank(font)   ; our data bank at 6000-7FFF, for as long as we run
        .if TEST_SAVE & $40
        farcall test_store
        .endif
        farcall store_check     ; data in the BIOS's store: ask first (farcall keeps carry)
        br nc, .play
        pop MMU3                ; B: back to the BIOS's menu, which called us (entry), with
        ei                      ; its bank at 6000
        ret
.play:  pop r7                  ; the BIOS's MMU3, and the rest quit_bios puts back, kept
        movw rr8, SP            ; in registers until our RAM is clear: the stack as the
        mov r10, IE0            ; BIOS called us (its return address on top)
        mov r11, IE1
        mov r12, TM1C
        mov r13, TM1D
        mov r14, LCDC
        movw rr4, TIMER1_VECTOR ; its Timer1 vector and bank
        mov r6, TIMER1_BANK
        movw rr0, #tick_irq     ; take over Timer1: the vector, then the handler's bank
        movw TIMER1_VECTOR, rr0
        mov TIMER1_BANK, #bank(tick_irq)
        mov TM1D, #TICK_LIMIT   ; the limit first: writing TM1C restarts the count
        mov TM1C, #TICK_SELECT
        mov IE0, #IE0_RUN
        mov IE1, #IE1_RUN
        clr SGC                 ; the BIOS leaves sound as it was
        movw rr0, #STORE        ; clear our RAM, four bytes a pass (up to 3 past ram_end and
        clr r2                  ; high_end, which are free), so that boot time hardly grows
.clr:   mov (rr0)+, r2          ; with it; from STORE, which is written again below
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov (rr0)+, r2
        cmpw rr0, #ram_end
        br c, .clr
        movw rr0, #high_start
.clr2:  mov (rr0)+, r2
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov (rr0)+, r2
        cmpw rr0, #high_end
        br c, .clr2
        movw rr0, #STORE        ; the BIOS's store, empty, and its signature: so the BIOS
        mov r2, #$F0            ; keeps battery RAM at the next power-on (and under the open
        mov (rr0)+, r2          ; BIOS, which has no store, too)
        clr r2
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov r2, #$FF
        mov @rr0, r2
        movw rr0, #STORE_SIG
        mov r2, #$AA
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov @rr0, r2
        movw bios_t1, rr4       ; for power_off and quit_bios
        mov bios_t1_bank, r6
        mov bios_mmu3, r7
        movw bios_sp, rr8
        mov r0, r10
        mov bios_ie0, r0
        mov r0, r11
        mov bios_ie1, r0
        mov r0, r12
        mov bios_tm1c, r0
        mov r0, r13
        mov bios_tm1d, r0
        mov r0, r14
        mov bios_lcdc, r0
        mov r0, #BUILD_FLAGS
        mov build_flags, r0
        .if TEST_SAVE & $BF
        farcall test_save
        .endif
        mov r0, #1              ; the levels open: level 1, the save's, and the test cart's
        mov reached, r0         ; (every level with DEV_CASH)
        farcall load_save
        .if DEV_CASH
        mov r0, #1              ; and the tutorial done, so level 1 starts at once
        mov tut_seen, r0
        mov r0, #CAMPAIGN_LEVELS
        .else
        .if TEST_LEVEL > CAMPAIGN_LEVELS
        mov r0, #1              ; free play and the tutorial open no level
        .else
        mov r0, #TEST_LEVEL
        .endif
        .endif
        mov r1, reached
        cmp r1, r0
        br nc, .open
        mov reached, r0
.open:
        movw rr0, #RNG_TEST_SEED >> 16  ; the random numbers start from a fixed seed, so
        movw rng, rr0                   ; every run is the same
        movw rr0, #RNG_TEST_SEED & $FFFF
        movw rng + 2, rr0
        bclr LCDC, #6           ; show page 0 and draw on page 1 first
        mov r0, #1
        mov back_page, r0
        .if TEST_STATE == ST_PLAY
        mov r0, #TEST_LEVEL
        call start_level
        .else
        mov r0, #TEST_LEVEL     ; the won screen moves on from this level, the menu
        mov level, r0           ; starts at it
        mov menu_pick, r0
        mov r0, #TEST_STATE
        call show_state
        .endif
        ei
        .if TEST_STATE == ST_WON
        call unlock_next        ; a won screen at boot: as if the level were just won
        .endif

; ----------------------------------------------------------------- the main loop
; Run the logic once for every tick since the last frame (at most MAX_CATCH_UP, so a slow
; frame doesn't change the game's speed), draw the back page, wait for vblank, flip. When
; it ran more than one, the game is running behind: it flips as soon as the drawing is
; done and waits only before the next drawing, so the wait doesn't take a tick's time.
main:   mov r0, ticks
        mov r1, done_ticks
        mov r2, r0
        sub r2, r1              ; ticks due (8-bit, so it wraps correctly)
        br z, main
        mov r3, r2              ; dropped += due - 1: the ticks no frame was drawn for
        dec r3
        br z, .late
        movw rr4, dropped
        add r5, r3
        adc r4, #0
        br nc, .sat
        movw rr4, #$FFFF        ; saturate
.sat:   movw dropped, rr4
.late:  cmp r2, #MAX_CATCH_UP + 1
        br c, .run
        mov r3, r2              ; lost += due - MAX_CATCH_UP
        sub r3, #MAX_CATCH_UP
        movw rr4, lost
        add r5, r3
        adc r4, #0
        br nc, .lsat
        movw rr4, #$FFFF
.lsat:  movw lost, rr4
        mov r2, #MAX_CATCH_UP   ; too far behind: drop the rest
        mov r1, r0
        sub r1, r2
.run:   add r1, r2
        mov done_ticks, r1
        mov due, r2
        push r2
.tick:  call update
        mov r0, due
        dec r0
        mov due, r0
        br nz, .tick
        pop r0                  ; due = the ticks just run, until the next frame
        mov due, r0
        farcall sound_tick      ; the Sound button, and the effect playing (in real ticks)
        mov r0, game_state      ; paused: the pages stay as they are
        cmp r0, #ST_PAUSED
        jmp z, main
        mov r0, due             ; running behind (more than a tick due): no wait after the
        cmp r0, #2              ; drawing, only one before it, for a vblank since the last
        br nc, .behind          ; flip (it shows from the next vblank on the emulator)
        call render             ; on time: draw, wait for vblank, flip
        bclr IR0, #0
        call wait_vblank
        br .show
.behind:
        call wait_vblank
        call render
.show:  bclr IR0, #0            ; count vblanks from the flip
        mov r0, back_page       ; show the page just drawn, draw on the other
        cmp r0, #0
        br z, .show0
        bset LCDC, #6
        clr r0
        br .flip
.show0: bclr LCDC, #6
        mov r0, #1
.flip:  mov back_page, r0
        movw rr0, frames
        incw rr0
        movw frames, rr0
        jmp main

; Timer1, through the BIOS's stub, which has switched to register bank $38 (so r0 here is
; not the main loop's r0) and saved MMU2. It replaces the BIOS's own tick, so the BIOS's key
; repeat and auto power-off stop too.
tick_irq:
        mov r0, ticks
        inc r0
        mov ticks, r0
        jmp IRQ_TAIL

; Wait for a vblank since the last flip (IR0 bit 0, cleared at the flip; at once if the
; ticks since took longer than a frame), or 2 ticks if it never comes.
wait_vblank:
        mov r1, ticks
        add r1, #2
.w:     bbs IR0, #0, .done
        mov r0, ticks
        cmp r0, r1
        br nz, .w
.done:  ret


; ----------------------------------------------------------------- the state machine
; One tick of logic: read the buttons, then run the current state's tick.
update: call read_input
        mov r0, game_state
        cmp r0, #ST_PLAY
        jmp z, play_tick
        cmp r0, #ST_PAUSED
        jmp z, paused_tick
        cmp r0, #ST_MENU
        jmp z, menu_tick
        cmp r0, #ST_INTRO
        jmp z, intro_tick
        cmp r0, #ST_TITLE
        jmp z, title_tick
        cmp r0, #ST_CARD
        jmp z, card_tick
        farcall title_anim      ; won or lost: the marble or the ant moves (bank $23)
        call a_or_tap           ; A or a tap moves on
        br z, .done
        mov r0, game_state
        cmp r0, #ST_WON         ; won: the next level, the title after the last (and after
        br nz, .title           ; free play)
        mov r0, level
        cmp r0, #CAMPAIGN_LEVELS
        br nc, .title
        inc r0
        jmp intro_level
.title: mov r0, #ST_TITLE       ; lost, or the last level won: back to the title
        jmp show_state
.done:  ret

; The title's menu: Up and Down move '>' over CAMPAIGN, FREE PLAY and HOW TO PLAY,
; wrapping; A chooses the one marked, a tap on one's touch row chooses it (a tap above
; them, the one marked): the level menu (at the last campaign level played, else the last
; open), free play, or the tutorial, at once (the original has no intro for them).
title_tick:
        farcall title_anim      ; the ant and the marble (bank $23)
        mov r0, pad_new
        bbc r0, #PAD_MENU, .stay
        jmp quit_bios           ; Menu: QUIT, without moving to it
.stay:
        mov r0, pad2_new
        bbc r0, #PAD2_TAP, .a
        mov r0, touch_row
        sub r0, #TITLE_ROW0
        br c, .go               ; above the rows: the one marked
        mov title_pick, r0
        br .go
.a:     mov r0, pad_new
        bbs r0, #PAD_A, .go
        mov r2, title_pick
        bbc r0, #PAD_UP, .dn
        dec r2
        bbc r2, #7, .dn
        mov r2, #TITLE_ROWS - 1
.dn:    bbc r0, #PAD_DOWN, .set
        inc r2
        cmp r2, #TITLE_ROWS
        br c, .set
        clr r2
.set:   mov r1, title_pick
        cmp r1, r2
        br z, .done
        mov hud_item, r2        ; the new pick, kept over the drawing
        mov r0, #' '
        call title_mark
        mov r0, hud_item
        mov title_pick, r0
        mov r0, #'>'
        jmp title_mark
.done:  ret
.go:    mov r0, title_pick
        cmp r0, #TITLE_CAMPAIGN
        br nz, .play
        mov r0, level           ; the level menu, at the last campaign level played
        cmp r0, #CAMPAIGN_LEVELS + 1
        br nc, .last
        cmp r0, #0              ; (level 1 after power-on)
        br nz, .menu
.last:  mov r0, reached
.menu:  mov menu_pick, r0
        mov r0, #ST_MENU
        jmp show_state
.play:  cmp r0, #TITLE_QUIT
        br nz, .new
        jmp quit_bios
.new:   call mix_seed
        mov r1, title_pick
        mov r0, #LEVEL_FREE
        cmp r1, #TITLE_FREE
        jmp z, start_level
; The tutorial, from its first card (HOW TO PLAY; level 1 before it is done).
tut_start:
        mov r0, #LEVEL_TUTOR
        call level_setup
        jmp tut_begin

; A new game: the frame count mixed into the seed, so that the schedule, the lanes and the
; crumbs differ each time. Uses r0-r3.
mix_seed:
        movw rr0, rng + 2
        mov r2, frames
        mov r3, frames + 1
        xor r0, r2
        xor r1, r3
        movw rng + 2, rr0
        ret

; Z clear if A or the stylus went down this tick.
a_or_tap:
        mov r0, pad_new
        and r0, #1 << PAD_A
        mov r1, pad2_new
        and r1, #1 << PAD2_TAP
        or r0, r1
        ret

play_tick:
        mov r0, pad_new
        bbs r0, #PAD_PAUSE, .pause
        movw rr0, play_ticks    ; phase 1: the level's clock
        incw rr0
        movw play_ticks, rr0
        call play_input         ; the player's moves come before the tick, as the
        call sim_tick           ; original's input events come before updateGame
        mov r0, lost_flag
        cmp r0, #0
        br z, .won
        mov r0, #ST_LOST
        jmp show_state
.won:   mov r0, won_flag
        cmp r0, #0
        br z, .tut
        call unlock_next
        mov r0, #ST_WON
        jmp show_state
.tut:   mov r0, lv_flags        ; the tutorial: has the player done its step?
        bbc r0, #LVB_TUTOR, .done
        jmp tut_check
.done:  ret
.pause: mov r0, #ST_PAUSED
        mov game_state, r0
        jmp draw_paused

; Paused: Pause plays on, B quits the level for the level menu.
paused_tick:
        mov r0, pad2_new
        bbs r0, #PAD2_B, to_menu
        mov r0, pad_new
        bbc r0, #PAD_PAUSE, .done
        mov r0, #ST_PLAY
        mov game_state, r0
        jmp clear_paused
.done:  ret

; A tutorial card: A or a tap goes on (tut_next), B skips the tutorial for level 1.
card_tick:
        mov r0, pad2_new
        bbc r0, #PAD2_B, .a
        jmp tut_done
.a:     call a_or_tap
        jmp nz, tut_next
        ret

; The intro: A or a tap plays the level, B goes back to the level menu.
intro_tick:
        mov r0, pad2_new
        bbs r0, #PAD2_B, to_menu
        call a_or_tap
        br z, .done
        br play_level
.done:  ret

; Back to the level menu, at this level (the intro's B, and the pause's); from free play
; or the tutorial, back to the title.
to_menu:
        mov r0, level
        cmp r0, #CAMPAIGN_LEVELS + 1
        br c, .menu
        mov r0, #ST_TITLE
        jmp show_state
.menu:  mov menu_pick, r0
        mov r0, #ST_MENU
        jmp show_state

; Start level r0 with its intro (the menu, the won screen): the board is made now, as the
; original's startGame makes it, and the intro's A or tap plays it (intro_tick).
intro_level:
        call level_setup
        mov r0, #ST_INTRO
        mov game_state, r0
        farcall draw_intro
        ret

; Start level r0 in play at once (a test cart's TEST_STATE ST_PLAY).
start_level:
        call level_setup
play_level:
        mov r0, #ST_PLAY
        mov game_state, r0
        jmp draw_board

; A fresh board for level r0.
level_setup:
        mov level, r0
        movw rr0, #0
        movw play_ticks, rr0
        movw crumbs, rr0
        movw last_damage, rr0
        clr r0
        mov ants_alive, r0
        mov ants_left, r0
        mov ants_killed, r0
        jmp level_init

; The level menu: Up and Down move the '>' over the open levels, 1 to reached (wrapping),
; A starts its level, a tap starts the level of the touch row tapped (row n - 1: level n)
; if it is open, B goes back to the title.
menu_tick:
        mov r0, pad2_new
        bbc r0, #PAD2_B, .tap
        mov r0, #ST_TITLE
        jmp show_state
.tap:   bbc r0, #PAD2_TAP, .a
        mov r0, touch_row
        inc r0
        mov r1, reached
        cmp r1, r0
        br c, .done             ; a locked level
        mov menu_pick, r0
        br .go
.a:     mov r0, pad_new
        bbc r0, #PAD_A, .move
.go:    call mix_seed
        mov r0, menu_pick
        cmp r0, #1              ; level 1 before the tutorial is done: the tutorial first,
        br nz, .intro           ; as the original (its finish or skip starts level 1)
        mov r1, tut_seen
        cmp r1, #0
        jmp z, tut_start
.intro: jmp intro_level
.move:  mov r2, menu_pick
        mov r3, reached
        bbc r0, #PAD_UP, .dn
        dec r2
        br nz, .dn
        mov r2, r3
.dn:    bbc r0, #PAD_DOWN, .set
        inc r2
        cmp r3, r2
        br nc, .set
        mov r2, #1
.set:   mov r1, menu_pick
        cmp r1, r2
        br z, .done
        mov hud_item, r2        ; the new level, kept over the drawing
        mov r0, #' '
        call menu_mark
        mov r0, hud_item
        mov menu_pick, r0
        mov r0, #'>'
        jmp menu_mark
.done:  ret

; Draw character r0 before the title's menu's title_pick row. Uses r0-r9, r12, r13.
title_mark:
        mov r1, title_pick
        movw rr12, #VRAM0 + TITLE_MARK_X * COLUMN + TITLE_Y / 4
        br mark_row

; Draw character r0 before menu_pick's row. Uses r0-r9, r12, r13.
menu_mark:
        mov r1, menu_pick
        dec r1
        movw rr12, #VRAM0 + MENU_MARK_X * COLUMN + 4 / 4
mark_row:                       ; row r1 (16 px each) under rr12
        sll r1
        sll r1
        add r13, r1
        adc r12, #0
        jmp put_char

; ----------------------------------------------------------------- saving progress
; A win opens the next level (reached, as the original unlocks it), and the BIOS's save
; record keeps it through power-off. Only the levels reached are saved: one record, written
; only when reached grows, never from DEV_CASH.

; The level won opens the next, and the save keeps it. Uses r0-r3, r7-r9, and whatever the
; BIOS's call changes but rr10-rr14.
unlock_next:
        mov r0, level
        cmp r0, #CAMPAIGN_LEVELS
        br nc, .done            ; level 10: nothing more to open
        inc r0
        mov r1, reached
        cmp r1, r0
        br nc, .done            ; open already
        mov reached, r0
        .if DEV_CASH == 0
        jmp save_level
        .endif
.done:  ret

; Write reached into our record, which service 4C finds or makes (and moves to the front).
; Keeps rr10-rr14; anything else may change.
save_level:
        pushw rr10              ; a system call may change any register
        pushw rr12
        pushw rr14
        movw rr0, #PROGRAM_ID   ; 4C: the id in rr0, and r2 for the record's BIOS byte
        clr r2
        call .svc               ; rr0 = the record's data
        movw rr8, rr0
        popw rr14
        popw rr12
        popw rr10
        mov MMU3, #bank(font)   ; our data bank, should the BIOS have moved it
        movw rr0, #save_name    ; the name the High Score list shows, and its $01
        mov r2, #SAVE_NAME_LEN + 1
.name:  mov r3, (rr0)+
        mov (rr8)+, r3
        dbnz r2, .name
        mov r0, reached         ; its score: the level reached, two characters (right-aligned
        mov r1, #' '            ; in the list)
        cmp r0, #10
        br c, .units
        mov r1, #'1'
        sub r0, #10
.units: mov (rr8)+, r1
        add r0, #'0'
        mov (rr8)+, r0
        clr r0
        mov (rr8)+, r0          ; the score's end
        mov r0, #SAVE_MAGIC     ; then ours, at SAVE_AT
        mov (rr8)+, r0
        mov r0, reached
        mov r1, tut_seen
        cmp r1, #0
        br z, .lv
        or r0, #SAVE_TUTOR
.lv:    mov (rr8)+, r0
        xor r0, #SAVE_KEY
        mov @rr8, r0
        ret
.svc:   pushw rr6               ; the system call convention; the BIOS returns to our caller
        mov r7, #SVC_SAVE
        jmp SVC_GATE
save_name:
        .db "ANT MARBLES", 1    ; 11 characters at most: a 12th runs into the score
        .if $ - save_name != SAVE_NAME_LEN + 1
        .error "save_name must be SAVE_NAME_LEN characters and its $01"
        .endif

; Go to state r0 (ST_TITLE, ST_MENU, ST_WON, ST_LOST or ST_CARD) and draw its screen (draw_state,
; in bank $23). Uses r0-r15.
show_state:
        mov game_state, r0
        farcall draw_state
        ret

; ----------------------------------------------------------------- input
; The pad: write P1 = FF, P2 = 7F and read U D L R Menu Pause Sound A on P0 and B C on P1
; bits 0-1; then P2 = FF and read Power D on P0 bits 0-1. Everything reads active low.
read_input:
        mov P1, #$FF
        mov P2, #$7F
        mov r0, P0
        com r0
        mov r1, P1
        com r1
        and r1, #3
        mov P2, #$FF
        mov r2, P0
        com r2
        and r2, #3
        sll r2
        sll r2
        or r1, r2
        mov r3, pad             ; new presses: down now, up last tick
        com r3
        and r3, r0
        mov pad_new, r3
        mov pad, r0
        call read_touch
        cmp r0, #$FF
        br z, .up
        or r1, #1 << PAD2_TAP   ; a touch counts as a button of its own
.up:    mov r3, pad2
        com r3
        and r3, r1
        mov pad2_new, r3
        mov pad2, r1
        bbs r3, #PAD2_POWER, power_off  ; Power pressed: the console goes off
        mov r0, pad             ; anything held or touched (r1: pad2): not idle
        or r0, r1
        br z, .idle
        clr r2
        clr r3
        movw idle_t, rr2
        ret
.idle:  movw rr2, idle_t        ; IDLE_OFF ticks idle: the console goes off (under the open
        incw rr2                ; BIOS power_off returns, and the count starts again)
        movw idle_t, rr2
        cmpw rr2, #IDLE_OFF
        br c, .awake
        clr r2
        clr r3
        movw idle_t, rr2
        jmp power_off
.awake: ret

; Quit: back to the BIOS's menu, by returning from our entry as the BIOS called it, with
; what start changed put back: the Timer1 vector and bank, the timer, IE0/IE1, the LCD, the
; bank at 6000 and the stack. Sound off. The BIOS's store is whole (as always), so it keeps
; battery RAM. Under the open BIOS the shell ends in a halt loop. Never returns.
quit_bios:
        di
        clr SGC
        movw rr0, bios_t1
        movw TIMER1_VECTOR, rr0
        mov r0, bios_t1_bank
        mov TIMER1_BANK, r0
        mov r0, bios_tm1d       ; the limit first: writing TM1C restarts the count
        mov TM1D, r0
        mov r0, bios_tm1c
        mov TM1C, r0
        mov r0, bios_ie0
        mov IE0, r0
        mov r0, bios_ie1
        mov IE1, r0
        mov r0, bios_lcdc
        mov LCDC, r0
        mov r0, bios_mmu3
        mov MMU3, r0
        movw rr0, bios_sp
        movw SP, rr0
        ei
        ret                     ; to the BIOS, from entry

; Power: the console's BIOS's own power-off, kernel BIOS_POWER_OFF at MMU1 (where its shell
; goes for the Power key, kernel 26B7, after telling the app): sound and interrupts off, the
; LCD off, `stop` until Power is pressed again, then the BIOS starts again with battery RAM
; as it was (its store whole, so it keeps it). Its Timer1 vector and bank go back first, as
; it found them at launch: its restart doesn't set them. The open BIOS has no power-off: if
; the bytes there aren't the console's BIOS's, nothing happens. Never returns otherwise.
BIOS_POWER_OFF = $26C5
power_off:
        movw rr0, #BIOS_POWER_OFF
        mov r2, (rr0)+          ; the console's BIOS: clr r0, then mov $0169, r0
        or r2, (rr0)+
        br nz, .no
        mov r2, (rr0)+
        cmp r2, #$39
        br nz, .no
        mov r2, @rr0
        cmp r2, #$80
        br nz, .no
        di
        movw rr0, bios_t1
        movw TIMER1_VECTOR, rr0
        mov r0, bios_t1_bank
        mov TIMER1_BANK, r0
        jmp BIOS_POWER_OFF
.no:    ret

; Scan the touch screen's 13 columns. Each is selected by clearing its bit (2-14) in the
; P2:P1 input mux; its rows then read active low, 0-7 on P0 and 8-9 on P1 bits 0-1. On a
; touch: touch_col, touch_row = the cell, r0 = the column; none: r0 = $FF. Keeps r1.
read_touch:
        movw rr2, #touch_cols
        clr r7
.col:   mov r4, (rr2)+
        mov P1, r4
        mov r4, (rr2)+
        mov P2, r4
        mov r4, P0
        com r4
        cmp r4, #0
        br nz, .row
        mov r4, P1
        com r4
        and r4, #3
        cmp r4, #0
        br z, .next
        mov r0, #8              ; rows 8-9
        br .bit
.row:   clr r0
.bit:   bbs r4, #0, .found
        srl r4
        inc r0
        br .bit
.found: mov touch_row, r0
        mov touch_col, r7
        mov r0, r7
        br .idle
.next:  inc r7
        cmp r7, #13
        br nz, .col
        mov r0, #$FF
.idle:  mov P2, #$FF            ; deselect every column, P2 first: a column left selected
        mov P1, #$FF            ; turns the next pad read into its rows
        ret
touch_cols:                     ; P1, P2 for each column
        .db $FB, $FF, $F7, $FF, $EF, $FF, $DF, $FF, $BF, $FF, $7F, $FF
        .db $FF, $FE, $FF, $FD, $FF, $FB, $FF, $F7, $FF, $EF, $FF, $DF, $FF, $BF

; ----------------------------------------------------------------- screens
; Drawn by the CPU on both pages, so they show whichever page the LCD is on.

; Text at screen x, y (y a multiple of 4): the string at label s.
        .macro text x, y, s
        .if (\y) % 4
        .error "text rows start on a multiple of 4"
        .endif
        movw rr12, #VRAM0 + (\x) * COLUMN + (\y) / 4
        movw rr10, #\s
        call put_string
        .endm

TITLE_GROUND = 98               ; the title scene's ground line, a row of pen 2
TITLE_ANT_X = 30
TITLE_MARBLE_X = 140
END_MARBLE_X = 50               ; the won screen's marble, on the title's ground line
END_ANT_X = 70                  ; the lost screen's ant
END_CRUMB_X = END_ANT_X + 41    ; the crumb in the lost screen's ant's jaws
END_CRUMB_Y = TITLE_GROUND - T_ANT_H + 11
END_HEAD_Y = 44                 ; the heading under the big word, centred
END_KEYS_Y = 128                ; PRESS A, under the ground line
        .if TITLE_GROUND % 4 != 2
        .error "draw_title draws the ground in pixels 2-3 of a VRAM byte"
        .endif

; The board: the chute's edges and the level in the HUD.
draw_board:
        call clear_screen
        movw rr8, #VRAM0 + (BOARD_X - 1) * COLUMN
        call vline
        movw rr8, #VRAM0 + BAR_X * COLUMN
        call vline
        mov r0, level           ; "LEVEL n", or free play's or the tutorial's name
        cmp r0, #LEVEL_FREE
        br c, .camp
        br nz, .tut
        text 4, 4, s_free
        br .hud
.tut:   text 4, 4, s_tutor
        br .hud
.camp:  text 4, 4, s_level
        movw rr12, #VRAM0 + 4 * COLUMN + 12 / 4
        mov r0, level
        call put_num
.hud:
        text HUD_X, HUD_CRUMBS_Y - 8, s_crumbs
        text HUD_X, HUD_LEFT_Y - 8, s_ants
        clr r0                  ; the bar's icons, on both pages, from its first item, on
        mov bar_top, r0         ; a clear screen
        mov r15, #1
        call bar_draw
        mov r0, selected        ; the selected item's name, drawn a character a frame
        mov hud_name, r0
        clr r0
        mov name_pos, r0
        movw rr2, #hud_crumbs   ; the HUD's numbers on the first frame: nothing shown yet
        mov r4, #3
        mov r0, #$FF
.h:     mov (rr2)+, r0
        dbnz r4, .h
        clr r0                  ; nothing drawn on either page yet
        mov dirty_n, r0
        mov dirty_n + 1, r0
        mov r0, #SCR_BOARD
        mov screen, r0
        ret

draw_paused:
        text PAUSED_X, PAUSED_Y, s_paused
        text PAUSED_X, PAUSED_QUIT_Y, s_quit
        ret

; Draw the next character (name_pos, 0-13: line 1's 7, then line 2's) of hud_name's name
; (SEL_NONE: blanks) under the ants count, on both pages: a character a frame, so a new
; selection costs no frame more than that. Each line is padded to 7 to cover the last
; name. Uses r0-r13.
name_step:
        mov r0, hud_name
        movw rr10, #s_no_name
        cmp r0, #SEL_NONE
        br z, .nm
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #item_names
        movw rr10, @rr2
.nm:    mov r1, name_pos
        movw rr12, #VRAM0 + HUD_X * COLUMN + HUD_NAME_Y / 4
        cmp r1, #7
        br c, .l1
        sub r1, #7              ; line 2: past line 1's 7 and its 0, 8 rows down
        addw rr10, #8
        addw rr12, #8 / 4
.l1:    clr r2                  ; the character, and its column
        mov r3, r1
        addw rr10, rr2
        clr r4
        mov r5, r1
        mult rr4, #CHAR_W * COLUMN
        addw rr12, rr4
        mov r0, @rr10
        call put_char
        mov r0, name_pos
        inc r0
        mov name_pos, r0
        ret

; Each frame in play, before the sprites: scroll the bar to the selected item (bar_scroll),
; then redraw the HUD's numbers and the bar's rows where they changed, on both pages with
; the CPU (no sprite reaches them). Uses r0-r15.
hud_update:
        call bar_scroll
        mov r0, selected        ; the selected item's name, when it changes
        mov r1, hud_name
        cmp r0, r1
        br z, .step
        mov hud_name, r0        ; a new name: from its first character
        clr r0
        mov name_pos, r0
.step:  mov r0, name_pos
        cmp r0, #2 * 7
        br nc, .crumb
        call name_step
.crumb: movw rr0, crumbs
        movw rr2, hud_crumbs
        cmpw rr0, rr2
        br z, .left
        movw hud_crumbs, rr0
        movw rr12, #VRAM0 + HUD_X * COLUMN + HUD_CRUMBS_Y / 4
        mov r15, #5
        call put_u16
.left:  mov r1, ants_left
        mov r0, hud_left
        cmp r0, r1
        br z, .rows
        mov hud_left, r1
        clr r0
        movw rr12, #VRAM0 + HUD_X * COLUMN + HUD_LEFT_Y / 4
        mov r15, #3
        call put_u16
.rows:  clr r0
        mov hud_row, r0
.row:   mov r0, hud_row         ; row r14 shows item bar_top + r14, if there is one
        mov r14, r0
        cmp r14, #BAR_ROWS
        jmp nc, .done
        mov r1, bar_top
        add r0, r1
        mov r1, n_bar
        cmp r0, r1
        jmp nc, .done
        clr r2
        mov r3, r0
        addw rr2, #bar_items
        mov r0, @rr2
        mov hud_item, r0
        mov r8, #4              ; a tool (the glove, the Ant Eater): no cost, blank
        cmp r0, #N_ITEMS
        br nc, .dim
        clr r2                  ; its cost: light when the crumbs are short of it
        mov r3, r0
        sll r3
        addw rr2, #ITEM_COST
        movw rr6, @rr2
        movw rr0, crumbs
        clr r8
        cmpw rr0, rr6
        br nc, .dim
        mov r8, #2
.dim:   clr r4
        mov r5, r14
        addw rr4, #hud_dim
        mov r0, @rr4
        cmp r0, r8
        br z, .mark
        mov r0, r8
        mov @rr4, r0
        clr r12
        mov r13, r14
        sll r13
        sll r13
        addw rr12, #VRAM0 + BAR_COST_X * COLUMN + 4 / 4
        cmp r8, #4
        br nz, .cost
        mov r0, #' '
        call put_char
        mov r0, #' '
        call put_char
        mov r0, #' '
        call put_char
        br .mark
.cost:  mov r0, r8
        mov text_dim, r0
        movw rr0, rr6
        mov r15, #3
        call put_u16
        clr r0
        mov text_dim, r0
.mark:  mov r0, hud_row
        mov r14, r0        ; '<' if it is the one selected
        mov r0, hud_item
        mov r1, selected
        clr r8
        cmp r0, r1
        br nz, .m1
        mov r8, #1
.m1:    clr r4
        mov r5, r14
        addw rr4, #hud_mark
        mov r0, @rr4
        cmp r0, r8
        br z, .cd
        mov r0, r8
        mov @rr4, r0
        clr r12
        mov r13, r14
        sll r13
        sll r13
        addw rr12, #VRAM0 + BAR_MARK_X * COLUMN + 4 / 4
        mov r0, #' '
        cmp r8, #0
        br z, .m2
        mov r0, #'<'
.m2:    call put_char
.cd:    mov r0, hud_row
        mov r14, r0        ; the cooldown bar: cooldown / ceil(ITEM_CD / BAR_CD_W),
        mov r0, hud_item        ; rounded up, so that it shows until the cooldown ends
        clr r2
        mov r3, r0
        sll r3
        movw rr4, rr2
        addw rr2, #cooldowns
        movw rr0, @rr2
        clr r8
        cmpw rr0, #0
        br z, .w
        addw rr4, #ITEM_CD
        movw rr6, @rr4
        addw rr6, #BAR_CD_W - 1
        div rr6, #BAR_CD_W
        movw rr2, rr6           ; r3: the step, at most 32
        div rr0, rr2            ; rr0 = cooldown / step, r2 = the remainder
        cmp r2, #0
        br z, .nr
        incw rr0
.nr:    mov r8, r1
        cmp r8, #BAR_CD_W + 1
        br c, .w
        mov r8, #BAR_CD_W
.w:     clr r4
        mov r5, r14
        addw rr4, #hud_cd
        mov r0, @rr4
        cmp r0, r8
        br z, .next
        mov r0, r8
        mov @rr4, r0
        clr r12
        mov r13, r14
        sll r13
        sll r13
        addw rr12, #VRAM0 + BAR_CD_X * COLUMN + 12 / 4
        mov r7, #BAR_CD_W
.bar:   mov r0, #BAR_CD_BYTE
        cmp r8, #0
        br nz, .on
        clr r0
        br .put
.on:    dec r8
.put:
.w0:    mov @rr12, r0
.w1:    mov PAGE1(rr12), r0
        addw rr12, #COLUMN
        dbnz r7, .bar
.next:  mov r0, hud_row
        mov r14, r0
        inc r14
        mov r0, r14
        mov hud_row, r0
        jmp .row
.done:  ret

; Blanks the text's two 36x8 blocks on both pages. Once the chute has sprites, render must
; redraw what was under it.
clear_paused:
        movw rr12, #VRAM0 + PAUSED_X * COLUMN + PAUSED_Y / 4
        call .blank
        movw rr12, #VRAM0 + PAUSED_X * COLUMN + PAUSED_QUIT_Y / 4
.blank: clr r8
        clr r9
        mov r5, #6 * CHAR_W
.c:     call put_column
        dbnz r5, .c
        ret

; ----------------------------------------------------------------- play: the player
; Before each tick in play: B puts a held marble back or deselects, C or Up and D or Down
; pick the previous and next item (or tool), Left and Right move the cursor a lane and up to
; the highest drop (Y_DROP_MIN, where a tap on touch row 1 puts it: only a tap moves it down
; the lane), A acts there (act: put the held marble down, pick one up with the glove
; selected, or buy the selected item), and a tap on the chute moves the
; cursor to the tapped cell and picks up a marble or piece in it (tap_item) or acts there. A tap
; on a crumb collects it, and the cursor collects those it passes. A tap on the bar selects
; its row's item, or calls the Ant Eater on its row; A or a tap on the chute calls it too
; while it is selected (buy).
play_input:
        mov r0, pad2_new
        bbc r0, #PAD2_B, .c
        call press_b
        mov r0, pad2_new
.c:     bbc r0, #PAD2_C, .d
        mov r1, #$FF
        call pick
.d:     mov r0, pad2_new
        bbc r0, #PAD2_D, .up
        mov r1, #1
        call pick
.up:    mov r0, pad_new         ; Up and Down step through the bar as C and D do
        bbc r0, #PAD_UP, .dn
        mov r1, #$FF
        call pick
        mov r0, pad_new
.dn:    bbc r0, #PAD_DOWN, .move
        mov r1, #1
        call pick
.move:  mov r0, pad_new
        mov r1, r0              ; Left or Right: the cursor goes up to the highest drop
        and r1, #(1 << PAD_LEFT) | (1 << PAD_RIGHT)
        br z, .lr
        movw rr2, #Y_DROP_MIN
        movw cursor_y, rr2
.lr:    mov r1, cursor_lane
        bbc r0, #PAD_LEFT, .r
        cmp r1, #0
        br z, .r
        dec r1
.r:     bbc r0, #PAD_RIGHT, .lane
        cmp r1, #LANES - 1
        br nc, .lane
        inc r1
.lane:  mov cursor_lane, r1
        mov r0, pad2_new
        bbs r0, #PAD2_TAP, .tap
        jmp .pass
.tap:
        mov r0, touch_col       ; a tap on a lane (touch column 3-7)
        sub r0, #TAP_COL0
        cmp r0, #LANES
        br nc, .bar             ; off the chute (columns 0-2 wrap past LANES too)
        mov r1, touch_row       ; first a crumb in its cell, from any row: stored y
        inc r1                  ; (row + 1) x 16 to + 15
        swap r1
        mov r2, r1
        add r2, #15
        farcall collect
        jmp nz, .done           ; a crumb: nothing else
        mov r0, touch_row       ; row 0 is above the chute: nothing more
        cmp r0, #0
        br z, .pass
        mov r0, touch_col       ; the cursor goes there
        sub r0, #TAP_COL0
        mov cursor_lane, r0
        mov r0, touch_row       ; the row's middle: y = row x 16 + 8 on screen
        clr r2
        mov r3, r0
        mult rr2, #16
        addw rr2, #8 + SCREEN_DY
        mov r2, r3              ; stored y, whole px: the 8.8's high byte
        clr r3
        cmpw rr2, #Y_DROP_MIN   ; clamped to the drop range
        br nc, .tlo
        movw rr2, #Y_DROP_MIN
.tlo:   cmpw rr2, #Y_DROP_MAX + 1
        br c, .thi
        movw rr2, #Y_DROP_MAX
.thi:   movw cursor_y, rr2
        call tap_item           ; a marble or piece in the cell: picked up (or not: the
                                ; glove cools), or a spring cycled
        br nz, .done
        br .place
.bar:   mov r0, touch_col       ; a tap on the bar (columns 8-12): its row's item is
        cmp r0, #BAR_COL0       ; selected, or deselected if it was
        br c, .pass
        mov r0, touch_row       ; the row's item: bar_top on
        mov r1, bar_top
        add r0, r1
        mov r1, n_bar
        cmp r0, r1
        br nc, .pass
        clr r2
        mov r3, r0
        addw rr2, #bar_items
        mov r0, @rr2
        cmp r0, #IT_EATER       ; the Ant Eater's row calls it, the selection kept
        br nz, .bitem
        call call_eater
        br .pass
.bitem: mov r1, selected
        cmp r0, r1
        br nz, .bsel
        mov r0, #SEL_NONE
.bsel:  mov selected, r0
.pass:  mov r0, cursor_lane     ; the cursor collects a crumb it passes over
        mov r1, cursor_y
        mov r2, r1
        sub r1, #CRUMB_REACH
        add r2, #CRUMB_REACH
        farcall collect
.a:
        .if TEST_SCRIPT
        mov r0, script_buy      ; OP_BUY's A, once
        cmp r0, #0
        br z, .pad
        clr r0
        mov script_buy, r0
        br .place
.pad:
        .endif
        mov r0, pad_new
        bbc r0, #PAD_A, .done
.place: call act
.done:  ret

; C (r1 = $FF) or D (r1 = 1): with nothing selected, the item last placed; else the next
; unlocked item or tool that way, wrapping round. Uses r1-r5.
pick:   mov r2, selected
        cmp r2, #SEL_NONE
        br nz, .step
        mov r2, last_sel
        mov selected, r2
        ret
.step:  mov r5, #N_BAR_ITEMS
.s:     add r2, r1
        cmp r2, #N_BAR_ITEMS
        br c, .in
        clr r2                  ; past the last (D)
        cmp r1, #1
        br z, .in
        mov r2, #N_BAR_ITEMS - 1 ; before the first (C)
.in:    call item_bit
        br nz, .got
        dbnz r5, .s
        ret
.got:   mov selected, r2
        ret

; ----------------------------------------------------------------- play: drawing
; The back page, every frame in play: erase what was drawn on it two frames ago (the
; rectangles in its dirty list), then draw everything, listing where. All erasing comes
; before any drawing, so an erase never cuts into a sprite just drawn.
render: mov r0, game_state
        cmp r0, #ST_PLAY
        br z, .go
        ret
.go:    call hud_update
        call dirty_list         ; rr10 -> the list, rr12 -> its count
        mov r0, @rr12
        mov r5, r0
        clr r0
        mov @rr12, r0
.e:     cmp r5, #0
        br z, .draw
        mov r0, (rr10)+
        mov r1, (rr10)+
        mov r2, (rr10)+
        mov r3, (rr10)+
        mov r8, #BLANK_X        ; an opaque copy of blank pen 0 erases it
        mov r9, #BLANK_Y
        mov r7, #DMC_OPAQUE
        call blit
        dec r5
        br .e
.draw:  call draw_pieces         ; first: they are drawn opaque, under every sprite
        call draw_shots
        call draw_marbles
        call draw_ants
        call draw_eater
        call draw_drops
        call draw_shards
        jmp draw_held           ; the held marble on the cursor, then the cursor

; rr10 -> the back page's rectangle list, rr12 -> its count. Uses r4.
dirty_list:
        movw rr12, #dirty_n
        movw rr10, #dirty
        mov r4, back_page
        cmp r4, #0
        br z, .p
        incw rr12
        addw rr10, #DIRTY_MAX * 4
.p:     ret

draw_shots:
        movw rr10, #shots
        mov r0, n_shots
        mov r15, r0
.s:     cmp r15, #0
        br z, .done
        mov r0, S_LANE(rr10)
        call lane_x
        sub r0, #SHOT_W / 2
        mov r1, S_Y(rr10)       ; whole px of the 8.8 y
        clr r6
        mov r7, r1
        subw rr6, #SCREEN_DY + SHOT_H / 2
        mov r8, #SHOT_X
        mov r9, #SHOT_Y
        mov r2, #SHOT_W
        mov r3, #SHOT_H
        mov r4, S_ICE(rr10)
        cmp r4, #0
        br z, .put
        mov r8, #SHOT_ICE_X
        mov r9, #SHOT_ICE_Y
        mov r2, #SHOT_ICE_W
        mov r3, #SHOT_ICE_H
.put:   call put_sprite
        addw rr10, #SS
        dec r15
        br .s
.done:  ret

draw_marbles:
        clr r0                  ; one frame: draw_ants leaves walk_frame set
        mov walk_frame, r0
        movw rr10, #marbles
        mov r0, n_marbles
        mov r15, r0
.m:     cmp r15, #0
        br z, .done
        mov r0, M_TYPE(rr10)    ; rr12 -> its sprite: x, y, w, h
        clr r12
        mov r13, r0
        sll r13
        sll r13
        addw rr12, #spr_marble
        mov r0, M_LANE(rr10)
        call lane_x
        mov r1, M_XOFF(rr10)    ; sliding across: the 8.8 offset's whole px
        add r0, r1
        mov r1, M_Y(rr10)
        call put_marble         ; and its health bar, if damaged
        addw rr10, #MS
        dec r15
        br .m
.done:  ret

draw_ants:
        movw rr10, #ants
        mov r0, n_ants
        mov r15, r0
.a:     cmp r15, #0
        br z, .done
        mov r0, A_TYPE(rr10)    ; rr12 -> its sprite: x, y, w, h (frame 0; frame 1 is
        clr r12                 ; w further along)
        mov r13, r0
        sll r13
        sll r13
        addw rr12, #spr_ant
        mov r0, A_LANE(rr10)
        call lane_x
        movw rr2, A_X(rr10)     ; across: the 8.8 offset, rounded
        addw rr2, #$80
        add r0, r2
        mov r1, A_Y(rr10)
        mov r4, A_TYPE(rr10)    ; the Queen's y is her head, QUEEN_DY rows into her sprite:
        cmp r4, #AT_QUEEN       ; her sprite's middle is this much lower
        br nz, .y
        add r1, #A_QUEEN_H / 2 - QUEEN_DY
.y:     mov r4, A_FLAGS(rr10)   ; jumping: drawn JUMP_ARC[t] px higher
        bbc r4, #AF_TRAVERSE, .walk
        bbs r4, #AF_DIG, .dig
        clr r4
        mov r5, A_T + 1(rr10)
        addw rr4, #JUMP_ARC
        mov r4, @rr4
        sub r1, r4
        br .walk
.dig:   movw rr12, #spr_dig     ; digging: a mound of soil in its place
        clr r4
        br .put
.walk:  mov r4, play_ticks + 1  ; walking: the frame changes every 8 ticks
        and r4, #8
.put:   mov walk_frame, r4
        call put_ant            ; and its health bar, if damaged
        addw rr10, #AS
        dec r15
        br .a
.done:  ret

draw_drops:
        clr r0                  ; one frame (draw_ants leaves walk_frame set)
        mov walk_frame, r0
        movw rr10, #drops
        mov r0, n_drops
        mov r15, r0
.d:     cmp r15, #0
        br z, .done
        movw rr12, #spr_crumb
        mov r0, DR_X(rr10)
        mov r1, DR_Y(rr10)
        call put_centred
        addw rr10, #DRS
        dec r15
        br .d
.done:  ret

; Shards, after draw_drops, which leaves walk_frame 0 (one frame): keep that order, or clear it.
draw_shards:
        movw rr10, #shards
        mov r0, n_shards
        mov r15, r0
.s:     cmp r15, #0
        br z, .done
        movw rr12, #spr_shard
        mov r0, SH_LANE(rr10)
        call lane_x
        mov r1, SH_X(rr10)      ; the whole px of the signed offset
        add r0, r1
        mov r1, SH_Y(rr10)
        call put_centred
        addw rr10, #SHS
        dec r15
        br .s
.done:  ret

draw_cursor:
        mov r0, cursor_lane
        call lane_x
        sub r0, #CURSOR_W / 2
        mov r1, cursor_y
        clr r6
        mov r7, r1
        subw rr6, #SCREEN_DY + CURSOR_H / 2
        mov r8, #CURSOR_X
        mov r9, #CURSOR_Y
        mov r2, #CURSOR_W
        mov r3, #CURSOR_H
        jmp put_sprite

; r0 = the screen x of lane r0's centre. Uses r2, r3.
lane_x: clr r2
        mov r3, r0
        addw rr2, #lane_cx
        mov r0, @rr2
        ret

; Draw the sprite at rr12 (x, y, w, h in the sheet) centred on screen x r0 and stored y
; r1 (whole px); for an ant, walk_frame (0 or 8) picks the second frame. Keeps r10-r15.
put_centred:
        mov r2, 2(rr12)         ; w
        mov r4, r2
        srl r4
        sub r0, r4              ; left = x - w / 2
        mov r3, 3(rr12)         ; h
        clr r6                  ; top = y - SCREEN_DY - h / 2, signed
        mov r7, r1
        subw rr6, #SCREEN_DY
        mov r4, r3
        srl r4
        sub r7, r4
        sbc r6, #0
        mov r4, @rr12           ; the sheet's x and y (loads take r0-r7)
        mov r8, r4
        mov r4, 1(rr12)
        mov r9, r4
        mov r4, walk_frame
        cmp r4, #0
        br z, put_sprite
        add r8, r2              ; the next frame, w along
; Draw sheet rectangle r8 (x), r9 (y), r2 x r3 at screen x r0, signed top rr6, see-through,
; on the back page, and list it to erase later. Rows off the screen are clipped. Keeps
; r10-r15.
put_sprite:
        bbc r6, #7, .top        ; above the screen: drop the rows above row 0
        movw rr4, #0
        subw rr4, rr6           ; rr4 = rows above
        cmp r4, #0
        br nz, .none
        cmp r5, r3
        br nc, .none
        add r9, r5
        sub r3, r5
        movw rr6, #0
.top:   cmp r6, #0
        br nz, .none
        cmp r7, #SCREEN_H
        br nc, .none
        mov r4, r7              ; bottom = top + h, at most SCREEN_H
        add r4, r3
        cmp r4, #SCREEN_H + 1
        br c, .list
        mov r3, #SCREEN_H
        sub r3, r7
.list:  mov r1, r7
        pushw rr10
        pushw rr12
        call dirty_list         ; append x, y, w, h
        mov r4, @rr12
        cmp r4, #DIRTY_MAX
        br nc, .full
        inc r4
        mov @rr12, r4
        mov listed, r4          ; not 0: listed (put_ant, put_marble)
        dec r4
        clr r6
        mov r7, r4
        sll r7
        rlc r6
        sll r7
        rlc r6
        addw rr10, rr6
        mov (rr10)+, r0
        mov (rr10)+, r1
        mov (rr10)+, r2
        mov (rr10)+, r3
        popw rr12
        popw rr10
        mov r7, #DMC_TRANSPARENT
        jmp blit
.full:  popw rr12               ; no room to list it: not drawn
        popw rr10
.none:  ret

; Copy a w x h rectangle (r2, r3) from sheet x r8, y r9 to the back page at screen x r0,
; y r1, with DMC r7. In the image bank, as in VRAM, a line is a screen column; the DMA's x
; runs along a line, so its x is screen y, and its y screen x. Uses r4.
blit:   mov DMBR, #SHEET_BANK
        mov DMY1, r8
        mov DMX1, r9
        mov r4, r2
        dec r4
        mov DMDY, r4
        mov r4, r3
        dec r4
        mov DMDX, r4
        mov DMY2, r0
        mov DMX2, r1
        mov DMPL, #PALETTE
        mov r4, back_page       ; DMVP bit 1: write VRAM page 1
        sll r4
        mov DMVP, r4
        br dma_go

; blit to both pages (for what stays put: the bar's icons). Uses r4.
blit_both:
        mov r4, back_page
        push r4
        clr r4
        mov back_page, r4
        call blit
        mov r4, #1
        mov back_page, r4
        call blit
        pop r4
        mov back_page, r4
        ret

; Start a transfer with DMC = r7 and wait for it. The CPU halts until the DMA's request,
; with every other interrupt masked meanwhile.
dma_go: di
        mov IE0, #$80
        clr IE1
        mov DMC, r7
        halt
        bclr IR0, #7
        mov IE1, #IE1_RUN
        mov IE0, #IE0_RUN
        ei
        ret

; ----------------------------------------------------------------- drawing with the CPU
; The CPU can write VRAM but not read it, so it writes whole bytes: 4 pixels of a column,
; top pixel in bits 7-6. Every instruction that writes VRAM has a local label .w0, .w1...,
; counted from .w0 in each routine (clear_screen, vline and put_column here, hud_update and
; draw_ground): the colour pack colours what each routine draws by those addresses
; (tools/colour.py, colour/colours.txt).

; Clear both VRAM pages.
clear_screen:
        movw rr0, #VRAM0
        clr r2
.c:
.w0:    mov (rr0)+, r2
        cmpw rr0, #VRAM_END
        br nz, .c
        ret

; A full-height line in pen 2 down the column at rr8 (a column's first byte), both pages.
vline:  mov r2, #LINE_BYTE
        mov r4, #COLUMN
.v:
.w0:    mov @rr8, r2
.w1:    mov PAGE1(rr8), r2
        incw rr8
        dbnz r4, .v
        ret

; Draw r0 (0-99) in decimal at rr12, without a leading zero. Moves rr12; uses r14, r15.
put_num:
        mov r15, r0
        clr r14
.t:     cmp r15, #10
        br c, .ones
        sub r15, #10
        inc r14
        br .t
.ones:  cmp r14, #0
        br z, .one
        mov r0, r14
        add r0, #'0'
        call put_char
.one:   mov r0, r15
        add r0, #'0'
        jmp put_char

; Draw rr0 (0-65535) in decimal at rr12, right-aligned in r15 characters (spaces before;
; at least its digits). Moves rr12; uses r0-r9, r14, r15.
put_u16:
        clr r14                 ; the digits, last first, into num_buf
.d:     movw rr2, #10
        div rr0, rr2            ; rr0 /= 10, r2 = the remainder
        clr r4
        mov r5, r14
        addw rr4, #num_buf
        mov @rr4, r2
        inc r14
        cmpw rr0, #0
        br nz, .d
        sub r15, r14
        br nc, .sp
        clr r15
.sp:    cmp r15, #0
        br z, .dig
        mov r0, #' '
        call put_char
        dec r15
        br .sp
.dig:   dec r14
        clr r4
        mov r5, r14
        addw rr4, #num_buf
        mov r0, @rr4
        add r0, #'0'
        call put_char
        cmp r14, #0
        br nz, .dig
        ret

; Draw the string at rr10 (ending in 0) at rr12. Moves rr10 and rr12.
put_string:
        mov r0, (rr10)+
        cmp r0, #0
        br z, .done
        call put_char
        br put_string
.done:  ret

; Draw character r0 (' ' to 'Z') at rr12, the top of an 8-pixel cell, on both pages; rr12
; moves on 6 columns. A glyph is 7 rows of 5 bits, top row first, bit 4 the left column.
; Each column of pixels is built in r8 (rows 0-3) and r9 (rows 4-7), 2 bits a pixel, in
; pen 3, or pen 1 while text_dim is 2. Uses r0-r9.
put_char:
        mov r5, text_dim
        xor r5, #3
put_char_pen:                   ; the same with the pen in r5 (store_check: no RAM yet)
        sub r0, #' '
        clr r2
        mov r3, r0
        mult rr2, #7            ; rr2 = font + 7 x index
        addw rr2, #font
        mov r4, #%10000         ; the column's bit in each row, left column first
.col:   movw rr0, rr2
        clr r8
        clr r9
        mov r6, #7
.row:   sll r9                  ; make room for one pixel: rr8 <<= 2
        rlc r8
        sll r9
        rlc r8
        mov r7, (rr0)+
        and r7, r4
        br z, .off
        or r9, r5               ; the pen
.off:   dbnz r6, .row
        sll r9                  ; row 7, blank
        rlc r8
        sll r9
        rlc r8
        call put_column
        srl r4
        br nz, .col
        clr r8                  ; a blank column between characters
        clr r9
; Write r8 (rows 0-3) and r9 (rows 4-7) at rr12 on both pages; rr12 moves a column right.
; Uses r0, r1.
put_column:
        mov r0, r8
        mov r1, r9
.w0:    mov @rr12, r0
.w1:    mov 1(rr12), r1
.w2:    mov PAGE1(rr12), r0     ; the same bytes on page 1
.w3:    mov PAGE1 + 1(rr12), r1
        addw rr12, #COLUMN
        ret

code20_end:                     ; play.s's code goes on from here, in bank $20

; The font: ' ' (32) to 'Z' (90), 7 rows a glyph, 5 bits a row, bit 4 on the left. The
; studio's Starfall font, which was drawn for it. A macro: bank $21 and bank $23 each hold
; a copy at 6000, so put_char reads one whichever of them is mapped at MMU3.
        .macro font_glyphs
        .db %00000, %00000, %00000, %00000, %00000, %00000, %00000  ; ' '
        .db %00100, %00100, %00100, %00100, %00100, %00000, %00100  ; !
        .ds 7, 0                                                    ; "
        .db %00100, %01110, %11111, %00100, %00100, %00100, %00000  ; # (ours: the bar's up arrow)
        .db %00000, %00100, %00100, %00100, %11111, %01110, %00100  ; $ (ours: the bar's down arrow)
        .ds 7 * 2, 0                                                ; % &
        .db %00100, %00100, %00000, %00000, %00000, %00000, %00000  ; '
        .db %00010, %00100, %01000, %01000, %01000, %00100, %00010  ; (
        .db %01000, %00100, %00010, %00010, %00010, %00100, %01000  ; )
        .db %00000, %00100, %10101, %01110, %10101, %00100, %00000  ; *
        .db %00000, %00100, %00100, %11111, %00100, %00100, %00000  ; +
        .db %00000, %00000, %00000, %00000, %00110, %00100, %01000  ; ,
        .db %00000, %00000, %00000, %11111, %00000, %00000, %00000  ; -
        .db %00000, %00000, %00000, %00000, %00000, %01100, %01100  ; .
        .db %00001, %00010, %00010, %00100, %01000, %01000, %10000  ; /
        .db %01110, %10001, %10011, %10101, %11001, %10001, %01110  ; 0
        .db %00100, %01100, %00100, %00100, %00100, %00100, %01110  ; 1
        .db %01110, %10001, %00001, %00010, %00100, %01000, %11111  ; 2
        .db %11111, %00010, %00100, %00010, %00001, %10001, %01110  ; 3
        .db %00010, %00110, %01010, %10010, %11111, %00010, %00010  ; 4
        .db %11111, %10000, %11110, %00001, %00001, %10001, %01110  ; 5
        .db %00110, %01000, %10000, %11110, %10001, %10001, %01110  ; 6
        .db %11111, %00001, %00010, %00100, %01000, %01000, %01000  ; 7
        .db %01110, %10001, %10001, %01110, %10001, %10001, %01110  ; 8
        .db %01110, %10001, %10001, %01111, %00001, %00010, %01100  ; 9
        .db %00000, %01100, %01100, %00000, %01100, %01100, %00000  ; :
        .ds 7, 0                                                    ; ;
        .db %00010, %00100, %01000, %10000, %01000, %00100, %00010  ; < (ours: the bar's mark)
        .ds 7, 0                                                    ; =
        .db %01000, %00100, %00010, %00001, %00010, %00100, %01000  ; > (ours: the menu's mark)
        .db %01110, %10001, %00001, %00010, %00100, %00000, %00100  ; ?
        .ds 7, 0                                                    ; @
        .db %01110, %10001, %10001, %11111, %10001, %10001, %10001  ; A
        .db %11110, %10001, %10001, %11110, %10001, %10001, %11110  ; B
        .db %01110, %10001, %10000, %10000, %10000, %10001, %01110  ; C
        .db %11100, %10010, %10001, %10001, %10001, %10010, %11100  ; D
        .db %11111, %10000, %10000, %11110, %10000, %10000, %11111  ; E
        .db %11111, %10000, %10000, %11110, %10000, %10000, %10000  ; F
        .db %01110, %10001, %10000, %10111, %10001, %10001, %01111  ; G
        .db %10001, %10001, %10001, %11111, %10001, %10001, %10001  ; H
        .db %01110, %00100, %00100, %00100, %00100, %00100, %01110  ; I
        .db %00111, %00010, %00010, %00010, %00010, %10010, %01100  ; J
        .db %10001, %10010, %10100, %11000, %10100, %10010, %10001  ; K
        .db %10000, %10000, %10000, %10000, %10000, %10000, %11111  ; L
        .db %10001, %11011, %10101, %10101, %10001, %10001, %10001  ; M
        .db %10001, %10001, %11001, %10101, %10011, %10001, %10001  ; N
        .db %01110, %10001, %10001, %10001, %10001, %10001, %01110  ; O
        .db %11110, %10001, %10001, %11110, %10000, %10000, %10000  ; P
        .db %01110, %10001, %10001, %10001, %10101, %10010, %01101  ; Q
        .db %11110, %10001, %10001, %11110, %10100, %10010, %10001  ; R
        .db %01111, %10000, %10000, %01110, %00001, %00001, %11110  ; S
        .db %11111, %00100, %00100, %00100, %00100, %00100, %00100  ; T
        .db %10001, %10001, %10001, %10001, %10001, %10001, %01110  ; U
        .db %10001, %10001, %10001, %10001, %10001, %01010, %00100  ; V
        .db %10001, %10001, %10001, %10101, %10101, %10101, %01010  ; W
        .db %10001, %10001, %01010, %00100, %01010, %10001, %10001  ; X
        .db %10001, %10001, %01010, %00100, %00100, %00100, %00100  ; Y
        .db %11111, %00001, %00010, %00100, %01000, %10000, %11111  ; Z
        .endm

; ================================================================= bank $21: data
; Mapped at MMU3, 6000-7FFF, by `start`. The CPU reads it there.
        .bank $21
        .org $6000
font:                           ; first in the bank, as in bank $23 (font23)
        font_glyphs

s_level:  .db "LEVEL", 0
s_free:   .db "FREE", 0
s_tutor:  .db "LEARN", 0
s_paused: .db "PAUSED", 0
s_quit:   .db "B QUIT", 0
s_crumbs: .db "CRUMBS", 0
s_ants:   .db "ANTS", 0
; Each item's and tool's name (IT_*) for the HUD: two lines of 7 characters, each ending in 0.
item_names:
        .dw n_gold, n_shooter, n_frost, n_twin, n_steel, n_bomb, n_glass, n_spring
        .dw n_ramp_l, n_ramp_r, n_boost, n_ring, n_glove, n_eater
item_names_end:
        .if item_names_end - item_names != 2 * N_BAR_ITEMS
        .error "item_names: a name for each IT_*"
        .endif
s_no_name: .db "       ", 0, "       ", 0
n_gold:    .db "GOLD   ", 0, "       ", 0
n_shooter: .db "SHOOTER", 0, "       ", 0
n_frost:   .db "FROST  ", 0, "       ", 0
n_twin:    .db "TWIN   ", 0, "       ", 0
n_steel:   .db "STEEL  ", 0, "       ", 0
n_bomb:    .db "BOMB   ", 0, "       ", 0
n_glass:   .db "GLASS  ", 0, "       ", 0
n_spring:  .db "SPRING ", 0, "       ", 0
n_ramp_l:  .db "LEFT   ", 0, "RAMP   ", 0
n_ramp_r:  .db "RIGHT  ", 0, "RAMP   ", 0
n_boost:   .db "BOOST  ", 0, "       ", 0
n_ring:    .db "RING   ", 0, "       ", 0
n_glove:   .db "GLOVE  ", 0, "       ", 0
n_eater:   .db "ANT    ", 0, "EATER  ", 0

; The bar's icons in the sheet, by item, then the tools: x, y (each I_GOLD_W x I_GOLD_H).
spr_icon:
        .db I_GOLD_X, I_GOLD_Y, I_SHOOTER_X, I_SHOOTER_Y, I_FROST_X, I_FROST_Y
        .db I_TWIN_X, I_TWIN_Y, I_STEEL_X, I_STEEL_Y, I_BOMB_X, I_BOMB_Y
        .db I_GLASS_X, I_GLASS_Y, I_SPRING_X, I_SPRING_Y, I_RAMP_L_X, I_RAMP_L_Y
        .db I_RAMP_R_X, I_RAMP_R_Y, I_BOOST_X, I_BOOST_Y, I_RING_X, I_RING_Y
        .db I_GLOVE_X, I_GLOVE_Y, I_EATER_X, I_EATER_Y

; Each lane's centre on screen: the middle of its touch column, whose pixels are those with
; x x 13 / 200 = the column (docs/plan.md, Lanes on the touch grid).
lane_cx:
        .db 54, 69, 84, 100, 115
; The first screen x of lanes 1-4: a crumb's x is in the last lane whose edge it reaches.
lane_edge:
        .db 62, 77, 93, 108
spr_crumb:
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H
spr_shard:
        .db GLASS_SHARD_X, GLASS_SHARD_Y, GLASS_SHARD_W, GLASS_SHARD_H

; Sprites in the sheet: x, y, w, h. Marbles by item (0-6); ants by type, frame 0 (frame 1
; is w further along). By AT_*; the mite, digger and Queen (milestone 8) use the basic
; ant's for now.
spr_marble:
        .db M_GOLD_X, M_GOLD_Y, M_GOLD_W, M_GOLD_H
        .db M_SHOOTER_X, M_SHOOTER_Y, M_SHOOTER_W, M_SHOOTER_H
        .db M_FROST_X, M_FROST_Y, M_FROST_W, M_FROST_H
        .db M_TWIN_X, M_TWIN_Y, M_TWIN_W, M_TWIN_H
        .db M_STEEL_X, M_STEEL_Y, M_STEEL_W, M_STEEL_H
        .db M_BOMB_X, M_BOMB_Y, M_BOMB_W, M_BOMB_H
        .db M_GLASS_X, M_GLASS_Y, M_GLASS_W, M_GLASS_H
spr_dig:                        ; a digging digger (draw_ants)
        .db DIG_X, DIG_Y, DIG_W, DIG_H
spr_ant:
        .db A_BASIC_X, A_BASIC_Y, A_BASIC_W, A_BASIC_H
        .db A_FAST_X, A_FAST_Y, A_FAST_W, A_FAST_H
        .db A_TANK_X, A_TANK_Y, A_TANK_W, A_TANK_H
        .db A_JUMPER_X, A_JUMPER_Y, A_JUMPER_W, A_JUMPER_H
        .db A_ARMORED_X, A_ARMORED_Y, A_ARMORED_W, A_ARMORED_H
        .db A_SPITTER_X, A_SPITTER_Y, A_SPITTER_W, A_SPITTER_H
        .db A_RED_X, A_RED_Y, A_RED_W, A_RED_H
        .db A_SWARM_X, A_SWARM_Y, A_SWARM_W, A_SWARM_H
        .db A_MITE_X, A_MITE_Y, A_MITE_W, A_MITE_H
        .db A_DIGGER_X, A_DIGGER_Y, A_DIGGER_W, A_DIGGER_H
        .db A_BOSS_X, A_BOSS_Y, A_BOSS_W, A_BOSS_H
        .db A_QUEEN_X, A_QUEEN_Y, A_QUEEN_W, A_QUEEN_H


; The entry file includes play.s next: its code goes in bank $20 after game.s's
; (code20_end), then it comes back here (data21_end) for tables.s (a test script has bank $22).
data21_end:
        .if TEST_SCRIPT == 0
test_script = 0                 ; no script (a test cart defines one after tables.s)
        .endif

; ================================================================= bank $23: screens
; Code run outside the tick (all but title_anim), called from bank $20 by `farcall`, which maps this bank at
; MMU3 in place of bank $21 for the call. So it reads its own strings and its own copy of
; the font (at the same address, for put_char), and never bank $21's data. tables.s puts
; the intro's data after this code (code23_end).
        .bank $23
        .org $6000
font23:
        font_glyphs
        .if font23 != font
        .error "bank $23's font must be at bank $21's font's address"
        .endif

INTRO_HEAD_Y = 4                ; the heading, "LEVEL n: NAME", centred
INTRO_TIP_Y = 16                ; the tip's two lines, centred
INTRO_NEW_Y = 36                ; "NEW THIS LEVEL", if it brings anything
INTRO_ROW_Y = 48                ; the first row: an icon, its name (and cost), a line
INTRO_ROW_H = 24
INTRO_TEXT_X = 28
INTRO_KEYS_Y = 148

; The intro before a level (milestone 7.6), as the original's: the level's number and
; name, its tip, and a row for each thing it brings (its items, the glove, the Ant Eater,
; its ants: INTRO_LEVELS, from tools/rules_gen.py), then the buttons. Uses r0-r15, and
; hud_row and hud_item (hud_update's, free outside play: draw_board sets them up again).
draw_intro:
        call clear_screen
        text (SCREEN_W - 15 * CHAR_W) / 2, INTRO_KEYS_Y, s_intro_keys
        mov r0, level           ; rr6 -> the level's record
        dec r0
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #INTRO_LEVELS
        movw rr6, @rr2
        pushw rr6
        movw rr0, @rr6          ; the heading
        movw rr10, rr0
        mov r0, 6(rr6)
        mov r1, #INTRO_HEAD_Y
        call put_at
        popw rr6
        pushw rr6
        movw rr0, 2(rr6)        ; the tip
        movw rr10, rr0
        mov r0, 7(rr6)
        mov r1, #INTRO_TIP_Y
        call put_at
        popw rr6
        pushw rr6
        movw rr0, 4(rr6)
        movw rr10, rr0
        mov r0, 8(rr6)
        mov r1, #INTRO_TIP_Y + 8
        call put_at
        popw rr6
        mov r0, #INTRO_ROW_Y    ; the rows: hud_item is their y (left at the next row's:
        mov hud_item, r0        ; scenario intro-rows), hud_row counts them down
        mov r0, 9(rr6)
        mov hud_row, r0
        cmp r0, #0
        jmp z, .done
        pushw rr6
        text (SCREEN_W - 14 * CHAR_W) / 2, INTRO_NEW_Y, s_intro_new
        popw rr6
        addw rr6, #10
.row:   pushw rr6
        mov r0, @rr6            ; the icon, see-through: sheet x, y, w, h
        mov r8, r0
        mov r0, 1(rr6)
        mov r9, r0
        mov r2, 2(rr6)
        mov r3, 3(rr6)
        mov r1, 5(rr6)          ; at the row's y + its offset, and its x
        mov r0, hud_item
        add r1, r0
        mov r0, 4(rr6)
        mov r7, #DMC_TRANSPARENT
        call blit_both
        popw rr6
        pushw rr6
        movw rr0, 8(rr6)        ; its name
        movw rr10, rr0
        mov r0, #INTRO_TEXT_X
        mov r1, hud_item
        call put_at
        popw rr6
        pushw rr6
        movw rr0, 6(rr6)        ; its cost, if it has one, after the name
        cmpw rr0, #0
        br z, .line
        pushw rr0
        mov r0, #' '
        call put_char
        popw rr0
        mov r15, #1
        call put_u16
.line:  popw rr6
        pushw rr6
        movw rr0, 10(rr6)       ; the line under it
        movw rr10, rr0
        mov r0, #INTRO_TEXT_X
        mov r1, hud_item
        add r1, #8
        call put_at
        popw rr6
        addw rr6, #12
        mov r0, hud_item
        add r0, #INTRO_ROW_H
        mov hud_item, r0
        mov r0, hud_row
        dec r0
        mov hud_row, r0
        jmp nz, .row
.done:  mov r0, #SCR_INTRO
        mov screen, r0
        ret

; Draw the string at rr10 at screen x r0, y r1 (a multiple of 4). Moves rr10 and rr12;
; uses r0-r9.
put_at: clr r4
        mov r5, r0
        mult rr4, #COLUMN
        srl r1
        srl r1
        add r5, r1
        adc r4, #0
        addw rr4, #VRAM0
        movw rr12, rr4
        jmp put_string

; Draw game_state's screen: the title, the level menu, the won or the lost screen, or a
; tutorial card.
draw_state:
        mov r0, game_state
        cmp r0, #ST_MENU
        jmp z, draw_menu
        cmp r0, #ST_WON
        jmp z, draw_won
        cmp r0, #ST_LOST
        jmp z, draw_lost
        cmp r0, #ST_CARD
        jmp z, draw_card
        jmp draw_title

; The title: the logo (ANTS, VS on a marble, MARBLES), an ant and a marble facing off over
; two crumbs on a dotted ground line, and the menu. The ant and the marble move (title_anim).
draw_title:
        call clear_screen
        call draw_ground
        movw rr10, #title_pics
        mov r6, #TITLE_PICS
        call draw_pics
        text TITLE_X, TITLE_Y, s_campaign
        text TITLE_X, TITLE_Y + 16, s_free_play
        text TITLE_X, TITLE_Y + 32, s_how
        text TITLE_X, TITLE_Y + 48, s_bios
        clr r0                  ; the animation from its first frame, '>' at the campaign
        mov title_t, r0
        mov title_pick, r0
        mov r0, #'>'
        call title_mark
        mov r0, #SCR_TITLE
        mov screen, r0
        ret

; The title's ground line at TITLE_GROUND, pen 2, and every third pixel row below it, on
; both pages (whole bytes, so before anything else is drawn). Uses r1, r2, r8, r9.
draw_ground:
        movw rr8, #VRAM0 + TITLE_GROUND / 4
        clr r1                                  ; in its row, every third px below
.g:     mov r2, #%00001000
        cmp r1, #0
        br nz, .one
        mov r2, #%00001010
.one:
.w0:    mov @rr8, r2
.w1:    mov PAGE1(rr8), r2
        inc r1
        cmp r1, #3
        br nz, .next
        clr r1
.next:  addw rr8, #COLUMN
        cmpw rr8, #VRAM0 + SCREEN_W * COLUMN
        br c, .g
        ret

; The r6 pictures in the table at rr10 (sheet x, y, w, h, then screen x, y each),
; see-through, on both pages. Uses r0-r4, r6-r11.
draw_pics:                      ; blit_both keeps r5, r6, r10-r15
.p:     mov r0, (rr10)+         ; sheet x, y, w, h, then screen x, y (loads take r0-r7)
        mov r8, r0
        mov r0, (rr10)+
        mov r9, r0
        mov r2, (rr10)+
        mov r3, (rr10)+
        mov r0, (rr10)+
        mov r1, (rr10)+
        mov r7, #DMC_TRANSPARENT
        call blit_both
        dbnz r6, .p
        ret

; The title's animation, one call a tick (title_tick): every TITLE_STEP ticks the next of
; TITLE_FRAMES frames of the ant (walking in place) and the marble (rolling). Opaque copies
; on both pages, all but each picture's bottom row, which stays on the ground line as
; draw_title left it. The won screen has the marble alone (at END_MARBLE_X), the lost one
; the ant alone (at END_ANT_X) with a crumb drawn back in its jaws. Uses r0-r4, r7-r9.
TITLE_STEP = 8                  ; a power of 2
TITLE_FRAMES = 4                ; a power of 2
        .if (T_ANT_FRAMES != TITLE_FRAMES) | (T_ANT_COLS != TITLE_FRAMES) | (T_MARBLE_FRAMES != TITLE_FRAMES) | (T_MARBLE_COLS != TITLE_FRAMES)
        .error "title_anim: each picture's frames, TITLE_FRAMES of them in one row"
        .endif
title_anim:
        mov r0, title_t
        inc r0
        mov title_t, r0
        mov r1, r0
        and r1, #TITLE_STEP - 1
        br nz, .done
        srl r0                  ; / TITLE_STEP
        srl r0
        srl r0
        and r0, #TITLE_FRAMES - 1
        mov r8, #T_ANT_X        ; r8, r9: the frame's place in the sheet
        mov r1, #T_MARBLE_X
.f:     cmp r0, #0
        br z, .draw
        add r8, #T_ANT_W
        add r1, #T_MARBLE_W
        dec r0
        br .f
.draw:  mov r0, game_state
        cmp r0, #ST_WON
        br z, .won              ; won: the marble alone
        push r1
        mov r9, #T_ANT_Y
        mov r2, #T_ANT_W
        mov r3, #T_ANT_H - 1
        mov r1, #TITLE_GROUND - T_ANT_H + 1
        mov r7, #DMC_OPAQUE
        cmp r0, #ST_LOST
        br z, .lost
        mov r0, #TITLE_ANT_X
        call blit_both
        pop r0
        mov r8, r0
        mov r0, #TITLE_MARBLE_X
        br .marble
.lost:  mov r0, #END_ANT_X      ; lost: the ant alone, a crumb in its jaws
        call blit_both
        pop r0
        mov r8, #CRUMB_X
        mov r9, #CRUMB_Y
        mov r2, #CRUMB_W
        mov r3, #CRUMB_H
        mov r0, #END_CRUMB_X
        mov r1, #END_CRUMB_Y
        mov r7, #DMC_TRANSPARENT
        jmp blit_both
.won:   mov r8, r1
        mov r0, #END_MARBLE_X
.marble:
        mov r9, #T_MARBLE_Y
        mov r2, #T_MARBLE_W
        mov r3, #T_MARBLE_H - 1
        mov r1, #TITLE_GROUND - T_MARBLE_H + 1
        mov r7, #DMC_OPAQUE
        jmp blit_both
.done:  ret

; The level menu: "CHOOSE A LEVEL" on the left, "LEVEL 1" to "LEVEL 10" a touch row
; each (light past reached: locked), '>' at menu_pick, and the buttons' help on the right.
draw_menu:
        call clear_screen
        text 4, 4, s_choose
        text 4, 20, s_a_level
        text MENU_HELP_X, 68, s_a_play
        text MENU_HELP_X, 84, s_b_back
        clr r0
        mov hud_row, r0
.l:     mov r0, hud_row         ; row r0: "LEVEL r0 + 1"
        clr r1
        mov r2, reached
        cmp r0, r2
        br c, .open
        mov r1, #2              ; locked: light
.open:  mov text_dim, r1
        clr r12
        mov r13, r0
        sll r13
        sll r13
        addw rr12, #VRAM0 + MENU_X * COLUMN + 4 / 4
        movw rr10, #s_level23
        call put_string
        mov r0, #' '
        call put_char
        mov r0, hud_row
        inc r0
        mov hud_row, r0
        call put_num
        mov r0, hud_row
        cmp r0, #CAMPAIGN_LEVELS
        br c, .l
        clr r0
        mov text_dim, r0
        mov r0, #'>'
        call menu_mark
        mov r0, #SCR_MENU
        mov screen, r0
        ret

; The won screen, as the title's scene: YOU WIN! in big letters, the original's heading for
; the win (LEVEL n COMPLETE!, CAMPAIGN COMPLETE! after the last level, YOU DEFENDED THE MAZE!
; after free play), the marble rolling away from a flattened ant over scattered crumbs.
draw_won:
        call clear_screen
        call draw_ground
        movw rr10, #won_pics
        mov r6, #WON_PICS
        call draw_pics
        mov r0, level
        cmp r0, #CAMPAIGN_LEVELS
        br c, .level
        br nz, .free
        text (SCREEN_W - 18 * CHAR_W) / 2, END_HEAD_Y, s_campaign_done
        br .keys
.free:  text (SCREEN_W - 22 * CHAR_W) / 2, END_HEAD_Y, s_defended
        br .keys
.level: text (SCREEN_W - 17 * CHAR_W) / 2, END_HEAD_Y, s_level_head
        .if CAMPAIGN_LEVELS > 10
        .error "draw_won: LEVEL n COMPLETE! draws n as one digit"
        .endif
        mov r0, level           ; 1-9: one digit
        add r0, #'0'
        call put_char
        movw rr10, #s_complete
        call put_string
.keys:  mov r0, #SCR_WON
        mov r1, #SFX_WIN
        br end_keys

; The lost screen, as the title's scene: GAME OVER in big letters, THE ANTS BROKE THROUGH!,
; a cracked marble left behind and the ant walking off with a crumb.
draw_lost:
        call clear_screen
        call draw_ground
        movw rr10, #lost_pics
        mov r6, #LOST_PICS
        call draw_pics
        text (SCREEN_W - 23 * CHAR_W) / 2, END_HEAD_Y, s_broke
        mov r0, #SCR_LOST
        mov r1, #SFX_LOSE

; Both end screens: screen = r0, PRESS A, the marble or the ant drawn at once, its
; animation from its first frame, then the sound r1 (last: the drawing takes several ticks,
; which would lengthen its first note).
end_keys:
        mov screen, r0
        push r1
        text (SCREEN_W - 7 * CHAR_W) / 2, END_KEYS_Y, s_again
        mov r0, #$FF            ; title_anim's next tick is 0: a frame is drawn
        mov title_t, r0
        call title_anim
        pop r0
        jmp play_sfx

; ----------------------------------------------------------------- saving progress
; Read at boot (the writing, save_level, is in bank $20: the BIOS's call may move MMU3).

; reached = the saved level and tut_seen its SAVE_TUTOR, if our record holds a valid one;
; else they stay as they are. Finds
; the record itself: service 4C would make one, which could push out another game's.
; Uses r0-r3, r7.
load_save:
        movw rr2, #RECORDS
        mov r7, #RECORD_COUNT
.rec:   movw rr0, @rr2
        cmpw rr0, #PROGRAM_ID
        br z, .found
        addw rr2, #RECORD_SIZE
        dbnz r7, .rec
        ret
.found: addw rr2, #RECORD_DATA
        mov r0, @rr2
        cmp r0, #SAVE_MAGIC     ; 0.2.0's record: our three bytes first, no name
        br z, .ours
        addw rr2, #SAVE_AT      ; now: after the name and score the High Score list shows
        mov r0, @rr2
        cmp r0, #SAVE_MAGIC
        br nz, .bad
.ours:  mov r1, 1(rr2)
        mov r0, r1
        xor r0, #SAVE_KEY
        mov r3, 2(rr2)
        cmp r0, r3
        br nz, .bad
        mov r0, r1
        and r1, #$7F            ; the level, without SAVE_TUTOR
        cmp r1, #0
        br z, .bad
        cmp r1, #CAMPAIGN_LEVELS + 1
        br nc, .bad
        mov reached, r1
        bbc r0, #7, .bad        ; SAVE_TUTOR
        mov r0, #1
        mov tut_seen, r0
.bad:   ret

        .if TEST_SAVE & $40
; TEST_SAVE $40: the BIOS's store signed, with one entry (F0, its length 1, 'X', a byte,
; then FF), as the phone book might leave it.
test_store:
        movw rr0, #STORE_SIG
        mov r2, #$AA
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov (rr0)+, r2
        mov @rr0, r2
        movw rr0, #STORE
        mov r2, #$F0
        mov (rr0)+, r2
        mov r2, #1
        mov (rr0)+, r2
        mov r2, #'X'
        mov (rr0)+, r2
        clr r2
        mov (rr0)+, r2
        mov r2, #$FF
        mov @rr0, r2
        ret
        .endif

        .if TEST_SAVE & $BF
; TEST_SAVE: our record in the table's first slot, as a game played before would leave it
; (in 0.2.0's layout with $20).
TS_LEVEL = TEST_SAVE & $0F
TS_BYTE = TS_LEVEL | ((TEST_SAVE & $10) << 3)  ; and SAVE_TUTOR with $10
TS_CHECK = TS_BYTE ^ SAVE_KEY ^ ((TEST_SAVE >> 7) & 1)
test_save:
        movw rr2, #RECORDS
        movw rr0, #test_record
        mov r4, #test_record_end - test_record
.c:     mov r5, (rr0)+
        mov (rr2)+, r5
        dbnz r4, .c
        ret
test_record:
        .db hi(PROGRAM_ID), lo(PROGRAM_ID), 0
        .if (TEST_SAVE & $20) == 0
        .db "ANT MARBLES", 1
        .if TS_LEVEL < 10
        .db ' ', '0' + TS_LEVEL
        .else
        .db '1', '0' + TS_LEVEL - 10
        .endif
        .db 0
        .endif
        .db SAVE_MAGIC, TS_BYTE, TS_CHECK
test_record_end:
        .endif

; The title's pictures (draw_title): sheet x, y, w, h, screen x, y.
title_pics:
        .db T_ANTS_X, T_ANTS_Y, T_ANTS_W, T_ANTS_H, 46, 6
        .db T_VS_X, T_VS_Y, T_VS_W, T_VS_H, 125, 4
        .db T_MARBLES_X, T_MARBLES_Y, T_MARBLES_W, T_MARBLES_H, 36, 36
        .db T_ANT_X, T_ANT_Y, T_ANT_W, T_ANT_H, TITLE_ANT_X, TITLE_GROUND - T_ANT_H + 1
        .db T_MARBLE_X, T_MARBLE_Y, T_MARBLE_W, T_MARBLE_H, TITLE_MARBLE_X, TITLE_GROUND - T_MARBLE_H + 1
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 93, TITLE_GROUND - CRUMB_H
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 105, TITLE_GROUND - CRUMB_H
TITLE_PICS = ($ - title_pics) / 6
s_campaign:  .db "CAMPAIGN", 0
s_free_play: .db "FREE PLAY", 0
s_how:       .db "HOW TO PLAY", 0
s_bios:      .db "QUIT", 0
s_card_keys: .db "A NEXT   B SKIP", 0
; The end screens' pictures (draw_won, draw_lost), as title_pics; the marble and the ant
; are title_anim's.
won_pics:
        .db E_WIN_X, E_WIN_Y, E_WIN_W, E_WIN_H, (SCREEN_W - E_WIN_W) / 2, 10
        .db E_FLAT_X, E_FLAT_Y, E_FLAT_W, E_FLAT_H, 122, TITLE_GROUND - E_FLAT_H + 1
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 106, TITLE_GROUND - CRUMB_H
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 174, TITLE_GROUND - CRUMB_H
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 182, TITLE_GROUND - CRUMB_H
WON_PICS = ($ - won_pics) / 6
lost_pics:
        .db E_OVER_X, E_OVER_Y, E_OVER_W, E_OVER_H, (SCREEN_W - E_OVER_W) / 2, 10
        .db E_CRACK_X, E_CRACK_Y, E_CRACK_W, E_CRACK_H, 20, TITLE_GROUND - E_CRACK_H + 1
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 150, TITLE_GROUND - CRUMB_H
        .db CRUMB_X, CRUMB_Y, CRUMB_W, CRUMB_H, 162, TITLE_GROUND - CRUMB_H
LOST_PICS = ($ - lost_pics) / 6
s_level_head:    .db "LEVEL ", 0                ; then the level's digit and s_complete
s_complete:      .db " COMPLETE!", 0
s_campaign_done: .db "CAMPAIGN COMPLETE!", 0
s_defended:      .db "YOU DEFENDED THE MAZE!", 0
s_broke:         .db "THE ANTS BROKE THROUGH!", 0
s_again:  .db "PRESS A", 0
s_choose: .db "CHOOSE", 0
s_a_level: .db "A LEVEL", 0
s_a_play: .db "A PLAY", 0
s_b_back: .db "B BACK", 0
s_level23: .db "LEVEL", 0
s_intro_keys: .db "A START  B BACK", 0
s_intro_new:  .db "NEW THIS LEVEL", 0
CARD_HEAD_Y = 16
CARD_TEXT_Y = 40                ; the first line; CARD_LINE_H apart
CARD_LINE_H = 12

; The tutorial's card for tut_step (ST_CARD, milestone 8.5): HOW TO PLAY, the step's lines
; from CARD_TEXT, centred, and the keys. Uses r0-r15.
draw_card:
        call clear_screen
        text (SCREEN_W - 11 * CHAR_W) / 2, CARD_HEAD_Y, s_how
        text (SCREEN_W - 15 * CHAR_W) / 2, INTRO_KEYS_Y, s_card_keys
        mov r0, tut_step
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #CARD_TEXT
        movw rr10, @rr2
        mov r1, #CARD_TEXT_Y
.line:  mov r0, @rr10           ; x, or $FF: the card's end
        cmp r0, #$FF
        br z, .done
        incw rr10
        push r1
        call put_at             ; rr10 moves past the line's 0
        pop r1
        add r1, #CARD_LINE_H
        br .line
.done:  ret

; Each tutorial card's lines (draw_card): x, the text, 0; $FF ends a card. Centred.
CARD_TEXT:
        .dw card_0, card_1, card_2, card_3, card_4, card_5
card_0:
        .db (SCREEN_W - 26 * CHAR_W) / 2, "ANTS DIG UP FROM THE HILLS", 0
        .db (SCREEN_W - 20 * CHAR_W) / 2, "AND CLIMB THE LANES.", 0
        .db (SCREEN_W - 23 * CHAR_W) / 2, "IF ONE REACHES THE TOP,", 0
        .db (SCREEN_W - 9 * CHAR_W) / 2, "YOU LOSE.", 0
        .db $FF
card_1:
        .db (SCREEN_W - 23 * CHAR_W) / 2, "CRUMBS PAY FOR MARBLES.", 0
        .db (SCREEN_W - 29 * CHAR_W) / 2, "YOU COLLECT MORE AS YOU PLAY.", 0
        .db $FF
card_2:
        .db (SCREEN_W - 27 * CHAR_W) / 2, "AN ANT IS COMING UP LANE 3.", 0
        .db (SCREEN_W - 27 * CHAR_W) / 2, "DROP THE SHOOTER IN LANE 3,", 0
        .db (SCREEN_W - 28 * CHAR_W) / 2, "ABOVE THE ANT: TAP THERE, OR", 0
        .db (SCREEN_W - 28 * CHAR_W) / 2, "PRESS A THERE. THE HIGHER IT", 0
        .db (SCREEN_W - 27 * CHAR_W) / 2, "DROPS, THE HARDER IT LANDS.", 0
        .db $FF
card_3:
        .db (SCREEN_W - 28 * CHAR_W) / 2, "YOUR SHOOTER ALSO FIRES DOWN", 0
        .db (SCREEN_W - 30 * CHAR_W) / 2, "ITS LANE AT ANYTHING BELOW IT.", 0
        .db (SCREEN_W - 24 * CHAR_W) / 2, "WATCH IT FINISH THE ANT.", 0
        .db $FF
card_4:
        .db (SCREEN_W - 30 * CHAR_W) / 2, "CRUMBS ALSO FALL FROM THE SKY.", 0
        .db (SCREEN_W - 27 * CHAR_W) / 2, "TAP THIS ONE TO COLLECT IT,", 0
        .db (SCREEN_W - 27 * CHAR_W) / 2, "OR MOVE THE CURSOR OVER IT.", 0
        .db $FF
card_5:
        .db (SCREEN_W - 28 * CHAR_W) / 2, "PAUSE PAUSES THE GAME, AND B", 0
        .db (SCREEN_W - 24 * CHAR_W) / 2, "PUTS BACK A HELD MARBLE.", 0
        .db (SCREEN_W - 26 * CHAR_W) / 2, "YOU ARE READY FOR LEVEL 1.", 0
        .db $FF
;
; Before boot clears our RAM: is the BIOS's store (STORE) empty? The console's BIOS leaves it
; F0 00 00 FF, signed at STORE_SIG, unless something was saved there; the open BIOS keeps no
; store (no signature). Empty or unsigned, it returns at once. Otherwise our RAM holds that
; data, so a screen says playing erases it: A returns carry clear (boot then empties the
; store), B carry set (start returns to the BIOS's shell, its menu: the emulator's
; docs/bios-map.md, Cartridge launch). Uses registers and the stack only: our RAM is the
; store's until A.
; Interrupts are off. (The BIOS's warm-boot check: kernel 4BE7, the chain's walk 5685.)
WARN_X = 4
WARN_Y = 28
WARN_LINE = 12
store_check:
        movw rr0, #STORE_SIG
        mov r3, #4
.sig:   mov r2, (rr0)+
        cmp r2, #$AA
        br nz, .ok              ; not signed: no store to keep
        dbnz r3, .sig
        movw rr0, #STORE
        mov r2, (rr0)+
        cmp r2, #$F0
        br nz, .ask
        mov r2, (rr0)+
        or r2, (rr0)+           ; F0 00 00: the empty entry
        br nz, .ask
        mov r2, @rr0
        cmp r2, #$FF            ; and the chain ends
        br nz, .ask
.ok:    clrc
        ret
.ask:   bclr LCDC, #6           ; show page 0
        call clear_screen
        movw rr10, #s_store
        movw rr12, #VRAM0 + WARN_X * COLUMN + WARN_Y / 4
.line:  mov r0, (rr10)+         ; the lines, each ending in 0; $FF after the last
        cmp r0, #$FF
        br z, .keys
        pushw rr12
.ch:    cmp r0, #0
        br z, .eol
        mov r5, #3
        call put_char_pen
        mov r0, (rr10)+
        br .ch
.eol:   popw rr12
        addw rr12, #WARN_LINE / 4
        br .line
.keys:  call .pad               ; wait for A and B to be let go (A may have launched us)
        br nz, .keys
.wait:  call .pad
        br z, .wait
        bbs r0, #7, .ok         ; A: play
        setc                    ; B: carry, and start returns to the BIOS's shell
        ret
; A (bit 7) and B (bit 0) in r0, 1 while held; Z when neither.
.pad:   mov P1, #$FF
        mov P2, #$7F
        mov r0, P0
        com r0
        and r0, #$80
        mov r1, P1
        com r1
        and r1, #1
        or r0, r1
        ret
s_store:
        .db "THIS GAME.COM HAS PHONE BOOK OR", 0
        .db "OTHER DATA IN ITS MEMORY.", 0
        .db "ANTS VS MARBLES NEEDS THAT", 0
        .db "MEMORY, AND PLAYING ERASES IT.", 0
        .db 0
        .db 0
        .db "A  ERASE IT AND PLAY", 0
        .db "B  BACK TO THE MENU", 0
        .db $FF
code23_end:                     ; tables.s's intro data goes on from here
