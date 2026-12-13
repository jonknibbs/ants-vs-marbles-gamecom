; One ant of each type but the Queen on the board, out of the hill, to check its sprite (the
; erase list's w and h, in draw order). The swarm's pack comes last.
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
        .db OP_ANT, AT_BASIC, 0, 70
        .dw 1
        .db OP_ANT, AT_FAST, 1, 70
        .dw 1
        .db OP_ANT, AT_TANK, 2, 70
        .dw 1
        .db OP_ANT, AT_JUMPER, 3, 70
        .dw 1
        .db OP_ANT, AT_ARMORED, 4, 70
        .dw 1
        .db OP_ANT, AT_SPITTER, 0, 130
        .dw 1
        .db OP_ANT, AT_RED, 1, 130
        .dw 1
        .db OP_ANT, AT_BOSS, 2, 130
        .dw 1
        .db OP_ANT, AT_SWARM, 4, 130
        .dw 1
        .db OP_ANT, AT_DIGGER, 1, 100
        .dw 1
        .db OP_ANT, AT_MITE, 3, 100
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
