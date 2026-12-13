; Golds placed above and below the drop range (clamped to Y_DROP_MIN, Y_DROP_MAX), and a fast
; ant in lane 4: its HP and climbing speed.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 1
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
        .db OP_MARBLE, IT_GOLD, 0, 0
        .dw 1
        .db OP_MARBLE, IT_GOLD, 1, 255
        .dw 1
        .db OP_ANT, AT_FAST, 4, 0
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
