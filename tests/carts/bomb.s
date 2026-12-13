; The Bomb's reach (golden run bomb_reach): a Bomb dropped in lane 2 onto a basic ant at
; stored y 124; basic ants at 124 in lanes 1, 3 and 4, and one in lane 3 at 72. Each has
; 3000 HP. The ant below chews the Bomb's 1 HP away and it explodes.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 6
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
        .db OP_ANT, AT_BASIC, 4, 124
        .dw 1
        .db OP_HP, 0, 3000 >> 8, 3000 & 255
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 72
        .dw 1
        .db OP_HP, 1, 3000 >> 8, 3000 & 255
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 124
        .dw 1
        .db OP_HP, 2, 3000 >> 8, 3000 & 255
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 124
        .dw 1
        .db OP_HP, 3, 3000 >> 8, 3000 & 255
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 124
        .dw 1
        .db OP_HP, 4, 3000 >> 8, 3000 & 255
        .dw 1
        .db OP_MARBLE, IT_BOMB, 2, 44
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
