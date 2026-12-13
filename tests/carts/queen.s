; The Queen (free play, LEVEL_FREE): out of the hill in lane 2 at stored y 100, her brood
; timer poked to 5 (OP_POKE: it is T_BROOD + 1 from her spawn), so her first brood comes on
; tick 5. On tick 10 five mite packs (45) fill the table past ANTS_MAX and her timer is
; poked to 2: it runs out on tick 11 and waits. On tick 20 five mites lose their HP
; (OP_HP): they go that tick, leaving 44, and the brood comes on tick 21.
TEST_STATE = 1
TEST_LEVEL = 11                 ; LEVEL_FREE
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
test_script:
        .dw 1
        .db OP_CRUMB_T, $FF, $FF, 0
        .dw 1
        .db OP_ANT, AT_QUEEN, 0, 100
        .dw 1
        .db OP_POKE, hi(ants + A_BROOD), lo(ants + A_BROOD), 0
        .dw 1
        .db OP_POKE, hi(ants + A_BROOD + 1), lo(ants + A_BROOD + 1), 5
        .dw 10
        .db OP_ANT, AT_MITE, 0, 150
        .dw 10
        .db OP_ANT, AT_MITE, 1, 150
        .dw 10
        .db OP_ANT, AT_MITE, 3, 150
        .dw 10
        .db OP_ANT, AT_MITE, 4, 150
        .dw 10
        .db OP_ANT, AT_MITE, 0, 170
        .dw 10
        .db OP_POKE, hi(ants + A_BROOD), lo(ants + A_BROOD), 0
        .dw 10
        .db OP_POKE, hi(ants + A_BROOD + 1), lo(ants + A_BROOD + 1), 2
        .dw 20
        .db OP_HP, 4, 0, 0
        .dw 20
        .db OP_HP, 5, 0, 0
        .dw 20
        .db OP_HP, 6, 0, 0
        .dw 20
        .db OP_HP, 7, 0, 0
        .dw 20
        .db OP_HP, 8, 0, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
