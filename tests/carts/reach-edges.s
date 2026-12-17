; Reach edges (scenario reach-edges), level 1: in each lane a basic ant (3000 HP) at stored
; y 100 with a Steel dropped onto it from 44, which it stands chewing from tick 54: the ants
; at $62.70B5, the Steels at $57.B344. On tick 80, each at an edge of its reach or 1/256 px
; inside it: two spitters below the Steels in lanes 0 and 1 (D_SPIT), two shots poked
; into the table in lanes 0 and 1 (D_SHOT_HIT, after their move), and four shards in lanes
; 2 to 4 (SHARD_RY, SHARD_RX; they act from tick 81).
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
        .db OP_ANT, AT_BASIC, 0, 100              ; ant 0
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 100              ; ant 1
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 100              ; ant 2
        .dw 1
        .db OP_HP, 2, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 100              ; ant 3
        .dw 1
        .db OP_HP, 3, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 4, 100              ; ant 4
        .dw 1
        .db OP_HP, 4, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 0, 44             ; marble 0
        .dw 1
        .db OP_MARBLE, IT_STEEL, 1, 44             ; marble 1
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 44             ; marble 2
        .dw 1
        .db OP_MARBLE, IT_STEEL, 3, 44             ; marble 3
        .dw 1
        .db OP_MARBLE, IT_STEEL, 4, 44             ; marble 4
        .dw 80                  ; ant 5: a spitter in lane 0, D_SPIT below its Steel
        .db OP_ANT, AT_SPITTER, 0, $8F
        .dw 80
        .db OP_POKE, hi(ants + 5 * AS + A_Y + 1), lo(ants + 5 * AS + A_Y + 1), $B3
        .dw 80
        .db OP_POKE, hi(ants + 5 * AS + A_Y + 2), lo(ants + 5 * AS + A_Y + 2), $44
        .dw 80                  ; ant 6: a spitter in lane 1, 1/256 px nearer
        .db OP_ANT, AT_SPITTER, 1, $8F
        .dw 80
        .db OP_POKE, hi(ants + 6 * AS + A_Y + 1), lo(ants + 6 * AS + A_Y + 1), $B2
        .dw 80
        .db OP_POKE, hi(ants + 6 * AS + A_Y + 2), lo(ants + 6 * AS + A_Y + 2), $44
        .dw 80                  ; shot 0: lane 0, $5C4E before its move
        .db OP_POKE, hi(shots + 0 * SS + S_LANE), lo(shots + 0 * SS + S_LANE), 0
        .dw 80
        .db OP_POKE, hi(shots + 0 * SS + S_Y), lo(shots + 0 * SS + S_Y), $5C
        .dw 80
        .db OP_POKE, hi(shots + 0 * SS + S_Y + 1), lo(shots + 0 * SS + S_Y + 1), $4E
        .dw 80
        .db OP_POKE, hi(shots + 0 * SS + S_ICE), lo(shots + 0 * SS + S_ICE), 0
        .dw 80                  ; shot 1: lane 1, $5C4F before its move
        .db OP_POKE, hi(shots + 1 * SS + S_LANE), lo(shots + 1 * SS + S_LANE), 1
        .dw 80
        .db OP_POKE, hi(shots + 1 * SS + S_Y), lo(shots + 1 * SS + S_Y), $5C
        .dw 80
        .db OP_POKE, hi(shots + 1 * SS + S_Y + 1), lo(shots + 1 * SS + S_Y + 1), $4F
        .dw 80
        .db OP_POKE, hi(shots + 1 * SS + S_ICE), lo(shots + 1 * SS + S_ICE), 0
        .dw 80
        .db OP_POKE, hi(n_shots), lo(n_shots), 2
        .dw 80                  ; shard 0: lane 2, SHARD_RY above the ant
        .db OP_POKE, hi(shards + 0 * SHS + SH_LANE), lo(shards + 0 * SHS + SH_LANE), 2
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_X), lo(shards + 0 * SHS + SH_X), $00
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_X + 1), lo(shards + 0 * SHS + SH_X + 1), $00
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_Y), lo(shards + 0 * SHS + SH_Y), $5C
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_Y + 1), lo(shards + 0 * SHS + SH_Y + 1), $92
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_LIFE), lo(shards + 0 * SHS + SH_LIFE), $07
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_LIFE + 1), lo(shards + 0 * SHS + SH_LIFE + 1), $08
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_WEAR), lo(shards + 0 * SHS + SH_WEAR), $5A
        .dw 80
        .db OP_POKE, hi(shards + 0 * SHS + SH_WEAR + 1), lo(shards + 0 * SHS + SH_WEAR + 1), 0
        .dw 80                  ; shard 1: lane 2, SHARD_RX across
        .db OP_POKE, hi(shards + 1 * SHS + SH_LANE), lo(shards + 1 * SHS + SH_LANE), 2
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_X), lo(shards + 1 * SHS + SH_X), $03
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_X + 1), lo(shards + 1 * SHS + SH_X + 1), $4D
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_Y), lo(shards + 1 * SHS + SH_Y), $62
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_Y + 1), lo(shards + 1 * SHS + SH_Y + 1), $70
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_LIFE), lo(shards + 1 * SHS + SH_LIFE), $07
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_LIFE + 1), lo(shards + 1 * SHS + SH_LIFE + 1), $08
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_WEAR), lo(shards + 1 * SHS + SH_WEAR), $5A
        .dw 80
        .db OP_POKE, hi(shards + 1 * SHS + SH_WEAR + 1), lo(shards + 1 * SHS + SH_WEAR + 1), 0
        .dw 80                  ; shard 2: lane 3, 1/256 px inside SHARD_RY
        .db OP_POKE, hi(shards + 2 * SHS + SH_LANE), lo(shards + 2 * SHS + SH_LANE), 3
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_X), lo(shards + 2 * SHS + SH_X), $00
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_X + 1), lo(shards + 2 * SHS + SH_X + 1), $00
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_Y), lo(shards + 2 * SHS + SH_Y), $5C
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_Y + 1), lo(shards + 2 * SHS + SH_Y + 1), $93
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_LIFE), lo(shards + 2 * SHS + SH_LIFE), $07
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_LIFE + 1), lo(shards + 2 * SHS + SH_LIFE + 1), $08
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_WEAR), lo(shards + 2 * SHS + SH_WEAR), $5A
        .dw 80
        .db OP_POKE, hi(shards + 2 * SHS + SH_WEAR + 1), lo(shards + 2 * SHS + SH_WEAR + 1), 0
        .dw 80                  ; shard 3: lane 4, 1/256 px inside SHARD_RX
        .db OP_POKE, hi(shards + 3 * SHS + SH_LANE), lo(shards + 3 * SHS + SH_LANE), 4
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_X), lo(shards + 3 * SHS + SH_X), $03
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_X + 1), lo(shards + 3 * SHS + SH_X + 1), $4C
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_Y), lo(shards + 3 * SHS + SH_Y), $62
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_Y + 1), lo(shards + 3 * SHS + SH_Y + 1), $70
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_LIFE), lo(shards + 3 * SHS + SH_LIFE), $07
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_LIFE + 1), lo(shards + 3 * SHS + SH_LIFE + 1), $08
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_WEAR), lo(shards + 3 * SHS + SH_WEAR), $5A
        .dw 80
        .db OP_POKE, hi(shards + 3 * SHS + SH_WEAR + 1), lo(shards + 3 * SHS + SH_WEAR + 1), 0
        .dw 80
        .db OP_POKE, hi(n_shards), lo(n_shards), 4
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
