; The glove with the marble table full (scenario glove-full), level 1: MARBLE_SLOTS (40)
; Shooters placed on tick 1, eight a lane from stored y 40, come to rest; the scenario picks
; one up, and on tick 130 the script places one more in lane 4, filling the table again.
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
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 130
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
