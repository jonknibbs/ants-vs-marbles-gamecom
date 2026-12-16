; The glove (scenario glove), level 1: a Shooter placed in lane 1 rests on the rest line; a
; basic ant out of the hill, 3000 HP so the Shooter's shots never kill it, climbs in lane 3
; from stored y 100. On tick 180 the glove's cooldown is cut to 0; on tick 188, with a
; marble held, it is set to 10.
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
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 100
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 180
        .db OP_COOL, IT_GLOVE, 0, 0
        .dw 188
        .db OP_COOL, IT_GLOVE, 0, 10
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
