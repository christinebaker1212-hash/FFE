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
bgc_end:

section wram, $C160                 ; (the level's RAM, cleared at each load: a gap after obj2.s's variables)
bgc_pend:   ds 1                            ; the cycles whose colours are due (a bit each)
bgc_bo:     ds 1                            ; bo_v's bit 0 as last seen
bgc_lim:    ds 1
bgc_t:      ds 4                            ; the cycles' steps left in their state (0: the level's first step)
bgc_s:      ds 4                            ; their states
