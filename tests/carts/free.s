; Free play (LEVEL_FREE) from its schedule: built from the test seed (123456: free_sched_0 in
; the golden trace), the clock moved to 1734 so that the first ant (stored 1740) spawns on
; tick 1741, then on tick 1830 to 11022, so that ants 1-19 come at once on the next tick and
; ant 20 and its first extra on 11028, the other extras 48 ticks apart. The falling-crumb
; timer runs as in play.
TEST_STATE = 1
TEST_LEVEL = 11                 ; LEVEL_FREE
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
        .db OP_SCHED, 0, 0, 0
        .dw 1
        .db OP_CLOCK, $06, $C6, 0       ; 1734
        .dw 1830
        .db OP_CLOCK, $2B, $0E, 0       ; 11022
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
