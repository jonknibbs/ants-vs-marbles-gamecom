; Seven mite packs (63 ants) and 41 Golds at once: the tables fill (56 ants, 40 marbles)
; and the error code says which.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 1
TEST_SCRIPT = 1
        .include "../../src/rules.s"
        .include "../../src/sheet.s"
        .include "../../src/game.s"
        .include "../../src/play.s"
        .include "../../src/tables.s"
test_script:                    ; tick, op, arguments (game.s, OP_*)
        .dw 1
        .db OP_ANT, AT_MITE, 0, 0
        .dw 1
        .db OP_ANT, AT_MITE, 1, 0
        .dw 1
        .db OP_ANT, AT_MITE, 2, 0
        .dw 1
        .db OP_ANT, AT_MITE, 3, 0
        .dw 1
        .db OP_ANT, AT_MITE, 4, 0
        .dw 1
        .db OP_ANT, AT_MITE, 0, 0
        .dw 1
        .db OP_ANT, AT_MITE, 1, 0
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 41
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 41
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 41
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 41
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 41
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 55
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 55
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 55
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 55
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 55
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 69
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 69
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 69
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 69
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 69
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 83
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 83
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 83
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 83
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 83
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 97
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 97
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 97
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 97
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 97
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 111
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 111
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 111
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 111
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 111
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 125
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 125
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 125
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 125
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 125
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 139
        .dw 2
        .db OP_MARBLE, IT_GOLD, 1, 139
        .dw 2
        .db OP_MARBLE, IT_GOLD, 2, 139
        .dw 2
        .db OP_MARBLE, IT_GOLD, 3, 139
        .dw 2
        .db OP_MARBLE, IT_GOLD, 4, 139
        .dw 2
        .db OP_MARBLE, IT_GOLD, 0, 153
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
