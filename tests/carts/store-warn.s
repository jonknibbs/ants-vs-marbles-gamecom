; The title, with data in the BIOS's store at launch (TEST_SAVE $40): store_check asks
; before boot clears our RAM, A erasing the store and playing, B going back to the menu.
TEST_STATE = 0                  ; ST_TITLE
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 0
TEST_SAVE = $40                 ; the store holds an entry (game.s, test_store)
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
