; A board to show the colour pack (tools/colour.py, the README's screenshots and a coverage
; view): level 8, every item in the bar, a marble of each kind and an ant of each common
; type, a spring and a ring, the Shooter firing at the ant below it.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 8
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
        .db OP_MARBLE, IT_SPRING, 1, 60
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 70
        .dw 1
        .db OP_MARBLE, IT_GOLD, 0, 110
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 110
        .dw 1
        .db OP_MARBLE, IT_FROST, 2, 110
        .dw 1
        .db OP_MARBLE, IT_TWIN, 3, 110
        .dw 1
        .db OP_MARBLE, IT_GLASS, 4, 110
        .dw 1
        .db OP_MARBLE, IT_STEEL, 0, 140
        .dw 1
        .db OP_MARBLE, IT_BOMB, 4, 140
        .dw 2
        .db OP_ANT, AT_BASIC, 0, 0
        .dw 2
        .db OP_ANT, AT_ARMORED, 1, 0
        .dw 2
        .db OP_ANT, AT_SPITTER, 2, 0
        .dw 2
        .db OP_ANT, AT_RED, 3, 0
        .dw 2
        .db OP_ANT, AT_JUMPER, 4, 0
        .dw 30
        .db OP_ANT, AT_SWARM, 2, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
