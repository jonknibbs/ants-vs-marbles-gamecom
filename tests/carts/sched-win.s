; Level 1's schedule cut to its first ant (OP_SCHED, OP_SCHED_N), which the script kills
; (HP 0) the tick after it spawns: the win that the last scheduled spawn makes possible.
TEST_STATE = 1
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
test_script:
        .dw 1
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_SCHED, 0, 0, 0
        .dw 1
        .db OP_SCHED_N, 1, 0, 0
        .dw 302
        .db OP_HP, 0, 0, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
