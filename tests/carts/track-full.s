; The track piece table's limit (scenario track-full), level 1: 25 rings placed free on
; tick 1, five a lane, 12 px apart (more than D_PIECE_GAP): the 25th finds the table full.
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
        .db OP_MARBLE, IT_RING, 0, 44
        .dw 1
        .db OP_MARBLE, IT_RING, 0, 56
        .dw 1
        .db OP_MARBLE, IT_RING, 0, 68
        .dw 1
        .db OP_MARBLE, IT_RING, 0, 80
        .dw 1
        .db OP_MARBLE, IT_RING, 0, 92
        .dw 1
        .db OP_MARBLE, IT_RING, 1, 44
        .dw 1
        .db OP_MARBLE, IT_RING, 1, 56
        .dw 1
        .db OP_MARBLE, IT_RING, 1, 68
        .dw 1
        .db OP_MARBLE, IT_RING, 1, 80
        .dw 1
        .db OP_MARBLE, IT_RING, 1, 92
        .dw 1
        .db OP_MARBLE, IT_RING, 2, 44
        .dw 1
        .db OP_MARBLE, IT_RING, 2, 56
        .dw 1
        .db OP_MARBLE, IT_RING, 2, 68
        .dw 1
        .db OP_MARBLE, IT_RING, 2, 80
        .dw 1
        .db OP_MARBLE, IT_RING, 2, 92
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 44
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 56
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 68
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 80
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 92
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 44
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 56
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 68
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 80
        .dw 1
        .db OP_MARBLE, IT_RING, 4, 92
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
