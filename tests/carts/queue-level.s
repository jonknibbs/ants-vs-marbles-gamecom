; contact_queue's records (queue_note, milestone 9): X rests on the rest line in lane 0;
; then A and B, level, 10 px above it in lane 0, and Z level with them in lane 2.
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
        .db OP_MARBLE, IT_GOLD, 0, 160
        .dw 40
        .db OP_MARBLE, IT_GOLD, 0, 158
        .dw 40
        .db OP_MARBLE, IT_GOLD, 0, 158
        .dw 40
        .db OP_MARBLE, IT_GOLD, 2, 158
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
