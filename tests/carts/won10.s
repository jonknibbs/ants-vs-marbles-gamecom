; Boots straight into the won screen after the last level.
TEST_STATE = 3
TEST_LEVEL = 10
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
