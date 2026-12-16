; The spitter and the glove (scenario spit), level 1: a spitter (3000 HP) out of the hill in
; lane 2 at stored y 184 and a Steel dropped in lane 2 from 120 onto the rest line (168),
; 16 px above it: in range (D_SPIT, 56 px), out of reach (D_CONTACT, 12.3 px). The
; scenario's taps pick the poisoned Steel up and put it down in lane 4.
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
        .db OP_MARBLE, IT_STEEL, 2, 120
        .dw 1
        .db OP_ANT, AT_SPITTER, 2, 184
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
