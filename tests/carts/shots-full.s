; A full shot table (scenario shots-full), level 1: a basic ant (3000 HP) out of the hill
; at stored y 150 in each lane, and 35 Shooters, 7 a lane at 40, 55, ... 130, their fire
; timers wound so that all fire on their first tick: 35 shots for SHOT_SLOTS (32).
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
        .db OP_ANT, AT_BASIC, 0, 150
        .dw 1
        .db OP_HP, 0, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 1, 150
        .dw 1
        .db OP_HP, 1, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 2, 150
        .dw 1
        .db OP_HP, 2, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 3, 150
        .dw 1
        .db OP_HP, 3, hi(3000), lo(3000)
        .dw 1
        .db OP_ANT, AT_BASIC, 4, 150
        .dw 1
        .db OP_HP, 4, hi(3000), lo(3000)
        .dw 1                   ; marble 0
        .db OP_MARBLE, IT_SHOOTER, 0, 40
        .dw 1
        .db OP_POKE, hi(marbles + 0 * MS + M_T + 1), lo(marbles + 0 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 1
        .db OP_MARBLE, IT_SHOOTER, 0, 55
        .dw 1
        .db OP_POKE, hi(marbles + 1 * MS + M_T + 1), lo(marbles + 1 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 2
        .db OP_MARBLE, IT_SHOOTER, 0, 70
        .dw 1
        .db OP_POKE, hi(marbles + 2 * MS + M_T + 1), lo(marbles + 2 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 3
        .db OP_MARBLE, IT_SHOOTER, 0, 85
        .dw 1
        .db OP_POKE, hi(marbles + 3 * MS + M_T + 1), lo(marbles + 3 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 4
        .db OP_MARBLE, IT_SHOOTER, 0, 100
        .dw 1
        .db OP_POKE, hi(marbles + 4 * MS + M_T + 1), lo(marbles + 4 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 5
        .db OP_MARBLE, IT_SHOOTER, 0, 115
        .dw 1
        .db OP_POKE, hi(marbles + 5 * MS + M_T + 1), lo(marbles + 5 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 6
        .db OP_MARBLE, IT_SHOOTER, 0, 130
        .dw 1
        .db OP_POKE, hi(marbles + 6 * MS + M_T + 1), lo(marbles + 6 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 7
        .db OP_MARBLE, IT_SHOOTER, 1, 40
        .dw 1
        .db OP_POKE, hi(marbles + 7 * MS + M_T + 1), lo(marbles + 7 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 8
        .db OP_MARBLE, IT_SHOOTER, 1, 55
        .dw 1
        .db OP_POKE, hi(marbles + 8 * MS + M_T + 1), lo(marbles + 8 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 9
        .db OP_MARBLE, IT_SHOOTER, 1, 70
        .dw 1
        .db OP_POKE, hi(marbles + 9 * MS + M_T + 1), lo(marbles + 9 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 10
        .db OP_MARBLE, IT_SHOOTER, 1, 85
        .dw 1
        .db OP_POKE, hi(marbles + 10 * MS + M_T + 1), lo(marbles + 10 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 11
        .db OP_MARBLE, IT_SHOOTER, 1, 100
        .dw 1
        .db OP_POKE, hi(marbles + 11 * MS + M_T + 1), lo(marbles + 11 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 12
        .db OP_MARBLE, IT_SHOOTER, 1, 115
        .dw 1
        .db OP_POKE, hi(marbles + 12 * MS + M_T + 1), lo(marbles + 12 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 13
        .db OP_MARBLE, IT_SHOOTER, 1, 130
        .dw 1
        .db OP_POKE, hi(marbles + 13 * MS + M_T + 1), lo(marbles + 13 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 14
        .db OP_MARBLE, IT_SHOOTER, 2, 40
        .dw 1
        .db OP_POKE, hi(marbles + 14 * MS + M_T + 1), lo(marbles + 14 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 15
        .db OP_MARBLE, IT_SHOOTER, 2, 55
        .dw 1
        .db OP_POKE, hi(marbles + 15 * MS + M_T + 1), lo(marbles + 15 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 16
        .db OP_MARBLE, IT_SHOOTER, 2, 70
        .dw 1
        .db OP_POKE, hi(marbles + 16 * MS + M_T + 1), lo(marbles + 16 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 17
        .db OP_MARBLE, IT_SHOOTER, 2, 85
        .dw 1
        .db OP_POKE, hi(marbles + 17 * MS + M_T + 1), lo(marbles + 17 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 18
        .db OP_MARBLE, IT_SHOOTER, 2, 100
        .dw 1
        .db OP_POKE, hi(marbles + 18 * MS + M_T + 1), lo(marbles + 18 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 19
        .db OP_MARBLE, IT_SHOOTER, 2, 115
        .dw 1
        .db OP_POKE, hi(marbles + 19 * MS + M_T + 1), lo(marbles + 19 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 20
        .db OP_MARBLE, IT_SHOOTER, 2, 130
        .dw 1
        .db OP_POKE, hi(marbles + 20 * MS + M_T + 1), lo(marbles + 20 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 21
        .db OP_MARBLE, IT_SHOOTER, 3, 40
        .dw 1
        .db OP_POKE, hi(marbles + 21 * MS + M_T + 1), lo(marbles + 21 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 22
        .db OP_MARBLE, IT_SHOOTER, 3, 55
        .dw 1
        .db OP_POKE, hi(marbles + 22 * MS + M_T + 1), lo(marbles + 22 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 23
        .db OP_MARBLE, IT_SHOOTER, 3, 70
        .dw 1
        .db OP_POKE, hi(marbles + 23 * MS + M_T + 1), lo(marbles + 23 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 24
        .db OP_MARBLE, IT_SHOOTER, 3, 85
        .dw 1
        .db OP_POKE, hi(marbles + 24 * MS + M_T + 1), lo(marbles + 24 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 25
        .db OP_MARBLE, IT_SHOOTER, 3, 100
        .dw 1
        .db OP_POKE, hi(marbles + 25 * MS + M_T + 1), lo(marbles + 25 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 26
        .db OP_MARBLE, IT_SHOOTER, 3, 115
        .dw 1
        .db OP_POKE, hi(marbles + 26 * MS + M_T + 1), lo(marbles + 26 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 27
        .db OP_MARBLE, IT_SHOOTER, 3, 130
        .dw 1
        .db OP_POKE, hi(marbles + 27 * MS + M_T + 1), lo(marbles + 27 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 28
        .db OP_MARBLE, IT_SHOOTER, 4, 40
        .dw 1
        .db OP_POKE, hi(marbles + 28 * MS + M_T + 1), lo(marbles + 28 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 29
        .db OP_MARBLE, IT_SHOOTER, 4, 55
        .dw 1
        .db OP_POKE, hi(marbles + 29 * MS + M_T + 1), lo(marbles + 29 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 30
        .db OP_MARBLE, IT_SHOOTER, 4, 70
        .dw 1
        .db OP_POKE, hi(marbles + 30 * MS + M_T + 1), lo(marbles + 30 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 31
        .db OP_MARBLE, IT_SHOOTER, 4, 85
        .dw 1
        .db OP_POKE, hi(marbles + 31 * MS + M_T + 1), lo(marbles + 31 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 32
        .db OP_MARBLE, IT_SHOOTER, 4, 100
        .dw 1
        .db OP_POKE, hi(marbles + 32 * MS + M_T + 1), lo(marbles + 32 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 33
        .db OP_MARBLE, IT_SHOOTER, 4, 115
        .dw 1
        .db OP_POKE, hi(marbles + 33 * MS + M_T + 1), lo(marbles + 33 * MS + M_T + 1), T_FIRE - 1
        .dw 1                   ; marble 34
        .db OP_MARBLE, IT_SHOOTER, 4, 130
        .dw 1
        .db OP_POKE, hi(marbles + 34 * MS + M_T + 1), lo(marbles + 34 * MS + M_T + 1), T_FIRE - 1
        .dw 30000
        .db OP_END, 0, 0, 0
        .bank $24
        .org $4000
sheet:  .incbin "../../src/sheet.bin"
