; Free play's falling crumbs on a quiet board (LEVEL_FREE, no schedule: the script ends at
; once), so that each frame runs one tick: the first crumb falls on tick T_CRUMB_FIRST and
; sets the next at free play's T_CRUMB + rand(T_CRUMB_RAND).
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
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
