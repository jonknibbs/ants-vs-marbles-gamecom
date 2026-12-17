; A full shard table (scenario shards-full), level 7: five Glasses dropped from stored y 160,
; one in each lane, shatter on the rest line (the original's: no bounce) on the same tick:
; 40 shards for SHARD_SLOTS (32).
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 7
TEST_SCRIPT = 2                 ; a script, and the original's rest line (no bounce)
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
        .db OP_MARBLE, IT_GLASS, 0, 160
        .dw 1
        .db OP_MARBLE, IT_GLASS, 1, 160
        .dw 1
        .db OP_MARBLE, IT_GLASS, 2, 160
        .dw 1
        .db OP_MARBLE, IT_GLASS, 3, 160
        .dw 1
        .db OP_MARBLE, IT_GLASS, 4, 160
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
