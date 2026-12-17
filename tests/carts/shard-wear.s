; A shard worn out before its life ends (scenario shard-wear), level 7: a Steel dropped in
; lane 3 from stored y 150 onto the rest line (the original's: no bounce), and an armored
; ant (3000 HP) at 181 that climbs to it and stays, chewing. A Glass dropped in lane 0 from
; 160 shatters on the rest line; on tick 30 its shard 0 is moved (OP_POKE) to lane 3, on the
; lane's centre at the stored y where the ant stops, so that one shard alone cuts it.
TEST_STATE = 1                  ; ST_PLAY
TEST_LEVEL = 7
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
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_MARBLE, IT_STEEL, 3, 150
        .dw 1
        .db OP_ANT, AT_ARMORED, 3, 181
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_GLASS, 0, 160
        .dw 30
        .db OP_POKE, hi(shards + SH_LANE), lo(shards + SH_LANE), 3
        .dw 30
        .db OP_POKE, hi(shards + SH_X), lo(shards + SH_X), 0
        .dw 30
        .db OP_POKE, hi(shards + SH_X + 1), lo(shards + SH_X + 1), 0
        .dw 30
        .db OP_POKE, hi(shards + SH_Y), lo(shards + SH_Y), SHARD_AT
        .dw 30
        .db OP_POKE, hi(shards + SH_Y + 1), lo(shards + SH_Y + 1), 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
SHARD_AT = 180                  ; whole px: where the ant stops, chewing the Steel
