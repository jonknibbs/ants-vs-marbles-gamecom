; ANTS VS MARBLES for the Game.com: the release cart (out/Ants vs Marbles (2026) (Homebrew).tgc). Every TEST_* is off,
; and DEV_CASH;
; tests/carts/*.s set them otherwise. src/game.s is the game, and says what each one does.
TEST_STATE = 0                  ; ST_TITLE: boot into the title
TEST_LEVEL = 1
TEST_SCRIPT = 0
DEV_CASH = 0                    ; no infinite crumbs
TEST_SAVE = 0                   ; no save record written at boot
        .include "rules.s"
        .include "sheet.s"
        .include "game.s"
        .include "play.s"
        .include "tables.s"
        .bank $24               ; the sprite sheet, an image bank the DMA reads
        .org $4000
sheet:  .incbin "sheet.bin"
