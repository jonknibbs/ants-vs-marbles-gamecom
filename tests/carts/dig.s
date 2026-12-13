; The digger in free play (LEVEL_FREE): a digger (3000 HP) out of the hill in lane 2 at
; stored y 150, a basic ant (3000 HP) under it at 170, and a Steel dropped from 100 onto
; the digger. On tick 37 a Shooter at 40 above them, its fire timer wound to T_FIRE - 1
; (OP_POKE) so that it fires at once; on 130 a second Steel from 70, on 260 a third from 20.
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
        .db OP_ANT, AT_DIGGER, 2, 150
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 170
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 100
        .dw 37
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 37
        .db OP_POKE, hi(marbles + MS + M_T + 1), lo(marbles + MS + M_T + 1), T_FIRE - 1
        .dw 130
        .db OP_MARBLE, IT_STEEL, 2, 70
        .dw 260
        .db OP_MARBLE, IT_STEEL, 2, 20
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
