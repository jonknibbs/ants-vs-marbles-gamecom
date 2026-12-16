; The level menu at level 1 with a save in 0.2.0's layout (TEST_SAVE $20 + 6: our three
; bytes first, no name): still read, so levels 1-6 are open.
TEST_STATE = 5                  ; ST_MENU
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = $26                 ; level 6, the old layout (game.s, test_save)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
