; ---- Sonic Pocket Adventure for Game Boy Color: CONTINUE's Zone Select (ContSel_*) and the continue screen after the
; game over (ContScr_*). Pictures: screens.py zone_page, continue_screen; the frame's work: scr.s.

section bank SCR_BANK, scr_code_end
; ---- Zone Select: the title's CONTINUE. The zones reached (SV_CLR), from the level saved (SV_NXT) on: up / down the
; act, left / right the zone (a picture each: shown behind black, faded in), A: the act (its line flashing 20 steps,
; then through the fade), B: the title. Nothing cleared yet: the first level at once
zs_lv      = sv_cur                ; the level chosen
zs_cl      = sv_ct                 ; the last one reached
zs_t       = sv_at                 ; the act line's blink: steps left, the next look (bit 0: lit)
zs_f       = sv_anim
zs_ct      = SCRW + 113            ; the cursor's: steps left, its palette
zs_cf      = SCRW + 114
zs_go      = SCRW + 115            ; chosen: the flash's count ($FF: not)
zs_v       = SCRW + 116            ; the page's first variant (acts: 0, 3, 5)
zone_sel:   ld a, 15                        ; (ShowContLvlSel: the options' music in 15 steps)
            ld [sv_ct2], a
            ld e, SV_CLR
            call zs_rd
            ld [zs_cl], a
            and a
            ld a, START_LEVEL
            ld [zs_lv], a
            jr z, .play
            ld e, SV_NXT
            call zs_rd
            cp N_LEVELS
            jr c, .k
            ld a, N_LEVELS - 1
.k:         ld [zs_lv], a
.page:      ld a, $FF
            ld [zs_go], a
            ld a, 5
            ld [zs_t], a
            ld [zs_ct], a
            xor a
            ld [zs_f], a
            ld [zs_cf], a
            call zs_acts                    ; the page's variants: both acts 0-2, act 1 alone 3-4, both without the
            ld b, 0                         ;   arrows 5-7; a single level: its only one
            jr z, .v
            ld a, [zs_cl]
            cp 1
            ld b, 5
            jr z, .v
            ld c, a
            ld a, [zs_lv]
            or 1
            dec a
            cp c
            ld b, 0
            jr c, .v
            ld b, 3
.v:         ld a, b
            ld [zs_v], a
            call zs_lit
            ldh [sv_v0], a
            ld a, [zs_lv]                   ; the page
            ld hl, zs_pg
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld l, [hl]
            ld h, 0
            add hl, hl
            ld de, zs_tabs
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call scr_load
            ld hl, zs_tick
            call set_tick
            call fade_in
.l:         call zs_tick
            call scr_step
            ld a, [sv_sp]
            ld b, a
            bit 4, b                        ; A: chosen
            jr nz, .a
            bit 5, b                        ; B: back
            jr nz, .b
            call zs_acts
            jr z, .z
            ld a, [zs_lv]
            bit 2, b                        ; up: act 1
            jr z, .nu
            bit 0, a
            jr z, .z
            dec a
            jr .act
.nu:        bit 3, b                        ; down: act 2, if reached
            jr z, .z
            bit 0, a
            jr nz, .z
            ld hl, zs_cl
            cp [hl]
            jr z, .z
            inc a
.act:       ld [zs_lv], a
            call sw_title.mv
            call zs_lit
            call zs_row
.z:         ld a, [zs_cl]                   ; left / right: from the second zone on
            cp 2
            jr c, .l
            ld a, b
            and 3
            jr z, .l
            call sw_title.mv
            ld a, b
            rrca
            jr c, .r
            call zs_left
            jr .to
.r:         call zs_right
.to:        ld [zs_lv], a
            call scr_black
            jr .page
.b:         ld hl, $81
            call snd_play
            call fade_out
            ld a, 1
            jp sw_title
.a:         ld hl, $80
            call snd_play
            ld a, 20
            ld [zs_go], a
.fl:        call zs_tick
            call scr_step
            ld a, [zs_go]
            and a
            jr nz, .fl
            call fade_out
.play:      call scr_black
            ld a, [zs_lv]
            ld [cur_level], a
            jp game_start
; A = the save's byte E
zs_rd:      ld hl, sav_rd
            ld a, SAVEB
            jp far_call
; Z: a zone of a single level (Sky Chase, Aerobase, Last Utopia, Chaotic Space)
zs_acts:    ld a, [zs_lv]
            cp 8
            ret z
            cp 9
            ret z
            cp 12
            ret z
            cp 13
            ret
; the next / the last zone from this one (ContSel_Run)
zs_right:   ld a, [zs_lv]
            cp 13
            jr z, .z
            cp 8
            jr nc, .o
            and $FE
.o:         ld c, a                         ; (8, 9: + 1, the pairs + 2, if reached)
            cp 8
            jr z, .p1
            cp 9
            jr z, .p1
            cp 12
            jr z, .p1
            and $FE
            inc a
.p1:        inc a
            ld hl, zs_cl
            ld c, a
            ld a, [hl]
            cp c
            ld a, c
            ret nc
.z:         xor a
            ret
zs_left:    ld a, [zs_lv]
            cp 9
            jr z, .m1
            cp 13
            jr z, .m1
            and $FE
            jr z, .end
            cp 10                           ; (Gigantic Angel: Aerobase)
            jr z, .m1
            dec a
.m1:        dec a
            ret
.end:       ld a, [zs_cl]                   ; (before the first zone: the last one reached)
            cp N_LEVELS
            jr c, .n
            ld a, N_LEVELS - 1
.n:         cp 9
            ret z
            cp 12
            ret nc
            and $FE
            ret
; A = the page's variant with the chosen act's line lit
zs_lit:     call zs_acts
            ld a, 0
            ret z
            ld a, [zs_lv]
            and 1
            add a, a
            jr zs_va
; both acts' lines dim
zs_dim:     ld a, 1
zs_va:      ld hl, zs_v
            add a, [hl]
            ret
; the act lines' rows from variant A
zs_row:     push bc
            ld b, ZS_R0
            ld c, ZS_NR
            call scr_q
            pop bc
            ret
; a step: the music's delay, the act line's blink (every 5 steps; chosen: every step), the cursor
zs_tick:    call room_tick
            call zs_acts
            jr z, .cur
            ld hl, zs_go
            ld a, [hl]
            cp $FF
            jr z, .bl
            and a                           ; (0: through the fade on)
            jr z, .g
            dec [hl]
.g:         ld hl, zs_f
            inc [hl]
            bit 0, [hl]
            jr .set
.bl:        ld hl, zs_t
            dec [hl]
            jr nz, .cur
            ld [hl], 5
            ld hl, zs_f
            ld a, [hl]
            inc [hl]
            bit 0, a
            jr nz, .li
            jr .di
.set:       jr nz, .di
.li:        call zs_lit
            jr .st
.di:        call zs_dim
.st:        call zs_row
.cur:       call zs_acts                    ; (a single level chosen: the count alone)
            jr nz, .c0
            ld hl, zs_go
            ld a, [hl]
            inc a
            jr z, .c0
            dec a
            jr z, .c0
            dec [hl]
.c0:        ld hl, zs_ct                    ; the cursor (ContSel_CurRun)
            dec [hl]
            jr nz, .c1
            ld a, [zs_go]
            inc a
            ld a, 5
            jr z, .c2
            ld a, 1
.c2:        ld [hl], a
            ld hl, zs_cf
            ld a, [hl]
            xor 1
            ld [hl], a
.c1:        ld a, [zs_lv]
            and 1
            ld a, ZS_Y0 + 16
            jr z, .y
            ld a, ZS_Y1 + 16
.y:         ld c, a
            ld hl, zs_cc
            ld de, OAMBUF
            ld b, ZS_NC
.o:         ld a, [hl+]                     ; its cells: y, x, tile
            add a, c
            ld [de], a
            inc e
            ld a, [hl+]
            add a, $58 + 8
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [zs_cf]
            ld [de], a
            inc e
            dec b
            jr nz, .o
            ret
zs_pg:      db 0, 0, 1, 1, 2, 2, 3, 3, 4, 5, 6, 6, 7, 8
zs_tabs:    dw SCRT_ZS0, SCRT_ZS1, SCRT_ZS2, SCRT_ZS3, SCRT_ZS4, SCRT_ZS5, SCRT_ZS6, SCRT_ZS7, SCRT_ZS8
zs_cc:      incbin_bytes ZS_CC

; ---- the continue screen (Game_Continue: the lives gone, continues left): the count from 10 seconds, B hurries it;
; A takes a continue: Sonic runs off, the act from its start; at 0: his time-out pose, 30 steps, then the SEGA screen
cs_n       = sv_tm                 ; the count (2)
cs_md      = sv_anim               ; Sonic: 0 waiting, 1 worried, 2 timed out, 3 off (cs_tick: nothing)
cs_ph      = sv_at                 ; his animation's step
cs_vb      = sv_ct                 ; his sprites' tiles: VRAM bank 0 / 1 (0, 8)
cs_dx      = sv_ct2                ; their x from his place
cs_scr:     ld hl, scr_none
            call set_tick
            ld hl, SCRT_CONT
            call scr_load
            ld hl, SCRR_CONT
            ld a, l
            ld [sv_rv], a
            ld a, h
            ld [sv_rv + 1], a
            xor a
            ld [cs_md], a
            ld [cs_vb], a
            ld [cs_dx], a
            dec a
            ld [cs_ph], a                   ; (the first step: 0)
            ld a, low($140)
            ld [cs_n], a
            ld a, high($140)
            ld [cs_n + 1], a
            ld hl, sv_gs                    ; no digit yet, the continues, Sonic's first pose (cs_tick)
            ld a, 10
            ld [hl+], a
            ld a, [conts]
            cp 10
            jr c, .c
            ld a, 9
.c:         ld [hl+], a
            ld [hl], $FF
            ld a, $0D
            call snd_group
            ld hl, $2F
            call snd_play
            call cs_tick
            call scr_frame
            xor a
            call scr_grp
            ld a, 1
            call scr_grp
            ld hl, cs_tick
            call set_tick
            call fade_in
.l:         ld hl, cs_n                     ; ContScr_Count
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, -1
            ld a, [sv_sp]
            ld b, a
            bit 5, b
            jr z, .nb
            ld de, -$20
.nb:        add hl, de
            ld a, l
            ld [cs_n], a
            ld a, h
            ld [cs_n + 1], a
            bit 7, h
            jr nz, .out
            ld a, h
            and a
            jr nz, .nw
            ld a, l
            cp $20
            jr c, .out
            cp $A0
            jr nc, .nw
            ld hl, cs_md                    ; (worried)
            ld a, [hl]
            and a
            jr nz, .nw
            ld [hl], 1
            ld a, $FF
            ld [cs_ph], a
.nw:        push bc
            call cs_tick
            call scr_frame
            ld a, [cs_n]                    ; the digit: the count / 32
            ld l, a
            ld a, [cs_n + 1]
            rra
            ld a, l
            rra
            swap a
            and $0F
            ld hl, sv_gs
            cp [hl]
            ld [hl], a
            ld a, 0
            call nz, scr_grp
            pop bc
            bit 4, b
            jr nz, .a
            call scr_step1
            jr .l
.out:       ld a, 2                         ; the time out
            ld [cs_md], a
            call cs_tick
            call scr_frame
            xor a
            ld [sv_gs], a
            call scr_grp
            call scr_step1
            ld a, 29
            call scr_steps
            call fade_out
            jp scr_title.sg
.a:         ld hl, $80                      ; a continue taken
            call snd_play
            ld hl, conts
            dec [hl]
            ld a, 3
            ld [cs_md], a
            ld hl, sv_gs
            ld a, 10
            ld [hl+], a
            ld a, [conts]
            cp 10
            jr c, .c1
            ld a, 9
.c1:        ld [hl], a
            xor a
            call scr_grp
            ld a, 1
            call scr_grp
            call scr_frame
            call scr_frame
            ld a, CS_GONE                   ; Sonic: sprites from here, a place each frame (cs_rt)
            ld [sv_gs + 2], a
            ld a, 2
            call scr_grp
            ld hl, cs_rt
            ld c, $FF
.r:         ld a, [hl+]                     ; (frame, x)
            cp $FF
            jr z, .re
            ld b, a
            ld a, [hl+]
            ld [cs_dx], a
            push hl
            ld a, b
            cp c
            ld c, a
            push bc
            jr z, .same
            call cs_fr
            jr .rn
.same:      call cs_oam
.rn:        call scr_frame
            pop bc
            pop hl
            jr .r
.re:        call fade_out
            ld a, [opt_lives]               ; (UseContinue, ResetLifeCntr)
            dec a
            ld [lives], a
            call scr_black
            jp level_new
; Sonic's step: his pose, if another (its rows, its sprites)
cs_tick:    ld a, [cs_md]
            cp 3
            ret z
            ld b, a
            ld hl, cs_ph
            inc [hl]
            ld c, [hl]
            ld a, b
            and a
            jr z, .w
            dec a
            ld a, CS_OUTP
            jr nz, .p
            ld a, c                         ; (worried: 16 steps)
            and 15
            ld hl, cs_wo
            jr .t
.w:         ld a, c                         ; (waiting: 180 steps)
            cp 180
            jr c, .w1
            xor a
            ld [hl], a
.w1:        ld hl, cs_wa
.t:         add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl]
.p:         ld hl, sv_gs + 2
            cp [hl]
            ret z
            ld [hl], a
            push af
            ld a, 2
            call scr_grp
            pop af
            ; (fall through)
; the sprites of frame A: its tiles into the VRAM bank not shown, its cells into the OAM shadow
cs_fr:      ld l, a
            ld h, 0
            add hl, hl
            ld de, cs_ft
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [sv_bk]
            push af
            ld a, CS_FB
            ld [sv_bk], a
            push hl
            ld de, SCRF
            ld bc, 112
            call dcopy
            pop hl
            ld a, [SCRF]                    ; the tiles: after the list (3 n + 1 bytes, to 16)
            ld b, a
            add a, a
            add a, b
            add a, 16
            and $F0
            ld e, a
            ld d, 0
            add hl, de
            ld a, b                         ; 32 n bytes
            swap a
            add a, a
            ld c, a
            and $E0
            ld b, a
            ld a, [SCRF]
            srl a
            srl a
            srl a
            ld d, a
            ld c, b
            ld b, d
            ld a, [cs_vb]
            xor 8
            ld [cs_vb], a
            jr z, .z
            ld a, 1
.z:         ldh [rVBK], a
            ld de, $8000
            ld a, b
            or c
            call nz, vhdma
            xor a
            ldh [rVBK], a
            pop af
            ld [sv_bk], a
            ; (fall through)
; its cells (SCRF: n, then y, x, palette of each) -> the OAM shadow, x + cs_dx
cs_oam:     ld hl, SCRF
            ld de, OAMBUF
            ld a, [hl+]
            ld b, a
            ld c, 0
            and a
            jr z, .e
.l:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [cs_dx]
            add a, [hl]
            inc hl
            ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            add a, 2
            ld c, a
            ld a, [cs_vb]
            or [hl]
            inc hl
            ld [de], a
            inc e
            dec b
            jr nz, .l
.e:         ld a, e                         ; (no others)
            cp low(OAMBUF) + 160
            ret z
            xor a
            ld [de], a
            inc e
            inc e
            inc e
            inc e
            jr .e
cs_wa:      incbin_bytes CS_WA
cs_wo:      incbin_bytes CS_WO
cs_rt:      incbin_bytes CS_RT
cont_end:
