; contact_ants at the edges of ant_spans' skip (milestone 9): a Gold over a basic ant in
; lanes 0-2, their y set on tick 1, before phase 5 tests them. Lane 0: the same whole px,
; the ant 0.5 px lower (on it). Lane 1: 13 whole px apart, 12.1 px in full, under
; D_CONTACT's 12.27 (on it). Lane 2: 14 px apart (not on it: the marble falls).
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
        .db OP_MARBLE, IT_GOLD, 0, 100
        .dw 1
        .db OP_MARBLE, IT_GOLD, 1, 100
        .dw 1
        .db OP_MARBLE, IT_GOLD, 2, 100
        .dw 1
        .db OP_ANT, AT_BASIC, 0, 100
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 113
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 114
        .dw 1                   ; lane 0's ant 100.5
        .db OP_POKE, hi(ants + A_Y + 1), lo(ants + A_Y + 1), $80
        .dw 1                   ; lane 1's marble 100.9 ($E6 / 256)
        .db OP_POKE, hi(marbles + MS + M_Y + 1), lo(marbles + MS + M_Y + 1), $E6
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
