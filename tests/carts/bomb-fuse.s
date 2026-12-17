; The Bomb's fuse (scenario bomb-fuse), level 6: in lane 4 a Bomb dropped from stored y 44
; onto a basic ant at 124, its HP poked to 200 so that chewing can't kill it before the
; fuse runs out; in lane 1 a Steel from 84 onto a basic ant at 124 and a Bomb from 44
; queued on the Steel, touching no ant. Both ants have 3000 HP.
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
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 124
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_BOMB, 4, 44
        .dw 1                   ; marble 0, the lone Bomb: 200 HP
        .db OP_POKE, hi(marbles + M_HP + 1), lo(marbles + M_HP + 1), 200
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 84
        .dw 1
        .db OP_MARBLE, IT_BOMB, 1, 44
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
