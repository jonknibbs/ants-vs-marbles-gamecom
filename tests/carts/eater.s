; The Ant Eater (scenario eater), level 3: its bar row is the fifth (Gold, Shooter, Steel,
; the glove, the Ant Eater). Ready 30 ticks after tick 1; a basic ant out of the hill in lane 0 at
; stored y 100, one in the hill in lane 2 shortly before the call, and one in the hill in
; lane 4 in the sweep's last ticks, when its y less D_EATER_REACH is below 0. Snapshots at
; the end of ticks 136 and 137 (n_ants first) pin the tick the lane 0 ant is eaten on.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 3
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
        .db OP_COOL, IT_EATER, 0, 30
        .dw 1
        .db OP_ANT, AT_BASIC, 0, 100
        .dw 36
        .db OP_ANT, AT_BASIC, 2, 0
        .dw 136
        .db OP_SNAP, 0, 0, 0
        .dw 137
        .db OP_SNAP, 0, 0, 0
        .dw 235
        .db OP_ANT, AT_BASIC, 4, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
