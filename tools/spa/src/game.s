; ---- Sonic Pocket Adventure for Game Boy Color: the game's flow. A level is loaded with the LCD off
; (level_load), then runs one game step every second frame (30 a second, as the NGPC game: spa.asm
; WaitSomeFrames with FrameWaitCnt 2). Death (spa.asm CheckDeathPit, DoDeath, Death_Normal,
; sub_39C218): below Y 64 the player dies, jumps up and falls off the screen (a life lost there); 50 steps after
; the death, Time Over / Game Over slides in where due, the screen fades and the level starts again (lives below 0:
; the game starts over). bgc.s dth_step.

section bank 0, main_end
game_start: xor a
            ld [cur_level], a
            ld a, [opt_lives]               ; lives (ResetLifeCntr: the option's less one: the HUD starts at 2)
            dec a
            ld [lives], a
            ld a, START_LEVEL
            ld [cur_level], a
            call puz_init
            ldh a, [rDIV]                   ; InitializeRNG (the clock's minutes / seconds there)
            ld h, a
            ldh a, [vbl_cnt]
            ld l, a
            call rng_seed
            ; (fall through)
; a level from its start (ResetLvlCntrs, sub_39E221: no star post)
level_new:  ld a, 1
            ld [lp_new], a
            ; (fall through)

; ---- the level cur_level, with the LCD off
level_load: xor a
            ldh [$FF24], a                  ; (the sound held while loading: silent)
            call lv_white                   ; (the display stays on, white: Game_LoadLvl's MakeScreenWhite)
            ld a, 1                         ; V-Blank interrupt only while loading
            ldh [rIE], a
            xor a
            ldh [rSTAT], a
            ldh [rVBK], a
            ld hl, lv_clr                   ; the level's RAM cleared (bgc.s)
            ld a, 2
            call far_call
            ld a, 1                         ; the level's header bank (bank 1 table)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [cur_level]
            ld l, a
            ld h, 0
            ld de, T_LEVELS
            add hl, de
            ld a, [hl]
            ld [lvl_bank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [$4000]
            ld [lv_sx], a
            ld a, [$4001]
            ld [lv_sx + 1], a
            ld a, [$4002]
            ld [lv_sy], a
            ld a, [$4008]
            ld [mb_bank], a
            ld a, [$4009]
            ld [cl_bank], a
            ld a, [$400A]
            ld [lv_coll], a
            ld a, [$400C]
            ld [lv_h], a
            ld a, [$400D]
            ld [lv_h + 1], a
            ld a, [lp_new]                  ; a new level: the star post is its start
            and a
            jr z, .lp
            xor a
            ld [lp_new], a
            ld [lp_time], a
            ld [lp_time + 1], a
            ld [lp_p2], a
            dec a
            ld [lp_id], a
            ld a, [$400E]
            ld [lp_x], a
            ld a, [$400F]
            ld [lp_x + 1], a
            ld a, [$4050]
            ld [lp_y], a
            ld a, [$4051]
            ld [lp_y + 1], a
.lp:        ld hl, lv_set                   ; (bgc.s: the start, time, width, counters)
            ld a, 2
            call far_call
            call cells_init
            call bo_lvl                     ; (the boss's VRAM slots kept: main.s)
            call ring_init
            call obj_level_init
            ld a, 1
            ldh [rSVBK], a
            call lv_vbl
            call oam_init
            call bank_plr
            call plr_init
            call cam_fol0
            call bank0x
            call ngp_cam                    ; (obj.s: the objects' two cameras, both the start's)
            call ngp_cam
            ld hl, cd_setup                 ; the title card (card.s), else the level's view and HUD at once
            ld a, CARDB
            call far_call
            call lv_flush                   ; (everything, in the V-Blanks)
            call set_scroll
            call spr_build
            call hram_dma
            call spr_upload
            ld a, $9C                       ; (the BG map shown: $9800; copies into $9C00 first)
            ldh [map_bk], a
            ld a, [cd_on]                   ; the line interrupt for the attributes copy (the card's: its
            and a                           ;   first, HUD_TOP)
            ld a, 72
            jr z, .ly
            ld a, HUD_TOP
.ly:        ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            call samp_init
            xor a
            ldh [rIF], a
            ld a, 3 + T_SAMP * 4
            ldh [rIE], a
            ld a, %10000101                 ; LCD on, BG, 8x16 sprites (off until lv_show), tiles $8800 mode,
            ldh [rLCDC], a                  ;   map $9800
            ldh a, [vbl_cnt]
            ldh [vbl_last], a
            ; (falls through into the game step: nothing may be placed here)

; ---- the game step
game_loop:  call wait_vbl
            ldh a, [lv_dark]
            and a
            call nz, lv_show
            call prof_go
            call hd_pause
            call prof_mk
            call pres_mid                   ; the step's VRAM work, in the V-Blank (main.s: the picture between)
            ldh a, [fd_f]                   ; (the fade after an act: its palettes only, bgc.s fd_vbl)
            and a
            jr z, .pv
            ld hl, fd_vbl
            ld a, 2
            call far_call
            jr .pd
.pv:        call pal_vbl
            ld a, [bgc_pend]                ; (bgc.s: the level's palette cycles, the colours that changed)
            and a
            call nz, bgc_go
.pd:
            call prof_mk
            call spr_upload
            call prof_mk
            call fc_upload
            call prof_mk
            call flush
            call bo_tup                     ; (the boss's tiles, with room left: bow.s)
            ldh a, [rs_mc]                  ; (the act's results' tiles, with room left: res.s rs_vbk)
            and a
            call nz, rs_vbk
            call prof_mk
            call hd_resume
            call prof_mk
            ldh a, [rs_mc]                  ; (the act's results: the picture due, before its map copy)
            and a
            call nz, rs_glk + 1
            call map_copy                   ; (after every general DMA: one would stop it)
            call pres_scr
            ld a, 1                         ; (the next V-Blank, mid-step: uploads in main.s vbl_isr)
            ldh [in_step], a
            call prof_mk
            ld a, [co_st]                   ; the player's step: begun in the step before's spare time and
            cp 2                            ;   stopped by its V-Blank (co_susp): the rest now; made already
            call z, co_resume               ;   (pre_run); or now
            ld a, [pre_f]
            and a
            call z, plr_step
            xor a
            ld [pre_f], a
            call prof_mk
            ld hl, fc_tick
            inc [hl]
            call obj_tick
            call prof_mk
            call ring_coll
            call prof_mk
            ld hl, b2_step                  ; (bank 2: bgc.s bgc_tick, ring.s ring_anim)
            ld a, 2
            call far_call
            call prof_mk
            call time_tick
            call prof_mk
            call lvl_tick
            call prof_mk
            ld a, [lvl_state]               ; the act cleared (sub_39EA85: 4): the fade, then the next level
            cp 4
            jr nz, .nc
            ld hl, fd_step                  ; (bgc.s)
            ld a, 2
            call far_call
            jr c, .clear
.nc:
            ld hl, death_chk                ; (plr.s: the pit, the fall off the screen and the life lost)
            ld a, 1
            call far_call
            ld a, [death]
            and a
            jr z, .al
            ld hl, dth_step                 ; (bgc.s: the death's wait, its text, the fade)
            ld a, 2
            call far_call
            jr c, .next
.al:
            call scroll_cells
            call bo_step
            ld a, T_REFCHK                  ; (test builds: the slots' counts checked)
            and a
            call nz, ref_chk
            call prof_mk
.pw:        ldh a, [in_step]                ; (the V-Blank in the middle of the step shows the step
            and a                           ;   before from the OAM shadow: built after it)
            jr nz, .pw
            call rq_safe                    ; (ring.s: the rings' / walls' squares drawn again, the map's copy over)
            call spr_build
            ld a, [cd_on]                   ; (the title card: the picture between with Sonic last, card.s)
            and a
            jr z, .nr
            ld hl, cd_rot
            ld a, CARDB
            call far_call
.nr:
            call prof_mk
            call prof_end
            ld hl, sp_ovf                   ; (a line with more than 10 sprites: objs.s, in the spare time)
            ld a, OBJB
            call far_call
            call pre_run
            jp game_loop
.clear:     ld a, [cur_level]
            inc a
            cp N_LEVELS
            jr c, .cl
            xor a
.cl:        ld [cur_level], a
            jp level_new
.next:      ld a, [lives]                   ; after a death (the life lost as the player left the screen): again,
            bit 7, a                        ;   or from the start
            jp z, level_load
            jp title_far
; the player's step (the pad, PlayerMain): no video memory work, nothing the pending picture reads but the
; scroll (main.s pres_scr: kept aside)
plr_step:   call read_pad
            call bank_plr
            call pad_ngp
            call plr_frame
            jp bank0x
; the next step's player stage in the step's spare time (pre_run), as a coroutine: begun with time left before
; line PRE_END (or in a V-Blank not the step's own), and if the V-Blank comes first, vbl_isr stops it there
; (co_susp: its part of the stack, from SP to co_msp, kept in WRAM 6 CO_BUF; the step's V-Blank work goes on
; on time) and the step goes on with it where the player stage runs (co_resume: the stack copied back to the
; same place; pre_run and game_loop call at the same depth). Not with a boss in the background (its picture
; follows the camera).
PRE_END    = 140
PRE_RS     = 52
CO_BUF     = $D180                          ; (WRAM 6, between the ring bitmap and ospr.s's FC_OWN0)
CO_MAX     = 128
pre_run:    ldh a, [bo_v]
            and a
            ret nz
            ldh a, [rLY]
            cp 144
            jr c, .t
            ldh a, [vbl_last]               ; (in the step's own V-Blank: its V-Blank work now)
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            cp 2
            ret z
            jr .go
.t:         ld b, a
            ldh a, [rs_mc]                  ; (the act's results draw in the spare time: only with room for a
            and a                           ;   whole player stage then)
            ld a, b
            jr z, .e
            cp PRE_RS
            ret nc
.e:         cp PRE_END
            ret nc
.go:        call pres_snap
            ld a, 1
            ld [pre_f], a
co_run:     push af                         ; (the caller's banks; co_ret)
            ldh a, [cur_rb]
            push af
            ldh a, [cur_rbh]
            push af
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            ld [co_msp], sp
            ld a, 1
            ld [co_st], a
            call plr_step
            di
            xor a
            ld [co_st], a
            jr co_ret
co_resume:  push af
            ldh a, [cur_rb]
            push af
            ldh a, [cur_rbh]
            push af
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af                         ; (SP = co_msp again)
            di
            ld a, 3
            ld [co_st], a
            ld a, [co_len]
            ld c, a
            cpl
            inc a
            ld e, a
            ld d, $FF
            ld hl, sp + 0
            add hl, de
            ld sp, hl
            ld d, h
            ld e, l
            ld a, 6
            ldh [rSVBK], a
            ld hl, CO_BUF
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .c
            pop hl
            pop de
            pop bc
            jr co_ret
; (vbl_isr, co_st 1: AF and the return pushed) the coroutine stopped, back to pre_run's caller
co_susp:    ldh a, [cur_rb]
            push af
            ldh a, [cur_rbh]
            push af
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            push bc
            push de
            push hl
            ld hl, sp + 0
            ld a, [co_msp]
            sub l
            ld c, a
            ld a, [co_msp + 1]
            sbc h
            jr nz, co_long
            ld a, c
            cp CO_MAX + 1
            jr nc, co_long
            ld [co_len], a
            ld a, 6
            ldh [rSVBK], a
            ld de, CO_BUF
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .c
            ld a, 2
            ld [co_st], a
            ld a, [co_msp]
            ld l, a
            ld a, [co_msp + 1]
            ld h, a
            ld sp, hl
co_ret:     pop af                          ; the banks as pushed, AF, back with interrupts on
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            pop af
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            reti
co_long:    pop hl                          ; (too deep: it runs on)
            pop de
            pop bc
            add sp, 8
            jp vbl_tail

#if T_SAMP
; test builds (--samp): the timer samples where the CPU is: 8-byte entries in WRAM 7 $D400-$DEFF (PC, ROM bank,
; LY, the word above the interrupted stack, oi), the next entry's address at $DFF0 (vectors $58-$60 unused)
SAMP_SG    = $FFEE
samp_isr:   push af
            push hl
            ldh a, [rSVBK]
            push af
            push de
            push bc
#if T_SAMP6
            ld a, 6                         ; (--samp6: WRAM 6 $D600-$DBFF, the pointer at $DCFE: a boss level)
            ldh [rSVBK], a
            ld hl, $DCFE
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h
            sub $D6
            cp $06
            jr c, .k
            ld hl, $D600
#else
            ld a, 7
            ldh [rSVBK], a
            ld hl, $DFF0
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h
            sub $D4
            cp $0B
            jr c, .k
            ld hl, $D400
#endif
.k:         ld d, h
            ld e, l
            ld hl, sp + 10
            ld b, 4
.c:         ld a, [hl+]                     ; (PC, then the stack word above; then the object running)
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ldh a, [oi]                     ; (NOBJ outside the object loop)
            ld [de], a
            inc de
            ldh a, [SAMP_SG]                ; (the step's stage)
            ld [de], a
            inc de
            ldh a, [cur_rb]
            ld [de], a
            inc de
            ldh a, [rLY]
            ld [de], a
            inc de
            ld a, e
#if T_SAMP6
            ld [$DCFE], a
            ld a, d
            ld [$DCFF], a
#else
            ld [$DFF0], a
            ld a, d
            ld [$DFF1], a
#endif
            pop bc
            pop de
            pop af
            ldh [rSVBK], a
            pop hl
            pop af
            reti
samp_init:  ld a, T_SAMP
            and a
            ret z
            ld a, 256 - 125                 ; (every 2000 M-cycles: 65536 Hz x 2)
            ldh [rTMA], a
            ld a, 6
            ldh [rTAC], a
            ret
#else
samp_init:  ret
#endif
; ---- test builds (--prof): each stage of the step records the line (LY) and V-Blank count it ended on;
; the last 16 steps are kept in WRAM 3 at $DC00 (64 bytes each: pairs LY, V-Blank count; WRAM 7 $DC00: per object program
; 64 x (address, bank, 0, lines, steps))
#if T_PROF
prof_end:   ld a, 3
            ldh [rSVBK], a
            ld a, [prof_r]
            inc a
            and 15
            ld [prof_r], a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $DC00
            add hl, de
            ld de, prof_t
            ld b, 36
.c:         ld a, [de]
            inc de
            ld [hl+], a
            dec b
            jr nz, .c
            ld a, 1
            ldh [rSVBK], a
            ret
#else
#if T_SAMP
prof_go:    ld a, 1                         ; (--samp: the step's stage with each sample, as prof.py numbers them)
            ldh [SAMP_SG], a
            ret
prof_mk:    ldh a, [SAMP_SG]
            inc a
            ldh [SAMP_SG], a
prof_end:   ret
#else
prof_go:
prof_mk:
prof_end:   ret
#endif
#endif
; RestoreBGM: the level's music (or the invincibility theme), sped up again with speed shoes; not
; while locked (a boss, the act's end)
restore_bgm: ld a, [bgm_lock]
            and a
            ret nz
            ld a, [P_FL]
            bit 6, a
            jr z, .l
            call play_inv
            jr .s
.l:         call lvl_bgm
.s:         ld a, [P_SHOES]
            and a
            ret z
            ld hl, 1                        ; (tempo 150 %)
            jp snd_play
; PlayInvincMusic (sound group 3, song $23)
play_inv:   xor a
            ld [bgm_cnt], a
            ld a, 3
            call snd_group
            ld hl, $23
            jp snd_play
; DoExtraLife: a life, the 1-up jingle (group 2, $22), the level music back after 120 steps
extra_life: ld hl, lives
            inc [hl]
            ld a, 2
            call snd_group
            ld hl, $22
            call snd_play
            ld a, 120
            ld [bgm_cnt], a
            ret

; CheckTimeOver: the level's time (steps, at most 17999: 10 minutes; reaching it, the time over)
; GlobalTimer (+1 a step) and the level's own counters (LvlInit_SP1 / SP2: loc_3DA2D1, word_6930 mod
; $F8 and word_6932 mod $C0; LvlInit_CC: loc_3E3106, word_6930 mod 160)
lvl_tick:   ld hl, g_timer
            inc [hl]
            jr nz, .c
            inc hl
            inc [hl]
.c:         ld a, [cur_level]
            add a, LVL_BASE                 ; (a one-level test build: its number)
            cp 2
            jr c, .x
            cp 4
            jr c, .sp
            cp 6
            ret nc
            ld b, 160
            jr .a
.sp:        ld hl, ctr_b
            ld b, $C0
            call .one
            ld b, $F8
.a:         ld hl, ctr_a
.one:       inc [hl]                        ; (counters below 256)
            ld a, [hl]
            cp b
            ret c
            ld [hl], 0
.x:         ret
time_tick:  ld a, [death]
            and a
            ret nz
            ld a, [lvl_state]               ; (stopped from the signpost on: byte_67D3 >= 2)
            cp 2
            ret nc
            ld hl, lvl_time
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, -17999
            add hl, de
            ret c
            ld hl, lvl_time
            inc [hl]
            jr nz, .c
            inc hl
            inc [hl]
.c:         ld a, [lvl_time]                ; (CheckTimeOver: at 17999, with Time Over on, DoDeath 2)
            cp low(17999)
            ret nz
            ld a, [lvl_time + 1]
            cp high(17999)
            ret nz
            ld a, [opt_tmo]
            and a
            ret z
            ld hl, p_tmo                    ; (plr.s)
            ld a, 1
            jp far_call

; the player's bank mapped (hbank: the bank-0 services give it back)
bank_plr:   ld a, 1
            ldh [hbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
; no code bank (bank-0 code only: the services leave their data banks)
bank0x:     xor a
            ldh [hbank], a
            ret

#if T_REFCHK
; test builds (--refchk): each slot's count against the drawn region's map places using it (255:
; stuck); a mismatch counts in WRAM 7 $DF00 (16 bits) and keeps the first slot / counts at $DF02
ref_chk:    call oq_flush                   ; (the released lines' counts first)
            ld a, 7
            ldh [rSVBK], a
            ld hl, $DD00                    ; (counts: WRAM 7 $DD00, 512 x 1)
            ld bc, 512
            call memclr
            ld a, 2
            ldh [rSVBK], a
            ld a, [dr0]
            ld [rc_r], a
            ld a, RH
            ld [rc_n], a
.row:       ld a, [dc0]
            ld [rc_c], a
            ld a, RW
            ld [rc_m], a
.col:       ld a, [rc_r]                    ; the mirror at (r & 31) * 32 + (c & 31): MAPA bit 4
            and 31                          ;   counted, bit 3 slot bit 8; MAPT slot low
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [rc_c]
            and 31
            or l
            ld l, a
            ld a, h
            add a, high(MAPT)
            ld h, a
            ld e, [hl]
            set 2, h
            ld a, [hl]
            bit 4, a
            jr z, .nx
            and 8
            rrca
            rrca
            rrca
            add a, $DD
            ld d, a
            ld a, 7
            ldh [rSVBK], a
            ld a, [de]
            inc a
            jr z, .sat
            ld [de], a
.sat:       ld a, 2
            ldh [rSVBK], a
.nx:        ld hl, rc_c
            inc [hl]
            ld hl, rc_m
            dec [hl]
            jr nz, .col
            ld hl, rc_r
            inc [hl]
            ld hl, rc_n
            dec [hl]
            jr nz, .row
            ld hl, SLOT_REF                 ; compare (WRAM 2 counts, WRAM 7 recount)
            ld de, $DD00
            ld bc, 512
.cmp:       ld a, 2
            ldh [rSVBK], a
            ld a, [hl]
            push af
            ld a, 7
            ldh [rSVBK], a
            pop af
            cp $FF
            jr z, .ok
            push hl
            ld h, d
            ld l, e
            cp [hl]
            pop hl
            jr z, .ok
            push hl
            ld hl, $DF00
            inc [hl]
            jr nz, .f
            inc hl
            inc [hl]
.f:         pop hl
            push af
            ld a, [$DF02]
            and a
            jr nz, .f2
            ld a, l
            ld [$DF02], a
            ld a, h
            ld [$DF03], a
            pop af
            ld [$DF04], a
            ld a, [de]
            ld [$DF05], a
            jr .ok
.f2:        pop af
.ok:        inc hl
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .cmp
            ld a, 1
            ldh [rSVBK], a
            ret

#else
ref_chk:    ret
#endif
; ---- a level's first five steps run behind black (the objects are loaded in the first two, their first runs
; and their sprites' loads in the next take several frames: no picture stands still for them, and the HUD's
; digits are there when it shows); then, in a step's V-Blank, the level's palettes and the sprites on
bgc_go:     ldh a, [lv_dark]                ; (not behind black: they stay due)
            and a
            ret nz
            ld hl, bgc_vbl
            ld a, 2
            jp far_call
lv_show:    dec a
            ldh [lv_dark], a
            ret nz
            ldh a, [cur_rb]
            push af
            ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call bg_pals
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh a, [rLCDC]
            or 2
            ldh [rLCDC], a
            ret
; ---- a level loaded with the display on (it goes off only at boot): first white palettes (the original's load
; behind white, MakeScreenWhite, which its title card starts from) and no sprites, in a V-Blank; the tiles and the
; map then in V-Blanks (lv_flush), the palettes too (lv_vbl)
lv_white:   ldh a, [rLCDC]
            bit 7, a
            ret z
            call lv_vbl
            ld a, $80
            ldh [rBCPS], a
            ldh [rOCPS], a
            ld a, $FF
            ld b, 64
.p:         ldh [rBCPD], a
            ldh [rOCPD], a
            dec b
            jr nz, .p
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            jp hram_dma
; the next V-Blank's start (the display on; at once when it is off)
lv_vbl:     ldh a, [rLCDC]
            bit 7, a
            ret z
            ldh a, [vbl_cnt]
            ld b, a
.w:         halt
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
            ret
; the queued tiles and the map mirror into VRAM: at once with the display off; else in V-Blanks (the
; tiles as many as fit each; the map's tiles, then its attributes, a V-Blank each)
lv_flush:   ldh a, [rLCDC]
            bit 7, a
            jp z, flush_all
.t:         ld a, [tq_n]
            and a
            jr z, .m
            call lv_vbl
            call flush
            jr .t
.m:         ld c, 0
            call .one
            ld c, 1
.one:       call lv_vbl
            ld a, c
            ldh [rVBK], a
            and a
            ld a, high(MAPT)
            jr z, .s
            ld a, high(MAPA)
.s:         ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ld a, $98
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, 63
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ld [map_dirty], a
            ret

; the Game Option defaults (InitSaveData: normal, time out on, 3 lives, auto power off on)
opt_init:   ld a, 1
            ld [opt_diff], a
            ld [opt_tmo], a
            ld [opt_apo], a
            ld a, 3
            ld [opt_lives], a
            ret

game_end:

section wram, $C0B0
cur_level:  ds 1
lvl_bank:   ds 1
lives:      ds 1
death:      ds 1
g_fade:     ds 1
plr_start:  ds 4

section wram, $C0D0
bgm_cnt:    ds 1                            ; BGMRestartCntr (steps)
bgm_lock:   ds 1                            ; byte_67B6: the level music not to be restored
lp_new:     ds 1                            ; star post (lampPost*): number ($FF none), parameter,
lp_id:      ds 1                            ;   position, time
lp_p2:      ds 1
lp_x:       ds 2
lp_y:       ds 2
lp_time:    ds 2
lvl_time:   ds 2                            ; LevelTime (steps)
lvl_state:  ds 1
g_timer:    ds 2                            ; GlobalTimer
ctr_a:      ds 2                            ; word_6930, word_6932
ctr_b:      ds 2
prof_i:     ds 1
prof_r:     ds 1
rc_r:       ds 1
rc_c:       ds 1
rc_n:       ds 1
rc_m:       ds 1                            ; byte_67D3: 0 playing, 2 signpost, 3 results, 4 cleared
opt_diff:   ds 1                            ; Game Option: DifficultyOpt (1 normal, 0 easy)
opt_tmo:    ds 1                            ;   TimeOverOption (1 on)
opt_lives:  ds 1                            ;   LifeCntOption (1, 3, 5)
opt_apo:    ds 1                            ;   AutoPowerOff (1 on)

section wram, $C4D8                 ; (after AN_CMD; it lay over ospr.s's HUD variables at $C1C8)
prof_t:     ds 36                           ; (test builds' stage times)

section wram, $C4FC                 ; (the level's RAM, cleared at each load; IDBUF from $C500)
co_st:      ds 1                            ; pre_run's coroutine: 0 none, 1 running, 2 stopped, 3 running again
co_msp:     ds 2                            ; (the caller's SP, its banks pushed)
co_len:     ds 1                            ; (its stack's length, kept in CO_BUF)
