; Boots straight into the level menu at level 4, for scenarios that start there.
TEST_STATE = 5                  ; ST_MENU
TEST_LEVEL = 4
TEST_SCRIPT = 0
DEV_CASH = 0
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
