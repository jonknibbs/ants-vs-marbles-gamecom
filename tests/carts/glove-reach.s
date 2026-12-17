; The glove's reach and a crumb under a marble's tap (scenario glove-reach), level 1: Steels
; dropped in lanes 1 and 3 from stored y 160 rest on the rest line (the original's: no
; bounce) at $A8.00. On tick 30 the glove is selected with the cursor in lane 3 at $9E.EE
; (D_GLOVE_MARBLE + 1/256 above the Steel) and A pressed; on tick 40 the same in lane 1 at
; $9E.EF (D_GLOVE_MARBLE exactly). On tick 60 a crumb lands in lane 3 at 168, in the touch
; cell of lane 3's Steel; the scenario taps that cell twice.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 1
TEST_SCRIPT = 2                 ; a script, and the original's rest line (no bounce) to hold a marble
DEV_CASH = 0
TEST_SAVE = 0
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $22               ; the script's own bank (play.s, script_fetch)
        .org $6000
test_script:                    ; tick, op, arguments (game.s, OP_*)
        .dw 1
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 160
        .dw 1
        .db OP_MARBLE, IT_STEEL, 3, 160
        .dw 30                  ; out of reach by 1/256 px
        .db OP_BUY, IT_GLOVE, 3, $9E
        .dw 30
        .db OP_POKE, hi(cursor_y + 1), lo(cursor_y + 1), $EE
        .dw 40                  ; in reach, exactly
        .db OP_BUY, IT_GLOVE, 1, $9E
        .dw 40
        .db OP_POKE, hi(cursor_y + 1), lo(cursor_y + 1), $EF
        .dw 60
        .db OP_CRUMB, 3, 168
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
