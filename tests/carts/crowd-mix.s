; A busy board for timing: 25 ants of every campaign type (a swarm pack in lanes 0 and 4;
; five singles in each of lanes 1-3, 13 ticks apart: basic, fast, tank, jumper, armored,
; spitter, red and the boss) and 30 Golds, six a lane, dropped from tick 2, 3 ticks apart.
; The script runs in order (run_script), so its entries are sorted by tick.
; The speed check: how many ticks the main loop had to skip.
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
test_script:
        .dw 1
        .db OP_ANT, AT_SWARM, 0, 0
        .dw 1
        .db OP_ANT, AT_SWARM, 4, 0
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 0
        .dw 1
        .db OP_ANT, AT_SPITTER, 2, 0
        .dw 1
        .db OP_ANT, AT_TANK, 3, 0
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 41
        .dw 5
        .db OP_MARBLE, IT_GOLD, 1, 41
        .dw 8
        .db OP_MARBLE, IT_GOLD, 2, 41
        .dw 11
        .db OP_MARBLE, IT_GOLD, 3, 41
        .dw 14
        .db OP_ANT, AT_FAST, 1, 0
        .dw 14
        .db OP_ANT, AT_RED, 2, 0
        .dw 14
        .db OP_ANT, AT_JUMPER, 3, 0
        .dw 14
        .db OP_MARBLE, IT_GOLD, 4, 41
        .dw 17
        .db OP_MARBLE, IT_GOLD, 0, 55
        .dw 20
        .db OP_MARBLE, IT_GOLD, 1, 55
        .dw 23
        .db OP_MARBLE, IT_GOLD, 2, 55
        .dw 26
        .db OP_MARBLE, IT_GOLD, 3, 55
        .dw 27
        .db OP_ANT, AT_TANK, 1, 0
        .dw 27
        .db OP_ANT, AT_BOSS, 2, 0
        .dw 27
        .db OP_ANT, AT_ARMORED, 3, 0
        .dw 29
        .db OP_MARBLE, IT_GOLD, 4, 55
        .dw 32
        .db OP_MARBLE, IT_GOLD, 0, 69
        .dw 35
        .db OP_MARBLE, IT_GOLD, 1, 69
        .dw 38
        .db OP_MARBLE, IT_GOLD, 2, 69
        .dw 40
        .db OP_ANT, AT_JUMPER, 1, 0
        .dw 40
        .db OP_ANT, AT_BASIC, 2, 0
        .dw 40
        .db OP_ANT, AT_SPITTER, 3, 0
        .dw 41
        .db OP_MARBLE, IT_GOLD, 3, 69
        .dw 44
        .db OP_MARBLE, IT_GOLD, 4, 69
        .dw 47
        .db OP_MARBLE, IT_GOLD, 0, 83
        .dw 50
        .db OP_MARBLE, IT_GOLD, 1, 83
        .dw 53
        .db OP_ANT, AT_ARMORED, 1, 0
        .dw 53
        .db OP_ANT, AT_FAST, 2, 0
        .dw 53
        .db OP_ANT, AT_RED, 3, 0
        .dw 53
        .db OP_MARBLE, IT_GOLD, 2, 83
        .dw 56
        .db OP_MARBLE, IT_GOLD, 3, 83
        .dw 59
        .db OP_MARBLE, IT_GOLD, 4, 83
        .dw 62
        .db OP_MARBLE, IT_GOLD, 0, 97
        .dw 65
        .db OP_MARBLE, IT_GOLD, 1, 97
        .dw 68
        .db OP_MARBLE, IT_GOLD, 2, 97
        .dw 71
        .db OP_MARBLE, IT_GOLD, 3, 97
        .dw 74
        .db OP_MARBLE, IT_GOLD, 4, 97
        .dw 77
        .db OP_MARBLE, IT_GOLD, 0, 111
        .dw 80
        .db OP_MARBLE, IT_GOLD, 1, 111
        .dw 83
        .db OP_MARBLE, IT_GOLD, 2, 111
        .dw 86
        .db OP_MARBLE, IT_GOLD, 3, 111
        .dw 89
        .db OP_MARBLE, IT_GOLD, 4, 111
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
