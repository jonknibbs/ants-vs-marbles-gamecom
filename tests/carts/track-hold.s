; The glove and pieces, and a blocked marble (scenario track-hold), level 1. Boosts at
; stored y 100 in lanes 0 (piece 0) and 2 (piece 1); a Steel from 150 rests on the rest
; line in lane 2 (the original's: no bounce). With the glove (OP_BUY: A on the next tick):
;   tick 20  cursor lane 0 at $5D.9A, D_GLOVE_PIECE ($6.66) above the boost
;   tick 30  cursor lane 0 at $5D.9B, 1/256 px nearer
;   tick 32  a Steel from 40 in lane 0, falling through where the boost was
;   tick 110 cursor lane 0 at 100: the boost put back; the glove's cooldown cut to 0
;   tick 120 cursor lane 2 at 168: the resting Steel
;   tick 130 cursor lane 2 at 100: it is put down on the boost
; From tick 140 two rings in lane 1 at 100 and 112 (pieces 3 and 4): ring 3 is picked up
; (tick 142) and put back (150), then the glove reaches from 106, midway (152).
; In lane 4 a Steel from 44 lands on a basic ant (3000 HP) at 124, which chews it; on
; tick 70 a boost (piece 2) is placed at the Steel's y.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 1
TEST_SCRIPT = 2                 ; a script, and the original's rest line (no bounce) to hold a marble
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
        .db OP_MARBLE, IT_BOOST, 0, 100         ; piece 0
        .dw 1
        .db OP_MARBLE, IT_BOOST, 2, 100         ; 1
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 150         ; marble 0
        .dw 1
        .db OP_ANT, AT_BASIC, 4, 124
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 4, 44          ; 1
        .dw 20                  ; out of reach by 1/256 px
        .db OP_BUY, IT_GLOVE, 0, $5D
        .dw 20
        .db OP_POKE, hi(cursor_y + 1), lo(cursor_y + 1), $9A
        .dw 30                  ; in reach
        .db OP_BUY, IT_GLOVE, 0, $5D
        .dw 30
        .db OP_POKE, hi(cursor_y + 1), lo(cursor_y + 1), $9B
        .dw 32
        .db OP_MARBLE, IT_STEEL, 0, 40          ; 2
        .dw 70
        .db OP_MARBLE, IT_BOOST, 4, STEEL4_Y    ; piece 2, by the blocked Steel
        .dw 110
        .db OP_BUY, IT_GLOVE, 0, 100
        .dw 112
        .db OP_COOL, IT_GLOVE, 0, 0
        .dw 120
        .db OP_BUY, IT_GLOVE, 2, 168
        .dw 130
        .db OP_BUY, IT_GLOVE, 2, 100
        .dw 140                 ; a tie: rings 12 px apart in lane 1 (pieces 3 and 4)
        .db OP_MARBLE, IT_RING, 1, 100
        .dw 140
        .db OP_MARBLE, IT_RING, 1, 112
        .dw 141
        .db OP_COOL, IT_GLOVE, 0, 0
        .dw 142                 ; ring 3 picked up
        .db OP_BUY, IT_GLOVE, 1, 100
        .dw 150                 ; and put back
        .db OP_BUY, IT_GLOVE, 1, 100
        .dw 151
        .db OP_COOL, IT_GLOVE, 0, 0
        .dw 152                 ; midway: both 6 px off, within D_GLOVE_PIECE
        .db OP_BUY, IT_GLOVE, 1, 106
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
STEEL4_Y = 110                  ; whole px: lane 4's Steel, held up on its ant
