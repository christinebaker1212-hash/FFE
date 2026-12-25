; ---- the levels' palette cycles (the original's LvlInit_* palette objects, sub_39E892: waterfalls, lights):
; a cycle is a list of (steps, palette); each step its timer falls, at 0 the next palette goes onto the
; level's palette line (the list over: from its start). Here the lists come from the owner's ROM at build
; time (rom.py pal_cycles), and the colours they change are followed through the palette packing
; (convert.py cyc_tags), so a cycle is, per state, the BG palette entries to write (build.py, BGC_TAB):
;   BGC_TAB: a word a level (0: no cycle) -> db cycles, dw each cycle's address
;   a cycle: db states, entries; the states: db steps, palette number; then palette by palette the entries:
;   BCPS value, low, high
; (Aerobase's rocket flames, a timer object changing one palette every step, loc_3E3F68, are a cycle of 160
; states here.)
; The variables are in the level's RAM (cleared at each load): every cycle starts in state 0, the level's
; own palettes, and stays its first state's steps from the first step on, as the original.
section bank 2, b2_end2
; a step (game.s through ring.s b2_step)
bgc_tick:   ld a, [cd_on]                   ; (not while the title card's palettes show: card.s)
            and a
            ret nz
            ld a, [cur_level]
            add a, LVL_BASE
            cp 8
            jr z, bgc_scsw
            ld hl, rgn_tick                 ; (a level with palettes by region: its cycles with them, regpal.s)
            call rg_call
            ret c
            ld a, [cur_level]
            add a, a
            ld l, a
            ld h, high(BGC_TAB)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            ret z
            ldh a, [bo_v]                   ; a boss's map shown / gone again (it has the palettes 4-7
            and 1                           ;   meanwhile: bgc_vbl): every cycle's colours due
            ld b, a
            ld a, [bgc_bo]
            cp b
            jr z, .nb
            ld a, b
            ld [bgc_bo], a
            ld a, $0F
            ld [bgc_pend], a
.nb:        ld a, [hl+]
            ld b, a                         ; B: the cycles, C: this one's bit, DE: its timer
            ld c, 1
            ld de, bgc_t
.c:         push hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [de]
            and a
            jr z, .first
            dec a
            ld [de], a
            jr nz, .nx
            push de                         ; the next state
            ld a, e
            add a, 4
            ld e, a
            ld a, [de]
            inc a
            cp [hl]
            jr c, .s
            xor a
.s:         ld [de], a
            pop de
            call bgc_st                     ; its steps
            ld [de], a
            ld a, [bgc_pend]
            or c
            ld [bgc_pend], a
            jr .nx
.first:     xor a                           ; (the level's first step: state 0's steps)
            call bgc_st
            ld [de], a
.nx:        pop hl
            inc hl
            inc hl
            inc de
            sla c
            dec b
            jr nz, .c
            ret
; HL: a routine of regpal.s, in the level's header bank
rg_call:    ld a, [lvl_bank]
            jp far_call

; Sky Chase: its one cycle is palette 1 swapped by the camera (build.py _sc_merge): the grey girders' colours, from
; the camera X in the states' step bytes on the Aerobase bridge's
bgc_scsw:   ld a, [cur_level]
            add a, a
            ld l, a
            ld h, high(BGC_TAB)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            ret z
            inc hl                          ; (the count, then cycle 0's address)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            inc hl
            inc hl
            ld e, [hl]                      ; DE = the camera X
            inc hl
            inc hl
            ld d, [hl]
            ld a, [ncam_x]
            sub e
            ld a, [ncam_x + 1]
            sbc d
            ccf
            sbc a, a
            and 1                           ; (1: X >= it)
            ld hl, bgc_s
            cp [hl]
            ret z
            ld [hl], a
            ld a, [bgc_pend]
            or 1
            ld [bgc_pend], a
            ret

; HL: a cycle, A: a state -> HL at the state (steps, palette number), A: its steps; BC, DE kept
bgc_st:     push bc
            ld c, a
            ld b, 0
            inc hl
            inc hl
            add hl, bc
            add hl, bc
            pop bc
            ld a, [hl]
            ret

; in the V-Blank (game.s bgc_go: bgc_pend set, the level shown): the due cycles' colours
bgc_vbl:    ld hl, rgn_vbl
            call rg_call
            ret c
            ldh a, [rLY]                    ; (too late in the V-Blank: they stay due)
            sub 144
            cp 7
            ret nc
            ld a, [cur_level]
            add a, a
            ld l, a
            ld h, high(BGC_TAB)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ldh a, [bo_v]                   ; (a boss shown: its palettes are its own)
            rra
            ld a, $C0
            jr nc, .l
            ld a, [cur_level]
            add a, LVL_BASE
            cp 11                           ; (Gigantic Angel's: 3-7, boss.py ARENA_K)
            ld a, $98
            jr z, .l
            ld a, $A0
.l:         ld [bgc_lim], a
            ld a, [hl+]
            ld b, a
            ld a, [bgc_pend]
            ld c, a
            xor a
            ld [bgc_pend], a
            ld de, bgc_s
.c:         srl c
            jr nc, .nx
            push hl
            push bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld a, [de]                      ; the state's palette number
            call bgc_st
            inc hl
            ld c, [hl]
            pop hl
            ld a, [hl+]                     ; (states)
            ld b, [hl]                      ; B: the entries
            inc hl
            push bc                         ; past the states
            ld c, a
            ld b, 0
            add hl, bc
            add hl, bc
            pop bc
            ld a, c                         ; the palette's entries: 3 x entries x its number on
            and a
            jr z, .w
.m:         ld a, b
            add a, a
            add a, b
            add a, l
            ld l, a
            jr nc, .m1
            inc h
.m1:        dec c
            jr nz, .m
.w:         ld a, [bgc_lim]
            ld c, a
.e:         ld a, [hl+]
            cp c
            jr nc, .sk
            ldh [rBCPS], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .e
            jr .dn
.sk:        inc hl
            inc hl
            dec b
            jr nz, .e
.dn:        pop bc
            pop hl
.nx:        inc hl
            inc hl
            inc de
            dec b
            jr nz, .c
            ret
; ---- the fade to black after an act (Game_ClearWait -> Game_StartFade / Game_FadeOut): the level goes on (drawn,
; its objects run) while the global fade (SetGlobalFade: added to every colour's red, green and blue) goes one step
; darker every second step, 15 steps; the step after the last, Game_AfterAct (game.s: the next level). Here the
; palettes as shown are read once (fd_vbl, the V-Blank after the first step) into FD_BUF, darkened there a step at
; a time (2 of 31 a component; the last step black), and written whole in the V-Blank after; meanwhile the object
; palettes and the cycles are not written (game.s); the act results' line colours (res.s RS_EV) darkened in place.
FD_BUF     = $DC00                  ; (WRAM 6) the BG palettes, then the OBJ palettes (64 bytes each)

; a step of the fade (game.s, while lvl_state is 4): carry once it is over
fd_step:    ldh a, [fd_f]
            bit 7, a
            jr nz, .on
            ld a, $81                       ; (bit 0: the palettes read in the next V-Blank)
            ldh [fd_f], a
            xor a
            ldh [fd_lv], a
            ld a, 2                         ; (Game_ClearWait's step, then Game_StartFade's: the first step
            ldh [fd_t], a                   ;   darker two steps after that)
            and a
            ret
.on:        ldh a, [fd_lv]
            cp 15
            ccf
            ret c
            ldh a, [fd_t]                   ; (every second step: the delay 1, as the original's)
            dec a
            ldh [fd_t], a
            bit 7, a
            ret z
            ld a, 1
            ldh [fd_t], a
            ldh a, [fd_lv]
            inc a
            ldh [fd_lv], a
            ld b, a
            ldh a, [rSVBK]
            push af
            ldh a, [bo_v]                   ; (a boss's map: made again, its row colours at the new level, also
            rra                             ;   when nothing moves: Tails's plane after a life)
            jr nc, .nb
            ld a, 7
            ldh [rSVBK], a
            ld a, $FF
            ld [bw_last], a
.nb:        ld a, 6
            ldh [rSVBK], a
            ld hl, FD_BUF
            ld c, 64
            call fd_dk
            ld a, [pz_cd]                   ; (a trial's pause, pause.s: palette 7 and the box's)
            and a
            jr z, .np
            ld a, 2
            ldh [rSVBK], a
            ld hl, $D670                    ; (PZ_PAL, PZ_BOX)
            ld c, 8
            call fd_dk
.np:        ldh a, [rs_mc]                  ; the act results' line colours (WRAM 2 RS_EV: 24 bytes a record, P's
            and a                           ;   4 colours at +4, Q's at +13; kinds 0 and $10; the end: line $FF)
            jr z, .nr
            ld a, 2
            ldh [rSVBK], a
            ld hl, RS_EV
.r:         ld a, [hl+]
            inc a
            jr z, .nr
            ld a, [hl+]
            and $EF
            jr nz, .rn
            push hl
            inc hl
            inc hl
            ld c, 4
            call fd_dk
            inc hl
            ld c, 4
            call fd_dk
            pop hl
.rn:        ld de, 22
            add hl, de
            jr .r
.nr:        pop af
            ldh [rSVBK], a
            ldh a, [fd_f]                   ; (written in the next V-Blank)
            or 2
            ldh [fd_f], a
            and a
            ret

; C colours at HL one fade step darker (B: the step; 15 black); HL after them
fd_dk:      ld a, b
            cp 15
            jr nz, .l
            xor a
.z:         ld [hl+], a
            ld [hl+], a
            dec c
            jr nz, .z
            ret
.l:         ld a, [hl+]                     ; (a component under 2 made 2, then 2 off each: no borrows between)
            ld e, a
            ld d, [hl]
            and $1E
            jr nz, .r
            ld a, e
            and $E0
            or 2
            ld e, a
.r:         ld a, e
            and $C0
            jr nz, .g
            ld a, d
            and 3
            jr nz, .g
            ld a, e
            and $1F
            or $40
            ld e, a
.g:         ld a, d
            and $78
            jr nz, .b
            ld a, d
            and $83
            or 8
            ld d, a
.b:         ld a, e
            sub $42
            dec hl
            ld [hl+], a
            ld a, d
            sbc 8
            ld [hl+], a
            dec c
            jr nz, .l
            ret

; (interrupts: res.s hud_dry) the HUD keeps its colours while Sonic has others (under water, Super): in its lines (to
; HUD_TOP, from HUD_BOT on) his palettes 0 and 3 are as they are without (the lives; the digits and the ring while the
; HUD has lent its palette); and the lent HUD's ring icon is yellow, not his palette 3's gold (not with him up there).
; C: 0 the V-Blank, 1 HUD_TOP (his own again), 2 HUD_BOT (palette 0)
hud_dry_b:  ldh a, [fd_f]                   ; (a fade: it writes them all)
            rlca
            ret c
            ld a, [hud_on]
            and a
            ret z
            ld a, [stat_vec + 1]            ; (the levels' line interrupt only: not the pause's, the results')
            cp low(stat_isr)
            ret nz
            ld a, [stat_vec + 2]
            cp high(stat_isr)
            ret nz
            ld a, [SUP_PS]
            and $0F
            jr z, .y
            swap a
            add a, a
            ld l, a
            ld h, high(SUP_PALS)
            dec c
            jr z, .o                        ; (1: his set's)
            ld l, 0
.o:         inc c
            ld b, $80
            push bc
            call .p
            pop bc
            bit 1, c
            ret nz
            ld a, l
            add a, 16
            ld l, a
            ld b, $80 | 24
            push bc
            call .p
            pop bc
            bit 0, c
            ret nz
.y:         ld a, [hud_kp]
            rlca
            ret nc
            ld b, $80 | 30
            ld hl, SUP_PALS + 30            ; (palette 3's gold)
            dec c
            jr z, .h1
            inc c
            ret nz
            ld a, [spr_sy + 1]              ; (he is above line 56: his colours)
            and a
            jr nz, .yy
            ld a, [spr_sy]
            cp 56
            ret c
.yy:        ld hl, .yel
            jr .h1
.yel:       dw HUD_YEL
.p:         call .h
.h:         call .w                         ; two colours: in the V-Blank, or the next H-Blank
            ld a, [hl+]
            ldh [rOCPD], a
            ld a, [hl+]
            ldh [rOCPD], a
            jr .c
.h1:        call .w
.c:         ld a, [hl+]
            ldh [rOCPD], a
            ld a, [hl+]
            ldh [rOCPD], a
            ret
.w:         ldh a, [rLY]
            cp 144
            jr nc, .g
.a:         ldh a, [rSTAT]
            and 3
            jr z, .a
.b:         ldh a, [rSTAT]
            and 3
            jr nz, .b
.g:         ld a, b
            ldh [rOCPS], a
            add a, 4
            ld b, a
            ret

; the step's V-Blank (game.s, while fd_f is set): the palettes read (bit 0) or the darkened ones written (bit 1)
fd_vbl:     ldh a, [fd_f]                   ; (bit 6: Super Sonic's palettes, plr.s sup_pal: OBJ 0-3 from SUP_PALS
            bit 6, a                        ;   set SUP_PS; not while a fade is on, which writes them)
            jr z, fd_vbl0
            res 6, a
            ldh [fd_f], a
            bit 7, a
            jr nz, fd_vbl0
            ld a, [SUP_PS]
            and $0F
            swap a
            add a, a
            ld l, a
            ld h, high(SUP_PALS)
            ldh a, [rLY]                    ; (in the V-Blank's first lines: one quick run, OCPS counting on;
            cp 144                          ;   later, a byte at a time outside the lines drawn, as .wr)
            jr c, .sv
            cp 151
            jr nc, .sv
            ld a, $80
            ldh [rOCPS], a
            ld c, low(rOCPD)
            ld b, 4
.fq:        ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .fq
            jr .sd
.sv:        ld de, rOCPS
            ld b, 0
.sl:        di                              ; (as .wr: 32 bytes)
            ldh a, [rSTAT]
            bit 1, a
            jr nz, .sw
            ld a, b
            ld c, e
            ldh [c], a
            inc c
            ld a, [hl+]
            ldh [c], a
            ei
            inc b
            bit 5, b
            jr z, .sl
.sd:        ldh a, [fd_f]                   ; (only these: the rest as game.s does without a fade)
            and a
            jr nz, fd_vbl0
            call pal_vbl
            ld a, [bgc_pend]
            and a
            ret z
            jp bgc_go
.sw:        ei
            jr .sl
fd_vbl0:    ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ldh a, [fd_f]
            bit 0, a
            jr z, .w
            res 0, a
            ldh [fd_f], a
            ld hl, FD_BUF
            ld de, rBCPS
            call .rd
            ld de, rOCPS
            call .rd
            jr .x
.w:         bit 1, a
            jr z, .x
            res 1, a
            ldh [fd_f], a
            ld hl, FD_BUF
            ldh a, [rLY]                    ; (in the V-Blank's first lines: both in one run, under 3 lines)
            cp 144
            jr c, .ws
            cp 150
            jr nc, .ws
            ld a, $80
            ldh [rBCPS], a
            ldh [rOCPS], a
            ld c, low(rBCPD)
            call .fw
            ld c, low(rOCPD)
            call .fw
            jr .wd
.ws:        ldh a, [fd_lv]                  ; (bend.s's flicker, late: with the next picture instead)
            cp $10
            jr c, .ws1
            cp $2F                          ; (all white: at once)
            jr z, .ws1
            ldh a, [fd_f]
            set 1, a
            ldh [fd_f], a
            jr .x
.ws1:       ld de, rBCPS
            call .wr
            ld de, rOCPS
            call .wr
.wd:        ldh a, [fd_f]                   ; (bit 2: a cutscene's fade in over: the palettes back to normal)
            bit 2, a
            jr z, .x
            xor a
            ldh [fd_f], a
            ld a, $0F
            ld [pal_dirty], a
.x:         pop af
            ldh [rSVBK], a
            ret
.fw:        ld b, 8                         ; (64 bytes, the index counting on)
.f8:        ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .f8
            ret
; (64 bytes; palette RAM not while a line is drawn: past the V-Blank in the H-Blanks, the index set for each
; byte, as reading does not count up and the act results' line interrupt sets it too)
.rd:        ld b, 0
.rl:        di
            ldh a, [rSTAT]
            bit 1, a
            jr nz, .rw
            ld a, b
            ld c, e
            ldh [c], a
            inc c
            ldh a, [c]
            ei
            ld [hl+], a
            inc b
            bit 6, b
            jr z, .rl
            ret
.rw:        ei
            jr .rl
.wr:        ld b, 0
.wl:        di
            ldh a, [rSTAT]
            bit 1, a
            jr nz, .ww
            ld a, b
            ld c, e
            ldh [c], a
            inc c
            ld a, [hl+]
            ldh [c], a
            ei
            inc b
            bit 6, b
            jr z, .wl
            ret
.ww:        ei
            jr .wl
; ---- the cutscenes' fades (FadeOutToBlack / FadeInFromBlack: SetGlobalFade, added to every colour's components;
; knux.s counts their delays). As the act's fade: while fd_f is set only these palettes are written (game.s). The
; palettes at full colour in FD_ORG: read from the palette RAM (cf_snap, in the next V-Blank; cf_keep the step
; after) before a fade out; for a fade in the BG and OBJ 0-3 from there, OBJ 4-7 from the object palettes now
; (pal_buf: those added meanwhile). Level n: each 5-bit component 2n less (at least 0); 15 black.
FD_ORG     = $D600                  ; (WRAM 6)
cf_snap:    ld a, $81
            ldh [fd_f], a
            ret
cf_keep:    ld hl, FD_BUF
            ld de, FD_ORG
            jr cf_cp
cf_tgt:     ld hl, pal_buf                  ; (the fade in's target: the object palettes added meanwhile)
            ld de, FD_ORG + 96
            ld c, 32
            jr cf_cp0
cf_cp:      ld c, 128
cf_cp0:     ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            call cf_cp1
            pop af
            ldh [rSVBK], a
            ret
cf_cp1:     ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, cf_cp1
            ret
; FD_BUF = FD_ORG at level B, written in the next V-Blank; D bit 2: the fade's end (fd_f cleared after the write)
cf_lvl:     ld a, d
            or $82
            ldh [fd_f], a
            ld a, b                         ; (the level: the boss's row colours too, boss.s rw_tri)
            ldh [fd_lv], a
            ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld a, b
            add a, a
            ld b, a                         ; (2n)
            ld hl, FD_ORG
            ld de, FD_BUF
.l:         push bc
            ld a, [hl+]                     ; (lo: g2 g1 g0 r4..r0; hi: 0 b4..b0 g4 g3)
            ld c, a
            ld a, [hl+]
            push hl
            ld h, a
            ld l, c                         ; (HL = the colour)
            ld a, l                         ; red
            and $1F
            sub b
            jr nc, .r
            xor a
.r:         ld c, a
            push hl                         ; green: bits 5-9
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            and $1F
            sub b
            jr nc, .g
            xor a
.g:         pop hl
            push af
            ld a, h                         ; blue: bits 10-14
            rra
            rra
            and $1F
            sub b
            jr nc, .b
            xor a
.b:         add a, a
            add a, a
            ld h, a                         ; (blue << 2)
            pop af                          ; green: low 3 bits to bits 5-7, high 2 to bits 0-1 of the high byte
            push af
            rrca
            rrca
            rrca
            and $03
            or h
            ld h, a
            pop af
            swap a
            add a, a
            and $E0
            or c
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            pop hl
            pop bc
            ld a, e
            cp low(FD_BUF + 128)
            jr nz, .l
            pop af
            ldh [rSVBK], a
            ret

; ---- the player's death (game.s, each step after the objects while dead; time_tick makes the time over's):
; Game_InLevel (the death seen: 50 steps), Game_DeathWait (then Game_GetOverTxt:
; GAME OVER with no lives left, its music, 210 steps; TIME OVER after a time over, the star post's time cleared,
; 30 steps; else the fade at once), Game_OverSlide (the text from x 240, 4 a step, to 80; the same step on),
; Game_OverWait (its steps, or A / B: the music stopped), Game_FadeOut (fd_step, the text still drawn). Carry
; when the fade is over (game.s: the level again, or the title)
SPR_TOVER  = $465C                          ; Spr_02CD_465C (palette 0, at y $4C; GAME OVER: dth_spr)
dth_step:
            ld a, [dth_st]
            and a
            jr nz, .s1
            inc a
            ld [dth_st], a
            ld a, 50
            ld [dth_t], a
.nc:        and a
            ret
.s1:        dec a
            jr nz, .s2
            ld hl, dth_t
            dec [hl]
            jr nz, .nc
            ld a, [gmode]                   ; (never GAME OVER in a trial)
            and a
            jr nz, .tr
            ld a, [lives]
            bit 7, a
            ld bc, $01D2                    ; (B: GAME OVER, C: 210 steps)
            jr nz, .tx
.tr:
            ld a, [death]
            cp 2
            jr nz, .fade
            xor a
            ld [lp_time], a
            ld [lp_time + 1], a
            ld bc, $021E
.tx:        ld a, b
            ld [dth_tx], a
            ld a, c
            ld [dth_t], a
            dec b
            jr nz, .ni
            ld a, $0E                       ; (Game Over's music: group $0E, song $30)
            call snd_group
            ld hl, $30
            call snd_play
.ni:        ld a, 240
            ld [dth_x], a
            ld a, 2
            ld [dth_st], a
.sl:        call dth_spr
            ld a, [dth_x]
            sub 4
            ld [dth_x], a
            cp 81
            jr nc, .nc
            ld a, 80
            ld [dth_x], a
            ld a, 3
            ld [dth_st], a
            jr .nc
.s2:        dec a
            jr z, .sl
            dec a
            jr nz, .s4
            call dth_spr
            ld a, [jpress]
            and $30
            jr nz, .ab
            ld hl, dth_t
            dec [hl]
            jr nz, .nc
            jr .fade
.ab:        ld hl, 0
            call snd_play
.fade:      ld a, 4
            ld [dth_st], a
            jr .nc
.s4:        call dth_spr
            call fd_step
            ret nc
            ld a, [gmode]                   ; (a trial: back to its room, scr.s tra_go)
            and a
            jr z, .r
            ld a, $80
            ld [lives], a
.r:         scf
            ret
; the death text's requests (WRAM 4 SPRQ, as objects' o_putspr; no object: they stand on the screen). GAME OVER as
; its two words (build.py / sonic.py synth_sprites: 11 cells on a line), told apart for objs.s sp_ovf by the
; object number's parity (bits 3-7 of the palette byte: $1E, $1F)
dth_spr:    ld a, [dth_tx]
            and a
            ret z
            dec a
            jr z, .go
            ld de, SPR_TOVER
            ld b, $F8
            jr dth_rq
.go:        ld de, SPR_GAME
            ld b, $F0
            call dth_rq
            ld de, SPR_OVER
            ld b, $F8
; sprite DE at (dth_x, $4C), palette byte B
dth_rq:     ld a, 4
            ldh [rSVBK], a
            ld a, [sprq_n]
            cp SPRQ_MAX
            jr nc, .x
            inc a
            ld [sprq_n], a
            dec a
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld a, [dth_x]
            ld [hl+], a
            ld [hl], 0
            inc l
            ld [hl], $4C
            inc l
            ld [hl], 0
            inc l
            ld [hl], $18
            inc l
            ld [hl], b
.x:         ld a, 1
            ldh [rSVBK], a
            ret
; ---- the palette id at pa_id (oapi.s pal_son): one of Sonic's colours -> carry, A his GBC OBJ palette; else pa_id
; made the lowest id with the same colours, no carry (PAL_CANON, $7800: a word per id, build.py pal_canon)
PAL_CANON  = $7800
pal_canon:  ld a, [P_3C]                    ; (Chaotic Space's end: the explosions' red ones in OBJ palette 0, the lives',
            cp K6P_CS                       ;   not shown there; csend.s ce_red)
            jr c, .n
            ld a, [pb_list + 7]             ; (cs_act)
            and a
            jr z, .n
            ld a, [pa_id]
            cp low(RED_ID)
            jr nz, .n
            ld a, [pa_id + 1]
            cp high(RED_ID)
            jr nz, .n
            xor a
            scf
            ret
.n:         ld a, [pa_id + 1]
            and 3
            ld h, a
            ld a, [pa_id]
            ld l, a
            add hl, hl
            ld de, PAL_CANON
            add hl, de
            ld a, [hl+]
            ld e, a
            ld a, [hl]
            cp $F0
            jr nc, .son
            ld [pa_id + 1], a
            ld a, e
            ld [pa_id], a
            and a
            ret
.son:       ld a, e
            cp 2
            jr nz, .s
            ld a, [P_3C]                    ; (red, white and black: not Sonic's where the water turns his colours or he
            cp K6P_CS                       ;   is Super Sonic: their lowest id's)
            jr nc, .own
            ld a, [SUP_ON]
            ld l, a
            ld a, [wtr_lvl]
            or l
            ld l, a
            ld a, [wtr_lvl + 1]
            or l
            ld a, e
            jr z, .s
.own:       ld a, $20
            ld [pa_id], a
            xor a
            ld [pa_id + 1], a
            ret
.s:         scf
            ret
; (game.s level_load) the level's RAM cleared: counters, hit box cache, work RAM, map mirror, tile queue
lv_clr:     call samp_init                  ; V-Blank interrupt only while loading (test builds, --samp: the
            ld a, [lk_on]                   ;   sampler too; the link's)
            or 1 + T_SAMP * 4
            ldh [rIE], a
            xor a
            ldh [rSTAT], a
            ldh [rVBK], a
            ldh [rw_ln], a                  ; (no boss row's line left over: a level loaded again, as Sky Chase after
            ldh [rw_k], a                   ;   a life, called BOW_ARM with the card's code there: a crash)
            ld [ctr_a], a
            ld [ctr_a + 1], a
            ld [ctr_b], a
            ld [ctr_b + 1], a
            ld hl, HBC                      ; (the hit box cache: no keys)
            ld bc, 128
            call memclr
            ld hl, $C100                    ; work RAM of the level: view, player, collision, sprites
            ld bc, $0500
            call memclr
            ld hl, $C800                    ; the map mirror
            ld bc, $0800
            call memclr
            ld a, 3                         ; the tile queue
            ldh [rSVBK], a
            ld hl, $D000
            ld bc, $1000
            call memclr
            ld a, 7                         ; the boss's (BW_DIR on: a level loaded again, as Sky Chase after
            ldh [rSVBK], a                  ;   its scene, finds nothing of its last load; the sound's RAM
            ld hl, BW_DIR                   ;   below stays)
            ld bc, $E000 - BW_DIR
            call memclr
            ld a, 1
            ldh [rSVBK], a
            ret
; (ring.s ring_spk, add_rings: the fixed bank's room)
ring_spk_b:  ld a, 4
            ldh [rSVBK], a
            ld hl, OBJS
            ld bc, $80
            ld de, NOBJ << 8
.l:         ld a, [hl+]
            or [hl]
            dec hl
            jr nz, .u
            inc e
.u:         add hl, bc
            dec d
            jr nz, .l
            ld a, e
            cp 7
            jr c, .x
            ld hl, ring_sparkle
            ld a, OBJB
            call obj_new
            jr c, .x
            ld hl, $12
            add hl, de
            ld a, [P_X]
            and $F0
            or 8
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl], a
            ld hl, $16
            add hl, de
            ld a, [P_Y]
            and $F0
            or 8
            ld [hl+], a
            ld a, [P_Y + 1]
            ld [hl], a
.x:         ld a, 1
            ldh [rSVBK], a
            ret
add_rings_b:
            ld h, d
            ld l, e
            ld a, [rings]
            ld c, a
            ld a, [rings + 1]
            ld b, a
            push bc
            add hl, bc
            ld de, 1000                     ; at most 999
            ld a, l
            sub e
            ld a, h
            sbc d
            jr c, .s
            ld hl, 999
.s:         ld a, l
            ld [rings], a
            ld a, h
            ld [rings + 1], a
            call .h100
            ld c, a
            pop hl
            call .h100
            cp c
            ret nc
            ld a, [cur_level]               ; (Chaotic Space: level 13)
            add a, LVL_BASE
            cp 13
            ret z
            jp extra_life
.h100:      ld a, 0                         ; HL / 100 -> A
.d:         push af
            ld a, l
            sub 100
            ld l, a
            ld a, h
            sbc 0
            ld h, a
            jr c, .dd
            pop af
            inc a
            jr .d
.dd:        pop af
            ret
; (game.s level_load's end) the level's display on
lv_on:      ld a, $9C                       ; (the BG map shown: $9800; copies into $9C00 first)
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
            ld a, [lk_on]
            or 3 + T_SAMP * 4
            ldh [rIE], a
            ld a, %10000101                 ; LCD on, BG, 8x16 sprites (off until lv_show), tiles $8800 mode,
            ldh [rLCDC], a                  ;   map $9800
            ldh a, [vbl_cnt]
            ldh [vbl_last], a
            ret
; (game.s level_load) the level's header (copied to OAMBUF: start, size, banks; a new level: its star post is the
; start), the player's start and the time from the star post, the width, the counters
lv_set:                                     ; (view.s cells_init's rest)
            ld hl, MAPA                     ; (the mirror: no cell counted)
            ld bc, $400
.ma:        res 4, [hl]
            inc hl
            dec bc
            ld a, b
            or c
            jr nz, .ma
            ld a, 2                         ; no slot in use, none on the map
            ldh [rSVBK], a
            ld hl, SLOT_CELL
            ld bc, $1000
            call memclr
            ld a, 1
            ldh [rSVBK], a
            ld hl, OAMBUF
            ld a, [hl+]
            ld [lv_sx], a
            ld a, [hl+]
            ld [lv_sx + 1], a
            ld a, [hl]
            ld [lv_sy], a
            ld l, 4
            ld a, [hl]
            ld [lv_cfr], a
            ld l, 8
            ld a, [hl+]
            ld [mb_bank], a
            ld a, [hl+]
            ld [cl_bank], a
            ld a, [hl]
            ld [lv_coll], a
            ld l, $0C
            ld a, [hl+]
            ld [lv_h], a
            ld a, [hl+]
            ld [lv_h + 1], a
            ld l, $52                       ; (the object index's bank: obj.s)
            ld a, [hl]
            ld [lv_oidx], a
            ld l, $0E
            ld a, [lp_new]
            and a
            jr z, .lp
            xor a
            ld [lp_new], a
            ld [lp_time], a
            ld [lp_time + 1], a
            ld [lp_p2], a
            dec a
            ld [lp_id], a
            ld a, [hl+]                     ; ($0E)
            ld [lp_x], a
            ld a, [hl]
            ld [lp_x + 1], a
            ld l, $50
            ld a, [hl+]
            ld [lp_y], a
            ld a, [hl]
            ld [lp_y + 1], a
.lp:        ld a, [lp_x]                    ; (the player's start, for plr_init: the star post)
            ld [plr_start], a
            ld a, [lp_x + 1]
            ld [plr_start + 1], a
            ld a, [lp_y]
            ld [plr_start + 2], a
            ld a, [lp_y + 1]
            ld [plr_start + 3], a
            ld a, [lp_time]                 ; the time from the star post
            ld [lvl_time], a
            ld a, [lp_time + 1]
            ld [lvl_time + 1], a
            ld a, [lv_sx]                   ; width in pixels
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            ld [lv_w], a
            ld a, h
            ld [lv_w + 1], a
            xor a
            ld [death], a
            ld [g_fade], a
            ldh [fd_f], a
            ld [lvl_state], a
            ld [bgm_cnt], a                 ; (ResetLvlCntrs)
            ld [bgm_lock], a
            ld hl, OAMBUF + $56             ; (curWaterLevel)
            ld a, [hl+]
            ld [wtr_lvl], a
            ld a, [hl]
            ld [wtr_lvl + 1], a
            ret
; ---- a level's load: first white palettes (the original's load behind white, MakeScreenWhite, which its title
; card starts from) and no sprites, in a V-Blank, then the display off (a Game Boy Color shows white): the tiles and
; the map at full speed (lv_flush: flush_all); with the display on, in V-Blanks (lv_flush, lv_vbl)
lv_white:   ld a, [sc_scn]                  ; (the scene before Sky Chase: loaded behind black, knux.s sc_main)
            and a
            jr z, .w
            xor a
            call lv_fill
            ldh a, [rHDMA5]
            bit 7, a
            ret nz
            xor a
            ldh [rHDMA5], a
            ret
.w:         ldh a, [rLCDC]
            bit 7, a
            ret z
            ld a, $FF
            call lv_fill
lv_hdx:     ldh a, [rHDMA5]                 ; then the display off (white too: the load at full speed), in a
            bit 7, a                        ;   V-Blank (lcd_off), an H-Blank copy stopped first
            jr nz, .o
            xor a
            ldh [rHDMA5], a
.o:         jp lcd_off
; every BG / OBJ colour A ($FF white, 0 black) and no sprites, in a V-Blank
lv_fill:    push af
            call lv_vbl
            ld a, $80
            ldh [rBCPS], a
            ldh [rOCPS], a
            pop af
            ld b, 64
.p:         ldh [rBCPD], a
            ldh [rOCPD], a
            dec b
            jr nz, .p
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            jp hram_dma

; ---- the demo (LoadDemoPlay, DemoKeys_Proc / _Init / _Finish, DemoPlay_Wait). The title's countdown starts it
; (scr.s t_demo: dm_on, then game_start); the two demos alternate (dm_id): Demo_LevelList's level, the random
; numbers from $1999, the recorded keys (build.py demo_tab: pairs of steps, NGPC keys) as the player's keys (plr.s
; pad_ngp). The original reads them once a step from the demo's start and its play (LevelTime 1) begins at the
; 70th read; here the reads start with the play (the load and the title card take other numbers of steps), as the
; original's 70th, and GlobalTimer is set to the original's there. A or B (the real keys): the title; the 630th
; step from the start (LevelTime 560): the SEGA screen, the screen black at once (SetEmptyWindow), the title music
; loaded (LoadSoundGroup 1).
DM_SKIP    = 70                                 ; (the reads before the play)
DM_END     = 560                                ; (the play's last step shown)
dm_init:    xor a                           ; (game.s game_start; ResetGameCntrs: the score, the continues)
            ld hl, score
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld [conts], a
            ld a, [dm_on]
            and a
            ret z
            ld a, 1
            ld [dm_on], a
            ld a, [dm_id]
            ld e, a
            ld d, 0
            ld hl, DEMO_TAB
            add hl, de
            ld a, [hl]
            ld [cur_level], a
            ld hl, DEMO_TAB + 2
            ld a, e
            and a
            jr z, .k
            ld hl, DEMO_TAB + 2 + $60
.k:         ld a, [hl+]                     ; (the first keys' steps, the reads before the play taken off)
            sub DM_SKIP
            ld [dm_dly], a
            ld a, l
            ld [dm_ptr], a
            ld a, h
            ld [dm_ptr + 1], a
            ld a, e
            xor 1
            ld [dm_id], a
            ld hl, $1999                    ; (SetRNGState: the demo plays the same each time)
            jp rng_seed
; the demo's keys for this player step (NGPC bits; plr.s pad_ngp): none before the play
dm_keys:    ld a, [lvl_time]
            ld b, a
            ld a, [lvl_time + 1]
            or b
            ret z
            ld a, [dm_on]
            dec a
            jr nz, .p
            ld a, 2
            ld [dm_on], a
            ld a, DM_SKIP                   ; (GlobalTimer: 0 at the demo's start, its reads before the play)
            ld [g_timer], a
            xor a
            ld [g_timer + 1], a
.p:         ld a, [dm_ptr]
            ld l, a
            ld a, [dm_ptr + 1]
            ld h, a
            ld a, [dm_dly]
            dec a
            ld [dm_dly], a
            jr nz, .k
            inc hl
            ld a, [hl+]
            ld [dm_dly], a
            ld a, l
            ld [dm_ptr], a
            ld a, h
            ld [dm_ptr + 1], a
.k:         ld a, [hl]
            ret
; a step of the demo (ring.s b2_step, from game.s game_loop): its end
dm_tick:    ld a, [dm_on]
            and a
            ret z
            ldh a, [pad]                    ; (A or B, the real keys: DemoPlay_Wait's BIOS_Joypad)
            and $30
            ld b, 1
            jr nz, .end
            ld a, [lvl_time]
            cp low(DM_END)
            ret nz
            ld a, [lvl_time + 1]
            cp high(DM_END)
            ret nz
            ld b, 2
.end:       xor a
            ld [dm_on], a
            ld a, b
            ld [dm_x], a
            xor a
            call lv_fill
            ldh a, [rHDMA5]                 ; (an H-Blank copy stopped)
            bit 7, a
            jr nz, .h
            xor a
            ldh [rHDMA5], a
.h:         ld hl, $7F                      ; (the music stopped, the title's sounds loaded)
            call snd_play
            ld a, 1
            call snd_group
            jp title_far                    ; (scr.s scr_title: dm_x 1 the title, 2 the SEGA screen)
#if T_SNAP
; test builds (--snap): each step's state after its objects (game.s ref_chk), for orig.py: in cart RAM, 8 entries
; of 32 bytes at $A000 (the player's +0B..+1E, +49, scam_x / scam_y, lvl_time), the count at $A100
snap:       ld a, $0A
            ld [$0000], a
            ld hl, $A100
            ld a, [hl]
            push af                         ; (Chaotic Space: 8 of 64 bytes at $A200: chaos.s CSV's 32, the player's
            inc [hl]                        ;   +10 .. +1F, cam_x, cam_y, rng_s1, rings)
            and 7
            ld d, a
            ld e, 0
            srl d
            rr e
            srl d
            rr e
            ld a, d
            add a, $A2
            ld d, a
            ld hl, pb_list
            ld c, 32
            call .cp
            ld hl, PL + $10
            ld c, 16
            call .cp
            ld hl, cam_x
            ld c, 4
            call .cp
            ld hl, rng_s1
            ld c, 2
            call .cp
            ld hl, rings
            ld c, 2
            call .cp
            pop af
            and 7
            swap a
            add a, a
            ld e, a
            ld d, $A0
            ld hl, PL + $0B
            ld c, $14
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec c
            jr nz, .c
            ld a, [PL + $49]
            ld [de], a
            inc e
            ld hl, scam_x
            ld c, 4
.d:         ld a, [hl+]
            ld [de], a
            inc e
            dec c
            jr nz, .d
            ld a, [lvl_time]
            ld [de], a
            inc e
            ld a, [lvl_time + 1]
            ld [de], a
            inc e                           ; (+27: the animation: the script's high byte, its timer, the angled
            ld a, [P_ANI + 1]               ;   frames' number and count, the hit box)
            ld [de], a
            inc e
            ld a, [P_ANT + 1]
            ld [de], a
            inc e
            ld a, [P_FRM]
            ld [de], a
            inc e
            ld a, [P_FRT]
            ld [de], a
            inc e
            ld a, [P_BOX]
            ld [de], a
            xor a
            ld [$0000], a
            ret
.cp:        ld a, [hl+]
            ld [de], a
            inc e
            dec c
            jr nz, .cp
            ret
#endif
#if T_SAMP
; test builds (--samp): the timer samples where the CPU is: 8-byte entries in WRAM 7 $D400-$DAFF (the sound logs above) (PC, ROM bank,
; LY, the word above the interrupted stack, oi), the next entry's address at $DFF0 (vectors $58-$60 unused)
samp_isr:   push hl                         ; (main.s $0050 pushed AF and mapped this bank)
            ldh a, [rSVBK]
            push af
            push de
            push bc
#if T_SAMP6
            ld a, 5                         ; (--samp6: WRAM 5 $D000-$DDFF, the pointer at $DFF0: a level
            ldh [rSVBK], a                  ;   without map rings, as Sky Chase; only once samp.py has put
            ld a, [$DFF2]                   ;   $5A at $DFF2: the screens' H-Blank programs are in WRAM 5)
            cp $5A
            jr nz, .x
            ld hl, $DFF0
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h
            sub $D0
            cp $0E
            jr c, .k
            ld hl, $D000
#else
            ld a, 7
            ldh [rSVBK], a
            ld hl, $DFF0
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h                         ; ($D400-$DAFF: the sound's logs at $DB00, snd.s SLOG)
            sub $D4
            cp $07
            jr c, .k
            ld hl, $D400
#endif
.k:         ld d, h
            ld e, l
            ld hl, sp + 12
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
            ld [$DFF0], a
            ld a, d
            ld [$DFF1], a
.x:         pop bc
            pop de
            pop af
            ldh [rSVBK], a
            pop hl
            ret
#endif

; (game.s restore_bgm / play_inv)
rbgm_b:     ld a, [drn]                     ; (the drowning's jingle on: the music waits, ar.s air_main)
            dec a
            ret z
            ld a, [bgm_lock]
            and a
            ret nz
            ld a, [P_FL]
            bit 6, a
            jr z, .l
            call pinv_b
            jr .s
.l:         ld hl, lvl_bgm                  ; (card.s)
            ld a, CARDB
            call far_call
.s:         ld a, [P_SHOES]
            and a
            ret z
            ld hl, 1                        ; (tempo 150 %)
            jp snd_play
; PlayInvincMusic (sound group 3, song $23; Super Sonic: Chaotic Space's, group $1D, song $3F: plr.s sup_chk)
pinv_b:     ld a, [drn]
            dec a
            ret z
            xor a
            ld [bgm_cnt], a
            ld hl, $23
            ld a, [SUP_ON]
            and a
            ld a, 3
            jr z, .g
            ld a, $1D
            ld l, $3F
.g:         call snd_group
            jp snd_play
; the rings at a level's start -> A: 50 with the title code (scr.s t_code), not in the demo, not in a trial
ring_st:    ld a, [dm_on]
            ld hl, gmode
            or [hl]
            ld a, 0
            ret nz
            ld a, [ss_emr]
            add a, a
            sbc a                           ; (bit 7: $FF)
            and 50
            ret
xlife_b:    ld a, [gmode]                   ; (DoExtraLife: not in a trial)
            and a
            ret nz
            ld hl, lives
            inc [hl]
            ld a, [drn]
            dec a
            ret z
            ld a, 2
            call snd_group
            ld hl, $22
            call snd_play
            ld a, 120
            ld [bgm_cnt], a
            ret
shoe_b:     ld a, [drn]
            dec a
            ret z
            ld hl, 1
            jp snd_play
bgc_end:

section wram, $C0CC                 ; (outside the level's RAM: the demo, bgc.s dm_*)
dm_on:      ds 1                            ; 0 no demo, 1 its load / card, 2 its play
dm_id:      ds 1                            ; the next demo (0, 1)
dm_ptr:     ds 2                            ; its keys now
section wram, $C0FE
dm_dly:     ds 1                            ; their steps left
dm_x:       ds 1                            ; the demo over: 1 to the title, 2 to the SEGA screen (scr.s scr_title)

section wram, $C160                 ; (the level's RAM, cleared at each load: a gap after obj2.s's variables)
bgc_pend:   ds 1                            ; the cycles whose colours are due (a bit each)
bgc_bo:     ds 1                            ; bo_v's bit 0 as last seen
bgc_lim:    ds 1
bgc_t:      ds 4                            ; the cycles' steps left in their state (0: the level's first step)
bgc_s:      ds 4                            ; their states
dth_st:     ds 1                            ; the death's state (dth_step): 0 alive, 1 the wait, 2 the slide, 3 the text, 4 the fade
dth_t:      ds 1                            ; its steps left
dth_x:      ds 1                            ; the text's x
dth_lost:   ds 1                            ; the life lost (plr.s death_chk: the player off the screen)
dth_tx:     ds 1                            ; the text: 0 none, 1 GAME OVER, 2 TIME OVER
