; Armor running out (scenario armor-out), level 1: as tests/carts/armor.s, a Shooter dropped
; at tick 60 onto an armored ant in lane 2, but the ant's armor poked to 5 on tick 2.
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
        .db OP_ANT, AT_ARMORED, 2, 0
        .dw 2
        .db OP_POKE, hi(ants + A_ARMOR), lo(ants + A_ARMOR), 5
        .dw 60
        .db OP_MARBLE, IT_SHOOTER, 2, 41
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
