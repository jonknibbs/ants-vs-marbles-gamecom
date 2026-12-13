; The release game with the developers' switch on (scenario dev-cash): every level starts
; with DEV_CRUMBS (9999) crumbs and buying costs nothing. Build it with tools/check.py and
; play out/carts/dev.tgc in the emulator to try any item.
TEST_STATE = 0                  ; ST_TITLE, as the release cart
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 1
TEST_SAVE = 0
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
