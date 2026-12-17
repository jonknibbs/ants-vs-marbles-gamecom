; The first ant in table order, not the nearest (scenario first-ant), level 1. In lane 1 two
; basic ants (3000 HP) under a Steel dropped from stored y 44: ant 0 at 124 + 1/256, ant 1 at 124,
; 1/256 px nearer the Steel. In lane 3 a Shooter dropped from 160 rests on the rest line (the
; original's: no bounce); on tick 30 two basic ants (3000 HP) are put under it, ant 2 at
; 186 + 1/256 and ant 3 at 186, and its fire timer is wound so that it fires then.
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
        .db OP_ANT, AT_BASIC, 1, 124            ; ant 0
        .dw 1
        .db OP_POKE, hi(ants + A_Y + 1), lo(ants + A_Y + 1), $01
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 124            ; ant 1
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 44          ; marble 0
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 160       ; marble 1
        .dw 30
        .db OP_ANT, AT_BASIC, 3, 186            ; ant 2
        .dw 30
        .db OP_POKE, hi(ants + 2 * AS + A_Y + 1), lo(ants + 2 * AS + A_Y + 1), $01
        .dw 30
        .db OP_HP, 2, hi(3000), lo(3000)
        .dw 30
        .db OP_ANT, AT_BASIC, 3, 186            ; ant 3
        .dw 30
        .db OP_HP, 3, hi(3000), lo(3000)
        .dw 30
        .db OP_POKE, hi(marbles + MS + M_T + 1), lo(marbles + MS + M_T + 1), T_FIRE - 1
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
