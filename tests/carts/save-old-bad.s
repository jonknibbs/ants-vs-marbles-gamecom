; The level menu with a save in 0.2.0's layout whose check byte is wrong (TEST_SAVE $A6:
; level 6, the old layout, the check flipped): ignored, so only level 1 is open.
TEST_STATE = 5                  ; ST_MENU
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = $A6                 ; level 6, old layout, a wrong check byte (test_save)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
