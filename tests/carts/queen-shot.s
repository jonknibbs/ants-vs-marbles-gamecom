; Shots passing the emerging Queen (scenario queen-shot), free play (LEVEL_FREE): the
; Queen emerging from the hill (lane 2), a basic ant (3000 HP) out of the hill below her in
; lane 2 at stored y 192, and a Shooter falling from 40 in lane 2 whose fire timer is wound
; on tick 50 so that it fires then, while she emerges.
TEST_STATE = 1                  ; ST_PLAY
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
test_script:                    ; tick, op, arguments (game.s, OP_*)
        .dw 1
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_ANT, AT_QUEEN, 2, 0             ; ant 0, emerging from the hill
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 192           ; ant 1, out of the hill below her
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 50                  ; its fire timer wound to T_FIRE - 1: it fires at once
        .db OP_POKE, hi(marbles + M_T + 1), lo(marbles + M_T + 1), T_FIRE - 1
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
