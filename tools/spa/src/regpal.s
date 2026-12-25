; ---- palettes by region (regions.py): the Color has 8 background palettes for the NGPC's 32 lines, so a level's palettes
; hold other colours in other places: the camera's place in squares of 64 px gives a zone, a zone the palette number of
; each of the 8 hardware palettes; one that changes shows no cell at that moment (the places are more than a screen
; apart). With them the palette cycles (bgc.s): a palette with cycling colours has its 8 bytes for each palette number of
; the cycle's. The code is put into every level's header bank at RGN_AT, the level's data at RGN_D (build.py
; reg_banks; regions.py data(): db cycles, squares across (0: no regions, bgc.s's own way), down; dw zones, palettes,
; rows; dw each cycle)
section bank RGN_BANK, RGN_AT
; a step (bgc.s bgc_tick) -> carry: the level has regions
rgn_tick:   ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            call rgn_blob
            jp z, .none
            ld a, [bgc_lim]                 ; (0: the level's first step; the level RAM is cleared at each load)
            and a
            jr nz, .in
            ld a, 8
            ld [bgc_lim], a
            push hl
            ld hl, RG_CUR                   ; the palettes shown: not known (all of the place's written once: the colours
            ld b, 8                         ;   the title card has faded in, card.py pals_at, or a load's)
            ld a, $FF
.i:         ld [hl+], a
            dec b
            jr nz, .i
            xor a
            ld [hl+], a                     ; RG_DUE
            dec a
            ld [hl+], a                     ; RG_SX, RG_SY: none
            ld [hl+], a
            inc a
            ld [hl+], a                     ; RG_PN
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            pop hl
.in:        ldh a, [bo_v]                   ; a boss's map shown / gone again (it has the last palettes meanwhile)
            and 1
            ld b, a
            ld a, [bgc_bo]
            cp b
            jr z, .nb
            ld a, b
            ld [bgc_bo], a
            ld a, $FF
            ld [RG_DUE], a
; the cycles: each one's timer a step on; at 0 its next state, the palettes with its colours due
.nb:        ld a, [hl]
            and a
            jr z, .rg
            push hl
            ld b, a                         ; B: the cycles, C: this one's bit, DE: its timer
            ld c, 1
            ld de, bgc_t
            ld a, l
            add a, 9
            ld l, a
            jr nc, .c
            inc h
.c:         push hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL: the cycle
            ld a, [de]
            and a
            jr z, .first
            dec a
            ld [de], a
            jr nz, .nx
            push de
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
            call .st
            ld [de], a
            inc hl                          ; its palette number
            ld h, [hl]
            ld a, e
            sub low(bgc_t)
            add a, low(RG_PN)
            ld l, a
            ld a, h
            ld h, high(RG_PN)
            cp [hl]
            jr z, .nx
            ld [hl], a
            push bc
            push de
            call .due
            pop de
            pop bc
            jr .nx
.first:     xor a                           ; (the level's first step: state 0's steps)
            call .st
            ld [de], a
.nx:        pop hl
            inc hl
            inc hl
            inc de
            sla c
            dec b
            jr nz, .c
            pop hl
; the camera's square
.rg:        push hl
            inc hl
            ld a, [hl+]
            ld b, a                         ; B, C: the squares across, down
            ld c, [hl]
            ld a, [cam_x]
            ld e, a
            ld a, [cam_x + 1]
            call .sq
            cp b
            jr c, .x
            ld a, b
            dec a
.x:         ld d, a
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            call .sq
            cp c
            jr c, .y
            ld a, c
            dec a
.y:         ld e, a                         ; D, E: the square
            ld hl, RG_SX
            ld a, [hl]
            cp d
            jr nz, .ch
            inc l
            ld a, [hl-]
            cp e
            jr z, .same
.ch:        ld [hl], d
            inc l
            ld [hl], e
            pop hl
            push hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a                         ; BC: the zones
            inc hl
            inc hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL: the rows
            ld a, e
            add a, a
            add a, l
            ld l, a
            jr nc, .r1
            inc h
.r1:        ld a, [hl+]
            ld h, [hl]
            add a, d
            ld l, a
            jr nc, .r2
            inc h
.r2:        ld l, [hl]                      ; the zone
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, bc                      ; its 8 palettes
            ld de, RG_CUR
            ld bc, $0801
.z:         ld a, [de]
            cp [hl]
            jr z, .zn
            ld a, [hl]
            ld [de], a
            ld a, [RG_DUE]
            or c
            ld [RG_DUE], a
.zn:        inc hl
            inc e
            sla c
            dec b
            jr nz, .z
.same:      pop hl
            ld a, [RG_DUE]
            and a
            jr z, .e
            ld a, $80
            ld [bgc_pend], a
.e:         pop af
            ldh [rSVBK], a
            scf
            ret
.none:      pop af
            ldh [rSVBK], a
            and a
            ret
; (A high, E low byte of a camera coordinate) -> A = its square; below 0: 0
.sq:        bit 7, a
            jr nz, .s0
            sla e
            rla
            sla e
            rla
            ret
.s0:        xor a
            ret
; HL: a cycle, A: a state -> HL at the state (steps, palette number), A: its steps
.st:        inc hl
            add a, a
            add a, l
            ld l, a
            jr nc, .st1
            inc h
.st1:       ld a, [hl]
            ret
; the palettes shown with the colours of cycle C (a bit): due
.due:       call rgn_blob
            inc hl
            inc hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, c
            ld [RG_H], a
            ld d, h
            ld e, l                         ; DE: the palettes' records
            ld bc, $0801
            ld hl, RG_CUR
.d:         push hl
            ld l, [hl]
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, de
            ld a, [RG_H]
            and [hl]
            jr z, .dn
            ld a, [RG_DUE]
            or c
            ld [RG_DUE], a
.dn:        pop hl
            inc l
            sla c
            dec b
            jr nz, .d
            ret

; -> HL: the level's data, Z: none
rgn_blob:   ld hl, RGN_D + 1
            ld a, [hl-]
            and a
            ret

; in the V-Blank (bgc.s bgc_vbl): the due palettes' colours -> carry: the level has regions
rgn_vbl:    ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            call rgn_blob
            jr nz, .on
            pop af
            ldh [rSVBK], a
            and a
            ret
.on:        ld bc, 5
            add hl, bc
            ld a, [hl+]
            ld b, [hl]
            ld c, a                         ; BC: the palettes' records
            ldh a, [bo_v]                   ; (a boss shown: its palettes are its own)
            rra
            ld a, 8
            jr nc, .l
            ld a, [cur_level]
            add a, LVL_BASE
            cp 11                           ; (Gigantic Angel's: 3-7, boss.py ARENA_K)
            ld a, 3
            jr z, .l
            inc a
.l:         ld [bgc_lim], a
            ld hl, RG_DUE
            ld e, [hl]
            xor a
            ld [hl], a
            ld [bgc_pend], a
            ld d, a
.s:         srl e
            jr nc, .nx
            ldh a, [rLY]                    ; (the V-Blank nearly over: the Color drops palette writes while a line is drawn;
            sub 144                         ;   this one and those after it stay due)
            cp 8
            jr nc, .late
            ld a, d
            ld hl, bgc_lim
            cp [hl]
            jr nc, .nx
            push de
            push bc
            add a, low(RG_CUR)
            ld l, a
            ld h, high(RG_CUR)
            ld l, [hl]
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, bc
            ld a, d
            add a, a
            add a, a
            add a, a
            or $80
            ldh [rBCPS], a
            ld a, [hl+]                     ; its cycles
            ld b, [hl]                      ; the first's palettes
            inc hl
            ld e, [hl]
            inc hl
            ld d, [hl]
            and a
            jr z, .go
            ld hl, RG_PN
.f1:        srl a
            jr c, .c1
            inc l
            jr .f1
.c1:        ld c, [hl]
            and a
            jr z, .one
.f2:        inc l
            srl a
            jr nc, .f2
            ld h, [hl]                      ; + the first's palettes x the second's number
            inc h
            ld a, c
.m:         dec h
            jr z, .m1
            add a, b
            jr .m
.m1:        ld c, a
.one:       ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            jr .cp
.go:        ld h, d
            ld l, e
.cp:        ld c, low(rBCPD)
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
            ld a, [hl+]
            ldh [c], a
            pop bc
            pop de
.nx:        inc d
            bit 3, d
            jr z, .s
            pop af
            ldh [rSVBK], a
            scf
            ret
.late:      scf                             ; E, a bit for each palette after this one: back to its place
            rl e
            ld a, d
            and a
            jr z, .l1
.l0:        sla e
            dec a
            jr nz, .l0
.l1:        ld hl, RG_DUE
            ld a, [hl]
            or e
            ld [hl], a
            ld a, $80
            ld [bgc_pend], a
            pop af
            ldh [rSVBK], a
            scf
            ret
