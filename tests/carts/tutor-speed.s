; The tutorial's speeds (scenario tutor-speed), LEVEL_TUTOR: a basic ant in lane 1 and a
; fast ant in lane 3 put out of the hill at stored y 150 on tick 1.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 12                 ; LEVEL_TUTOR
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
        .db OP_ANT, AT_BASIC, 1, 150
        .dw 1
        .db OP_ANT, AT_FAST, 3, 150
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
