; Pieces met one after another (scenario track-chain), level 1, no ants. Steels placed at
; the top of the drop range (stored y 40, clamped to Y_DROP_MIN) fall through:
;   lane 0: boosts at 60 and 100
;   lane 1: a boost at 60 and a spring of strength 3 at 110
;   lane 2: a boost at 60 and a ring at 100
;   lanes 3 and 4: right ramps in lane 3 at 60 and 140, a left ramp in lane 4 at 100
; The pieces come first, so the marbles see them as placed.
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
        .db OP_MARBLE, IT_BOOST, 0, 60          ; piece 0
        .dw 1
        .db OP_MARBLE, IT_BOOST, 0, 100         ; 1
        .dw 1
        .db OP_MARBLE, IT_BOOST, 1, 60          ; 2
        .dw 1
        .db OP_MARBLE, IT_SPRING, 1, 110        ; 3
        .dw 1
        .db OP_STR, 3, 3, 0
        .dw 1
        .db OP_MARBLE, IT_BOOST, 2, 60          ; 4
        .dw 1
        .db OP_MARBLE, IT_RING, 2, 100          ; 5
        .dw 1
        .db OP_MARBLE, IT_RAMP_R, 3, 60         ; 6
        .dw 1
        .db OP_MARBLE, IT_RAMP_L, 4, 100        ; 7
        .dw 1
        .db OP_MARBLE, IT_RAMP_R, 3, 140        ; 8
        .dw 1
        .db OP_MARBLE, IT_STEEL, 0, 40          ; marble 0
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 40          ; 1
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 40          ; 2
        .dw 1
        .db OP_MARBLE, IT_STEEL, 3, 40          ; 3
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
