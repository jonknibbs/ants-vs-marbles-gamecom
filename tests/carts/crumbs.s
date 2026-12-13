; No crumbs to start with, and five crumbs landed at tick 1 (the falling-crumb timer off): one under the
; cursor (lane 2, at the highest drop), one in a tap's cell (lane 0, row 2), one in row 0 (lane 4), and two
; the cursor reaches by moving a lane (lanes 4 and 2). At tick 100 the count is set to 100,
; exactly a Shooter's cost. At tick 115 the cursor is parked at lane 2, y 100 (OP_CURSOR) and a
; crumb lands in lane 1 at y 44, which Left then reaches by moving the cursor to the highest drop.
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
        .db OP_CRUMBS, 0, 0, 0
        .dw 1
        .db OP_CRUMB, 2, 44, 0
        .dw 1
        .db OP_CRUMB, 0, 60, 0
        .dw 1
        .db OP_CRUMB, 4, 20, 0
        .dw 1
        .db OP_CRUMB, 4, 145, 0
        .dw 1
        .db OP_CRUMB, 2, 128, 0
        .dw 100
        .db OP_CRUMBS, 0, 100, 0
        .dw 115
        .db OP_CURSOR, 2, 100, 0
        .dw 115
        .db OP_CRUMB, 1, 44, 0
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
