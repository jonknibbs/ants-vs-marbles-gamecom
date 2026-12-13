; A Twin dropped on a basic ant left with 37 HP: the drop deals 12, the first shot 25, so
; the ant is dead when the second shot fires T_TWIN2 ticks later, into an empty lane.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 8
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
        .db OP_ANT, AT_BASIC, 0, 124
        .dw 1
        .db OP_HP, 0, 0, 37
        .dw 1
        .db OP_MARBLE, IT_TWIN, 0, 44
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
