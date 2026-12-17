; A Glass shattering in a queue (scenario glass-queue), level 7: a Steel dropped in lane 1
; from stored y 84 onto a basic ant (3000 HP) at 124, and a Glass from 44 that queues on the
; Steel, touching no ant.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 7
TEST_SCRIPT = 1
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
        .db OP_ANT, AT_BASIC, 1, 124
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 84
        .dw 1
        .db OP_MARBLE, IT_GLASS, 1, 44
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
