; The lose check skipped while an ant jumps (scenario jump-lose), level 1: a jumper put out of
; the hill in lane 2 at stored y 52 and a Steel placed above it at 40 (just under Y_DROP_MIN, 40.53), in
; contact at once: the jumper leaps it, D_JUMP (23.04 px) in T_JUMP (36) ticks, landing
; past Y_LOSE (30.67). In lane 4 a second jumper at 100, slowed (its A_SLOW poked to 200),
; leaps a Steel placed at 88.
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
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_ANT, AT_JUMPER, 2, 52
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 40
        .dw 1                   ; ant 1: a slowed jumper in lane 4 at 100 under a Steel at 88
        .db OP_ANT, AT_JUMPER, 4, 100
        .dw 1
        .db OP_POKE, hi(ants + AS + A_SLOW), lo(ants + AS + A_SLOW), 200
        .dw 1
        .db OP_MARBLE, IT_STEEL, 4, 88
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
