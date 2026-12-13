; Taps and the glove on track pieces (scenario track-glove), level 5, no ants: a spring in
; lane 1, a right ramp in lane 2 and a ring in lane 3, all at stored y 88 (a tap on row 4's
; middle), and a boost in lane 4 at 160 (Y_DROP_MAX, the lowest a piece goes). On tick 50
; the glove's cooldown is cut to 0.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 5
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
        .db OP_MARBLE, IT_SPRING, 1, 88
        .dw 1
        .db OP_MARBLE, IT_RAMP_R, 2, 88
        .dw 1
        .db OP_MARBLE, IT_RING, 3, 88
        .dw 1
        .db OP_MARBLE, IT_BOOST, 4, 160
        .dw 50
        .db OP_COOL, IT_GLOVE, 0, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
