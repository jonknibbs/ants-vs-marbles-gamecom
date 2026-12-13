; The Glass (golden run glass_rest): a Glass dropped in lane 3 at stored y 128 onto a basic
; ant at stored y 160 with 200 HP. It shatters as it lands, and the ant climbs on through
; its shards.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 7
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
        .db OP_ANT, AT_BASIC, 3, 160
        .dw 1
        .db OP_HP, 0, 0, 200
        .dw 1
        .db OP_MARBLE, IT_GLASS, 3, 128
        .dw 1
        .db OP_SEED_H, $7B, $8B, 0     ; the trace's seed, so the shards fall as they do there
        .dw 1
        .db OP_SEED_L, $53, $36, 0
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
