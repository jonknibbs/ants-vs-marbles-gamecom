; The digger at the top of the board (dig_start's .top): in free play (LEVEL_FREE), two
; diggers out of the hill at stored y 31, each with a Steel dropped from 20 just above it.
TEST_STATE = 1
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
test_script:
        .dw 1
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_ANT, AT_DIGGER, 3, 36
        .dw 1
        .db OP_ANT, AT_DIGGER, 4, 36
        .dw 1
        .db OP_MARBLE, IT_STEEL, 3, 2
        .dw 1
        .db OP_MARBLE, IT_STEEL, 4, 2
        .dw 1
        .db OP_POKE, hi(marbles + M_Y), lo(marbles + M_Y), 20
        .dw 1
        .db OP_POKE, hi(marbles + MS + M_Y), lo(marbles + MS + M_Y), 20
        .dw 1
        .db OP_POKE, hi(ants + A_Y), lo(ants + A_Y), $1E
        .dw 1
        .db OP_POKE, hi(ants + A_Y + 1), lo(ants + A_Y + 1), $C0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
