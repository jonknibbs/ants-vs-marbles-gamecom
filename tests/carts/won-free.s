; Boots straight into the won screen after free play (LEVEL_FREE).
TEST_STATE = 3
TEST_LEVEL = 11                 ; LEVEL_FREE
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = 5                   ; a save with levels 1-5 open (game.s, test_save)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
