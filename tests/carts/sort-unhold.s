; sort_marbles after the glove's B (scenario sort-unhold): a Gold rests on the rest line in
; lane 0; another lands on a 3000 HP basic ant in lane 3 and is held there. The lane-0 Gold
; is picked up and put back as it was (B): last in order[], lowest on the board, and
; nothing moves after, so only unhold's flag (lanes_stale bit 2) gets it sorted.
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
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_MARBLE, IT_GOLD, 0, 160
        .dw 1
        .db OP_MARBLE, IT_GOLD, 3, 100
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 120
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
