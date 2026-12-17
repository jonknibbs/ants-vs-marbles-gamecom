; A Steel's health bar and none on a 1 HP marble (scenario bars-marble), level 6: a Steel
; dropped in lane 1 and a Bomb in lane 3, each from stored y 44 onto a basic ant (3000 HP)
; at 124 that chews it.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 6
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
        .db OP_ANT, AT_BASIC, 3, 124
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 44
        .dw 1
        .db OP_MARBLE, IT_BOMB, 3, 44
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
