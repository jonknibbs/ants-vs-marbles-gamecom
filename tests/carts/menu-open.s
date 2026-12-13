; The level menu at level 4 with every level open (a save of 10, TEST_SAVE 10), for
; scenarios that start any level from the menu.
TEST_STATE = 5                  ; ST_MENU
TEST_LEVEL = 4
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = 10                  ; a save with every level open (game.s, test_save)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
