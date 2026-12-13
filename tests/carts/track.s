; Track pieces (scenario track), level 1, no ants: in lane 0 a Steel placed on a boost (both
; at stored y 100); in lane 1 a Steel 5 px above a boost (more than D_TRIGGER); in lane 2 a
; Steel at 50 above a right ramp at 60; in lane 4 rings at 100, 111 (within D_PIECE_GAP of
; the first: refused) and 112. The pieces come first, so the marbles see them as placed.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 1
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
        .db OP_MARBLE, IT_BOOST, 0, 100
        .dw 1
        .db OP_MARBLE, IT_BOOST, 1, 100
        .dw 1
        .db OP_MARBLE, IT_RAMP_R, 2, 60
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 100
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 111
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 112
        .dw 1
        .db OP_MARBLE, IT_STEEL, 0, 100
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 95
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 50
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
