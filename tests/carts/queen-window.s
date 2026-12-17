; The Queen's shot window at its edge (scenario queen-window), free play (LEVEL_FREE): the
; Queen put out of the hill in lane 2 at stored y 100 on tick 10, and two shots poked into the
; table that tick, lane 0's to land exactly D_SHOT_HIT_Q above her after its move, lane 4's
; 1/256 px nearer.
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
        .dw 10
        .db OP_ANT, AT_QUEEN, 2, 100
        .dw 10                   ; shot 0: lane 0 at $5AAB, $5C00 after its move
        .db OP_POKE, hi(shots + S_LANE), lo(shots + S_LANE), 0
        .dw 10
        .db OP_POKE, hi(shots + S_Y), lo(shots + S_Y), $5A
        .dw 10
        .db OP_POKE, hi(shots + S_Y + 1), lo(shots + S_Y + 1), $AB
        .dw 10                   ; shot 1: lane 4 at $5AAC, $5C01 after its move
        .db OP_POKE, hi(shots + SS + S_LANE), lo(shots + SS + S_LANE), 4
        .dw 10
        .db OP_POKE, hi(shots + SS + S_Y), lo(shots + SS + S_Y), $5A
        .dw 10
        .db OP_POKE, hi(shots + SS + S_Y + 1), lo(shots + SS + S_Y + 1), $AC
        .dw 10
        .db OP_POKE, hi(n_shots), lo(n_shots), 2
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
