; Boots straight into the board, level 2, for playing the campaign through.
TEST_STATE = 1
TEST_LEVEL = 2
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
