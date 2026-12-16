; sched-win (level 1 won on tick 302) with a save in 0.2.0's layout at boot, level 1 reached
; (TEST_SAVE $21): the win rewrites the record in the new layout.
TEST_STATE = 1
TEST_LEVEL = 1
TEST_SCRIPT = 1
DEV_CASH = 0
TEST_SAVE = $21                 ; level 1, the old layout (game.s, test_save)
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
