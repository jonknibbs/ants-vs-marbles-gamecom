; ANTS VS MARBLES: the rules in play. One tick of the board in the original's order
; (docs/rules.md, "One tick, in order"), placing items, and the test script.
;
; Assembled in bank $20 (MMU2, 4000-5FFF, mapped for as long as the game runs) after
; game.s's code; at the end it goes back to bank $21 after game.s's data, where tables.s
; follows. The record layouts (A_*, M_*, S_*) and the tables in RAM are in game.s.
;
; Register use: these routines may change any register unless their comment says
; otherwise. Loops keep their record pointer in rr12 (ants) or rr10 (marbles) and their
; count in r15; helpers that say "keeps" leave those alone.

        .bank $20
        .org code20_end

; acc (r4 high .. r7 low) += reg x m << 8k, for the random number generator's multiply.
        .macro mac reg, m, k
        .if (\m) != 0
        clr r8
        mov r9, \reg
        mult rr8, #\m
        .if (\k) == 0
        add r7, r9
        adc r6, r8
        adc r5, #0
        adc r4, #0
        .endif
        .if (\k) == 1
        add r6, r9
        adc r5, r8
        adc r4, #0
        .endif
        .if (\k) == 2
        add r5, r9
        adc r4, r8
        .endif
        .if (\k) == 3
        add r4, r9
        .endif
        .endif
        .endm

; ================================================================= one tick
; Phases 1-10 of the original's updateGame; game.s has counted play_ticks (phase 1).
sim_tick:
        call glove_tick         ; 1: the glove's cooldown, unless a marble is held
        farcall update_shards   ; 2 (bank $26)
        farcall eater_tick      ; 3 (bank $26)
        farcall cool_down       ; 4: item cooldowns, the falling-crumb timer, then spawns
        call crumb_timer        ; whose time has come
        call run_script
        call run_sched
        mov r0, lanes_stale     ; the ants of each lane, for phases 5-7, if they changed
        bbc r0, #0, .lanes
        farcall lane_ants       ; (bank $26)
.lanes:
        call update_marbles     ; 5
        farcall update_shots    ; 6
        call update_ants        ; 7, with the lose check
        farcall remove_ants     ; 8
        farcall update_drops    ; 9
        mov r0, n_ants          ; 10: won once the schedule is done and no ant is left
        cmp r0, #0
        br nz, .live
        mov r0, sched_done
        cmp r0, #0
        br z, .live
        mov r0, #1
        mov won_flag, r0
.live:  mov r0, n_ants          ; the status block's counts
        mov ants_alive, r0
        mov r0, n_sched
        mov r1, sched_i
        sub r0, r1
        mov ants_left, r0
        .if TEST_SCRIPT
        farcall run_snaps
        .endif
        ret

; Phase 4, after the falling-crumb timer: each scheduled ant whose time has passed spawns
; in a lane drawn now (one draw, then spawn_ant's). The last one done, the schedule is.
; Clobbers r0-r9 and what spawn_ant does.
; Free play's time is FREE_SCHEDULE's and its type sched's byte (build_free), its lane not
; kept.
run_sched:
        mov r0, sched_i
        mov r1, n_sched
        cmp r0, r1
        br nc, .end
        clr r2
        mov r3, r0
        mov r4, lv_flags
        bbs r4, #LVB_FREE, .free
        sll r3
        sll r3
        addw rr2, #sched
        movw rr0, SC_T(rr2)
        br .when
.free:  movw rr6, rr2
        sll r7                  ; i x 2 (i < FREE_N)
        addw rr6, #FREE_SCHEDULE
        movw rr0, @rr6
        and r0, #$7F            ; bit 15: an extra
        addw rr2, #sched - SC_TYPE      ; SC_TYPE(rr2): its type
.when:  movw rr4, play_ticks    ; play_ticks > its time: now
        cmpw rr0, rr4
        br nc, .done
        pushw rr2
        mov r0, #LANES
        call rand_n
        popw rr2
        mov r1, r0
        mov r4, lv_flags
        bbs r4, #LVB_FREE, .sp
        mov SC_LANE(rr2), r0
.sp:    mov r0, sched_i
        inc r0
        mov sched_i, r0
        mov r0, SC_TYPE(rr2)
        call spawn_ant
        br run_sched
.end:   cmp r1, #0              ; a schedule, all spawned
        br z, .done
        mov r0, #1
        mov sched_done, r0
.done:  ret

; ================================================================= ants
; rr12 -> ant r0. Keeps r0.
ant_at: clr r12
        mov r13, r0
        mult rr12, #AS
        addw rr12, #ants
        ret

; rr10 -> marble r0. Keeps r0.
marble_at:
        clr r10
        mov r11, r0
        mult rr10, #MS
        addw rr10, #marbles
        ret

; Spawn an ant of type r0 in lane r1: a pack of ANT_PACK[type], about T_PACK ticks apart, each
; emerging from the hill. Each takes two random numbers, as in the original. The Queen goes
; in the middle lane (2, whatever r1 is), her brood timer set, and takes none.
spawn_ant:
        cmp r0, #AT_QUEEN
        br nz, .type
        mov r1, #QUEEN_LANE
.type:  mov sp_type, r0
        mov r0, lanes_stale
        or r0, #1
        mov lanes_stale, r0
        mov r0, sp_type
        mov sp_lane, r1
        clr r2
        mov r3, r0
        addw rr2, #ANT_PACK
        mov r0, @rr2
        mov sp_count, r0
        clr r0
        mov sp_k, r0
.one:   mov r0, n_ants
        cmp r0, #ANT_SLOTS
        br c, .room
        mov r0, #ERR_ANTS_FULL
        mov error, r0
        ret
.room:  call ant_at
        inc r0
        mov n_ants, r0
        movw rr8, rr12          ; clear the record
        mov r1, #AS
        clr r0
.clr:   mov (rr8)+, r0
        dbnz r1, .clr
        mov r0, sp_type
        mov A_TYPE(rr12), r0
        mov r0, sp_lane
        mov A_LANE(rr12), r0
        call pack_x             ; A_X
        call ant_hp             ; A_HP, A_ARMOR
        mov r0, sp_type         ; emergence: from, to, and y = from
        clr r2
        mov r3, r0
        sll r3
        movw rr4, rr2
        addw rr2, #ANT_EMERGE_FROM
        movw rr0, @rr2
        movw A_FROM(rr12), rr0
        mov A_Y(rr12), r0
        mov A_Y + 1(rr12), r1
        addw rr4, #ANT_EMERGE_TO
        movw rr0, @rr4
        movw A_TO(rr12), rr0
        clr r0                  ; A_T = -round(k x 13.2): a pack member waits its turn
        mov r1, sp_k
        mult rr0, #T_PACK_5     ; (k x 66 + 2) / 5 (k x 66 / 5 is never a half)
        addw rr0, #2
        div rr0, #5
        movw rr2, #0
        subw rr2, rr0
        movw A_T(rr12), rr2
        mov r0, #1 << AF_EMERGE
        mov A_FLAGS(rr12), r0
        mov r0, sp_type         ; diggers dig twice
        cmp r0, #AT_DIGGER
        br nz, .nodig
        mov r0, #DIGS
        mov A_DIGS(rr12), r0
        br .rand
.nodig: cmp r0, #AT_QUEEN       ; the Queen: her first brood in T_BROOD (the original's
        br nz, .rand            ; float countdown takes a tick more), no random numbers
        movw rr0, #T_BROOD + 1
        movw A_BROOD(rr12), rr0
        br .k
.rand:  call random             ; animationPhase: drawn only, but it takes a number
        mov r0, #T_SPIT_FIRST   ; the first spit: T_SPIT_FIRST + 1 + rand x T_SPIT_FIRST,
        call rand_n             ; the ticks the original's 1 + rand s takes (it spits on
        add r0, #T_SPIT_FIRST + 1       ; the tick its timer reaches 0)
        mov A_SPIT(rr12), r0
.k:     mov r0, sp_k
        inc r0
        mov sp_k, r0
        mov r1, sp_count
        cmp r0, r1
        jmp c, .one
        ret

; A_X of the pack member sp_k of sp_count: 2-5 alternate -/+PACK_DX2, 6 or more go
; -PACK_DX3, 0, +PACK_DX3 (the original's (k % 3) - 1).
pack_x: mov r0, sp_count
        movw rr2, #0
        cmp r0, #2
        br c, .set              ; alone: in the middle
        mov r1, sp_k
        cmp r0, #6
        br nc, .three
        movw rr2, #PACK_DX2
        bbs r1, #0, .set        ; odd: right
        movw rr2, #-PACK_DX2
        br .set
.three: cmp r1, #3              ; k % 3
        br c, .m
        sub r1, #3
        br .three
.m:     cmp r1, #1
        br z, .set              ; 1: the middle
        movw rr2, #PACK_DX3     ; 2: right
        cmp r1, #2
        br z, .set
        movw rr2, #-PACK_DX3    ; 0: left
.set:   movw A_X(rr12), rr2
        ret

; A_HP and A_ARMOR for an ant of type sp_type: the campaign's HP for this level
; (CAMPAIGN_HP), or the type's full HP where that is 0 (free-play types).
ant_hp: mov r0, level
        dec r0
        clr r2
        mov r3, r0
        mult rr2, #(AT_BOSS + 1) * 3
        mov r0, sp_type
        clr r4
        mov r5, r0
        mult rr4, #3
        addw rr2, rr4
        addw rr2, #CAMPAIGN_HP
        mov r0, sp_type
        cmp r0, #AT_BOSS + 1
        br nc, .full            ; the Queen: not in the table
        mov r0, @rr2
        mov r1, 1(rr2)
        mov r4, 2(rr2)
        mov r5, r0
        or r5, r1
        or r5, r4
        br z, .full
        mov A_HP(rr12), r0
        mov A_HP + 1(rr12), r1
        mov A_HP + 2(rr12), r4
        br .armor
.full:  mov r0, sp_type
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #ANT_HP
        movw rr0, @rr2
        mov A_HP(rr12), r0
        mov A_HP + 1(rr12), r1
.armor: mov r0, sp_type
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #ANT_ARMOR
        mov r0, 1(rr2)          ; armor is at most 150: the low byte
        mov A_ARMOR(rr12), r0
        ret

; ----------------------------------------------------------------- the ants' phase
update_ants:
        movw rr12, #ants
        mov r0, n_ants
        mov r15, r0
.loop:  cmp r15, #0
        br z, .done
        call ant_tick
        addw rr12, #AS
        dec r15
        br .loop
.done:  ret

; One ant's tick (rr12). Keeps rr12, and r15 but for the Queen's brood (queen_tick).
ant_tick:
        mov r0, A_HP(rr12)      ; no HP left: nothing (ant_alive, inline)
        mov r1, A_HP + 1(rr12)
        or r0, r1
        mov r1, A_HP + 2(rr12)
        or r0, r1
        br nz, .live
        ret
.live:  mov r0, A_SLOW(rr12)    ; the slow and flash timers
        cmp r0, #0
        br z, .s
        dec r0
        mov A_SLOW(rr12), r0
.s:     mov r0, A_FLASH(rr12)
        cmp r0, #0
        br z, .f
        dec r0
        mov A_FLASH(rr12), r0
.f:     mov r0, A_FLAGS(rr12)
        bbc r0, #AF_EMERGE, .out
        jmp emerge_tick         ; emerging: nothing else, not even the lose check
.out:   bbc r0, #AF_TRAVERSE, .walk
        bbs r0, #AF_DIG, .dig   ; digging or jumping: nothing else, not even the lose check
        jmp jump_tick
.dig:   jmp dig_tick
.walk:  mov r0, A_TYPE(rr12)
        cmp r0, #AT_QUEEN
        br nz, .ant
        farcall queen_tick      ; the Queen: every lane (bank $26)
        jmp .lose
.ant:   movw rr8, #D_CONTACT    ; a marble within reach above: chew it, or jump it
        call marble_ahead
        br z, .climb
        mov r0, A_TYPE(rr12)
        cmp r0, #AT_JUMPER
        br nz, .digr
        mov r0, A_FLAGS(rr12)   ; a jumper's first marble: jump it instead
        bbs r0, #AF_JUMPED, .chewj
        jmp jump_start
.digr:  cmp r0, #AT_DIGGER      ; a digger with digs left burrows under it instead
        br nz, .chew
        mov r1, A_DIGS(rr12)
        cmp r1, #0
        br z, .chew
        jmp dig_start
.chewj: mov r0, A_TYPE(rr12)
.chew:  ; marble HP -= ANT_DPT[type] (1/256 HP)
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #ANT_DPT
        movw rr0, @rr2
        mov r2, r1
        mov r1, r0
        clr r0
        movw rr6, rr10
        addw rr6, #M_HP
        call sub_hp
        br .lose
.climb: mov r0, A_TYPE(rr12)    ; a spitter with a marble in D_SPIT stops there and spits
        cmp r0, #AT_SPITTER
        br nz, .move
        movw rr8, #D_SPIT
        call marble_ahead
        br z, .spat
        call spit
        br .lose
.spat:  mov r0, #AT_SPITTER
.move:  clr r2                  ; y -= speed, halved while slowed
        mov r3, r0
        sll r3
        addw rr2, #ANT_SPDC     ; free play's speeds are ANT_SPD's
        mov r4, lv_flags
        bbc r4, #LVB_FREE, .spd
        addw rr2, #ANT_SPD - ANT_SPDC
.spd:   movw rr0, @rr2
        mov r4, A_SLOW(rr12)
        cmp r4, #0
        br z, .full
        srl r0
        rrc r1
.full:  mov r4, A_Y + 2(rr12)
        sub r4, r1
        mov A_Y + 2(rr12), r4
        mov r4, A_Y + 1(rr12)
        sbc r4, r0
        mov A_Y + 1(rr12), r4
        mov r4, A_Y(rr12)
        sbc r4, #0
        mov A_Y(rr12), r4
.lose:  mov r0, A_Y(rr12)       ; above the lose line: the game is lost
        cmp r0, #hi(Y_LOSE)
        br c, .lost
        br nz, .ok
        mov r0, A_Y + 1(rr12)
        cmp r0, #lo(Y_LOSE)
        br nc, .ok
.lost:  mov r0, #1
        mov lost_flag, r0
.ok:    ret

; A spitter (rr12) with a marble (rr10) in range and none in reach to chew: its timer
; counts down, and at 0 it spits (the original's updateSpitter): the marble takes DMG_SPIT
; and its poison starts again at T_POISON, and the timer at T_SPIT. Keeps rr12, r15.
spit:   mov r0, A_SPIT(rr12)
        dec r0
        br z, .spit
        mov A_SPIT(rr12), r0
        ret
.spit:  mov r0, #T_SPIT
        mov A_SPIT(rr12), r0
        mov r0, #T_POISON
        mov M_POISON(rr10), r0
        clr r0
        mov r1, #DMG_SPIT
        clr r2
        movw rr6, rr10
        addw rr6, #M_HP
        jmp sub_hp

; Z clear if the ant at rr12 has HP left. Uses r0, r1.
ant_alive:
        mov r0, A_HP(rr12)
        mov r1, A_HP + 1(rr12)
        or r0, r1
        mov r1, A_HP + 2(rr12)
        or r0, r1
        ret

; One tick of emergence: y eases from A_FROM to A_TO over T_EMERGE ticks (smoothstep, the
; EASE57 table), after waiting while A_T < 0. The Queen's takes T_EMERGE_Q (EASE108): on
; tick T_EMERGE_Q she is at A_TO, still emerging, and she is out on the next (the
; original's float progress reaches 1 a tick late). Keeps rr12, r15.
emerge_tick:
        movw rr0, A_T(rr12)
        incw rr0
        movw A_T(rr12), rr0
        bbs r0, #7, .wait       ; still waiting its turn in the pack
        cmpw rr0, #0
        br z, .wait
        mov r2, A_TYPE(rr12)
        cmp r2, #AT_QUEEN
        br z, .queen
        cmpw rr0, #T_EMERGE
        br nc, .end
        movw rr4, #EASE57 - 2   ; ease = EASE57[t - 1]
.ease:  sll r1
        rlc r0
        addw rr0, rr4
        movw rr2, @rr0
        br lerp_y
.queen: farcall queen_emerge     ; her table is in bank $26
.wait:  ret
.end:   mov r2, #~(1 << AF_EMERGE)
        br lerp_end

; A jumper meets its first marble (ant_tick: r0 its flags): it leaps D_JUMP up its lane over
; T_JUMP ticks, starting from here next tick, and does nothing else this tick (the
; original's startTraversal). Keeps rr12, r15.
jump_start:
        or r0, #(1 << AF_JUMPED) | (1 << AF_TRAVERSE)
        mov A_FLAGS(rr12), r0
        clr r0
        clr r1
        movw A_T(rr12), rr0
        mov r0, A_Y(rr12)       ; from = y (8.8), to = from - D_JUMP
        mov r1, A_Y + 1(rr12)
        movw A_FROM(rr12), rr0
        subw rr0, #D_JUMP
        movw A_TO(rr12), rr0
        ret

; One tick of a jump: y moves linearly from A_FROM to A_TO over T_JUMP ticks (JUMP_EASE).
; Keeps rr12, r15.
jump_tick:
        movw rr0, A_T(rr12)
        incw rr0
        movw A_T(rr12), rr0
        cmpw rr0, #T_JUMP
        br nc, .end
        decw rr0                ; ease = JUMP_EASE[t - 1]
        sll r1
        rlc r0
        addw rr0, #JUMP_EASE
        movw rr2, @rr0
        br lerp_y
.end:   mov r2, #~(1 << AF_TRAVERSE)
        br lerp_end

; y = A_FROM - (A_FROM - A_TO) x rr2 (a 0.16 fraction): emergence and jumps. Keeps rr12,
; r15.
lerp_y: movw rr0, A_FROM(rr12)  ; |delta| = from - to (it rises: y falls)
        movw rr4, A_TO(rr12)
        subw rr0, rr4
        call mul16              ; r4:r5:r6:r7 = |delta| x ease, 8.24
        mov r0, A_FROM + 1(rr12)        ; y = from (8.16) - product >> 8
        clr r1
        sub r1, r6
        sbc r0, r5
        mov r2, A_FROM(rr12)
        sbc r2, r4
        mov A_Y(rr12), r2
        mov A_Y + 1(rr12), r0
        mov A_Y + 2(rr12), r1
        ret

; The end of emergence or a jump: y = A_TO, climbing from the next tick; the flags ANDed
; with r2. Keeps rr12, r15.
lerp_end:
        movw rr0, A_TO(rr12)
        mov A_Y(rr12), r0
        mov A_Y + 1(rr12), r1
        clr r0
        mov A_Y + 2(rr12), r0
        mov r0, A_FLAGS(rr12)
        and r0, r2
        mov A_FLAGS(rr12), r0
        ret

; A digger meets a marble with digs left (ant_tick: r1 its digs, r0 its type): it burrows
; D_DIG up its lane (to Y_DIG_TOP at most) over T_DIG ticks, under the marble, starting from
; here next tick, and does nothing else this tick (the original's startTraversal). While it
; digs, marbles, shots, bombs and shards pass it by. Keeps rr12, r15.
dig_start:
        dec r1
        mov A_DIGS(rr12), r1
        mov r0, A_FLAGS(rr12)
        or r0, #(1 << AF_DIG) | (1 << AF_TRAVERSE)
        mov A_FLAGS(rr12), r0
        clr r0
        clr r1
        movw A_T(rr12), rr0
        mov r0, A_Y(rr12)       ; from = y (8.8), to = max(Y_DIG_TOP, from - D_DIG) <= from
        mov r1, A_Y + 1(rr12)
        movw A_FROM(rr12), rr0
        subw rr0, #D_DIG
        br c, .top
        cmpw rr0, #Y_DIG_TOP
        br nc, .to
.top:   movw rr0, #Y_DIG_TOP       ; past the lose line already (from < Y_DIG_TOP): it
        movw rr2, A_FROM(rr12)  ; stays put (the original eases down under 1 px)
        cmpw rr2, rr0
        br nc, .to
        movw rr0, rr2
.to:    movw A_TO(rr12), rr0
        ret

; One tick of a dig: y moves linearly from A_FROM to A_TO, t / T_DIG of the way (0.16,
; rounded), for T_DIG ticks; on tick T_DIG + 1 it is at A_TO and walks from the next (the
; original's float progress reaches 1 a tick late). Keeps rr12, r15.
dig_tick:
        movw rr0, A_T(rr12)
        incw rr0
        movw A_T(rr12), rr0
        cmpw rr0, #T_DIG
        br nc, .end
        movw rr4, rr0           ; (t x 65536 + T_DIG / 2) / T_DIG
        movw rr6, #T_DIG / 2
        movw rr8, #T_DIG
        call div32
        movw rr2, rr6
        jmp lerp_y
.end:   br nz, .out             ; tick T_DIG: at A_TO, still digging
        mov r2, #$FF
        jmp lerp_end
.out:   mov r2, #~((1 << AF_TRAVERSE) | (1 << AF_DIG))
        jmp lerp_end

; rr10 = the nearest marble above the ant at rr12 in its lane, closer than rr8 (8.8); Z
; set if there is none. "Nearest" is the largest y; a tie keeps the first. Keeps rr12,
; r15; uses r0-r7.
MA_SLACK = 7
marble_ahead:
        clr r10
        clr r11
        mov r0, A_LANE(rr12)
        call marble_head        ; rr2 -> each marble of the lane
        mov r1, A_Y(rr12)       ; whole px first: ant - marble must be 0..hi(rr8) + 1
        mov r7, r8
        add r7, #2
.m:     cmpw rr2, #0
        br z, .done
        mov r0, r1
        sub r0, M_Y(rr2)
        br c, .next
        cmp r0, r7
        br c, .near
        sub r0, r7              ; well past reach: the rest of the list (higher up, give or
        cmp r0, #MA_SLACK       ; take the tick's moves since the sort) is out of reach too
        br nc, .done
        br .next
.near:
        call ant_minus_marble   ; r4:r5:r6 = ant y - marble y; C if the marble is below
        br c, .next
        mov r0, r4
        or r0, r5
        or r0, r6
        br z, .next             ; level with the ant: not ahead
        cmp r4, r8              ; the distance (8.8) < rr8?
        br c, .in
        br nz, .next
        cmp r5, r9
        br nc, .next
.in:    cmpw rr10, #0
        br z, .take
        mov r0, M_Y(rr2)        ; lower (larger y) than the best so far?
        mov r4, M_Y(rr10)
        cmp r0, r4
        br c, .next
        br nz, .take
        mov r0, M_Y + 1(rr2)
        mov r4, M_Y + 1(rr10)
        cmp r0, r4
        br c, .next
        br nz, .take
        mov r0, M_Y + 2(rr2)
        mov r4, M_Y + 2(rr10)
        cmp r0, r4
        br c, .next
        br nz, .take
        cmpw rr2, rr10          ; level: the first in the table (the list is in sort order,
        br nc, .next            ; and marbles moved since the sort)
.take:  movw rr10, rr2
.next:  movw rr4, M_NEXT(rr2)
        movw rr2, rr4
        br .m
.done:  cmpw rr10, #0
        ret

; r4:r5:r6 = y of the ant at rr12 - y of the marble at rr2 (8.16); C set if negative.
; Uses r0.
ant_minus_marble:
        mov r4, A_Y(rr12)
        mov r5, A_Y + 1(rr12)
        mov r6, A_Y + 2(rr12)
        mov r0, M_Y + 2(rr2)
        sub r6, r0
        mov r0, M_Y + 1(rr2)
        sbc r5, r0
        mov r0, M_Y(rr2)
        sbc r4, r0
        ret

; ================================================================= marbles
; Phase 5: every marble, lowest first (largest y; a tie in table order), then the dead go.
update_marbles:
        farcall ant_spans       ; each lane's ant y range, for contact_ants (bank $26)
        farcall sort_marbles    ; (bank $26)
        mov r0, lanes_stale     ; the lane lists follow order[] when it changed
        bbc r0, #1, .lanes
        call lane_marbles
.lanes:
        movw rr2, #q_last       ; no held marble in any lane yet
        clr r0
        mov r1, #4 * LANES
.qz:    mov (rr2)+, r0
        dbnz r1, .qz
        movw rr2, #order        ; rr2 -> order[i], kept on the stack through the tick
        mov r0, n_marbles
        mov r15, r0
.loop:  cmp r15, #0
        br z, .dead
        mov r0, (rr2)+
        pushw rr2
        call marble_at
        pushw rr10
        call marble_tick
        popw rr10
        mov r0, M_FLAGS(rr10)   ; held up: its lane's record (contact_queue)
        bbc r0, #MF_HELD, .nq
        call queue_note
.nq:    popw rr2
        dec r15
        br .loop
.dead:  movw rr10, #marbles     ; no HP left: gone, a Bomb not yet exploded exploding first
        mov r0, n_marbles
        mov r15, r0
        clr r14
.d:     cmp r15, #0
        br z, .go
        mov r0, M_HP(rr10)
        mov r1, M_HP + 1(rr10)
        or r0, r1
        mov r1, M_HP + 2(rr10)
        or r0, r1
        br nz, .n
        mov r0, M_TYPE(rr10)
        cmp r0, #IT_BOMB
        br nz, .kill
        mov r0, M_FUSE(rr10)
        cmp r0, #0
        br z, .kill
        farcall explode
.kill:  mov r0, #$FF
        mov M_TYPE(rr10), r0
        inc r14
.n:     addw rr10, #MS
        dec r15
        br .d
.go:    cmp r14, #0
        br nz, purge_marbles
        mov r0, lanes_stale     ; a ramp moved a marble: the ants' phase needs the lanes
        bbs r0, #1, .ramp       ; as they are now
        ret
.ramp:  jmp lane_marbles

; Take every marble whose M_TYPE is $FF off the table: order[] keeps its order, renumbered,
; and the lane lists are made again. Uses r0-r9.
purge_marbles:
        movw rr2, #marbles      ; remap[i] = i's index after compaction, $FF if it goes
        movw rr4, #remap
        mov r0, n_marbles
        clr r1                  ; the next new index
.r:     cmp r0, #0
        br z, .o
        mov r6, M_TYPE(rr2)
        cmp r6, #$FF
        br z, .rgo
        mov r6, r1
        inc r1
.rgo:   mov (rr4)+, r6
        addw rr2, #MS
        dec r0
        br .r
.o:     movw rr2, #order        ; order[] keeps its order, less the dead, renumbered
        movw rr4, #order
        mov r0, n_marbles
.oi:    cmp r0, #0
        br z, .c
        mov r6, (rr2)+
        clr r8
        mov r9, r6
        addw rr8, #remap
        mov r6, @rr8
        cmp r6, #$FF
        br z, .on
        mov (rr4)+, r6
.on:    dec r0
        br .oi
.c:     movw rr2, #marbles
        mov r0, n_marbles
        mov r1, #MS
        call compact
        mov n_marbles, r0
        jmp lane_marbles        ; the ants' phase walks the lanes as they are now

; ----------------------------------------------------------------- lane lists
; Each lane's records as a list linked by address through A_NEXT / M_NEXT (0 at the end),
; from a_head / m_head, so a check walks one lane, not the whole table: the sim's time
; grows with the board's ants and marbles, not with their product. Made by pushing each
; record onto the front of its lane's list, last first, so a lane keeps the source order.
; A walk: rr = the head; loop while rr != 0; step with movw rr4, A_NEXT(rr) / movw rr, rr4.

; The marbles of each lane, in order[]'s order (lowest first when it was sorted). Uses
; r0-r5, rr10, r14.
lane_marbles:
        mov r0, lanes_stale
        and r0, #~2
        mov lanes_stale, r0
        clr r0
        movw rr2, #m_head
        mov r1, #2 * LANES
.h:     mov (rr2)+, r0
        dbnz r1, .h
        mov r0, n_marbles
        mov r14, r0
.k:     cmp r14, #0
        br z, .done
        dec r14
        movw rr2, #order        ; r0 = order[i]
        add r3, r14
        adc r2, #0
        mov r0, @rr2
        call marble_at
        clr r2
        mov r3, M_LANE(rr10)
        sll r3
        addw rr2, #m_head
        movw rr4, @rr2
        movw M_NEXT(rr10), rr4
        movw rr4, rr10
        movw @rr2, rr4
        br .k
.done:  ret

; rr12 = the first ant in lane r0 (0: none). Uses rr2, rr4.
ant_head:
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #a_head
        movw rr4, @rr2
        movw rr12, rr4
        ret

; rr2 = the first marble in lane r0 (0: none). Uses rr4.
marble_head:
        clr r4
        mov r5, r0
        sll r5
        addw rr4, #m_head
        movw rr2, @rr4
        ret

; One marble's tick (rr10). Keeps r15.
marble_tick:
        movw rr0, M_T(rr10)     ; its ability timer, stopping at FFFF
        incw rr0
        br nz, .t
        decw rr0
.t:     movw M_T(rr10), rr0
        mov r0, M_POISON(rr10)  ; poisoned: DPT_POISON a tick while it lasts
        cmp r0, #0
        br z, .p
        dec r0
        mov M_POISON(rr10), r0
        clr r0
        clr r1
        mov r2, #DPT_POISON
        movw rr6, rr10
        addw rr6, #M_HP
        call sub_hp
.p:     mov r0, M_FLAGS(rr10)   ; not touching or held up until found so this tick
        and r0, #~((1 << MF_TOUCH) | (1 << MF_HELD))
        mov M_FLAGS(rr10), r0
        clr r14                 ; r14 = blocked
        mov r0, M_VY(rr10)
        bbs r0, #7, .move       ; rising: nothing blocks it
        .if TEST_SCRIPT == 2
        mov r0, M_Y(rr10)       ; the golden runs (tools/golden.py): the original's rest line,
        cmp r0, #hi(Y_REST)     ; blocked and held up there, no bounce
        br c, .ants
        inc r14
        mov r0, M_FLAGS(rr10)
        or r0, #1 << MF_HELD
        mov M_FLAGS(rr10), r0
.ants:
        .endif
        call contact_ants
        mov r0, M_FLAGS(rr10)
        bbs r0, #MF_HELD, .move
        call contact_queue
        cmp r14, #0
        br nz, .move
        mov r0, M_Y(rr10)       ; at the rest line with nothing stopping it: it bounces
        cmp r0, #hi(Y_REST)     ; (the port's own rule: docs/rules.md)
        br c, .move
        call bounce
.move:  call move_marble
        mov r0, n_pieces        ; track pieces: with none, not even the call
        cmp r0, #0
        br z, .ab
        call track_tick
.ab:    jmp ability

; The marble at rr10 bounces off the rest line, back up to Y_DROP_MIN (V_BOUNCE, rising):
; its boost lost, falling again with no fall yet, so its fall back down counts from the top.
; Uses r0.
BOUNCE_UP = $1000000 - V_BOUNCE ; -V_BOUNCE, 8.16 signed
bounce:
        mov r0, #BOUNCE_UP >> 16
        mov M_VY(rr10), r0
        mov r0, #(BOUNCE_UP >> 8) & $FF
        mov M_VY + 1(rr10), r0
        mov r0, #BOUNCE_UP & $FF
        mov M_VY + 2(rr10), r0
        clr r0
        mov M_DIST(rr10), r0
        mov M_DIST + 1(rr10), r0
        mov M_DIST + 2(rr10), r0
        mov r0, M_FLAGS(rr10)
        and r0, #~(1 << MF_BOOST)
        or r0, #1 << MF_FALL
        mov M_FLAGS(rr10), r0
        ret

; Every ant this marble rests on: blocked, touching and held up, and the first one it
; falls onto takes the drop damage. Sets r14. Keeps rr10, r15.
contact_ants:
        mov r7, M_Y(rr10)       ; whole px first: ant - marble must be 0..hi(D_CONTACT) + 1
        clr r2                  ; none of the lane's ants can be (ant_spans): no walk
        mov r3, M_LANE(rr10)
        addw rr2, #a_ymax
        mov r0, @rr2
        cmp r0, r7
        jmp c, .done            ; every ant above the marble
        subw rr2, #a_ymax - a_ymin
        mov r0, @rr2
        sub r0, r7
        br c, .walk             ; some above, some at or below
        cmp r0, #hi(D_CONTACT) + 2
        jmp nc, .done           ; every ant too far below
.walk:  mov r0, M_LANE(rr10)
        call ant_head           ; rr12 -> each ant of the lane
        br .a
.r7:    mov r7, M_Y(rr10)       ; drop_damage and sub_hp use r7
.next:  movw rr4, A_NEXT(rr12)  ; the next ant (up here, in reach of the tests' branches)
        movw rr12, rr4
.a:     cmpw rr12, #0
        jmp z, .done
        mov r0, A_Y(rr12)
        sub r0, r7
        br c, .next
        cmp r0, #hi(D_CONTACT) + 2
        br nc, .next
        mov r0, A_FLAGS(rr12)
        and r0, #(1 << AF_EMERGE) | (1 << AF_TRAVERSE)
        br nz, .next
        mov r4, A_Y(rr12)       ; r4:r5:r6 = ant y - marble y: > 0, < D_CONTACT
        mov r5, A_Y + 1(rr12)
        mov r6, A_Y + 2(rr12)
        mov r0, M_Y + 2(rr10)
        sub r6, r0
        mov r0, M_Y + 1(rr10)
        sbc r5, r0
        mov r0, M_Y(rr10)
        sbc r4, r0
        br c, .next
        cmp r4, #hi(D_CONTACT)
        br c, .lt
        br nz, .next
        cmp r5, #lo(D_CONTACT)
        br nc, .next
.lt:    mov r0, r4
        or r0, r5
        or r0, r6
        br z, .next
        mov r0, A_HP(rr12)      ; no HP left: not there (ant_alive, inline)
        mov r1, A_HP + 1(rr12)
        or r0, r1
        mov r1, A_HP + 2(rr12)
        or r0, r1
        br z, .next
        mov r14, #1
        mov r0, M_FLAGS(rr10)
        or r0, #(1 << MF_TOUCH) | (1 << MF_HELD)
        mov M_FLAGS(rr10), r0
        bbc r0, #MF_FALL, .next
        and r0, #~(1 << MF_FALL)        ; its fall ends here
        mov M_FLAGS(rr10), r0
        pushw rr8
        call drop_damage                ; rr0 = damage, from the fall so far
        popw rr8
        cmpw rr0, #0
        jmp z, .r7
        movw last_damage, rr0
        clr r2                          ; ant HP (16.8) -= damage
        movw rr6, rr12
        addw rr6, #A_HP
        call sub_hp
        mov r0, #T_FLASH
        mov A_FLASH(rr12), r0
        jmp .r7
.done:  ret

; A marble not on an ant is held up by a held-up marble below it within D_SPACING in its
; lane. Sets r14. Keeps rr10, r15; uses r0-r6, rr8.
; The candidates are the lane's marbles already processed this tick (the lane list is in
; processing order, largest y first). A held one has not moved this tick (blocked: no move,
; no track piece), so their y never rises down the list, and this marble's y is at most
; theirs. The nearest below it is then the last held one at another y: q_last, or q_prev
; when q_last is level with it (queue_note keeps both).
contact_queue:
        clr r2
        mov r3, M_LANE(rr10)
        sll r3
        addw rr2, #q_last
        movw rr8, @rr2
        cmpw rr8, #0
        br z, .done             ; none held in the lane yet
        call .dy
        br c, .done
        mov r0, r4
        or r0, r5
        or r0, r6
        br nz, .near
        addw rr2, #q_prev - q_last      ; level with it: the one before, at another y
        movw rr8, @rr2
        cmpw rr8, #0
        br z, .done
        call .dy
        br c, .done
.near:  cmp r4, #hi(D_SPACING)
        br c, .in
        br nz, .done
        cmp r5, #lo(D_SPACING)
        br nc, .done
.in:    mov r14, #1
        mov r0, M_FLAGS(rr10)
        or r0, #1 << MF_HELD
        mov M_FLAGS(rr10), r0
.done:  ret
.dy:    mov r4, M_Y(rr8)        ; r4:r5:r6 = its y - this y; C if negative
        mov r5, M_Y + 1(rr8)
        mov r6, M_Y + 2(rr8)
        mov r0, M_Y + 2(rr10)
        sub r6, r0
        mov r0, M_Y + 1(rr10)
        sbc r5, r0
        mov r0, M_Y(rr10)
        sbc r4, r0
        ret

; After the tick of a held-up marble (rr10; update_marbles tests MF_HELD): it is its lane's
; q_last; the q_last before it becomes q_prev unless the two are level (then q_prev, at
; another y, stays). Uses r0-r5.
queue_note:
        clr r2
        mov r3, M_LANE(rr10)
        sll r3
        addw rr2, #q_last
        movw rr4, @rr2
        cmpw rr4, #0
        br z, .put
        mov r0, M_Y(rr4)
        mov r1, M_Y(rr10)
        cmp r0, r1
        br nz, .prev
        mov r0, M_Y + 1(rr4)
        mov r1, M_Y + 1(rr10)
        cmp r0, r1
        br nz, .prev
        mov r0, M_Y + 2(rr4)
        mov r1, M_Y + 2(rr10)
        cmp r0, r1
        br z, .put
.prev:  addw rr2, #q_prev - q_last
        movw @rr2, rr4
        subw rr2, #q_prev - q_last
.put:   movw rr4, rr10
        movw @rr2, rr4
        ret

; rr0 = the drop damage of the marble at rr10: round(mass x d x 3/80), x 9/160 boosted,
; d its fall distance in port px (16.8). Keeps rr10, rr12, r14, r15.
drop_damage:
        mov r0, M_TYPE(rr10)    ; k = mass x 3 (x 9 boosted)
        clr r2
        mov r3, r0
        addw rr2, #MARBLE_MASS
        mov r0, @rr2
        clr r8
        mov r9, r0
        mov r0, M_FLAGS(rr10)
        movw rr2, #DROP_DEN * 256       ; the divisor
        bbs r0, #MF_BOOST, .boost
        mult rr8, #DROP_NUM
        br .k
.boost: mult rr8, #DROP_BOOST_NUM
        movw rr2, #DROP_BOOST_DEN * 256
.k:     pushw rr2
        mov r0, r9
        mov r1, M_DIST(rr10)
        mov r2, M_DIST + 1(rr10)
        mov r3, M_DIST + 2(rr10)
        call mul24_8            ; r4:r5:r6:r7 = k x d
        popw rr8
        movw rr2, rr8           ; + divisor / 2, to round half up
        srl r2
        rrc r3
        add r7, r3
        adc r6, r2
        adc r5, #0
        adc r4, #0
        call div32              ; / divisor
        movw rr0, rr6
        ret

; Move the marble at rr10: blocked (r14), it rolls at V_ROLL and stops falling; else it
; speeds up by GRAVITY to its top speed and moves, no lower than Y_REST (the next tick
; bounces it there), adding what it falls to its fall distance. Keeps rr10, r14, r15.
move_marble:
        cmp r14, #0
        br z, .free
        mov r0, #0              ; vy = V_ROLL
        mov M_VY(rr10), r0
        mov r0, #hi(V_ROLL)
        mov M_VY + 1(rr10), r0
        mov r0, #lo(V_ROLL)
        mov M_VY + 2(rr10), r0
        mov r0, M_FLAGS(rr10)
        and r0, #~((1 << MF_FALL) | (1 << MF_BOOST))
        mov M_FLAGS(rr10), r0
        ret
.free:  mov r4, M_VY(rr10)      ; vy += GRAVITY
        mov r5, M_VY + 1(rr10)
        mov r6, M_VY + 2(rr10)
        add r6, #lo(GRAVITY)
        adc r5, #hi(GRAVITY)
        adc r4, #GRAVITY >> 16
        bbs r4, #7, .vy         ; still rising: no top speed to meet
        movw rr0, #V_MAX >> 8   ; the top speed, 8.16, in r0:r1:r2
        mov r2, #V_MAX & $FF
        mov r3, M_FLAGS(rr10)
        bbc r3, #MF_BOOST, .top
        movw rr0, #V_BOOST >> 8
        mov r2, #V_BOOST & $FF
.top:   cmp r4, r0              ; vy > top: vy = top
        br c, .vy
        br nz, .cap
        cmp r5, r1
        br c, .vy
        br nz, .cap
        cmp r6, r2
        br ule, .vy
.cap:   mov r4, r0
        mov r5, r1
        mov r6, r2
.vy:    mov M_VY(rr10), r4
        mov M_VY + 1(rr10), r5
        mov M_VY + 2(rr10), r6
        mov r0, M_Y(rr10)       ; next y = y + vy (vy signed)
        mov r1, M_Y + 1(rr10)
        mov r2, M_Y + 2(rr10)
        add r2, r6
        adc r1, r5
        adc r0, r4
        cmp r0, #hi(Y_REST)     ; no lower than Y_REST (a whole pixel)
        br c, .fall
        mov r0, #hi(Y_REST)
        clr r1
        clr r2
.fall:  mov r3, M_FLAGS(rr10)   ; falling and moving down: the fall distance grows
        bbc r3, #MF_FALL, .set
        bbs r4, #7, .set
        mov r4, r0              ; r4:r5:r6 = next - y
        mov r5, r1
        mov r6, r2
        mov r3, M_Y + 2(rr10)
        sub r6, r3
        mov r3, M_Y + 1(rr10)
        sbc r5, r3
        mov r3, M_Y(rr10)
        sbc r4, r3
        mov r3, M_DIST + 2(rr10)        ; dist (16.8) += the 8.8 of it
        add r3, r5
        mov M_DIST + 2(rr10), r3
        mov r3, M_DIST + 1(rr10)
        adc r3, r4
        mov M_DIST + 1(rr10), r3
        mov r3, M_DIST(rr10)
        adc r3, #0
        mov M_DIST(rr10), r3
.set:   mov M_Y(rr10), r0
        mov M_Y + 1(rr10), r1
        mov M_Y + 2(rr10), r2
        mov r3, lanes_stale     ; a marble moved: order[] may need sorting
        or r3, #4
        mov lanes_stale, r3
        ret

; The marble's ability: a Shooter, Frost or Twin with an ant below it fires every T_FIRE
; ticks; a Twin fires again T_TWIN2 ticks later, ant or not (counted down first, as the
; original's updateMarbleAbility does). Keeps rr10, r15.
ability:
        mov r0, M_TYPE(rr10)
        cmp r0, #IT_GOLD
        jmp z, .gold
        cmp r0, #IT_SHOOTER
        br z, .shoot
        cmp r0, #IT_FROST
        br z, .shoot
        cmp r0, #IT_TWIN
        br z, .twin
        cmp r0, #IT_BOMB
        br z, .bomb
        cmp r0, #IT_GLASS
        br z, .glass
        ret
.glass: cmp r14, #0             ; blocked this tick (never while rising): it shatters. The
        br z, .no               ; original shatters before moving, but a blocked marble's
        farcall shatter         ; move leaves its y alone, so the shards land the same
        ret
.bomb:  mov r0, M_FLAGS(rr10)   ; the fuse burns only while it touches an ant
        bbc r0, #MF_TOUCH, .no
        mov r0, M_FUSE(rr10)
        dec r0
        mov M_FUSE(rr10), r0
        br nz, .no
        farcall explode
        ret
.twin:  mov r0, M_TWIN(rr10)    ; its second shot due (only a Twin sets M_TWIN)
        cmp r0, #0
        br z, .shoot
        dec r0
        mov M_TWIN(rr10), r0
        br nz, .shoot
        call fire
.shoot: call ant_below
        br z, .no
        movw rr0, M_T(rr10)
        cmpw rr0, #T_FIRE
        br c, .no
        movw rr0, #0
        movw M_T(rr10), rr0
        mov r0, M_TYPE(rr10)
        cmp r0, #IT_TWIN
        br nz, .one
        mov r0, #T_TWIN2        ; the second shot, T_TWIN2 ticks on
        mov M_TWIN(rr10), r0
.one:   jmp fire
.no:    ret
.gold:  movw rr0, M_T(rr10)     ; every T_GOLD ticks, ants or not: a crumb at the lane's
        cmpw rr0, #T_GOLD       ; centre and the marble's y, landing D_GOLD_FALL lower
        br c, .no
        movw rr0, #0
        movw M_T(rr10), rr0
        mov r0, M_LANE(rr10)
        mov dr_new + DR_LANE, r0
        call lane_x
        mov dr_new + DR_X, r0
        mov r0, M_Y(rr10)
        mov r1, M_Y + 1(rr10)
        mov r2, M_Y + 2(rr10)
        mov dr_new + DR_Y, r0
        mov dr_new + DR_Y + 1, r1
        mov dr_new + DR_Y + 2, r2
        addw rr0, #D_GOLD_FALL
        mov dr_new + DR_TY, r0
        mov dr_new + DR_TY + 1, r1
        mov dr_new + DR_TY + 2, r2
        mov r0, #hi(V_GOLD_CRUMB)
        mov dr_new + DR_V, r0
        mov r0, #lo(V_GOLD_CRUMB)
        mov dr_new + DR_V + 1, r0
        jmp add_drop

; Z clear if a live ant that is out of the hill is below the marble at rr10 in its lane.
; Keeps rr10, r15.
ant_below:
        mov r0, M_LANE(rr10)
        call ant_head
.a:     cmpw rr12, #0
        br z, .no
        call ant_alive
        br z, .next
        mov r0, A_FLAGS(rr12)
        bbs r0, #AF_EMERGE, .next
        movw rr2, rr10
        call ant_minus_marble
        br c, .next
        mov r0, r4
        or r0, r5
        or r0, r6
        br nz, .yes
.next:  movw rr4, A_NEXT(rr12)
        movw rr12, rr4
        br .a
.no:    clr r0                  ; Z
        ret
.yes:   mov r0, #1
        cmp r0, #0
        ret

; A shot from the marble at rr10: in its lane, D_SHOT_START below it; ice from a Frost.
; Keeps rr10, r15.
fire:   mov r0, n_shots
        cmp r0, #SHOT_SLOTS
        br c, .room
        ret                     ; the table is full: this shot is lost
.room:  clr r2
        mov r3, r0
        sll r3
        sll r3
        addw rr2, #shots
        inc r0
        mov n_shots, r0
        mov r0, M_LANE(rr10)
        mov S_LANE(rr2), r0
        mov r0, M_Y(rr10)       ; y (8.8) = marble y + D_SHOT_START
        mov r1, M_Y + 1(rr10)
        addw rr0, #D_SHOT_START
        movw S_Y(rr2), rr0
        clr r0
        mov r1, M_TYPE(rr10)
        cmp r1, #IT_FROST
        br nz, .ice
        inc r0
.ice:   mov S_ICE(rr2), r0
        ret

; ================================================================= shots
; The shot at rr10 hits the ant at rr12: armor takes 0.6 of it if there is any, else HP
; takes it all; ice slows the ant. Keeps rr10, rr12, r14, r15.
shot_hits:
        mov r0, #T_FLASH
        mov A_FLASH(rr12), r0
        mov r4, S_ICE(rr10)
        mov r0, A_ARMOR(rr12)
        cmp r0, #0
        br z, .hp
        mov r1, #DMG_SHOT_ARMOR
        cmp r4, #0
        br z, .arm
        mov r1, #DMG_FROST_ARMOR
.arm:   sub r0, r1
        br nc, .a
        clr r0
.a:     mov A_ARMOR(rr12), r0
        br .slow
.hp:    clr r0
        mov r1, #DMG_SHOT
        cmp r4, #0
        br z, .dmg
        mov r1, #DMG_FROST
.dmg:   clr r2
        movw rr6, rr12
        addw rr6, #A_HP
        call sub_hp
.slow:  mov r4, S_ICE(rr10)
        cmp r4, #0
        br z, .done
        mov r0, #T_SLOW + 1     ; counted down before the test: slowed T_SLOW ticks
        mov A_SLOW(rr12), r0
.done:  ret

; ================================================================= crumbs
; Phase 4: the falling-crumb timer. When it runs out: the next interval, then the crumb's x,
; then where it lands, one draw each, as the original takes them.
crumb_timer:
        movw rr0, next_crumb
        decw rr0
        movw next_crumb, rr0
        cmpw rr0, #0
        br z, .drop
        ret
.drop:  mov r0, lv_flags        ; the next: free play's interval, or the campaign's
        bbs r0, #LVB_FREE, .free
        mov r0, #T_CRUMB_C_RAND
        call rand_n
        clr r2
        mov r3, r0
        addw rr2, #T_CRUMB_C
        br .next
.free:  mov r0, #T_CRUMB_RAND
        call rand_n
        clr r2
        mov r3, r0
        addw rr2, #T_CRUMB
.next:  movw next_crumb, rr2
        movw rr0, #D_CRUMB_X    ; x = the board's left + X_CRUMB + rand x D_CRUMB_X (8.8)
        call rand16
        addw rr0, #X_CRUMB
        add r0, #BOARD_X
        mov dr_new + DR_X, r0
        clr r1                  ; its lane: the last whose left edge it reaches
        movw rr2, #lane_edge
.l:     cmp r1, #LANES - 1
        br z, .lane
        mov r4, (rr2)+
        cmp r0, r4
        br c, .lane
        inc r1
        br .l
.lane:  mov dr_new + DR_LANE, r1
        movw rr0, #D_CRUMB_LAND ; landing y (8.16) = Y_CRUMB_LAND + rand x D_CRUMB_LAND
        call rand16             ; r6: the product's next byte, the 8.16's last
        addw rr0, #Y_CRUMB_LAND
        mov dr_new + DR_TY, r0
        mov dr_new + DR_TY + 1, r1
        mov dr_new + DR_TY + 2, r6
        mov r0, #hi(Y_CRUMB_SPAWN)
        mov dr_new + DR_Y, r0
        mov r0, #lo(Y_CRUMB_SPAWN)
        mov dr_new + DR_Y + 1, r0
        clr r0
        mov dr_new + DR_Y + 2, r0
        mov r0, #hi(V_CRUMB)
        mov dr_new + DR_V, r0
        mov r0, #lo(V_CRUMB)
        mov dr_new + DR_V + 1, r0
        ; falls through

; Append dr_new (DR_X to DR_V filled in) to the crumbs, with a full life. A crumb past
; DROP_SLOTS is lost and sets error. Uses r0-r9; keeps r10-r15.
add_drop:
        mov r0, n_drops
        cmp r0, #DROP_SLOTS
        br c, .room
        mov r0, #ERR_DROPS_FULL
        mov error, r0
        ret
.room:  clr r4
        mov r5, r0
        mult rr4, #DRS
        addw rr4, #drops
        inc r0
        mov n_drops, r0
        movw rr0, #T_CRUMB_LIFE
        movw dr_new + DR_LIFE, rr0
        movw rr6, #dr_new
        mov r1, #DRS
.c:     mov r0, (rr6)+
        mov (rr4)+, r0
        dbnz r1, .c
        ret

; ================================================================= helpers
; HP (16.8, 3 bytes at rr6) -= r0:r1:r2, stopping at 0. Uses r3.
sub_hp: mov r3, 2(rr6)
        sub r3, r2
        mov 2(rr6), r3
        mov r3, 1(rr6)
        sbc r3, r1
        mov 1(rr6), r3
        mov r3, @rr6
        sbc r3, r0
        mov @rr6, r3
        br nc, .ok
        clr r3
        mov @rr6, r3
        mov 1(rr6), r3
        mov 2(rr6), r3
.ok:    ret

; Remove the records whose first byte is $FF from the table at rr2 (r0 records of r1
; bytes), keeping the others in order. r0 = how many are left. Uses r0-r9.
compact:
        movw rr4, rr2
        mov r8, r0
        clr r9
.rec:   cmp r8, #0
        br z, .done
        mov r6, @rr4
        cmp r6, #$FF
        br z, .skip
        inc r9
        mov r7, r1
.c:     mov r6, (rr4)+
        mov (rr2)+, r6
        dbnz r7, .c
        br .nx
.skip:  add r5, r1
        adc r4, #0
.nx:    dec r8
        br .rec
.done:  mov r0, r9
        ret

; r4:r5:r6:r7 = rr0 x rr2 (16 x 16 bits). Uses r8, r9.
mul16:  clr r8
        mov r9, r1
        mult rr8, r3            ; low x low
        movw rr6, rr8
        clr r8
        mov r9, r0
        mult rr8, r2            ; high x high
        movw rr4, rr8
        clr r8
        mov r9, r1
        mult rr8, r2            ; low x high
        add r6, r9
        adc r5, r8
        adc r4, #0
        clr r8
        mov r9, r0
        mult rr8, r3            ; high x low
        add r6, r9
        adc r5, r8
        adc r4, #0
        ret

; r4:r5:r6:r7 = r1:r2:r3 x r0 (24 x 8 bits). Uses r8, r9.
mul24_8:
        clr r8
        mov r9, r3
        mult rr8, r0
        mov r7, r9
        mov r6, r8
        clr r8
        mov r9, r2
        mult rr8, r0
        add r6, r9
        clr r5
        adc r5, r8
        clr r8
        mov r9, r1
        mult rr8, r0
        clr r4
        add r5, r9
        adc r4, r8
        ret

; r4:r5:r6:r7 = r4:r5:r6:r7 / rr8, remainder rr2 (rr8 > 0). Uses r0.
div32:  clr r2
        clr r3
        mov r0, #32
.d:     sll r7
        rlc r6
        rlc r5
        rlc r4
        rlc r3
        rlc r2
        br c, .sub              ; the remainder passed 16 bits: it is over the divisor
        cmpw rr2, rr8
        br c, .no
.sub:   subw rr2, rr8
        inc r7
.no:    dbnz r0, .d
        ret

; The next random number: seed = seed x RNG_MUL + RNG_ADD (mod 2^32), as the original's
; tests' generator. rr4 = seed >> 16. Uses r0-r9.
random: movw rr0, rng           ; r0 (high) .. r3 (low) = the seed
        movw rr2, rng + 2
        clr r4                  ; r4 (high) .. r7 (low) = the product's low 32 bits
        clr r5
        clr r6
        clr r7
        mac r3, (RNG_MUL & $FF), 0
        mac r2, (RNG_MUL & $FF), 1
        mac r1, (RNG_MUL & $FF), 2
        mac r0, (RNG_MUL & $FF), 3
        mac r3, (RNG_MUL >> 8) & $FF, 1
        mac r2, (RNG_MUL >> 8) & $FF, 2
        mac r1, (RNG_MUL >> 8) & $FF, 3
        mac r3, (RNG_MUL >> 16) & $FF, 2
        mac r2, (RNG_MUL >> 16) & $FF, 3
        mac r3, (RNG_MUL >> 24) & $FF, 3
        add r7, #RNG_ADD & $FF
        adc r6, #(RNG_ADD >> 8) & $FF
        adc r5, #(RNG_ADD >> 16) & $FF
        adc r4, #(RNG_ADD >> 24) & $FF
        movw rng, rr4
        movw rng + 2, rr6
        ret

; rr0 = rand x rr0 (0..rr0-1): the top 16 bits of the next random number, times rr0,
; >> 16; r6 = the next 8 bits below. Uses r0-r9.
rand16: pushw rr0
        call random             ; rr4 = seed >> 16
        popw rr2
        movw rr0, rr4
        call mul16
        movw rr0, rr4
        ret

; r0 = rand x r0 (0..r0-1): the top 16 bits of the next random number, times r0, >> 16.
; Uses r0-r9.
rand_n: push r0
        call random
        pop r0
        clr r8
        mov r9, r5
        mult rr8, r0
        clr r6
        mov r7, r4
        mult rr6, r0
        add r7, r8
        adc r6, #0
        mov r0, r6
        ret

        .if TEST_SCRIPT
; script_ptr = rr2, and script_e = a copy of the entry there, in bank $22: mapped at MMU3
; for the copy, so this sits in bank $20 (the Timer1 handler reads nothing at 6000-7FFF).
; Only when the script moves on, so a tick that runs no entry costs what it did. Keeps rr2;
; uses rr6.
script_fetch:
        movw script_ptr, rr2
        push MMU3
        mov MMU3, #bank(test_script)
        movw rr6, @rr2
        movw script_e, rr6
        movw rr6, 2(rr2)
        movw script_e + 2, rr6
        movw rr6, 4(rr2)
        movw script_e + 4, rr6
        pop MMU3
        ret

; OP_SCHED_TAIL: keep only the schedule's last r1 ants (1 to n_sched), moved to its front,
; each r4:r5 ticks earlier (no record's time under that). Unchecked: k 0 or past n_sched, or a
; time that wraps, runs wild. Uses r0, r1, rr2, rr6, rr8.
sched_tail:
        mov r0, n_sched         ; from sched + (n_sched - k) x SCS
        sub r0, r1
        clr r6
        mov r7, r0
        sll r7
        sll r7
        addw rr6, #sched
        movw rr2, #sched
        mov n_sched, r1
.rec:   movw rr8, SC_T(rr6)
        subw rr8, rr4
        movw SC_T(rr2), rr8
        movw rr8, SC_TYPE(rr6)  ; the type and the lane
        movw SC_TYPE(rr2), rr8
        addw rr6, #SCS
        addw rr2, #SCS
        dbnz r1, .rec
        ret
        .endif

; ================================================================= sound
; Ask for sound effect r0 (SFX_*): of those asked for in a tick, the highest plays, from
; the next tick's sound_tick (bank $26). Reads no bank $21 data: any bank may call it. Keeps
; every register but r0.
play_sfx:
        push r1
        mov r1, sfx_req
        cmp r0, r1
        br c, .keep
        mov sfx_req, r0
.keep:  pop r1
        ret

code20_top:                     ; the end of bank $20's code
        .if code20_top > $6000
        .error "bank $20 code is past 5FFF"
        .endif

; ================================================================= bank $26
; Code run in the tick that reads no bank $21 data, called from bank $20 by `farcall`, which
; maps this bank at MMU3 in place of bank $21 for the call. It reads RAM, its own tables,
; and calls only bank $20 routines that read no bank $21 data either. (Banks $24-$25 are the
; sprite sheet.)
        .bank $26
        .org $6000

; The Bomb at rr10 explodes, as the original's explodeMarble: every ant out of the hill
; within D_BOMB_Y of it (strictly) is hit. The Queen takes DMG_QUEEN_BOMB in any lane;
; any other ant in its lane or either neighbour (within 1.6 lanes) dies, unless digging.
; The Bomb's HP and fuse go to 0: a fuse of 0 marks it as exploded. Keeps rr10, r14, r15;
; uses r0-r6, r9, rr12.
explode:
        mov r0, #SFX_BOMB
        call play_sfx
        clr r0
        mov M_FUSE(rr10), r0
        mov M_HP(rr10), r0
        mov M_HP + 1(rr10), r0
        mov M_HP + 2(rr10), r0
        movw rr12, #ants
        mov r0, n_ants
        mov r9, r0
.a:     cmp r9, #0
        br z, .done
        mov r0, A_FLAGS(rr12)
        bbs r0, #AF_EMERGE, .next
        movw rr2, rr10
        call ant_minus_marble   ; r4:r5:r6 = dy, C if negative
        br nc, .abs
        clr r0                  ; dy = -dy
        sub r0, r6
        mov r6, r0
        clr r0
        sbc r0, r5
        mov r5, r0
        clr r0
        sbc r0, r4
        mov r4, r0
.abs:   cmp r4, #hi(D_BOMB_Y)   ; |dy| < D_BOMB_Y (8.8; a fraction past it is not less)
        br c, .near
        br nz, .next
        cmp r5, #lo(D_BOMB_Y)
        br nc, .next
.near:  mov r0, A_TYPE(rr12)
        cmp r0, #AT_QUEEN
        br z, .queen
        mov r0, A_FLAGS(rr12)   ; digging: out of reach (as the shots test it)
        bbs r0, #AF_DIG, .next
        mov r0, A_LANE(rr12)    ; lane difference -1, 0 or 1
        mov r1, M_LANE(rr10)
        sub r0, r1
        inc r0
        cmp r0, #3
        br nc, .next
        clr r0                  ; the original's 99999: no HP left
        mov A_HP(rr12), r0
        mov A_HP + 1(rr12), r0
        mov A_HP + 2(rr12), r0
        br .hit
.queen: movw rr6, rr12
        addw rr6, #A_HP
        movw rr0, #DMG_QUEEN_BOMB
        clr r2
        call sub_hp
.hit:   mov r0, #T_FLASH
        mov A_FLASH(rr12), r0
.next:  addw rr12, #AS
        dec r9
        jmp .a
.done:  ret

; The Glass at rr10 shatters, as the original's shatterMarble: SHARDS shards about it, each
; drawing its x, its y, then a rotation and a size (the original draws those; here they are
; drawn and dropped, keeping the generator in step). A full table loses the shard and says
; so (ERR_SHARDS_FULL). The Glass's HP goes to 0. Keeps rr10, r14, r15; uses r0-r9.
shatter:
        mov r0, #SHARDS
        mov sh_k, r0
.s:     movw rr0, #2 * SHARD_DX         ; x: -SHARD_DX up to SHARD_DX
        call rand16
        subw rr0, #SHARD_DX
        movw sh_x, rr0
        movw rr0, #SHARD_DY1 - SHARD_DY0        ; y: the Glass's, SHARD_DY0 up to SHARD_DY1
        call rand16
        addw rr0, #SHARD_DY0 & $FFFF
        mov r2, M_Y(rr10)
        mov r3, M_Y + 1(rr10)
        addw rr0, rr2
        pushw rr0
        call random                     ; rotation and size: drawn only
        call random
        popw rr6
        mov r0, n_shards
        cmp r0, #SHARD_SLOTS
        br c, .room
        mov r0, #ERR_SHARDS_FULL
        mov error, r0
        br .next
.room:  clr r2
        mov r3, r0
        mult rr2, #SHS
        addw rr2, #shards
        inc r0
        mov n_shards, r0
        mov r0, M_LANE(rr10)
        mov SH_LANE(rr2), r0
        movw rr0, sh_x
        movw SH_X(rr2), rr0
        movw SH_Y(rr2), rr6
        movw rr0, #T_SHARD
        movw SH_LIFE(rr2), rr0
        movw rr0, #SHARD_WEAR * 256
        movw SH_WEAR(rr2), rr0
.next:  mov r0, sh_k
        dec r0
        mov sh_k, r0
        jmp nz, .s
        clr r0
        mov M_HP(rr10), r0
        mov M_HP + 1(rr10), r0
        mov M_HP + 2(rr10), r0
        ret

; Phase 9: each crumb short of its landing y falls; one at or past it counts its life down,
; and goes when that reaches 0.
update_drops:
        movw rr10, #drops
        mov r0, n_drops
        mov r15, r0
        clr r14                 ; any gone?
.d:     cmp r15, #0
        br z, .go
        mov r0, DR_Y(rr10)      ; landed: y at or past DR_TY (8.16)
        mov r1, DR_Y + 1(rr10)
        mov r2, DR_Y + 2(rr10)
        mov r3, DR_TY + 2(rr10)
        cmp r2, r3              ; y - ty, low byte first: carry set if y < ty
        mov r3, DR_TY + 1(rr10)
        mov r4, r1
        sbc r4, r3
        mov r3, DR_TY(rr10)
        mov r4, r0
        sbc r4, r3
        br nc, .age
        mov r2, DR_Y + 2(rr10)  ; y (8.16) += DR_V (0.16)
        movw rr4, DR_V(rr10)
        add r2, r5
        adc r1, r4
        adc r0, #0
        mov DR_Y(rr10), r0
        mov DR_Y + 1(rr10), r1
        mov DR_Y + 2(rr10), r2
        br .next
.age:   movw rr0, DR_LIFE(rr10)
        decw rr0
        movw DR_LIFE(rr10), rr0
        cmpw rr0, #0
        br nz, .next
        mov r0, #$FF
        mov DR_X(rr10), r0
        inc r14
.next:  addw rr10, #DRS
        dec r15
        br .d
.go:    cmp r14, #0
        br z, .done
        movw rr2, #drops
        mov r0, n_drops
        mov r1, #DRS
        call compact
        mov n_drops, r0
.done:  ret

; Phase 8: ants with no HP go, the rest keep their order.
remove_ants:
        movw rr12, #ants
        mov r0, n_ants
        mov r15, r0
        clr r14                 ; any to remove?
.a:     cmp r15, #0
        br z, .go
        call ant_alive
        br nz, .n
        mov r0, #$FF
        mov A_TYPE(rr12), r0
        inc r14
        mov r0, ants_killed
        inc r0
        mov ants_killed, r0
.n:     addw rr12, #AS
        dec r15
        br .a
.go:    cmp r14, #0
        br z, .done
        mov r0, #SFX_KILL
        call play_sfx
        movw rr2, #ants
        mov r0, n_ants
        mov r1, #AS
        call compact
        mov n_ants, r0
        mov r0, lanes_stale
        or r0, #1
        mov lanes_stale, r0
.done:  ret

; Phase 6: each shot moves V_SHOT down and hits the first ant (in table order) within
; D_SHOT_HIT of it in its lane; past Y_SHOT_GONE it is gone.
update_shots:
        movw rr10, #shots
        mov r0, n_shots
        mov r15, r0
        clr r14                 ; any gone?
.s:     cmp r15, #0
        jmp z, .go
        movw rr0, S_Y(rr10)
        addw rr0, #V_SHOT
        movw S_Y(rr10), rr0
        mov r0, S_LANE(rr10)
        call ant_head
.a:     cmpw rr12, #0
        br z, .miss
        call ant_alive
        br z, .next
        mov r0, A_FLAGS(rr12)
        bbs r0, #AF_EMERGE, .next
        bbs r0, #AF_DIG, .next
        mov r0, A_Y(rr12)       ; |ant y - shot y| (8.8) < D_SHOT_HIT
        mov r1, A_Y + 1(rr12)
        movw rr2, S_Y(rr10)
        subw rr0, rr2
        bbc r0, #7, .abs
        movw rr2, #0
        subw rr2, rr0
        movw rr0, rr2
.abs:   movw rr2, #D_SHOT_HIT
        mov r4, A_TYPE(rr12)
        cmp r4, #AT_QUEEN
        br nz, .win
        movw rr2, #D_SHOT_HIT_Q ; the Queen's window is wider
.win:   cmpw rr0, rr2
        br nc, .next
        call shot_hits
        mov r0, #$FF            ; the shot is spent
        mov S_LANE(rr10), r0
        inc r14
        br .nexts
.next:  movw rr4, A_NEXT(rr12)
        movw rr12, rr4
        br .a
.miss:  movw rr0, S_Y(rr10)
        cmpw rr0, #Y_SHOT_GONE
        br ule, .nexts
        mov r0, #$FF
        mov S_LANE(rr10), r0
        inc r14
.nexts: addw rr10, #SS
        dec r15
        jmp .s
.go:    cmp r14, #0
        br z, .done
        movw rr2, #shots
        mov r0, n_shots
        mov r1, #SS
        call compact
        mov n_shots, r0
.done:  ret

; Phase 4: each item's cooldown counts down to 0.
cool_down:
        movw rr2, #cooldowns
        mov r4, #N_ITEMS
.c:     movw rr0, @rr2
        cmpw rr0, #0
        br z, .n
        decw rr0
        movw @rr2, rr0
.n:     addw rr2, #2
        dbnz r4, .c
        ret

; Collect the first crumb (the oldest) in lane r0 whose stored y's whole px is r1 to r2:
; it is worth CRUMB_VALUE and goes at once. Z clear if one was collected. Uses r0-r9.
collect:
        movw rr4, #drops
        mov r3, n_drops
.c:     cmp r3, #0
        br z, .none
        mov r6, DR_LANE(rr4)
        cmp r6, r0
        br nz, .next
        mov r6, DR_Y(rr4)
        cmp r6, r1
        br c, .next
        cmp r2, r6
        br c, .next
        mov r0, #$FF            ; gone, and the crumbs counted
        mov DR_X(rr4), r0
        movw rr0, crumbs
        addw rr0, #CRUMB_VALUE
        br nc, .sum
        movw rr0, #$FFFF
.sum:   movw crumbs, rr0
        mov r0, #SFX_CRUMB
        call play_sfx
        movw rr2, #drops
        mov r0, n_drops
        mov r1, #DRS
        call compact
        mov n_drops, r0
        mov r0, #1              ; Z clear
        cmp r0, #0
        ret
.next:  addw rr4, #DRS
        dec r3
        br .c
.none:  clr r0                  ; Z set
        cmp r0, #0
        ret

; The ants of each lane, in table order. The Queen, who spans every lane, ends every lane's
; list (in free play: the only level she is in), so each walk meets her, after the lane's
; own ants rather than in table order (docs/rules.md). Bank $26, by farcall. Uses r0-r7, rr12.
lane_ants:
        mov r0, lanes_stale
        and r0, #~1
        mov lanes_stale, r0
        clr r6                  ; rr6 -> the Queen, or 0
        clr r7
        mov r0, lv_flags
        bbc r0, #LVB_FREE, .heads
        movw rr12, #ants
        mov r1, n_ants
.q:     cmp r1, #0
        br z, .heads
        mov r0, A_TYPE(rr12)
        cmp r0, #AT_QUEEN
        br z, .queen
        addw rr12, #AS
        dec r1
        br .q
.queen: movw A_NEXT(rr12), rr6  ; 0: she is last
        movw rr6, rr12
.heads: movw rr2, #a_head       ; every list starts as her, or empty
        mov r1, #LANES
.h:     mov (rr2)+, r6
        mov (rr2)+, r7
        dbnz r1, .h
        mov r0, n_ants
        call ant_at             ; rr12 -> the end of the table
.k:     cmp r0, #0
        br z, .done
        dec r0
        subw rr12, #AS
        cmpw rr12, rr6          ; the Queen is in already
        br z, .k
        clr r2                  ; rr2 -> a_head[lane]
        mov r3, A_LANE(rr12)
        sll r3
        addw rr2, #a_head
        movw rr4, @rr2          ; this ant first, the old first after it
        movw A_NEXT(rr12), rr4
        movw rr4, rr12
        movw @rr2, rr4
        br .k
.done:  ret

; order[] = the marbles' indexes, largest y first; equal y in table order. order[] is kept
; from the last tick (place_item appends to it, update_marbles renumbers it), so it is
; nearly sorted and this insertion sort costs about one compare a marble. The key is y,
; then the index, so the result is the same as a stable sort of the table. Bank $26, by
; farcall. Uses r0-r8, rr10, rr12, r14, r15.
; It runs only when lanes_stale's bit 2 says order[] may be out of order: a marble moved
; (move_marble) or came (place_item, unhold, then put_down's y). Nothing else changes a
; key: purge_marbles keeps the order, renumbered in step.
sort_marbles:
        mov r0, lanes_stale
        bbs r0, #2, .sort
        ret
.sort:  and r0, #~4
        mov lanes_stale, r0
        mov r14, #1             ; i
        movw rr8, #0            ; order[i - 1]'s marble, when known (0: not)
.i:     mov r0, n_marbles
        cmp r14, r0
        jmp nc, .done
        movw rr2, #order        ; r7 = order[i]: its y in r4:r5:r6
        add r3, r14
        adc r2, #0
        mov r0, @rr2
        mov r7, r0
        call marble_at
        movw rr12, rr10
        mov r4, M_Y(rr10)
        mov r5, M_Y + 1(rr10)
        mov r6, M_Y + 2(rr10)
        mov r15, r14            ; j: move order[j-1] up while it comes after order[i]
        cmpw rr8, #0            ; usually order[i] already follows order[i - 1]: no move
        br z, .j
        mov r1, M_Y(rr8)
        cmp r1, r4
        br c, .j
        br nz, .stay
        mov r1, M_Y + 1(rr8)
        cmp r1, r5
        br c, .j
        br nz, .stay
        mov r1, M_Y + 2(rr8)
        cmp r1, r6
        br c, .j
        br nz, .stay
        decw rr2                ; equal y: by index (order[i - 1])
        mov r0, @rr2
        cmp r7, r0
        br c, .j
.stay:  movw rr8, rr12          ; in place: the next one compares with this
        inc r14
        br .i
.j:     cmp r15, #0
        br z, .put
        movw rr2, #order - 1
        add r3, r15
        adc r2, #0
        mov r0, @rr2            ; order[j - 1]
        call marble_at          ; rr10 -> it
        mov r1, M_Y(rr10)
        cmp r1, r4
        br c, .move
        br nz, .put
        mov r1, M_Y + 1(rr10)
        cmp r1, r5
        br c, .move
        br nz, .put
        mov r1, M_Y + 2(rr10)
        cmp r1, r6
        br c, .move
        br nz, .put
        cmp r7, r0              ; equal y: the lower index first
        br nc, .put
.move:  mov 1(rr2), r0          ; order[j] = order[j - 1]
        mov r0, lanes_stale     ; the order changed: so do the lane lists
        or r0, #2
        mov lanes_stale, r0
        dec r15
        br .j
.put:   movw rr2, #order
        add r3, r15
        adc r2, #0
        mov @rr2, r7
        movw rr8, #0            ; order[i]'s marble: known only if nothing moved
        cmp r15, r14
        br nz, .moved
        movw rr8, rr12
.moved: inc r14
        jmp .i
.done:  ret

; Phase 5's start: each lane's lowest and highest ant y (whole px) in a_ymin and a_ymax
; ($FF and 0 for a lane with none), from its list, so the Queen counts in every lane.
; Nothing moves an ant in phase 5, so they hold through it: contact_ants skips a lane
; whose ants are all out of a marble's reach. Uses r0-r5, rr12.
ant_spans:
        clr r1                  ; the lane
.l:     clr r2                  ; rr12 = a_head[lane]
        mov r3, r1
        sll r3
        addw rr2, #a_head
        movw rr12, @rr2
        mov r4, #$FF            ; r4 = lowest y, r5 = highest
        clr r5
.a:     cmpw rr12, #0
        br z, .put
        mov r0, A_Y(rr12)
        cmp r0, r4
        br nc, .hi
        mov r4, r0
.hi:    cmp r0, r5
        br c, .n
        mov r5, r0
.n:     movw rr2, A_NEXT(rr12)
        movw rr12, rr2
        br .a
.put:   clr r2
        mov r3, r1
        addw rr2, #a_ymin
        mov @rr2, r4
        addw rr2, #a_ymax - a_ymin
        mov @rr2, r5
        inc r1
        cmp r1, #LANES
        br nz, .l
        ret

        .if TEST_SCRIPT
; After phase 10 (sim_tick's end): each OP_SNAP whose tick has come copies the board as this
; tick left it, so snapshot t is the state after t updates, as tools/golden.mts records.
run_snaps:
        movw rr2, script_ptr
        cmpw rr2, #0
        jmp z, .done
.next:  mov r0, script_e + 2
        cmp r0, #OP_SNAP
        jmp nz, .done
        movw rr0, script_e
        movw rr4, play_ticks
        cmpw rr4, rr0
        jmp c, .done
        pushw rr2
        mov r0, snap_n          ; snaps[snap_n++] = the board's first records
        cmp r0, #SNAP_SLOTS
        br nc, .skip
        clr r4
        mov r5, r0
        mult rr4, #SNAP_SIZE
        addw rr4, #snaps
        inc r0
        mov snap_n, r0
        mov r0, n_ants
        mov (rr4)+, r0
        mov r0, n_marbles
        mov (rr4)+, r0
        movw rr6, #ants
        mov r1, #SNAP_ANTS * AS
        call copy_bytes
        movw rr6, #marbles
        mov r1, #MS
        call copy_bytes
        movw rr6, #shots
        mov r1, #2 * SS
        call copy_bytes
        mov r0, n_drops
        mov (rr4)+, r0
        movw rr6, #drops
        mov r1, #SNAP_DROPS * DRS
        call copy_bytes
        movw rr6, #crumbs
        mov r1, #2
        call copy_bytes
        movw rr6, #cooldowns
        mov r1, #2 * N_BAR_ITEMS
        call copy_bytes
        mov r0, n_shards
        mov (rr4)+, r0
        movw rr6, #shards
        mov r1, #SNAP_SHARDS * SHS
        call copy_bytes
        movw rr6, #eater_y
        mov r1, #2
        call copy_bytes
.skip:  popw rr2
        addw rr2, #6
        call script_fetch
        jmp .next
.done:  ret
; Copy r1 bytes (1-255) from rr6 to rr4; both move on. Uses r0; leaves r1 0.
copy_bytes:
        mov r0, (rr6)+
        mov (rr4)+, r0
        dbnz r1, copy_bytes
        ret
        .endif

; ================================================================= shards
; Phase 2, as the original's updateShards: each shard ages a tick, then cuts every ant out of
; the hill and not traversing within SHARD_RX across and SHARD_RY up or down (the Queen in
; any lane), DPT_SHARD a tick off its HP and as much off the shard's wear, dead or not, as
; the original does. A shard out of life or wear goes. Across lanes no ant is in reach
; (lanes are 15 px apart, shards and ants at most 6 and 2.4 px off their centres), so only
; the shard's own lane is tested, first, since it rules out most ants (r8: the lane).
update_shards:
        movw rr10, #shards
        mov r0, n_shards
        mov r15, r0
        clr r14                 ; any gone?
.sh:    cmp r15, #0
        jmp z, .go
        movw rr0, SH_LIFE(rr10)
        decw rr0
        movw SH_LIFE(rr10), rr0
        mov r0, SH_LANE(rr10)
        mov r8, r0
        movw rr12, #ants
        mov r0, n_ants
        mov r9, r0
.a:     cmp r9, #0
        jmp z, .end
        mov r0, A_LANE(rr12)
        cmp r0, r8
        br z, .lane
        mov r0, A_TYPE(rr12)    ; another lane: only the Queen
        cmp r0, #AT_QUEEN
        br nz, .next
.lane:  mov r0, A_FLAGS(rr12)
        and r0, #(1 << AF_EMERGE) | (1 << AF_TRAVERSE)
        br nz, .next
        movw rr0, A_Y(rr12)     ; |dy| < SHARD_RY (8.8)
        movw rr2, SH_Y(rr10)
        subw rr0, rr2
        bbc r0, #7, .dy
        movw rr2, rr0
        movw rr0, #0
        subw rr0, rr2
.dy:    cmpw rr0, #SHARD_RY
        br nc, .next
        mov r0, A_TYPE(rr12)
        cmp r0, #AT_QUEEN
        br z, .cut
        movw rr0, A_X(rr12)     ; |dx| < SHARD_RX (8.8, both from the lane's centre)
        movw rr2, SH_X(rr10)
        subw rr0, rr2
        bbc r0, #7, .dx
        movw rr2, rr0
        movw rr0, #0
        subw rr0, rr2
.dx:    cmpw rr0, #SHARD_RX
        br nc, .next
.cut:   movw rr6, rr12          ; ant HP (16.8) -= DPT_SHARD / 256
        addw rr6, #A_HP
        clr r0
        clr r1
        mov r2, #DPT_SHARD
        call sub_hp
        movw rr0, SH_WEAR(rr10) ; wear -= the same, stopping at 0
        subw rr0, #DPT_SHARD
        br nc, .w
        movw rr0, #0
.w:     movw SH_WEAR(rr10), rr0
.next:  addw rr12, #AS
        dec r9
        jmp .a
.end:   movw rr0, SH_LIFE(rr10) ; out of life or wear: gone
        cmpw rr0, #0
        br z, .gone
        movw rr0, SH_WEAR(rr10)
        cmpw rr0, #0
        br nz, .keep
.gone:  mov r0, #$FF
        mov SH_LANE(rr10), r0
        inc r14
.keep:  addw rr10, #SHS
        dec r15
        jmp .sh
.go:    cmp r14, #0
        br z, .done
        movw rr2, #shards
        mov r0, n_shards
        mov r1, #SHS
        call compact
        mov n_shards, r0
.done:  ret

; ================================================================= the Ant Eater
; Phase 3, as the original's updateAnteater. Sweeping, it moves V_EATER up and eats every
; ant below its y less D_EATER_REACH, in the hill or not: the ant's HP goes to 0 (no
; flash), or the Queen, in any lane, loses DMG_QUEEN_EATER once a sweep. Past Y_EATER_END
; it is gone. Not sweeping, its cooldown counts down. Uses r0-r9, rr12.
eater_tick:
        movw rr0, eater_y
        cmpw rr0, #0
        br nz, .sweep
        movw rr0, cooldowns + 2 * IT_EATER
        cmpw rr0, #0
        br z, .done
        decw rr0
        movw cooldowns + 2 * IT_EATER, rr0
.done:  ret
.sweep: subw rr0, #V_EATER
        movw eater_y, rr0
        movw rr12, #ants
        mov r0, n_ants
        mov r9, r0
.a:     cmp r9, #0
        br z, .end
        movw rr2, A_Y(rr12)     ; ant y + reach > eater y: not y > eater y - reach, which
        addw rr2, #D_EATER_REACH ; goes below 0 near the top (docs/rules.md, Arithmetic traps)
        movw rr0, eater_y
        cmpw rr0, rr2
        br c, .eat
        br nz, .next
        mov r0, A_Y + 2(rr12)   ; equal in 8.8: more if the ant's last fraction byte is not 0
        cmp r0, #0
        br z, .next
.eat:   mov r0, A_TYPE(rr12)
        cmp r0, #AT_QUEEN
        br z, .queen
        clr r0
        mov A_HP(rr12), r0
        mov A_HP + 1(rr12), r0
        mov A_HP + 2(rr12), r0
        br .next
.queen: mov r0, A_FLAGS(rr12)
        bbs r0, #AF_EATEN, .next
        or r0, #1 << AF_EATEN
        mov A_FLAGS(rr12), r0
        movw rr6, rr12
        addw rr6, #A_HP
        movw rr0, #DMG_QUEEN_EATER
        clr r2
        call sub_hp
        mov r0, #T_FLASH
        mov A_FLASH(rr12), r0
.next:  addw rr12, #AS
        dec r9
        br .a
.end:   movw rr0, eater_y       ; past the top: gone
        cmpw rr0, #Y_EATER_END
        br nc, .on
        movw rr0, #0
        movw eater_y, rr0
.on:    ret

; ================================================================= the Queen
; Tick t (rr0, 1 on) of the Queen's emergence (emerge_tick): EASE108[t - 1] of the way up to
; T_EMERGE_Q - 1; at A_TO, still emerging, on T_EMERGE_Q; out on the next (the original's
; float progress reaches 1 a tick late). Keeps rr12, r15.
queen_emerge:
        cmpw rr0, #T_EMERGE_Q
        br nc, .end
        sll r1
        rlc r0
        addw rr0, #EASE108 - 2
        movw rr2, @rr0
        jmp lerp_y
.end:   br nz, .out
        mov r2, #$FF            ; tick T_EMERGE_Q: at A_TO, still emerging
        jmp lerp_end
.out:   mov r2, #~(1 << AF_EMERGE)
        jmp lerp_end

; The Queen's tick out of the hill (ant_tick, rr12), as the original's updateQueen: in every
; lane she chews the marble within D_CONTACT above her, DPT_QUEEN a tick; her brood timer
; counts down, and once it is out, with fewer than ANTS_MAX ants in the table, it starts
; again and she lays a brood; then she climbs SPD_QUEEN (halved while slowed), unless she
; chewed. Keeps rr12; r15 grows by the babies (brood). Uses r0-r11, r14.
queen_tick:
        clr r14                 ; lanes chewed
        clr r0
.lane:  mov A_LANE(rr12), r0    ; marble_ahead looks in her lane: each in turn
        movw rr8, #D_CONTACT
        call marble_ahead
        br z, .next
        inc r14
        movw rr6, rr10          ; marble HP (16.8) -= DPT_QUEEN / 256
        addw rr6, #M_HP
        clr r0
        mov r1, #hi(DPT_QUEEN)
        mov r2, #lo(DPT_QUEEN)
        call sub_hp
.next:  mov r0, A_LANE(rr12)
        inc r0
        cmp r0, #LANES
        br c, .lane
        mov r0, #QUEEN_LANE     ; her own lane again
        mov A_LANE(rr12), r0
        movw rr0, A_BROOD(rr12) ; the brood timer: at 0 it waits for room
        cmpw rr0, #0
        br z, .due
        decw rr0
        movw A_BROOD(rr12), rr0
        cmpw rr0, #0
        br nz, .move
.due:   mov r0, n_ants
        cmp r0, #ANTS_MAX
        br nc, .move
        movw rr0, #T_BROOD + 1  ; as at her spawn (spawn_ant)
        movw A_BROOD(rr12), rr0
        call brood
.move:  cmp r14, #0
        br nz, .done
        movw rr0, #SPD_QUEEN    ; y -= speed, halved while slowed
        mov r4, A_SLOW(rr12)
        cmp r4, #0
        br z, .full
        srl r0
        rrc r1
.full:  mov r4, A_Y + 2(rr12)
        sub r4, r1
        mov A_Y + 2(rr12), r4
        mov r4, A_Y + 1(rr12)
        sbc r4, r0
        mov A_Y + 1(rr12), r4
        mov r4, A_Y(rr12)
        sbc r4, #0
        mov A_Y(rr12), r4
.done:  ret

; The Queen (rr12) lays BROOD swarm babies at the end of the table, as the original's
; spawnQueenBrood: each in a lane drawn, x within BROOD_DX of its centre, y D_BROOD_OFF
; below her (Y_BROOD_MAX at most) plus rand x D_BROOD_JIT, then a number for its animation
; phase (drawn only): four random numbers. Out of the hill at once, with the swarm's HP for
; the level. The original's loop over its ants meets them this tick, so r15 (update_ants's
; count) grows by as many. Keeps rr12, r14. Uses r0-r11.
brood:
        mov r0, #BROOD
.one:   push r0
        mov r0, n_ants          ; rr10 -> the new record
        mov r11, r0
        clr r10
        inc r0
        mov n_ants, r0
        inc r15
        mult rr10, #AS
        addw rr10, #ants
        movw rr2, rr10          ; cleared: flags, armor, timers 0
        mov r1, #AS
        clr r0
.clr:   mov (rr2)+, r0
        dbnz r1, .clr
        mov r0, #AT_SWARM
        mov A_TYPE(rr10), r0
        mov r0, #LANES
        call rand_n
        mov A_LANE(rr10), r0
        movw rr0, #2 * BROOD_DX ; x = rand x 2 BROOD_DX - BROOD_DX
        call rand16
        subw rr0, #BROOD_DX
        movw A_X(rr10), rr0
        movw rr0, #D_BROOD_JIT
        call rand16
        movw rr2, A_Y(rr12)     ; y = min(Y_BROOD_MAX, her y + D_BROOD_OFF) + rand x jitter
        addw rr2, #D_BROOD_OFF
        cmpw rr2, #Y_BROOD_MAX
        br c, .y
        movw rr2, #Y_BROOD_MAX
.y:     addw rr2, rr0
        movw A_Y(rr10), rr2
        call random             ; its animationPhase
        movw rr2, #ant_max + 2 * AT_SWARM
        mov r0, @rr2
        mov A_HP(rr10), r0
        mov r0, 1(rr2)
        mov A_HP + 1(rr10), r0
        pop r0
        dec r0
        br nz, .one
        mov r0, lanes_stale     ; the lane lists take them in next tick
        or r0, #1
        mov lanes_stale, r0
        ret

; ----------------------------------------------------------------- sound
; The sound effects (the original has none: they are the port's). Once a pass of the main
; loop, after its ticks: the Sound button mutes and unmutes; an effect asked for (play_sfx)
; starts, replacing the one playing if it is as high (SFX_*, in order); and the one playing
; steps through its notes in sfx_notes, a step for each Timer1 tick since the last pass, so
; its notes keep their length when ticks run late and bunch up (after a screen's slow
; drawing, or on a busy board), and switches the sound off at its end. A note is 3 bytes:
; its length in ticks (bit 7: noise on channel 2, else a square tone on channel 0), then
; its time constant, high byte first (a tone of 5 MHz / (32 x (n - 1)) Hz; for noise, its
; rate). A length of 0 ends the effect. Uses r0-r6.
sound_tick:
        mov r0, pad             ; Sound held now, and at the last pass
        and r0, #1 << PAD_SOUND
        mov r1, sfx_mute
        mov r2, r1
        and r2, #1 << PAD_SOUND
        and r1, #1
        or r1, r0
        mov sfx_mute, r1
        cmp r0, #0
        br z, .req
        cmp r2, #0
        br nz, .req             ; held, not newly pressed
        xor r1, #1
        mov sfx_mute, r1
        call .off               ; muted or not, what played stops
.req:   mov r0, sfx_req
        cmp r0, #0
        br z, .run
        clr r1
        mov sfx_req, r1
        mov r1, sfx_mute
        bbs r1, #0, .run        ; muted: not played
        mov r1, sfx
        cmp r0, r1
        br c, .run              ; a higher one is playing
        mov sfx, r0
        clr r2
        mov r3, r0
        addw rr2, #sfx_start - 1
        mov r0, @rr2
        mov sfx_note, r0
        mov r0, #1
        mov sfx_t, r0
        clr SGC                 ; sfx_wave into channel 0's wave RAM
        clr r2
        mov r3, #SG0W0
        movw rr4, #sfx_wave
        mov r6, #16
.w:     mov r0, (rr4)+
        mov (rr2)+, r0
        dbnz r6, .w
        call .step              ; its first note now, timed from now
        mov r0, ticks
        mov sfx_seen, r0
        ret
.run:   mov r0, ticks           ; a step for each tick since the last pass
        mov r1, sfx_seen
        mov sfx_seen, r0
        sub r0, r1
        br z, .done
        mov r6, r0
.each:  call .step
        dec r6
        br nz, .each
.done:  ret
.step:  mov r0, sfx
        cmp r0, #0
        br z, .end
        mov r0, sfx_t
        dec r0
        mov sfx_t, r0
        br nz, .end
        clr r2                  ; the next note
        mov r3, sfx_note
        addw rr2, #sfx_notes
        mov r0, (rr2)+
        cmp r0, #0
        br z, .off
        mov r1, r0
        and r1, #$7F
        mov sfx_t, r1
        mov r4, (rr2)+          ; r4, r5: its time constant
        mov r5, (rr2)+
        mov r1, sfx_note
        add r1, #3
        mov sfx_note, r1
        clr SGC                 ; the last note off, while the time constant changes
        bbs r0, #7, .noise
        mov SG0TH, r4
        mov SG0TL, r5
        mov SG0L, #SFX_LEVEL
        mov SGC, #$81           ; the chip and channel 0
        ret
.noise: mov SG2TH, r4
        mov SG2TL, r5
        mov SG2L, #SFX_NOISE_LEVEL
        mov SGC, #$84           ; the chip and channel 2
.end:   ret
.off:   clr SGC
        clr r0
        mov sfx, r0
        ret

; Channel 0's wave: one period of a sine, 32 signed 4-bit steps (-8 to 7), the earlier step
; in each byte's low nibble. A square's odd harmonics made every note shrill; a sine has none.
sfx_wave:
        .db $20, $43, $65, $77, $77, $56, $34, $02, $DF, $BC, $9A, $88, $88, $A9, $CB, $FD

; Each effect's first note in sfx_notes (SFX_PLACE first).
sfx_start:
        .db sfx_place - sfx_notes, sfx_crumb - sfx_notes, sfx_kill - sfx_notes
        .db sfx_eater - sfx_notes, sfx_bomb - sfx_notes, sfx_lose - sfx_notes
        .db sfx_win - sfx_notes
SFX_NOISE = $80
sfx_notes:
sfx_place:
        .db 3, hi(NOTE_G5), lo(NOTE_G5), 0
sfx_crumb:
        .db 3, hi(NOTE_E5), lo(NOTE_E5), 5, hi(NOTE_A5), lo(NOTE_A5), 0
sfx_kill:
        .db 2, hi(NOTE_C5), lo(NOTE_C5), 2, hi(NOTE_G4), lo(NOTE_G4)
        .db 4, hi(NOTE_C4), lo(NOTE_C4), 0
sfx_eater:
        .db SFX_NOISE + 15, hi(NOISE_HISS), lo(NOISE_HISS), 0
sfx_bomb:
        .db SFX_NOISE + 30, hi(NOISE_RUMBLE), lo(NOISE_RUMBLE), 0
sfx_lose:
        .db 10, hi(NOTE_G4), lo(NOTE_G4), 10, hi(NOTE_E4), lo(NOTE_E4)
        .db 10, hi(NOTE_C4), lo(NOTE_C4), 24, hi(NOTE_G3), lo(NOTE_G3), 0
sfx_win:
        .db 6, hi(NOTE_C5), lo(NOTE_C5), 6, hi(NOTE_E5), lo(NOTE_E5)
        .db 6, hi(NOTE_G5), lo(NOTE_G5), 16, hi(NOTE_C6), lo(NOTE_C6), 0
sfx_notes_end:
        .if sfx_notes_end - sfx_notes > 256
        .error "sfx_notes: note offsets must fit a byte"
        .endif

code26_top:
        .if code26_top > $8000
        .error "bank $26 code is past 7FFF"
        .endif

; Back to bank $21 after game.s's data. Bank $21 stays mapped at 6000-7FFF for the whole run
; (start maps it; save_level maps it again after its BIOS call), so the code that runs once
; a level, on the player's input or only in tests lives here, after the data: level_init,
; the schedule's build, input, buying and placing, and the test script's runner (the
; script itself is in bank $22). tables.s follows it.
        .bank $21
        .org data21_end

; Reset the board for a new level (game.s's level_setup has set level and the counts).
level_init:
        mov r0, #3              ; both lane lists: made from nothing on the first tick
        mov lanes_stale, r0
        clr r0
        mov n_ants, r0
        mov n_marbles, r0
        mov held, r0
        mov n_shots, r0
        mov n_drops, r0
        mov n_shards, r0
        mov n_pieces, r0
        mov bar_top, r0
        mov lost_flag, r0
        mov won_flag, r0
        mov sched_done, r0
        mov r0, #2              ; the cursor starts mid-board
        mov cursor_lane, r0
        movw rr0, #CURSOR_START
        movw cursor_y, rr0
        mov r0, level           ; the level's record: CAMPAIGN + (level - 1) x CP_SIZE
        dec r0
        clr r2
        mov r3, r0
        mult rr2, #CP_SIZE
        addw rr2, #CAMPAIGN
        movw rr0, CP_CRUMBS(rr2)
        .if DEV_CASH
        movw rr0, #DEV_CRUMBS
        .endif
        movw crumbs, rr0
        mov r4, CP_FLAGS(rr2)
        mov lv_flags, r4
        movw rr0, CP_ITEMS(rr2) ; the level's items, then the tools
        mov r5, r4              ; the glove's bit
        and r5, #LV_GLOVE
        br z, .ng
        or r0, #1 << (IT_GLOVE - 8)
.ng:    and r4, #LV_EATER       ; the Ant Eater's bit too
        br z, .ne
        or r0, #1 << (IT_EATER - 8)
.ne:    movw unlocked, rr0
        movw rr2, #cooldowns    ; every item ready, the Ant Eater after T_EATER_FIRST
        mov r4, #2 * N_BAR_ITEMS
        clr r0
.cd:    mov (rr2)+, r0
        dbnz r4, .cd
        movw rr0, #T_EATER_FIRST
        movw cooldowns + 2 * IT_EATER, rr0
        movw rr0, #0            ; no sweep
        movw eater_y, rr0
        mov r2, #IT_SHOOTER     ; selected: the Shooter if unlocked, else the first item
        call item_bit
        br nz, .sel
        clr r2
.first: call item_bit
        br nz, .sel
        inc r2
        cmp r2, #N_ITEMS
        br c, .first
        mov r2, #SEL_NONE       ; nothing unlocked
.sel:   mov selected, r2
        mov last_sel, r2
        clr r2                  ; the bar: the unlocked items in order
        mov n_bar, r2
.bar:   call item_bit
        br z, .bn
        mov r0, n_bar
        clr r4
        mov r5, r0
        addw rr4, #bar_items
        mov @rr4, r2
        inc r0
        mov n_bar, r0
.bn:    inc r2
        cmp r2, #N_BAR_ITEMS    ; the items, then the tools
        br c, .bar
        clr r0                  ; each ant type's whole HP at spawn here, for the health
.mx:    mov sp_type, r0         ; bars: ant_hp's own, built in a scratch record
        movw rr12, #dr_new
        call ant_hp
        mov r0, sp_type
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #ant_max
        mov r1, dr_new + A_HP
        mov @rr2, r1
        mov r1, dr_new + A_HP + 1
        mov 1(rr2), r1
        inc r0
        cmp r0, #AT_QUEEN + 1
        br c, .mx
        movw rr0, #T_CRUMB_FIRST
        mov r2, lv_flags        ; the tutorial: no falling crumbs (not for 18 minutes)
        bbc r2, #LVB_TUTOR, .crumb
        movw rr0, #$FFFF
.crumb: movw next_crumb, rr0
        clr r0
        mov n_sched, r0
        mov sched_i, r0
        .if TEST_SCRIPT
        mov snap_n, r0
        mov script_buy, r0      ; no OP_BUY left over from a level before
        movw rr2, #test_script  ; a test script instead of the schedule (OP_SCHED makes it)
        call script_fetch
        ret
        .else
        movw rr0, #0
        movw script_ptr, rr0
        jmp build_sched
        .endif

; ----------------------------------------------------------------- the glove
; The port's glove (docs/rules.md, Where the port differs): a tap on a marble or a track
; piece picks it up (a tap on a spring cycles its strength instead, unless the glove is
; selected), and the next tap on the chute, or A, puts it down at the cursor: a marble
; falling as a new marble does, so it deals drop damage; a piece where the placing rules
; allow it. B puts it back as it was. With the glove's row selected, A picks up the marble
; or piece nearest the cursor; with nothing selected, A cycles the spring there.
        .if D_TAP_SPRING != D_GLOVE_PIECE
        .error "tap_item finds a spring to cycle with the glove's reach for a piece"
        .endif

; Phase 1: the glove's cooldown counts down, but not while something is held. Uses r0, r1.
glove_tick:
        mov r0, held
        cmp r0, #0
        br nz, .done
        movw rr0, cooldowns + 2 * IT_GLOVE
        cmpw rr0, #0
        br z, .done
        decw rr0
        movw cooldowns + 2 * IT_GLOVE, rr0
.done:  ret

; rr12 -> the marble in lane cursor_lane whose stored y is nearest rr6 (8.8), within
; D_GLOVE_MARBLE; Z set and rr12 = 0 if none. The first of equals. rr8 = its distance
; (D_GLOVE_MARBLE + 1 if none). Uses r0-r3, r5, r8-r11.
near_marble:
        movw rr12, #0
        movw rr8, #D_GLOVE_MARBLE + 1   ; the nearest so far
        movw rr10, #marbles
        mov r5, n_marbles
.m:     cmp r5, #0
        br z, .done
        mov r0, M_LANE(rr10)
        mov r1, cursor_lane
        cmp r0, r1
        br nz, .next
        mov r0, M_Y(rr10)       ; |y - rr6|, 8.8
        mov r1, M_Y + 1(rr10)
        subw rr0, rr6
        br nc, .pos
        movw rr2, #0
        subw rr2, rr0
        movw rr0, rr2
.pos:   cmpw rr0, rr8
        br nc, .next
        movw rr8, rr0
        movw rr12, rr10
.next:  addw rr10, #MS
        dec r5
        br .m
.done:  cmpw rr12, #0
        ret

; What the glove would take at y rr6 (8.8) in lane cursor_lane, as the original's
; findNearestItem: the nearest marble within D_GLOVE_MARBLE (rr12, or 0), unless a piece
; on the board within D_GLOVE_PIECE is nearer still (r9 = its index + 1, rr4 -> it, Z
; clear; else r9 = 0, Z set). Pieces lie in the drop range: rr6 is clamped to it for them,
; so a tap on row 9 (168) reaches one at Y_DROP_MAX. Uses r0-r13.
near_item:
        call near_marble
        cmpw rr6, #Y_DROP_MIN
        br nc, .lo
        movw rr6, #Y_DROP_MIN
.lo:    cmpw rr6, #Y_DROP_MAX + 1
        br c, .hi
        movw rr6, #Y_DROP_MAX
.hi:    cmpw rr8, #D_GLOVE_PIECE        ; a piece must be nearer than both
        br c, near_piece
        movw rr8, #D_GLOVE_PIECE
; r9 = the index + 1 of the piece on the board in lane cursor_lane whose y is nearest rr6
; (8.8) and nearer than rr8, the first of equals: rr4 -> it, Z clear. None: r9 = 0, Z set.
; Keeps rr6, rr12. Uses r0-r5, r8-r11.
near_piece:
        movw rr4, #pieces
        clr r10                 ; the nearest's index + 1 (0: none yet)
        clr r11                 ; this piece's index
.p:     mov r0, n_pieces
        cmp r11, r0
        br nc, .done
        mov r0, P_TYPE(rr4)
        bbs r0, #P_HELD, .next
        mov r0, P_LANE(rr4)
        mov r1, cursor_lane
        cmp r0, r1
        br nz, .next
        call piece_dy
        cmpw rr0, rr8
        br nc, .next
        movw rr8, rr0
        mov r10, r11
        inc r10
.next:  addw rr4, #PSZ
        inc r11
        br .p
.done:  mov r9, r10
        cmp r9, #0
        br z, .none
        mov r0, r9
        dec r0
        call piece_at
        cmp r9, #0              ; Z clear
.none:  ret

; A tap on the chute, the cursor moved to its cell (play_input). With nothing held: what
; the glove would take within reach of the cell's middle (near_item; for marbles not
; clamped to the drop range, so a marble at rest is in reach; for pieces clamped): a spring has its strength cycled, unless the
; glove is selected; anything else, with the glove unlocked, is picked up if the glove is
; ready. Either way the tap does nothing else: Z clear. Else Z set, and the tap acts (act).
; Uses r0-r13.
tap_item:
        mov r0, held
        cmp r0, #0
        br nz, .no
        mov r0, touch_row       ; the cell's middle: y = row x 16 + 8 on screen, 8.8
        clr r6
        mov r7, r0
        mult rr6, #16
        addw rr6, #8 + SCREEN_DY
        mov r6, r7
        clr r7
        call near_item
        br z, .marble
        mov r0, P_TYPE(rr4)     ; a spring, the glove not selected: cycled
        cmp r0, #IT_SPRING
        br nz, .glove
        mov r0, selected
        cmp r0, #IT_GLOVE
        br z, .glove
        call cycle
        br .yes
.marble: cmpw rr12, #0
        br z, .no
.glove: mov r2, #IT_GLOVE       ; keeps r9 and rr12
        call item_bit
        br z, .no
        cmp r9, #0
        br z, .take
        call take_piece
        br .yes
.take:  call take
.yes:   mov r0, #1
        cmp r0, #0
        ret
.no:    clr r0
        cmp r0, #0
        ret

; Pick up marble rr12 if the glove is ready: its record goes to held_rec and off the board.
; Uses r0-r9.
take:   movw rr0, cooldowns + 2 * IT_GLOVE
        cmpw rr0, #0
        br nz, .no
        movw rr2, rr12
        movw rr4, #held_rec
        mov r1, #MS
.c:     mov r0, (rr2)+
        mov (rr4)+, r0
        dbnz r1, .c
        mov r0, #1
        mov held, r0
        mov r0, #$FF            ; marked to go, as a dead marble is
        mov M_TYPE(rr12), r0
        jmp purge_marbles
.no:    ret

; Pick up piece r9 - 1 if the glove is ready: held where it is (P_HELD), off the board,
; and its picture blanked on both pages. Uses r0-r9.
take_piece:
        movw rr0, cooldowns + 2 * IT_GLOVE
        cmpw rr0, #0
        br nz, .no
        mov r0, r9
        dec r0
        mov held_k, r0
        call piece_at
        mov r0, P_TYPE(rr4)
        or r0, #1 << P_HELD
        mov P_TYPE(rr4), r0
        mov r0, #2
        mov held, r0
        call piece_spot         ; blank where it was: drawn opaque, it is never listed
        mov r2, #PIECE_W
        mov r3, #PIECE_H
        mov r8, #BLANK_X
        mov r9, #BLANK_Y
        mov r7, #DMC_OPAQUE
        jmp blit_both
.no:    ret

; Spring rr4's strength goes 4, 1, 2, 3, 4 (the original's tap on a spring). Uses r0.
cycle:  mov r0, P_STR(rr4)
        and r0, #3
        inc r0
        mov P_STR(rr4), r0
        ret

; A, or a tap on the chute that tap_item left, at the cursor: put down what is held; or,
; with the glove selected, pick up the marble or piece nearest the cursor; or, with
; nothing selected, cycle the spring there; or buy.
act:    mov r0, held
        cmp r0, #0
        jmp nz, put_down
        mov r0, selected
        cmp r0, #SEL_NONE
        br z, .spring
        cmp r0, #IT_GLOVE
        jmp nz, buy
        movw rr6, cursor_y
        call near_item
        jmp nz, take_piece
        cmpw rr12, #0
        jmp nz, take
        ret
.spring: movw rr6, cursor_y
        movw rr8, #D_TAP_SPRING
        call near_piece
        br z, .no
        mov r0, P_TYPE(rr4)
        cmp r0, #IT_SPRING
        jmp z, cycle
.no:    ret

; B: what is held goes back as it was, where it was, and the glove's cooldown does not
; start (the original's cancel); else B deselects.
press_b:
        mov r0, held
        cmp r0, #2
        br z, .piece
        cmp r0, #0
        jmp nz, unhold
        mov r0, #SEL_NONE
        mov selected, r0
        ret
.piece: mov r0, held_k          ; the piece: on the board again, where it was
        call piece_at
        mov r0, P_TYPE(rr4)
        and r0, #$FF ^ (1 << P_HELD)
        mov P_TYPE(rr4), r0
        clr r0
        mov held, r0
        ret

; Put the held marble back on the board as held_rec has it: rr10 -> it, Z clear. Refused
; (Z set, ERR_MARBLES_FULL) while the marble table is full: it stays held. Uses r0-r5.
unhold: mov r0, n_marbles
        cmp r0, #MARBLE_SLOTS
        br c, .room
        mov r0, #ERR_MARBLES_FULL
        mov error, r0
        clr r0
        cmp r0, #0
        ret
.room:  call marble_at          ; rr10 -> the new record, at the end of the table
        clr r2                  ; order[n] = n, as place_item
        mov r3, r0
        addw rr2, #order
        mov @rr2, r0
        inc r0
        mov n_marbles, r0
        mov r0, lanes_stale     ; the lanes change, and order[] needs sorting
        or r0, #6
        mov lanes_stale, r0
        movw rr2, #held_rec
        movw rr4, rr10
        mov r1, #MS
.c:     mov r0, (rr2)+
        mov (rr4)+, r0
        dbnz r1, .c
        clr r0
        mov held, r0
        mov r0, #1
        cmp r0, #0
        ret

; Put the held marble down at the cursor, falling from there at V_ROLL with no fall yet, as
; place_item places a new marble: it deals drop damage. It keeps its HP, ability timer, fuse
; and poison, and the glove's cooldown (T_GLOVE) starts. Refused while the table is full.
; A held piece goes down at the cursor if the placing rules allow it there (piece_ok; it is
; not on the board meanwhile), else it stays held.
put_down:
        mov r0, held
        cmp r0, #2
        br z, .piece
        call unhold
        br z, .no
        mov r0, cursor_lane
        mov M_LANE(rr10), r0
        movw rr0, cursor_y
        mov M_Y(rr10), r0
        mov M_Y + 1(rr10), r1
        clr r0
        mov M_Y + 2(rr10), r0
        mov M_VY(rr10), r0
        mov M_DIST(rr10), r0
        mov M_DIST + 1(rr10), r0
        mov M_DIST + 2(rr10), r0
        mov M_XOFF(rr10), r0
        mov M_XOFF + 1(rr10), r0
        mov r0, #hi(V_ROLL)
        mov M_VY + 1(rr10), r0
        mov r0, #lo(V_ROLL)
        mov M_VY + 2(rr10), r0
        mov r0, #1 << MF_FALL
        mov M_FLAGS(rr10), r0
        call on_piece
.cool:  movw rr0, #T_GLOVE
        movw cooldowns + 2 * IT_GLOVE, rr0
.no:    ret
.piece: mov r0, held_k
        call piece_at
        mov r0, P_TYPE(rr4)
        and r0, #$FF ^ (1 << P_HELD)
        mov arg_item, r0
        mov r0, cursor_lane
        mov arg_lane, r0
        movw rr0, cursor_y
        movw arg_y, rr0
        call piece_ok
        br z, .no
        mov r0, held_k
        call piece_at
        mov r0, arg_item        ; on the board again, there
        mov P_TYPE(rr4), r0
        mov r0, arg_lane
        mov P_LANE(rr4), r0
        movw rr0, arg_y
        movw P_Y(rr4), rr0
        clr r0
        mov held, r0
        br .cool

; What is held, drawn on the cursor, then the cursor: play's drawing ends here
; (walk_frame is 0 after draw_shards).
draw_held:
        mov r0, held
        cmp r0, #0
        jmp z, draw_cursor
        cmp r0, #2
        br z, .piece
        mov r0, held_rec + M_TYPE
        clr r12
        mov r13, r0
        sll r13
        sll r13
        addw rr12, #spr_marble
        mov r0, cursor_lane
        call lane_x
        mov r1, cursor_y
        call put_centred
        jmp draw_cursor
.piece: mov r0, held_k
        call piece_at
        call piece_sheet
        mov r0, cursor_lane
        call lane_x
        sub r0, #PIECE_W / 2
        clr r6
        mov r7, cursor_y
        subw rr6, #SCREEN_DY + PIECE_H / 2
        mov r2, #PIECE_W
        mov r3, #PIECE_H
        call put_sprite
        jmp draw_cursor

; ----------------------------------------------------------------- track pieces
; docs/rules.md, Track pieces. The table (P_*) only grows: the glove holds a piece in place.
        .if PIECE_X + (PIECE_FRAMES - 1) * PIECE_W > 255
        .error "piece_sheet: the pieces' pictures must start before sheet x 256"
        .endif

; After the marble at rr10 moves (r14: blocked), as the original's updateTrackInteraction:
; its slide across after a ramp (drawn only) eases back by V_SLIDE; the piece it last met
; re-arms once the marble is in another lane or more than D_REARM away; then, not blocked,
; moving down and on no piece, it meets the first piece in its lane within D_TRIGGER (table
; order): a boost (V_BOOST at once, boosted, falling, D_BOOST_BONUS more fall), a ring
; (RING_PAY crumbs), a spring (launched up at SPRING_V for its strength and the marble's y,
; falling again from no fall) or a ramp (in the next lane that way at once, sliding across
; from the old one). Only with pieces on the board (marble_tick tests n_pieces). Keeps rr10,
; r14, r15; uses r0-r9, rr12.
track_tick:
        movw rr0, M_XOFF(rr10)
        cmpw rr0, #0
        br z, .rearm
        bbs r0, #7, .left
        subw rr0, #V_SLIDE
        br nc, .x
        movw rr0, #0
        br .x
.left:  addw rr0, #V_SLIDE
        br nc, .x
        movw rr0, #0
.x:     movw M_XOFF(rr10), rr0
.rearm: mov r0, M_PIECE(rr10)
        cmp r0, #0
        br z, .meet
        dec r0
        call piece_at
        mov r0, P_LANE(rr4)
        mov r1, M_LANE(rr10)
        cmp r0, r1
        br nz, .free
        mov r6, M_Y(rr10)
        mov r7, M_Y + 1(rr10)
        call piece_dy
        cmpw rr0, #D_REARM         ; > 40 is 2730.67: 2731 re-arms (a whole-px
                                ; start never lands on it: untested at the edge)
        jmp c, .done            ; still on it: it meets nothing
.free:  clr r0
        mov M_PIECE(rr10), r0
.meet:  cmp r14, #0             ; blocked: nothing
        jmp nz, .done
        mov r0, M_VY(rr10)      ; moving down: vy > 0
        bbs r0, #7, .up
        mov r1, M_VY + 1(rr10)
        or r0, r1
        mov r1, M_VY + 2(rr10)
        or r0, r1
        br nz, .down
.up:    jmp .done
.down:  mov r0, M_LANE(rr10)
        mov r8, r0
        mov r6, M_Y(rr10)
        mov r7, M_Y + 1(rr10)
        movw rr12, #D_TRIGGER + 1
        call find_piece         ; rr4 -> it, r9 = its index
        jmp z, .done
        mov r0, P_TYPE(rr4)
        cmp r0, #IT_SPRING
        jmp z, .spring
        cmp r0, #IT_BOOST
        br c, .ramp
        br z, .boost
        movw rr0, crumbs        ; the ring: RING_PAY crumbs, straight onto the count
        addw rr0, #RING_PAY
        br nc, .sum
        movw rr0, #$FFFF
.sum:   movw crumbs, rr0
        br .met
.boost: movw rr0, #V_BOOST >> 8 ; vy = V_BOOST (3 bytes)
        mov M_VY(rr10), r0
        mov M_VY + 1(rr10), r1
        mov r0, #V_BOOST & $FF
        mov M_VY + 2(rr10), r0
        mov r0, M_FLAGS(rr10)   ; boosted, and falling again
        or r0, #(1 << MF_FALL) | (1 << MF_BOOST)
        mov M_FLAGS(rr10), r0
        mov r0, M_DIST + 1(rr10) ; fall distance (16.8) += D_BOOST_BONUS (8.8), carried
        mov r1, M_DIST + 2(rr10)
        addw rr0, #D_BOOST_BONUS
        mov M_DIST + 1(rr10), r0
        mov M_DIST + 2(rr10), r1
        mov r0, M_DIST(rr10)
        adc r0, #0
        mov M_DIST(rr10), r0
        br .met
.ramp:  mov r1, M_LANE(rr10)    ; the next lane that way
        mov r8, r1
        dec r8
        cmp r0, #IT_RAMP_L
        br z, .way
        add r8, #2
.way:   cmp r8, #LANES          ; none (a ramp is never placed so): nothing
        br nc, .done
        mov r0, r8
        mov M_LANE(rr10), r0
        mov r0, r1              ; drawn sliding across from the old lane's centre
        call lane_x
        mov r1, r0
        mov r0, r8
        call lane_x
        sub r1, r0
        mov M_XOFF(rr10), r1
        clr r0
        mov M_XOFF + 1(rr10), r0
        mov r0, lanes_stale     ; the lane lists change (update_marbles makes them again)
        or r0, #2
        mov lanes_stale, r0
.met:   mov r0, r9              ; on this piece now
        inc r0
        mov M_PIECE(rr10), r0
.done:  ret
.spring: mov r0, M_Y(rr10)      ; the launch for the marble's y, to the nearest px, and the
        mov r1, M_Y + 1(rr10)   ; spring's strength: SPRING_V's row
        bbc r1, #7, .round
        inc r0
.round: sub r0, #SPRING_Y0
        br nc, .low
        clr r0
.low:   cmp r0, #SPRING_N
        br c, .row
        mov r0, #SPRING_N - 1
.row:   mov r3, P_STR(rr4)      ; ((strength - 1) x SPRING_N + row) x 3
        dec r3
        clr r2
        mult rr2, #SPRING_N
        add r3, r0
        adc r2, #0
        movw rr0, rr2
        addw rr0, rr2
        addw rr0, rr2
        addw rr0, #SPRING_V
        mov r4, (rr0)+          ; vy = -it
        mov r5, (rr0)+
        mov r6, @rr0
        com r4
        com r5
        com r6
        add r6, #1
        adc r5, #0
        adc r4, #0
        mov M_VY(rr10), r4
        mov M_VY + 1(rr10), r5
        mov M_VY + 2(rr10), r6
        clr r0                  ; falling again, from no fall
        mov M_DIST(rr10), r0
        mov M_DIST + 1(rr10), r0
        mov M_DIST + 2(rr10), r0
        mov r0, M_FLAGS(rr10)
        or r0, #1 << MF_FALL
        mov M_FLAGS(rr10), r0
        br .met

; rr4 -> piece r0. Keeps r0.
piece_at:
        clr r4
        mov r5, r0
        mult rr4, #PSZ
        addw rr4, #pieces
        ret

; rr0 = |the y of piece rr4 - rr6|, 8.8. Uses r0-r3.
piece_dy:
        movw rr0, P_Y(rr4)
        subw rr0, rr6
        br nc, .pos
        movw rr2, #0
        subw rr2, rr0
        movw rr0, rr2
.pos:   ret

; The first piece on the board (not held), in table order, in lane r8 whose y is less than
; rr12 (8.8) from rr6: rr4 -> it, r9 = its index, Z clear; none: Z set. Uses r0-r5, r9.
find_piece:
        movw rr4, #pieces
        clr r9
.p:     mov r0, n_pieces
        cmp r9, r0
        br nc, .none
        mov r0, P_TYPE(rr4)
        bbs r0, #P_HELD, .next
        mov r0, P_LANE(rr4)
        cmp r0, r8
        br nz, .next
        call piece_dy
        cmpw rr0, rr12
        br c, .yes
.next:  addw rr4, #PSZ
        inc r9
        br .p
.none:  clr r0
        cmp r0, #0
        ret
.yes:   mov r0, #1
        cmp r0, #0
        ret

; The marble just placed or put down at rr10 starts on the first piece in its lane within
; D_TRIGGER (M_PIECE), as the original's placeItem and dropHeldItem: it does not meet that
; piece until it re-arms. Keeps rr10. Uses r0-r9, rr12.
on_piece:
        mov r0, n_pieces        ; none on the board (often): quick
        cmp r0, #0
        br nz, .look
        mov M_PIECE(rr10), r0
        ret
.look:  mov r0, M_LANE(rr10)
        mov r8, r0
        mov r6, M_Y(rr10)
        mov r7, M_Y + 1(rr10)
        movw rr12, #D_TRIGGER + 1
        call find_piece
        br nz, .on
        mov r9, #$FF            ; none: M_PIECE 0
.on:    mov r0, r9
        inc r0
        mov M_PIECE(rr10), r0
        ret

; ================================================================= buying
; Buy the selected item at the cursor, as the original's placeItem: refused while its
; cooldown runs or the crumbs are short of its cost. Placed, it costs ITEM_COST, starts its
; ITEM_CD cooldown (counted down from this tick's phase 4) and stays selected (the
; original deselects: docs/rules.md, Selection); the cursor keeps the clamped y.
buy:    mov r0, selected
        cmp r0, #SEL_NONE
        br z, .no
        cmp r0, #IT_EATER       ; the Ant Eater: called
        jmp z, call_eater
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #cooldowns
        movw rr0, @rr2
        cmpw rr0, #0
        br nz, .no
        call item_cost          ; rr6 = its cost
        movw rr0, crumbs
        cmpw rr0, rr6
        br c, .no
        mov r0, selected
        mov arg_item, r0
        mov r0, cursor_lane
        mov arg_lane, r0
        movw rr0, cursor_y
        movw arg_y, rr0
        call place_item
        br z, .no               ; no room
        movw rr0, arg_y
        movw cursor_y, rr0
        .if DEV_CASH == 0       ; paid for (DEV_CASH: free)
        call item_cost
        movw rr0, crumbs
        subw rr0, rr6
        movw crumbs, rr0
        .endif
        mov r0, #SFX_PLACE
        call play_sfx
        mov r0, selected        ; its cooldown starts
        clr r2
        mov r3, r0
        sll r3
        movw rr4, rr2
        addw rr2, #ITEM_CD
        movw rr0, @rr2
        addw rr4, #cooldowns
        movw @rr4, rr0
        mov r0, selected
        mov last_sel, r0
.no:    ret

; rr6 = the selected item's cost. Uses r2, r3.
item_cost:
        mov r3, selected
        clr r2
        sll r3
        addw rr2, #ITEM_COST
        movw rr6, @rr2
        ret

; Z clear if item r2 is unlocked in this level. Uses r3, r4.
item_bit:
        mov r3, unlocked + 1
        mov r4, r2
        cmp r4, #8
        br c, .lo
        mov r3, unlocked
        sub r4, #8
.lo:    cmp r4, #0
        br z, .t
.s:     srl r3
        dbnz r4, .s
.t:     and r3, #1
        ret

; ================================================================= placing
; Place item arg_item in lane arg_lane at stored y arg_y (8.8), clamped to the drop range:
; a marble, or a track piece (place_piece). Free: buy charges for it. Sets Z clear if placed.
place_item:
        movw rr0, arg_y         ; clamp to Y_DROP_MIN..Y_DROP_MAX
        cmpw rr0, #Y_DROP_MIN
        br nc, .lo
        movw rr0, #Y_DROP_MIN
.lo:    cmpw rr0, #Y_DROP_MAX + 1
        br c, .hi
        movw rr0, #Y_DROP_MAX
.hi:    movw arg_y, rr0
        mov r0, arg_item
        cmp r0, #N_MARBLES
        jmp nc, place_piece
        mov r0, n_marbles
        cmp r0, #MARBLE_SLOTS
        br c, .room
        mov r0, #ERR_MARBLES_FULL
        mov error, r0
        clr r0                  ; Z: not placed
        cmp r0, #0
        ret
.room:  call marble_at          ; rr10 = the new record, at the end of the table
        clr r2                  ; order[n] = n: sort_marbles puts it in its place
        mov r3, r0
        addw rr2, #order
        mov @rr2, r0
        mov r1, lanes_stale     ; the lanes change, and order[] needs sorting
        or r1, #6
        mov lanes_stale, r1
        inc r0
        mov n_marbles, r0
        movw rr8, rr10          ; clear it
        mov r1, #MS
        clr r0
.clr:   mov (rr8)+, r0
        dbnz r1, .clr
        mov r0, arg_item
        mov M_TYPE(rr10), r0
        mov r0, arg_lane
        mov M_LANE(rr10), r0
        movw rr0, arg_y         ; y: 8.8, then a zero byte of fraction
        mov M_Y(rr10), r0
        mov M_Y + 1(rr10), r1
        mov r0, #hi(V_ROLL)     ; rolling at V_ROLL, falling (a placed marble can hurt)
        mov M_VY + 1(rr10), r0
        mov r0, #lo(V_ROLL)
        mov M_VY + 2(rr10), r0
        mov r0, arg_item        ; HP from MARBLE_HP
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #MARBLE_HP
        movw rr0, @rr2
        mov M_HP(rr10), r0
        mov M_HP + 1(rr10), r1
        mov r0, #1 << MF_FALL
        mov M_FLAGS(rr10), r0
        mov r0, #T_FUSE
        mov M_FUSE(rr10), r0
        call on_piece           ; on a piece already: it does not meet it until it re-arms
        mov r0, #1              ; Z clear: placed
        cmp r0, #0
        ret

; Place piece arg_item at arg_lane, arg_y (place_item has clamped it), as the original's
; placeItem: refused (Z set) where piece_ok says no, or with the table full
; (ERR_PIECES_FULL). A spring starts at strength 4. Z clear if placed. Uses r0-r9, rr12.
place_piece:
        call piece_ok
        br z, .no
        mov r0, n_pieces
        cmp r0, #PIECE_SLOTS
        br c, .room
        mov r0, #ERR_PIECES_FULL
        mov error, r0
.no:    clr r0
        cmp r0, #0
        ret
.room:  call piece_at
        inc r0
        mov n_pieces, r0
        mov r0, arg_item
        mov P_TYPE(rr4), r0
        mov r0, arg_lane
        mov P_LANE(rr4), r0
        movw rr0, arg_y
        movw P_Y(rr4), rr0
        mov r0, #4
        mov P_STR(rr4), r0
        mov r0, #1
        cmp r0, #0
        ret

; Z clear if piece arg_item may go at arg_lane, arg_y, as the original's validatePlacement:
; a ramp needs a lane that way, and no piece on the board (a held one is not) may be within
; D_PIECE_GAP in the lane. Uses r0-r9, rr12.
piece_ok:
        mov r0, arg_lane
        mov r8, r0
        mov r0, arg_item
        cmp r0, #IT_RAMP_L
        br nz, .r
        cmp r8, #0
        br z, .no
.r:     cmp r0, #IT_RAMP_R
        br nz, .gap
        cmp r8, #LANES - 1
        br z, .no
.gap:   movw rr6, arg_y
        movw rr12, #D_PIECE_GAP ; < 44 is 3003.73: 3004 is allowed (pieces sit
                                ; whole px apart, so only 11 px vs 12 is tested)
        call find_piece
        br nz, .no
        mov r0, #1
        cmp r0, #0
        ret
.no:    clr r0
        cmp r0, #0
        ret

; r8, r9 = piece rr4's picture in the sheet (art/piece.txt): the spring's by its strength
; (frames 0-3), then the left ramp, the right ramp, the boost and the ring (4-7). Uses r2, r3.
piece_sheet:
        mov r3, P_TYPE(rr4)
        and r3, #$FF ^ (1 << P_HELD)
        sub r3, #IT_RAMP_L - 4
        cmp r3, #4
        br nc, .f
        mov r3, P_STR(rr4)
        dec r3
.f:     clr r2
        mult rr2, #PIECE_W
        add r3, #PIECE_X
        mov r8, r3
        mov r9, #PIECE_Y
        ret

; r0, r1 = piece rr4's top left on screen: centred on its lane and y. Uses r2, r3.
piece_spot:
        mov r0, P_LANE(rr4)
        call lane_x
        sub r0, #PIECE_W / 2
        mov r1, P_Y(rr4)        ; whole px
        sub r1, #SCREEN_DY + PIECE_H / 2
        ret

; Every piece on the board, drawn opaque on the back page first thing after the erases
; (render), so a piece is never listed: it is drawn again every frame where it is, and the
; sprites go over it. Keeps r10-r14.
draw_pieces:
        pushw rr10
        movw rr10, #pieces
        mov r0, n_pieces
        mov r15, r0
.p:     cmp r15, #0
        br z, .done
        mov r0, P_TYPE(rr10)
        bbs r0, #P_HELD, .next
        movw rr4, rr10
        call piece_sheet
        call piece_spot
        mov r2, #PIECE_W
        mov r3, #PIECE_H
        mov r7, #DMC_OPAQUE
        call blit
.next:  addw rr10, #PSZ
        dec r15
        br .p
.done:  popw rr10
        ret

; ----------------------------------------------------------------- the item bar's scroll
; With more items than BAR_ROWS, keep the selected one in view with a row to spare past it
; when there is more that way: bar_top moves, and the rows are drawn again (bar_draw).
; hud_update calls it every frame. Uses r0-r9, r12-r14.
bar_scroll:
        mov r0, n_bar
        cmp r0, #BAR_ROWS + 1
        br c, .done             ; all in view
        mov r1, selected        ; r2 = the selected item's place on the bar
        clr r2
.f:     cmp r2, r0
        br nc, .done            ; not on the bar (nothing selected)
        clr r4
        mov r5, r2
        addw rr4, #bar_items
        mov r3, @rr4
        cmp r3, r1
        br z, .got
        inc r2
        br .f
.got:   mov r3, bar_top         ; r3 = the new first row's item
        mov r4, r3
        inc r4
        cmp r2, r4
        br nc, .below
        mov r3, r2              ; in the first row or above: one row above it, if any
        cmp r3, #0
        br z, .set
        dec r3
        br .set
.below: mov r4, r3              ; in the last row or below: one row below it, if any
        add r4, #BAR_ROWS - 2
        cmp r4, r2
        br nc, .set
        mov r3, r2
        sub r3, #BAR_ROWS - 2
.set:   mov r4, n_bar           ; no further than the last full window
        sub r4, #BAR_ROWS
        cmp r4, r3
        br nc, .ok
        mov r3, r4
.ok:    mov r0, bar_top
        cmp r0, r3
        br z, .done
        mov bar_top, r3
        clr r15                 ; the rows as they were: a tool's cost blanked
        jmp bar_draw
.done:  ret

; The bar's rows from bar_top on: each icon, on both pages, and with more items than rows
; an arrow at the first row's end if there are items above, and at the last row's if there
; are items below. Each row's cost, mark and cooldown bar are drawn again by hud_update,
; but on a clear screen (r15 not 0) a tool's blank cost is there already. Uses r0-r9,
; r12-r14.
bar_draw:
        clr r14
.icon:  cmp r14, #BAR_ROWS
        br nc, .arrows
        mov r0, bar_top
        add r0, r14
        mov r1, n_bar
        cmp r0, r1
        br nc, .arrows
        clr r2
        mov r3, r0
        addw rr2, #bar_items
        mov r0, @rr2
        mov r1, #$FF            ; its cost: drawn again,
        cmp r15, #0
        br z, .dim
        cmp r0, #N_ITEMS        ; unless it is a tool's, on a clear screen
        br c, .dim
        mov r1, #4
.dim:   clr r4
        mov r5, r14
        addw rr4, #hud_dim
        mov @rr4, r1
        clr r2
        mov r3, r0
        sll r3
        addw rr2, #spr_icon
        mov r0, (rr2)+
        mov r8, r0
        mov r0, @rr2
        mov r9, r0
        mov r0, #BAR_ICON_X
        mov r1, r14
        swap r1                 ; y = row x 16
        mov r2, #I_GOLD_W
        mov r3, #I_GOLD_H
        mov r7, #DMC_OPAQUE
        call blit_both
        inc r14
        br .icon
.arrows: mov r0, n_bar
        cmp r0, #BAR_ROWS + 1
        br c, .reset
        mov r0, #' '
        mov r1, bar_top
        cmp r1, #0
        br z, .up
        mov r0, #ARROW_UP
.up:    movw rr12, #VRAM0 + BAR_ARROW_X * COLUMN + 4 / 4
        call put_char
        mov r0, #' '
        mov r1, bar_top
        add r1, #BAR_ROWS
        mov r2, n_bar
        cmp r1, r2
        br nc, .down
        mov r0, #ARROW_DOWN
.down:  movw rr12, #VRAM0 + BAR_ARROW_X * COLUMN + ((BAR_ROWS - 1) * 16 + 4) / 4
        call put_char
.reset: movw rr2, #hud_mark     ; each row's mark and cooldown: drawn again
        mov r4, #2 * BAR_ROWS
        mov r0, #$FF
.h:     mov (rr2)+, r0
        dbnz r4, .h
        ret

; ----------------------------------------------------------------- health bars
; As the original draws them (docs/rules.md, Health bars): over a damaged ant out of the
; hill, BAR_ANT_W / 2 px wide, and over a damaged marble of more than 1 HP, BAR_MARBLE_W / 2;
; over the Queen out of the hill, damaged or not, BAR_QUEEN_W / 2 (above her antennae, where
; the original's overlaps them); BAR_H px tall, BAR_GAP px above the sprite, filled ceil(HP x width / full HP) px, at
; least 1. The bar is not listed itself: the sprite's rectangle grows up over it, so a bar
; must be no wider than its sprite (or it leaves trails), and draw_bar tells the strips
; apart by their widths.
        .if (BAR_ANT_W / 2 > A_FAST_W) | (BAR_ANT_W / 2 > A_SWARM_W) | (BAR_ANT_W / 2 > A_MITE_W) | (BAR_MARBLE_W / 2 > M_GOLD_W) | (BAR_QUEEN_W / 2 > A_QUEEN_W)
        .error "a health bar is wider than its sprite: its erase rectangle would not cover it"
        .endif
        .if (BAR_ANT_W == BAR_MARBLE_W) | (BAR_QUEEN_W == BAR_ANT_W) | (BAR_QUEEN_W == BAR_MARBLE_W)
        .error "draw_bar tells the bars apart by width"
        .endif

; Draw ant rr10 as put_centred does (screen x r0, stored y r1, rr12 -> its sprite), then
; its health bar if it is damaged and out of the hill. Most are not: they cost only the
; test (put_centred takes r2-r9 anyway). Keeps r10-r15.
put_ant:
        mov r4, A_FLAGS(rr10)
        bbs r4, #AF_EMERGE, .plain
        mov r4, A_TYPE(rr10)    ; rr8 = its type's whole HP at spawn
        clr r2
        mov r3, r4
        sll r3
        addw rr2, #ant_max
        movw rr8, @rr2
        mov r6, A_HP(rr10)      ; rr6 = its whole HP
        mov r7, A_HP + 1(rr10)
        mov r5, #BAR_QUEEN_W / 2 ; the Queen's bar shows, damaged or not
        cmp r4, #AT_QUEEN
        br z, put_barred
        cmpw rr6, rr8
        br c, .bar
.plain: jmp put_centred
.bar:   mov r5, #BAR_ANT_W / 2
        br put_barred

; Draw marble rr10 as put_centred does, then its health bar if it is damaged and has more
; than 1 HP (not the Bomb or Glass), as the original. Keeps r10-r15.
put_marble:
        mov r4, M_TYPE(rr10)    ; rr8 = its type's whole HP when placed
        clr r2
        mov r3, r4
        sll r3
        addw rr2, #MARBLE_HP
        movw rr8, @rr2
        cmpw rr8, #2
        br c, .plain
        mov r6, M_HP(rr10)      ; rr6 = its whole HP
        mov r7, M_HP + 1(rr10)
        cmpw rr6, rr8
        br c, .bar
.plain: jmp put_centred
.bar:   mov r5, #BAR_MARBLE_W / 2

; put_centred, then a health bar r5 px wide for whole HP rr6 of rr8 if the sprite was
; drawn (listed: not off the screen). Keeps r10-r15.
put_barred:
        pushw rr6
        pushw rr8
        push r5
        push r0
        push r1
        clr r4
        mov listed, r4
        call put_centred
        pop r1
        pop r0
        pop r5
        popw rr8
        popw rr6
        mov r4, listed
        cmp r4, #0
        jmp nz, draw_bar
        ret

; r4 = ceil(rr6 x r5 / rr8), at least 1 and at most r5: the bar's filled px, from whole HP
; rr6 under the full rr8, by counting the multiples of rr8 below rr6 x r5 (24 bits, so no
; HP overflows). Keeps r5. Uses r0-r4, r6-r7.
bar_fill:
        clr r2                  ; t = HP x W: r0:r1:r3
        mov r3, r7
        mult rr2, r5
        clr r0
        mov r1, r6
        mult rr0, r5
        add r1, r2
        adc r0, #0
        clr r2                  ; acc = 0: r2:r6:r7
        clr r6
        clr r7
        clr r4
.f:     cmp r4, r5
        br nc, .done
        cmp r0, r2              ; t > acc: one more px
        br c, .done
        br nz, .more
        cmp r1, r6
        br c, .done
        br nz, .more
        cmp r3, r7
        br c, .done
        br z, .done
.more:  inc r4
        add r7, r9
        adc r6, r8
        adc r2, #0
        br .f
.done:  cmp r4, #0
        br nz, .r
        inc r4
.r:     ret

; Draw a health bar r5 px wide (BAR_ANT_W / 2, BAR_MARBLE_W / 2 or BAR_QUEEN_W / 2) for the
; sprite just drawn and listed (screen x r0, stored y r1, rr12 -> its sheet x, y, w, h), filled for
; whole HP rr6 of rr8 (bar_fill; bar_f keeps it), and grow the sprite's listed rectangle
; (the last) up over it, so it is erased with it. Keeps r10-r15.
draw_bar:
        push r0
        push r1
        call bar_fill
        mov bar_f, r4
        mov r8, r4              ; r8 = filled px
        pop r1
        pop r0
        mov r3, 3(rr12)         ; top = y - SCREEN_DY - h / 2 - BAR_GAP - BAR_H, signed:
        srl r3                  ; above the screen, no bar (pushed down, it would cover
        clr r6                  ; the sprite's head)
        mov r7, r1
        subw rr6, #SCREEN_DY + BAR_GAP + BAR_H
        sub r7, r3
        sbc r6, #0
        bbc r6, #7, .top
        ret
.top:   pushw rr10
        pushw rr12
        call dirty_list         ; rr10 -> the list, rr12 -> its count
        mov r4, @rr12           ; the last rectangle: (count - 1) x 4 in
        dec r4
        clr r2
        mov r3, r4
        sll r3
        rlc r2
        sll r3
        rlc r2
        addw rr10, rr2
        mov r2, 1(rr10)         ; its top: up to the bar's, its height grown as much
        cmp r7, r2
        br nc, .same
        mov r3, 3(rr10)
        add r3, r2
        sub r3, r7
        mov 3(rr10), r3
        mov 1(rr10), r7
.same:  popw rr12
        popw rr10
        mov r1, r7              ; blit r5 x BAR_H at x - r5 / 2, top: from the strip,
        mov r2, r5              ; r5 - filled px in
        mov r4, r5
        srl r4
        sub r0, r4
        mov r3, #BAR_H
        cmp r5, #BAR_MARBLE_W / 2
        br z, .m
        cmp r5, #BAR_QUEEN_W / 2
        br z, .q
        mov r6, #BAR_ANT_X
        mov r9, #BAR_ANT_Y
        br .s
.q:     mov r6, #BAR_QUEEN_X
        mov r9, #BAR_QUEEN_Y
        br .s
.m:     mov r6, #BAR_MARBLE_X
        mov r9, #BAR_MARBLE_Y
.s:     add r6, r5
        sub r6, r8
        mov r8, r6
        mov r7, #DMC_TRANSPARENT
        jmp blit

; ----------------------------------------------------------------- the Ant Eater
; Call the Ant Eater, as the original's callAnteater: not while it sweeps or its cooldown
; runs. It starts at Y_EATER_START (it moves on this tick's phase 3) and its cooldown is
; T_EATER, counted down once the sweep is over; the Queen may be bitten again. Uses r0-r4.
call_eater:
        movw rr0, eater_y
        cmpw rr0, #0
        br nz, .no
        movw rr0, cooldowns + 2 * IT_EATER
        cmpw rr0, #0
        br nz, .no
        movw rr0, #Y_EATER_START
        movw eater_y, rr0
        movw rr0, #T_EATER
        movw cooldowns + 2 * IT_EATER, rr0
        mov r0, #SFX_EATER
        call play_sfx
        movw rr2, #ants
        mov r4, n_ants
.a:     cmp r4, #0
        br z, .no
        mov r0, A_FLAGS(rr2)
        and r0, #$FF ^ (1 << AF_EATEN)
        mov A_FLAGS(rr2), r0
        addw rr2, #AS
        dec r4
        br .a
.no:    ret

; Draw the Ant Eater, while it sweeps, in every lane (as the original draws it): the
; sprite's bottom row at its y, so its snout reaches up about D_EATER_REACH. Keeps r10-r14.
draw_eater:
        movw rr0, eater_y
        cmpw rr0, #0
        br z, .done
        clr r15
.l:     mov r0, r15
        call lane_x
        sub r0, #EATER_W / 2
        clr r6                  ; top = y - SCREEN_DY - EATER_H, signed
        mov r7, eater_y
        subw rr6, #SCREEN_DY + EATER_H
        mov r8, #EATER_X
        mov r9, #EATER_Y
        mov r2, #EATER_W
        mov r3, #EATER_H
        call put_sprite
        inc r15
        cmp r15, #LANES
        br c, .l
.done:  ret

; ----------------------------------------------------------------- the test script
; Entries of 6 bytes: tick (word), op, three arguments. Each runs on the tick play_ticks
; reaches its tick. OP_ANT's third argument, if not 0, puts the ants straight on the board
; at that stored y, out of the hill. OP_END marks the schedule done (the level can then be won).
run_script:
.if TEST_SCRIPT == 0
        ret                     ; the release cart has no script
.else
        movw rr2, script_ptr
        cmpw rr2, #0
        jmp z, .done
.next:  mov r0, script_e + 2    ; the op
        cmp r0, #OP_END
        jmp z, .end
        cmp r0, #OP_SNAP        ; a snapshot waits for the end of its tick (run_snaps)
        jmp z, .done
        movw rr0, script_e      ; its tick
        movw rr4, play_ticks
        cmpw rr4, rr0
        jmp c, .done             ; not yet
        pushw rr2
        mov r0, script_e + 2
        mov r1, script_e + 3    ; arguments
        mov r4, script_e + 4
        mov r5, script_e + 5
        cmp r0, #OP_ANT
        br nz, .marble
        mov r0, n_ants          ; the first new ant
        mov script_k, r0
        mov script_y, r5
        mov r0, r1              ; type, lane
        mov r1, r4
        call spawn_ant
        mov r0, script_y        ; a y given: out of the hill already, at that y
        cmp r0, #0
        jmp z, .done1
        mov r0, script_k
        call ant_at
.out:   mov r0, script_k
        mov r1, n_ants
        cmp r0, r1
        jmp nc, .done1
        inc r0
        mov script_k, r0
        mov r0, script_y
        mov A_Y(rr12), r0
        clr r0
        mov A_Y + 1(rr12), r0
        mov A_Y + 2(rr12), r0
        mov A_FLAGS(rr12), r0
        addw rr12, #AS
        br .out
.marble:
        cmp r0, #OP_HP
        br nz, .place
        mov r0, r1              ; ant r1's HP = r4:r5, whole (16.8)
        call ant_at
        mov A_HP(rr12), r4
        mov A_HP + 1(rr12), r5
        clr r0
        mov A_HP + 2(rr12), r0
        jmp .done1
.place: cmp r0, #OP_SEED_H
        br nz, .seedl
        mov rng, r1
        mov rng + 1, r4
        jmp .done1
.seedl: cmp r0, #OP_SEED_L
        br nz, .crumb
        mov rng + 2, r1
        mov rng + 3, r4
        jmp .done1
.crumb: cmp r0, #OP_CRUMB_T
        br nz, .crumb1
        mov next_crumb, r1
        mov next_crumb + 1, r4
        jmp .done1
.crumb1:
        cmp r0, #OP_CRUMBS
        br nz, .crumb2
        mov crumbs, r1
        mov crumbs + 1, r4
        jmp .done1
.crumb2:
        cmp r0, #OP_SCHED
        br nz, .crumb3
        call build_sched
        jmp .done1
.crumb3:
        cmp r0, #OP_SCHED_N
        br nz, .tail
        mov n_sched, r1
        jmp .done1
.tail:  cmp r0, #OP_SCHED_TAIL
        br nz, .crumb4
        call sched_tail
        jmp .done1
.crumb4:
        cmp r0, #OP_CRUMB
        br nz, .buy
        mov dr_new + DR_LANE, r1 ; lane, stored y: landed there (DR_TY = DR_Y), still
        mov r0, r1
        call lane_x
        mov dr_new + DR_X, r0
        mov dr_new + DR_Y, r4
        mov dr_new + DR_TY, r4
        clr r0
        mov dr_new + DR_Y + 1, r0
        mov dr_new + DR_Y + 2, r0
        mov dr_new + DR_TY + 1, r0
        mov dr_new + DR_TY + 2, r0
        mov dr_new + DR_V, r0
        mov dr_new + DR_V + 1, r0
        call add_drop
        jmp .done1
.buy:   cmp r0, #OP_BUY
        br nz, .cool
        mov selected, r1        ; item, lane, stored y (whole px); play_input buys it
        mov cursor_lane, r4     ; next tick, before the tick's cooldowns count down
        mov cursor_y, r5
        clr r0
        mov cursor_y + 1, r0
        mov r0, #1
        mov script_buy, r0
        jmp .done1
.cool:  cmp r0, #OP_COOL
        br nz, .str
        clr r2                  ; cooldowns[item] = r4:r5
        mov r3, r1
        sll r3
        addw rr2, #cooldowns
        mov @rr2, r4
        mov 1(rr2), r5
        jmp .done1
.str:   cmp r0, #OP_STR
        br nz, .cur
        mov r0, r1              ; piece r1's strength = r4
        mov r6, r4
        call piece_at
        mov P_STR(rr4), r6
        jmp .done1
.cur:   cmp r0, #OP_CURSOR
        br nz, .clock
        mov cursor_lane, r1     ; lane, stored y (whole px)
        mov cursor_y, r4
        clr r0
        mov cursor_y + 1, r0
        jmp .done1
.clock: cmp r0, #OP_CLOCK
        br nz, .poke
        mov play_ticks, r1      ; high byte, low byte
        mov play_ticks + 1, r4
        jmp .done1
.poke:  cmp r0, #OP_POKE
        br nz, .item
        mov r6, r1              ; @(r1:r4) = r5
        mov r7, r4
        mov @rr6, r5
        mov r0, lanes_stale     ; it may be a marble's y: sort them next tick
        or r0, #4
        mov lanes_stale, r0
        jmp .done1
.item:  mov arg_item, r1        ; item, lane, stored y (whole px)
        mov arg_lane, r4
        mov arg_y, r5
        clr r0
        mov arg_y + 1, r0
        call place_item
        jmp .done1
.done1: popw rr2
        addw rr2, #6
        call script_fetch
        jmp .next
.end:   movw rr0, script_e      ; the end, once its tick comes
        movw rr4, play_ticks
        cmpw rr4, rr0
        br c, .done
        mov r0, #1
        mov sched_done, r0
.done:  ret

.endif

; ================================================================= the schedule
; Make the level's schedule as the original's buildCampaignSchedule: the first ant at tick
; 300, then each next one gap x (0.8 + rand x 0.4) later, while the time is before the
; level's end. Each ant's type: the level's new type if it has not come yet and this is
; ant CP_FORCED or later (no draw), else a pick from the level's weighted pool (one draw);
; then the gap's draw, the last ant's too. With LV_BOSS, the boss 240 ticks after that.
; level must be 1-10. Clobbers r0-r9 (r0-r15 in free play: build_free).
build_sched:
        clr r0
        mov n_sched, r0
        mov sched_i, r0
        mov sched_seen, r0
        mov r0, lv_flags        ; the tutorial has none; free play its own
        bbs r0, #LVB_TUTOR, .none
        bbc r0, #LVB_FREE, .camp
        jmp build_free
.none:  ret
.camp:
        mov r0, level           ; the record: CAMPAIGN + (level - 1) x CP_SIZE
        dec r0
        clr r2
        mov r3, r0
        mult rr2, #CP_SIZE
        addw rr2, #CAMPAIGN
        movw sched_rec, rr2
        movw rr0, #300          ; 16.8 ticks: 300.0
        movw sched_t, rr0
        clr r0
        mov sched_t + 2, r0
.ant:   movw rr2, sched_rec     ; before the end, and room: another ant
        movw rr0, sched_t
        movw rr4, CP_END(rr2)
        cmpw rr0, rr4
        jmp nc, .boss
        mov r0, n_sched
        cmp r0, #SCHED_SLOTS
        jmp nc, .boss
        mov r0, sched_seen      ; its type: the new type, forced?
        cmp r0, #0
        br nz, .pick
        mov r4, CP_NEW(rr2)
        cmp r4, #$FF
        br z, .pick
        mov r0, n_sched
        mov r1, CP_FORCED(rr2)
        cmp r0, r1
        br c, .pick
        mov r0, r4
        br .type
.pick:  mov r0, level           ; a weighted pick: CAMPAIGN_POOL + (level - 1) x
        dec r0                  ; (POOL_MAX + 1): the count, then the types
        clr r2
        mov r3, r0
        mult rr2, #POOL_MAX + 1
        addw rr2, #CAMPAIGN_POOL
        pushw rr2
        mov r0, @rr2
        call rand_n
        popw rr2
        inc r0
        add r3, r0
        adc r2, #0
        mov r0, @rr2
.type:  movw rr2, sched_rec     ; the level's new type: seen
        mov r1, CP_NEW(rr2)
        cmp r0, r1
        br nz, .put
        mov r1, #1
        mov sched_seen, r1
.put:   mov r4, r0              ; sched[n] = time, type, no lane yet
        mov r0, n_sched
        clr r2
        mov r3, r0
        sll r3
        sll r3
        addw rr2, #sched
        inc r0
        mov n_sched, r0
        movw rr0, sched_t
        movw SC_T(rr2), rr0
        mov SC_TYPE(rr2), r4
        mov r0, #$FF
        mov SC_LANE(rr2), r0
        movw rr2, sched_rec     ; time += gap x 0.8 + rand x gap x 0.4 (1/256 ticks)
        movw rr0, CP_GAP40(rr2)
        call rand16
        movw rr2, sched_rec
        movw rr4, CP_GAP80(rr2)
        addw rr0, rr4
        mov r2, #0
        adc r2, #0              ; the sum's carry: 17 bits
        mov r4, sched_t + 1     ; t (24 bits) += r2:r0:r1
        mov r5, sched_t + 2
        add r5, r1
        adc r4, r0
        mov r3, sched_t
        adc r3, r2
        mov sched_t, r3
        mov sched_t + 1, r4
        mov sched_t + 2, r5
        jmp .ant
.boss:  movw rr2, sched_rec
        mov r0, CP_FLAGS(rr2)
        and r0, #LV_BOSS
        br z, .done
        mov r0, n_sched
        cmp r0, #SCHED_SLOTS
        br nc, .done
        movw rr0, sched_t
        addw rr0, #240
        movw sched_t, rr0
        mov r4, #AT_BOSS
        mov r0, n_sched
        clr r2
        mov r3, r0
        sll r3
        sll r3
        addw rr2, #sched
        inc r0
        mov n_sched, r0
        movw rr0, sched_t
        movw SC_T(rr2), rr0
        mov SC_TYPE(rr2), r4
        mov r0, #$FF
        mov SC_LANE(rr2), r0
.done:  ret

; Free play's schedule, as the original's buildFreePlaySchedule: FREE_N spawns, their times
; in FREE_SCHEDULE, their types a byte each in sched (run_sched). Ant j (0-59) is basic, then
; each roll of FREE_ROLLS whose index test (j > its byte) passes takes a number, and makes
; its type on a success. The extras (bit 15) are basic and take none; the last is the Queen.
; Clobbers r0-r15.
        .if FREE_N > SCHED_SLOTS * SCS
        .error "free play's types must fit in sched"
        .endif
build_free:
        clr r14                 ; j: the ant's index
        clr r15                 ; the spawn's
.e:     mov r13, #AT_BASIC
        clr r2
        mov r3, r15
        sll r3
        addw rr2, #FREE_SCHEDULE
        mov r0, @rr2
        bbs r0, #7, .put        ; an extra: basic, no roll
        cmp r15, #FREE_N - 1
        br nz, .ant
        mov r13, #AT_QUEEN
        br .put
.ant:   movw rr10, #FREE_ROLLS
        mov r12, #FREE_ROLL_N
.r:     mov r0, @rr10           ; j > its index: roll
        cmp r0, r14
        br nc, .nx
        call random             ; rand < p: seed >> 16 < the word
        movw rr0, rng
        movw rr2, 2(rr10)
        cmpw rr0, rr2
        br nc, .nx
        movw rr2, rr10
        mov r0, 1(rr2)
        mov r13, r0
.nx:    addw rr10, #4
        dec r12
        br nz, .r
        inc r14
.put:   clr r2
        mov r3, r15
        addw rr2, #sched
        mov r0, r13
        mov @rr2, r0
        inc r15
        cmp r15, #FREE_N
        br c, .e
        mov r0, r15
        mov n_sched, r0
        ret

; ================================================================= the tutorial
; How to Play (LEVEL_TUTOR, milestone 8.5), as the original's tutorial: a card for each step
; (ST_CARD, draw_card in bank $23), which A or a tap closes and B skips for level 1. Cards
; 0, 1 and 5 are read and done; after 2, 3 and 4 play goes on until the player has done
; the step (tut_check): a marble in TUT_LANE, no ant left, the crumb collected. The original's
; "pick the Shooter" step is in card 2: a level starts with it picked. Starting card 2
; spawns a basic ant in TUT_LANE, card 4 drops a crumb there (V_TUT_CRUMB, from Y_CHUTE to
; Y_TUT_LAND, lasting). tut_step is in sched (the tutorial has no schedule).
TUT_DROP = 2                    ; the steps that wait for the player, and the last
TUT_WATCH = 3
TUT_CRUMB = 4
TUT_READY = 5

; The tutorial's board is made (level_setup): its first card.
tut_begin:
        clr r0
        mov tut_step, r0
; Start step tut_step: its action, then its card. Uses r0-r15.
tut_card:
        mov r0, tut_step
        cmp r0, #TUT_DROP
        br nz, .crumb
        mov r0, #AT_BASIC
        mov r1, #TUT_LANE
        call spawn_ant
        br .show
.crumb: cmp r0, #TUT_CRUMB
        br nz, .show
        mov r0, #TUT_LANE       ; at the lane's middle, from the chute
        call lane_x
        mov dr_new + DR_X, r0
        mov r0, #TUT_LANE
        mov dr_new + DR_LANE, r0
        mov r0, #hi(Y_CHUTE)
        mov dr_new + DR_Y, r0
        mov r0, #lo(Y_CHUTE)
        mov dr_new + DR_Y + 1, r0
        mov r0, #hi(Y_TUT_LAND)
        mov dr_new + DR_TY, r0
        mov r0, #lo(Y_TUT_LAND)
        mov dr_new + DR_TY + 1, r0
        clr r0
        mov dr_new + DR_Y + 2, r0
        mov dr_new + DR_TY + 2, r0
        mov r0, #hi(V_TUT_CRUMB)
        mov dr_new + DR_V, r0
        mov r0, #lo(V_TUT_CRUMB)
        mov dr_new + DR_V + 1, r0
        mov r0, n_drops
        push r0
        call add_drop
        pop r1
        mov r0, n_drops         ; the copy just added, if there was room: it lasts (18
        cmp r0, r1              ; minutes), as the original's never goes
        br z, .show
        dec r0
        clr r4
        mov r5, r0
        mult rr4, #DRS
        addw rr4, #drops + DR_LIFE
        movw rr0, #$FFFF
        movw @rr4, rr0
.show:  mov r0, #ST_CARD         ; (show_state: bank $21 cannot farcall)
        jmp show_state

; A or a tap on a card: the last starts level 1; one to read shows the next; after one
; with a step to do, play goes on.
tut_next:
        mov r0, tut_step
        cmp r0, #TUT_READY
        br z, tut_done
        cmp r0, #TUT_DROP
        br c, .next
        mov r0, #ST_PLAY
        mov game_state, r0
        jmp draw_board
.next:  inc r0
        mov tut_step, r0
        jmp tut_card

; After each tick of the tutorial's play: its step done, the next card.
tut_check:
        mov r0, tut_step
        cmp r0, #TUT_DROP
        br nz, .watch
        movw rr2, #marbles + M_LANE     ; a marble in TUT_LANE
        mov r1, n_marbles
.m:     cmp r1, #0
        br z, .no
        mov r0, @rr2
        cmp r0, #TUT_LANE
        br z, .yes
        addw rr2, #MS
        dec r1
        br .m
.watch: cmp r0, #TUT_WATCH
        br nz, .crumb
        mov r0, n_ants          ; no ant left
        cmp r0, #0
        br z, .yes
.no:    ret
.crumb: cmp r0, #TUT_CRUMB
        br nz, .no
        mov r0, n_drops         ; its crumb collected (the only one: no others fall)
        cmp r0, #0
        br nz, .no
.yes:   mov r0, tut_step
        inc r0
        mov tut_step, r0
        jmp tut_card

; Finished or skipped: the tutorial done (saved, the first time), then level 1, with its
; intro.
tut_done:
        mov r0, tut_seen
        cmp r0, #0
        br nz, .seen
        mov r0, #1
        mov tut_seen, r0
        .if DEV_CASH == 0
        call save_level         ; (bank $20; it maps this bank, $21, at MMU3 again)
        .endif
.seen:  call mix_seed
        mov r0, #1
        jmp intro_level

code21_top:                     ; the end of bank $21's code; tables.s follows
