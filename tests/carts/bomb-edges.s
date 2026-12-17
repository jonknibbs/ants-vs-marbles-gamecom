; The Bomb's reach at its edges (scenario bomb-edges), level 6: a Bomb dropped in lane 2
; from stored y 160 rests on the rest line (the original's: no bounce) at $A8.0000. On tick
; 40 eight ants are put out of the hill, their y's fractions poked, and the Bomb's HP poked
; to 0, so it explodes in that tick's marble phase, before any ant moves:
;   0  lane 2  y $85.5500  D_BOMB_Y above it exactly        out of reach
;   1  lane 2  y $85.5501  1/65536 px inside                dies
;   2  lane 2  y $CA.AB00  D_BOMB_Y below it exactly        out of reach
;   3  lane 2  y $CA.AAFF  1/65536 px inside                dies
;   4  lane 1  y $A8       armored, level with it           dies (armor or not)
;   5  lane 3  y $A8       level with it                    dies
;   6  lane 0  y $A8       two lanes away                   out of reach
;   7  lane 4  y $A8       two lanes away                   out of reach
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 6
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
        .db OP_MARBLE, IT_BOMB, 2, 160
        .dw 40
        .db OP_ANT, AT_BASIC, 2, $85
        .dw 40
        .db OP_POKE, hi(ants + A_Y + 1), lo(ants + A_Y + 1), $55
        .dw 40
        .db OP_ANT, AT_BASIC, 2, $85
        .dw 40
        .db OP_POKE, hi(ants + AS + A_Y + 1), lo(ants + AS + A_Y + 1), $55
        .dw 40
        .db OP_POKE, hi(ants + AS + A_Y + 2), lo(ants + AS + A_Y + 2), $01
        .dw 40
        .db OP_ANT, AT_BASIC, 2, $CA
        .dw 40
        .db OP_POKE, hi(ants + 2 * AS + A_Y + 1), lo(ants + 2 * AS + A_Y + 1), $AB
        .dw 40
        .db OP_ANT, AT_BASIC, 2, $CA
        .dw 40
        .db OP_POKE, hi(ants + 3 * AS + A_Y + 1), lo(ants + 3 * AS + A_Y + 1), $AA
        .dw 40
        .db OP_POKE, hi(ants + 3 * AS + A_Y + 2), lo(ants + 3 * AS + A_Y + 2), $FF
        .dw 40
        .db OP_ANT, AT_ARMORED, 1, $A8
        .dw 40
        .db OP_ANT, AT_BASIC, 3, $A8
        .dw 40
        .db OP_ANT, AT_BASIC, 0, $A8
        .dw 40
        .db OP_ANT, AT_BASIC, 4, $A8
        .dw 40                  ; the Bomb: no HP left, so it explodes this tick
        .db OP_POKE, hi(marbles + M_HP + 1), lo(marbles + M_HP + 1), 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
