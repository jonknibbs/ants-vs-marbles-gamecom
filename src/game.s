; ANTS VS MARBLES for the Game.com: the game itself.
;
; Not assembled on its own. An entry file (src/main.s, the release cart, or a test cart in
; tests/carts/) sets the TEST_* constants, then includes rules.s, this file and tables.s, in
; that order (`.include` paths are relative to the entry file). tables.s lands in this
; file's last window, bank $21. Every TEST_* must be set, in each of them:
;
;   TEST_STATE   the state the game boots into: ST_TITLE in the release cart; ST_PLAY starts
;                level TEST_LEVEL straight away; ST_WON and ST_LOST show those screens
;   TEST_LEVEL   the level ST_PLAY starts (1-10); 1 in the release cart
;
; The boilerplate (header, launch messages, Timer1 tick, page flip, DMA, text, input) follows
; the studio's Starfall example (docs/assembly.md in the studio repo).
;
; Register use: every routine may change r0-r9 unless its comment says otherwise; r10-r15
; are kept, except that text drawing (put_string, the text macro and the draw_* screens)
; moves rr10 and rr12, and put_num (so draw_board) uses r14 and r15.

; ================================================================= the cart header
        .title "ANTMARBLE"      ; the name on the BIOS menu (9 characters at most)
        .program_id $4156       ; our save record's id ('AV')
        .chip 256K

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
BOARD_X = 40                    ; the chute's first column
BOARD_W = LANES * LANE_W        ; 120
BAR_X = BOARD_X + BOARD_W       ; the item bar's first column (160)
PAUSED_X = BOARD_X + (BOARD_W - 6 * CHAR_W) / 2   ; "PAUSED", centred in the chute
PAUSED_Y = 76

; --- game states (status block: game_state)
ST_TITLE = 0
ST_PLAY = 1
ST_PAUSED = 2
ST_WON = 3
ST_LOST = 4

; --- screens (status block: screen): the last one drawn in full
SCR_NONE = 0
SCR_TITLE = 1
SCR_BOARD = 2
SCR_WON = 3
SCR_LOST = 4

; --- error codes (status block: error); 0 = none
ERR_NONE = 0

; --- build flags (status block: build_flags): one bit for each TEST_* that differs from
; the release cart. The release cart must have 0, and a scenario checks that.
BUILD_FLAGS = (TEST_STATE != ST_TITLE) | ((TEST_LEVEL != 1) << 1)
        .if (TEST_STATE == ST_PAUSED) | (TEST_STATE > ST_LOST)
        .error "TEST_STATE: ST_TITLE, ST_PLAY, ST_WON or ST_LOST"
        .endif
        .if (TEST_LEVEL < 1) | (TEST_LEVEL > 10)
        .error "TEST_LEVEL: 1-10"
        .endif

; --- timing: Timer1 ticks 60 times a second
TICK_SELECT = $81               ; TM1C: Timer1 on, prescaler selection 1
TICK_LIMIT = 81                 ; TM1D: 60.3 Hz in the emulator's clock model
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

; --- the BIOS
IRQ_TAIL = $2142                ; how a Timer1 handler returns (restores MMU2, iret)
TIMER1_VECTOR = $0102           ; the RAM vector the BIOS's Timer1 stub calls through
TIMER1_BANK = $A6               ; and the memory bank it maps at MMU2 first

; ================================================================= RAM
; Extended RAM, E000-F7FF, is the game's; F800- belongs to the BIOS. Labels here only name
; addresses. docs/ram.md is the map.
        .org $E000
ram_start:
; --- the status block: what tests read, at fixed addresses. Never move or reorder a
; field once a scenario uses it; add new ones in the spare bytes at the end.
STATUS = $E000
STATUS_SIZE = 32
game_state:  .ds 1              ; E000 ST_*
screen:      .ds 1              ; E001 SCR_*: the last screen drawn in full
level:       .ds 1              ; E002 campaign level 1-10
crumbs:      .ds 2              ; E003 binary, big-endian
ants_alive:  .ds 1              ; E005 ants on the board
ants_left:   .ds 1              ; E006 ants still to come this level
ants_killed: .ds 1              ; E007
last_damage: .ds 2              ; E008 the last impact's damage, in the original's HP
error:       .ds 1              ; E00A ERR_*
build_flags: .ds 1              ; E00B BUILD_FLAGS: 0 in the release cart
play_ticks:  .ds 2              ; E00C ticks run in play this level; stops while paused
frames:      .ds 2              ; E00E pages shown (one per frame drawn), wrapping
dropped:     .ds 2              ; E010 ticks run with no frame drawn after them, at most FFFF
pad:         .ds 1              ; E012 buttons held: U D L R Menu Pause Sound A (bits 0-7)
pad2:        .ds 1              ; E013 B C Power D (bits 0-3), touch (bit 7)
touch_col:   .ds 1              ; E014 the last cell of the touch grid touched (0-12)
touch_row:   .ds 1              ; E015 (0-9)
        .if $ > STATUS + STATUS_SIZE
        .error "the status block is full"
        .endif
        .org STATUS + STATUS_SIZE
; --- working variables, anywhere
ticks:       .ds 1              ; counted by the Timer1 handler
done_ticks:  .ds 1              ; ticks the main loop has run the logic for
due:         .ds 1              ; ticks left to run this frame
back_page:   .ds 1              ; the VRAM page being drawn (0 or 1); the other is shown
pad_new:     .ds 1              ; pressed since the last tick
pad2_new:    .ds 1
ram_end:

; ================================================================= bank $20: code
; The BIOS maps the header's bank at MMU2, 4000-5FFF, and calls 4020 with a message in r2.
; The code stays here; the Timer1 handler must (the BIOS's stub maps only MMU2).
        .bank $20
        .org $4020
entry:  cmp r2, #0              ; 0: run. 3 (init) comes at power-on and again at launch:
        br z, start             ; return from it, and from anything else, or the BIOS hangs
        ret

start:  di
        mov MMU3, #bank(font)   ; our data bank at 6000-7FFF, for as long as we run
        movw rr0, #tick_irq     ; take over Timer1: the vector, then the handler's bank
        movw TIMER1_VECTOR, rr0
        mov TIMER1_BANK, #bank(tick_irq)
        mov TM1D, #TICK_LIMIT   ; the limit first: writing TM1C restarts the count
        mov TM1C, #TICK_SELECT
        mov IE0, #IE0_RUN
        mov IE1, #IE1_RUN
        clr SGC                 ; the BIOS leaves sound as it was
        movw rr0, #ram_start    ; clear our RAM
        clr r2
.clr:   mov (rr0)+, r2
        cmpw rr0, #ram_end
        br nz, .clr
        mov r0, #BUILD_FLAGS
        mov build_flags, r0
        bclr LCDC, #6           ; show page 0 and draw on page 1 first
        mov r0, #1
        mov back_page, r0
        .if TEST_STATE == ST_PLAY
        mov r0, #TEST_LEVEL
        call start_level
        .else
        mov r0, #TEST_STATE
        call show_state
        .endif
        ei

; ----------------------------------------------------------------- the main loop
; Run the logic once for every tick since the last frame (at most MAX_CATCH_UP, so a slow
; frame doesn't change the game's speed), draw the back page, wait for vblank, flip.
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
        mov r2, #MAX_CATCH_UP   ; too far behind: drop the rest
        mov r1, r0
        sub r1, r2
.run:   add r1, r2
        mov done_ticks, r1
        mov due, r2
.tick:  call update
        mov r0, due
        dec r0
        mov due, r0
        br nz, .tick
        call render
        call wait_vblank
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
        br main

; Timer1, through the BIOS's stub, which has switched to register bank $38 (so r0 here is
; not the main loop's r0) and saved MMU2. It replaces the BIOS's own tick, so the BIOS's key
; repeat and auto power-off stop too.
tick_irq:
        mov r0, ticks
        inc r0
        mov ticks, r0
        jmp IRQ_TAIL

; Wait for the LCD's vblank request (IR0 bit 0), or 2 ticks if it never comes.
wait_vblank:
        mov r1, ticks
        add r1, #2
        bclr IR0, #0
.w:     bbs IR0, #0, .done
        mov r0, ticks
        cmp r0, r1
        br nz, .w
.done:  ret

; Draw the back page. Nothing moves yet: every screen so far is drawn by the CPU on both
; pages when it changes.
render: ret

; ----------------------------------------------------------------- the state machine
; One tick of logic: read the buttons, then run the current state's tick.
update: call read_input
        mov r0, game_state
        cmp r0, #ST_PLAY
        br z, play_tick
        cmp r0, #ST_PAUSED
        br z, paused_tick
        call a_or_tap           ; title, won or lost: A or a tap moves on
        br z, .done
        mov r0, game_state
        cmp r0, #ST_TITLE
        br nz, .title
        mov r0, #1              ; the title starts level 1
        jmp start_level
.title: mov r0, #ST_TITLE       ; won or lost: back to the title
        jmp show_state
.done:  ret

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
        movw rr0, play_ticks
        incw rr0
        movw play_ticks, rr0
        ret
.pause: mov r0, #ST_PAUSED
        mov game_state, r0
        jmp draw_paused

paused_tick:
        mov r0, pad_new
        bbc r0, #PAD_PAUSE, .done
        mov r0, #ST_PLAY
        mov game_state, r0
        jmp clear_paused
.done:  ret

; Start level r0: a fresh board, in play.
start_level:
        mov level, r0
        movw rr0, #0
        movw play_ticks, rr0
        movw crumbs, rr0
        movw last_damage, rr0
        clr r0
        mov ants_alive, r0
        mov ants_left, r0
        mov ants_killed, r0
        mov r0, #ST_PLAY
        mov game_state, r0
        jmp draw_board

; Go to state r0 (ST_TITLE, ST_WON or ST_LOST) and draw its screen.
show_state:
        mov game_state, r0
        cmp r0, #ST_WON
        jmp z, draw_won
        cmp r0, #ST_LOST
        jmp z, draw_lost
        jmp draw_title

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
        ret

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

draw_title:
        call clear_screen
        text 55, 40, s_title    ; 15 characters, centred
        text 58, 100, s_press   ; 14
        mov r0, #SCR_TITLE
        mov screen, r0
        ret

; The board: the chute's edges and the level in the HUD.
draw_board:
        call clear_screen
        movw rr8, #VRAM0 + (BOARD_X - 1) * COLUMN
        call vline
        movw rr8, #VRAM0 + BAR_X * COLUMN
        call vline
        text 4, 4, s_level
        movw rr12, #VRAM0 + 4 * COLUMN + 12 / 4
        mov r0, level
        call put_num
        mov r0, #SCR_BOARD
        mov screen, r0
        ret

draw_won:
        call clear_screen
        text 67, 60, s_won      ; 11
        text 79, 100, s_again   ; 7
        mov r0, #SCR_WON
        mov screen, r0
        ret

draw_lost:
        call clear_screen
        text 73, 60, s_lost     ; 9
        text 79, 100, s_again
        mov r0, #SCR_LOST
        mov screen, r0
        ret

draw_paused:
        text PAUSED_X, PAUSED_Y, s_paused
        ret

; Blanks the text's 36x8 block on both pages. Once the chute has sprites, render must
; redraw what was under it.
clear_paused:
        movw rr12, #VRAM0 + PAUSED_X * COLUMN + PAUSED_Y / 4
        clr r8
        clr r9
        mov r5, #6 * CHAR_W
.c:     call put_column
        dbnz r5, .c
        ret

; ----------------------------------------------------------------- drawing with the CPU
; The CPU can write VRAM but not read it, so it writes whole bytes: 4 pixels of a column,
; top pixel in bits 7-6.

; Clear both VRAM pages.
clear_screen:
        movw rr0, #VRAM0
        clr r2
.c:     mov (rr0)+, r2
        cmpw rr0, #VRAM_END
        br nz, .c
        ret

; A full-height line in pen 2 down the column at rr8 (a column's first byte), both pages.
vline:  mov r2, #LINE_BYTE
        mov r4, #COLUMN
.v:     mov @rr8, r2
        mov PAGE1(rr8), r2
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
; Each column of pixels is built in r8 (rows 0-3) and r9 (rows 4-7), 2 bits a pixel.
put_char:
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
        or r9, #3               ; pen 3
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
        mov @rr12, r0
        mov 1(rr12), r1
        mov PAGE1(rr12), r0     ; the same bytes on page 1
        mov PAGE1 + 1(rr12), r1
        addw rr12, #COLUMN
        ret

; ================================================================= bank $21: data
; Mapped at MMU3, 6000-7FFF, by `start`. The CPU reads it there.
        .bank $21
        .org $6000

s_title:  .db "ANTS VS MARBLES", 0
s_press:  .db "PRESS A OR TAP", 0
s_level:  .db "LEVEL", 0
s_paused: .db "PAUSED", 0
s_won:    .db "LEVEL CLEAR", 0
s_lost:   .db "GAME OVER", 0
s_again:  .db "PRESS A", 0

; The font: ' ' (32) to 'Z' (90), 7 rows a glyph, 5 bits a row, bit 4 on the left. The
; studio's Starfall font, which was drawn for it.
font:
        .db %00000, %00000, %00000, %00000, %00000, %00000, %00000  ; ' '
        .db %00100, %00100, %00100, %00100, %00100, %00000, %00100  ; !
        .ds 7 * 5, 0                                                ; " # $ % &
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
        .ds 7 * 4, 0                                                ; ; < = >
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

; The entry file includes tables.s here, the rules' lookup tables, in this window.
