; A jumper (3000 HP) in lane 2 at stored y 184 (the original's 680) climbs to a Steel resting
; on the bottom line, leaps it (updates 78-114, as golden run jump_shooter), then meets a
; second Steel dropped at tick 120 and chews it: one jump only.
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
        .db OP_ANT, AT_JUMPER, 2, 184
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 128
        .dw 120
        .db OP_MARBLE, IT_STEEL, 2, 44
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
