; The bounce (the port's own rule: docs/rules.md, Where the port differs): a Gold in lane 0
; with no ants bounces off the rest line to Y_DROP_MIN and back; a Gold dropped on a boost
; in lane 1 bounces without its boost; a Steel in lane 2, under a basic ant, rises through
; it and falls back onto it from the top; a Gold in lane 3 on the rest line with an ant
; under it is held there, not bounced; a Glass in lane 4 bounces whole; a Gold placed under lane 2's Steel, once it is on the ant,
; rises through both.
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
        .db OP_MARBLE, IT_GOLD, 0, 160
        .dw 1
        .db OP_MARBLE, IT_BOOST, 1, 100
        .dw 1
        .db OP_MARBLE, IT_GOLD, 1, 80
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 120
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_STEEL, 2, 160
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 180
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_MARBLE, IT_GOLD, 3, 160
        .dw 1
        .db OP_MARBLE, IT_GLASS, 4, 160
        .dw 200
        .db OP_MARBLE, IT_GOLD, 2, 160
        .dw 5000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
