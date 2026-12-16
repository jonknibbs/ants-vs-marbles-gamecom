; The level menu at level 4 with every level open and the tutorial done (TEST_SAVE $1A), for
; scenarios that start any level from the menu.
TEST_STATE = 5                  ; ST_MENU
TEST_LEVEL = 4
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = $1A                 ; a save with every level open and the tutorial done (test_save)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
