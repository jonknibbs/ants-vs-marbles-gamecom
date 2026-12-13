; Boots straight into the lost screen, for scenarios that start there.
TEST_STATE = 4
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = 0
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
