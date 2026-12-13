; Health bars (scenario bars), level 1: basic ants (55 HP at spawn here) out of the hill
; at stored y 100: A in lane 0 cut to 37 HP, B in lane 4 untouched, C in lane 2 raised to
; 3000 (above its spawn HP: never a bar); D emerging in lane 1, cut to 10 HP. A Gold
; dropped in lane 2 lands on C and is chewed. On tick 150 A and D are healed to 55; on
; tick 200 B is cut to 1.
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
        .db OP_ANT, AT_BASIC, 0, 100
        .dw 1
        .db OP_ANT, AT_BASIC, 4, 100
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 100
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 0
        .dw 1
        .db OP_HP, 0, 0, 37
        .dw 1
        .db OP_HP, 2, hi(3000), lo(3000)
        .dw 1
        .db OP_HP, 3, 0, 10
        .dw 1
        .db OP_MARBLE, IT_GOLD, 2, 40
        .dw 150
        .db OP_HP, 0, 0, 55
        .dw 150
        .db OP_HP, 3, 0, 55
        .dw 200
        .db OP_HP, 1, 0, 1
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
