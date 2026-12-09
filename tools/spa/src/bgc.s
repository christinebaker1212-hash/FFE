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
bgc_vbl:    ld a, [cur_level]
            add a, a
            ld l, a
            ld h, high(BGC_TAB)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ldh a, [bo_v]                   ; (a boss shown: the palettes 4-7 are its own)
            rra
            ld a, $C0
            jr nc, .l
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
            ld a, 6
            ldh [rSVBK], a
            ld hl, FD_BUF
            ld c, 64
            call fd_dk
            ldh a, [rs_mc]                  ; the act results' line colours (WRAM 2 RS_EV: 24 bytes a record, P's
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

; the step's V-Blank (game.s, while fd_f is set): the palettes read (bit 0) or the darkened ones written (bit 1)
fd_vbl:     ldh a, [rSVBK]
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
            ld de, rBCPS
            call .wr
            ld de, rOCPS
            call .wr
.x:         pop af
            ldh [rSVBK], a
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
bgc_end:

section wram, $C160                 ; (the level's RAM, cleared at each load: a gap after obj2.s's variables)
bgc_pend:   ds 1                            ; the cycles whose colours are due (a bit each)
bgc_bo:     ds 1                            ; bo_v's bit 0 as last seen
bgc_lim:    ds 1
bgc_t:      ds 4                            ; the cycles' steps left in their state (0: the level's first step)
bgc_s:      ds 4                            ; their states
