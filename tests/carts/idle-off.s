; The idle power-off without five minutes' wait: level 1 in play with no ants, and the idle
; count (idle_t) wound on to IDLE_SHORT ticks short of IDLE_OFF at tick 1.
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
IDLE_SHORT = 100
        .bank $22
        .org $6000
test_script:
        .dw 1
        .db OP_POKE, hi(idle_t), lo(idle_t), hi(IDLE_OFF - IDLE_SHORT)
        .dw 1
        .db OP_POKE, hi(idle_t + 1), lo(idle_t + 1), lo(IDLE_OFF - IDLE_SHORT)
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
