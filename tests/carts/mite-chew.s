; A mite pack chewing (scenario mite-chew), free play (LEVEL_FREE): a pack of PACK_MITE (9)
; mites put out of the hill in lane 2 at stored y 124, and a Steel dropped from 44 onto
; them.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 11                 ; LEVEL_FREE
TEST_SCRIPT = 1
DEV_CASH = 0
TEST_SAVE = 0
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
        .bank $22               ; the script's own bank (play.s, script_fetch)
        .org $6000
test_script:                    ; tick, op, arguments (game.s, OP_*)
        .dw 1
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_ANT, AT_MITE, 2, 124
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 44
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
