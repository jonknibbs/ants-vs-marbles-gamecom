; The glove with three marbles on the board (scenario glove-many), level 1: Gold in lane 0,
; a Shooter in lane 2 from stored y 40 and Steel in lane 2 from y 100, which rests first and
; holds the Shooter up behind it. No ants.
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
        .db OP_MARBLE, IT_GOLD, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 100
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
