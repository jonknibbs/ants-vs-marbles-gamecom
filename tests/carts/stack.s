; Three Golds in lane 0 and no ants: the first rests at the rest line, the others stack above
; it; a Glass dropped on the stack shatters at its top.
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
        .db OP_MARBLE, IT_GOLD, 0, 160
        .dw 20
        .db OP_MARBLE, IT_GOLD, 0, 41
        .dw 40
        .db OP_MARBLE, IT_GOLD, 0, 41
        .dw 60
        .db OP_MARBLE, IT_GLASS, 0, 41
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
