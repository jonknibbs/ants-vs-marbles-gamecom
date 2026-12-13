; Boots straight into the board, level 8, whose record unlocks every item: 14 in the bar, past its 10 rows.
TEST_STATE = 1
TEST_LEVEL = 8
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
