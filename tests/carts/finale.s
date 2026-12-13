; Level 10's finale. Its schedule built from the level-10 golden's seed (the last loop ant a
; jumper at tick 2254, the boss at 2679), then cut to those two, 2200 ticks earlier
; (OP_SCHED_TAIL): the jumper spawns on tick 54 and the boss on 479. The script kills the
; jumper on tick 56 and the boss on 481.
TEST_STATE = 1
TEST_LEVEL = 10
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
        .db OP_SEED_H, $6C, $AE, 0     ; sched 10's seed in the trace
        .dw 1
        .db OP_SEED_L, $7E, $D6, 0
        .dw 1
        .db OP_SCHED, 0, 0, 0
        .dw 1
        .db OP_SCHED_TAIL, 2, $08, $98 ; 2200 ticks earlier
        .dw 56
        .db OP_HP, 0, 0, 0
        .dw 481
        .db OP_HP, 0, 0, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
