; The level menu at level 1 with a save whose check byte is wrong (TEST_SAVE $80 + 6): it
; is ignored, so only level 1 is open.
TEST_STATE = 5                  ; ST_MENU
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = $86                 ; level 6, a wrong check byte (game.s, test_save)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
