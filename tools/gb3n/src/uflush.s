; ---- uflush.s (bank CODE10): the menus' screens sent to VRAM (ui.s u_flush, both copies). Owner,
; 2026-11-29: "I want INSTANT loads, NO artifacts" (videos: old and new words mixed for frames,
; pictures and outlines before or after their words, blank frames between Config's pages).
; The pool's tiles ($48-$FF) are kept twice: in VRAM bank 1 and in VRAM bank 0 (a cell's attribute
; picks the bank). uf_front is the bank the shown canvas uses; the other is free to rewrite unseen.
; UF_DB1 / UF_DB0 (WRAM 2): the tiles each bank still lacks (ui.s dbm_set marks both when a tile is
; drawn). A send:
;   - fast (the changed tiles, rows and pictures fit one V-Blank): all of it in that V-Blank, the
;     tiles into the shown bank;
;   - else a flip: the other bank gets every tile it lacks, over as many V-Blanks as that takes
;     (nothing shows: no cell uses that bank), then one V-Blank sends the whole canvas pointing at
;     it (map, attributes), the pictures and the sprites, and the banks swap roles;
;   - the screen black (a fade) or nothing shown yet: the tiles into bank 1, the whole canvas.
; WRAM 6 keeps the canvas as shown (U_SMAP / U_SATR, uf_shok) to find the rows that change. Bank 0's
; pool covers the field's tiles $48-$FF: ui.s u_closeb loads them again (uf_b0).
UF_RL      = qbuf + $A0         ; the final V-Blank's row runs: offset hi, lo, blocks - 1 (9 at most)
UF_DB1     = UF_DBM             ; WRAM 2: the tiles VRAM bank 1 lacks (23 bytes)
UF_DB0     = UF_DBM + $20       ; WRAM 2: the tiles VRAM bank 0 lacks
UF_TRL     = U_RM + $B8         ; WRAM 7: the fast way's tile runs: start, length (36 at most)
UF_TRMAX   = 36

; ---- before u_grbuild: the tiles (WRAM 2 after)
uf_prep:    xor a
            ld [m_dirty], a                 ; (the copy is ours: none from menu_vbl meanwhile)
            ld [uf_fast], a
            ld [uf_flip], a
            ld a, 2
            ldh [rSVBK], a
            ld a, [uf_dark]
            and a
            jr nz, .plain
            ld a, [uf_shok]
            and a
            jr z, .plain
            ld a, [uf_front]                ; (more tiles than one V-Blank takes: a flip at once)
            call uf_dbp
            call uf_pop
            cp 41
            jr nc, .flip
            ld a, [uf_front]                ; the pool cells on the shown bank; uf_rm: the rows that
            call uf_scan                    ;   change
            ld a, [uf_front]
            call uf_fl0                     ; U_FL bit 3: the tiles the shown bank lacks
            call uf_cost                    ; all in one V-Blank? (most cursor moves)
            jr nc, .flip2
            ld a, 1
            ld [uf_fast], a
            ld a, 2
            ldh [rSVBK], a
            ret
.flip2:     ld a, 1                         ; (rows found already: those, and every row with pool
            ld [uf_flip], a                 ;   cells, whose bank changes)
            ld a, [uf_front]
            xor 1
            jr nz, .g1
            ld a, 1
            ld [uf_b0], a
            xor a
.g1:        push af
            call uf_onb                     ; (the pool cells onto it; the rows to send: those found and
            pop af                          ;   every row with pool cells, whose bank changes)
            call uf_up
            ld a, 2
            ldh [rSVBK], a
            ret
.flip:      ld a, 1                         ; the other bank: its tiles now, unseen
            ld [uf_flip], a
            ld a, [uf_front]
            xor 1
            jr nz, .f1
            ld a, 1                         ; (bank 0: the field's tiles there gone till u_closeb)
            ld [uf_b0], a
            xor a
.f1:        push af
            call uf_scan                    ; (the canvas on the other bank: the rows to send are
            pop af                          ;   those that differ from what shows - every row with
                                            ;   pool cells, and the rest that changed)
            call uf_up
            ld a, 2
            ldh [rSVBK], a
            ret
.plain:     ld a, 1                         ; (bank 1 shown from now; bank 0 not known)
            ld [uf_front], a
            ld hl, UF_DB0
            ld b, 23
            ld a, $FF
.p0:        ld [hl+], a
            dec b
            jr nz, .p0
            ld a, 1
            call uf_scan
            ld a, $FF                       ; (all rows)
            ld [uf_rm], a
            ld [uf_rm + 1], a
            ld a, 3
            ld [uf_rm + 2], a
            ld a, 1
            call uf_up
            ld a, 2
            ldh [rSVBK], a
            ret

; ---- the canvas's rows (WRAM 2): its pool cells (tile >= U_T0, columns 0-19) put on VRAM bank A
; (attribute bit 3; A = $FF: left as they are), each row's check worked out (Fletcher-16 and a
; rotating xor over its 20 tiles and 20 attributes) -> UF_CKN; uf_rm = the rows whose check differs
; from UF_CK's (the canvas as last shown). No copy of the canvas is kept (the old WRAM 6 snapshot:
; two passes and a copy of every row, about two frames of a page change).
UF_CK      = $D700              ; WRAM 2: each row's check as shown (3 x 18)
UF_CKN     = $D740              ; WRAM 2: as the canvas is now
uf_scan:    ld [uf_ub], a                   ; (the bank; $FF: no change)
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [uf_rm], a
            ld [uf_rm + 1], a
            ld [uf_rm + 2], a
            ld [uf_req], a
.r:         ld a, [uf_req]                  ; HL = the row's tiles (its attributes: + $400)
            rrca
            rrca
            rrca
            ld h, a
            and $E0
            ld l, a
            ld a, h
            and 3
            add a, high(MC_MAP)
            ld h, a
            ld bc, 0                        ; C, D, E: sums of the bytes, of the sums, of those
            ld d, b                         ;   (the bank bit left out: the check holds for either)
            ld e, b
            ld a, [uf_ub]
            cp 1
            jp z, .m1
            and a
            jp z, .m0
            jp .mx
.m1:
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p0
            set 3, a
            ld [hl], a
.p0:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p1
            set 3, a
            ld [hl], a
.p1:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p2
            set 3, a
            ld [hl], a
.p2:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p3
            set 3, a
            ld [hl], a
.p3:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p4
            set 3, a
            ld [hl], a
.p4:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p5
            set 3, a
            ld [hl], a
.p5:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p6
            set 3, a
            ld [hl], a
.p6:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p7
            set 3, a
            ld [hl], a
.p7:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p8
            set 3, a
            ld [hl], a
.p8:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p9
            set 3, a
            ld [hl], a
.p9:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p10
            set 3, a
            ld [hl], a
.p10:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p11
            set 3, a
            ld [hl], a
.p11:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p12
            set 3, a
            ld [hl], a
.p12:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p13
            set 3, a
            ld [hl], a
.p13:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p14
            set 3, a
            ld [hl], a
.p14:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p15
            set 3, a
            ld [hl], a
.p15:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p16
            set 3, a
            ld [hl], a
.p16:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p17
            set 3, a
            ld [hl], a
.p17:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p18
            set 3, a
            ld [hl], a
.p18:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .p19
            set 3, a
            ld [hl], a
.p19:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            jp .rowd
.m0:
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q0
            res 3, a
            ld [hl], a
.q0:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q1
            res 3, a
            ld [hl], a
.q1:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q2
            res 3, a
            ld [hl], a
.q2:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q3
            res 3, a
            ld [hl], a
.q3:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q4
            res 3, a
            ld [hl], a
.q4:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q5
            res 3, a
            ld [hl], a
.q5:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q6
            res 3, a
            ld [hl], a
.q6:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q7
            res 3, a
            ld [hl], a
.q7:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q8
            res 3, a
            ld [hl], a
.q8:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q9
            res 3, a
            ld [hl], a
.q9:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q10
            res 3, a
            ld [hl], a
.q10:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q11
            res 3, a
            ld [hl], a
.q11:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q12
            res 3, a
            ld [hl], a
.q12:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q13
            res 3, a
            ld [hl], a
.q13:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q14
            res 3, a
            ld [hl], a
.q14:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q15
            res 3, a
            ld [hl], a
.q15:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q16
            res 3, a
            ld [hl], a
.q16:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q17
            res 3, a
            ld [hl], a
.q17:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q18
            res 3, a
            ld [hl], a
.q18:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, b
            cp U_T0
            ld a, [hl]
            jr c, .q19
            res 3, a
            ld [hl], a
.q19:
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            jp .rowd
.mx:
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            ld a, [hl]
            ld b, a
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            set 2, h
            ld a, [hl]
            and $F7
            add a, c
            ld c, a
            add a, d
            ld d, a
            add a, e
            ld e, a
            res 2, h
            inc l
            jp .rowd
.rowd:      ld a, [uf_req]                  ; -> UF_CKN + 3 row; differs from UF_CK: the row's bit
            ld b, a
            add a, a
            add a, b
            add a, low(UF_CKN)
            ld l, a
            ld h, high(UF_CKN)
            ld a, c
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld [hl], e
            ld a, l                         ; (UF_CK + 3 row: the same page)
            sub UF_CKN - UF_CK + 2
            ld l, a
            ld a, [hl+]
            cp c
            jr nz, .df
            ld a, [hl+]
            cp d
            jr nz, .df
            ld a, [hl]
            cp e
            jr z, .nx
.df:        ld a, [uf_req]
            call uf_rset
.nx:        ld a, [uf_req]
            inc a
            ld [uf_req], a
            cp 18
            jp nz, .r
            ret
; the canvas's pool cells onto VRAM bank A; uf_rm |= every row holding one (WRAM 2)
uf_onb:     ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld a, b
            and a
            jr z, .b
            ld a, 8
.b:         ld d, a
            ld c, 0                         ; C = the row
.r:         ld a, c
            rrca
            rrca
            rrca
            ld h, a
            and $E0
            ld l, a
            ld a, h
            and 3
            add a, high(MC_MAP)
            ld h, a
            ld b, 0                         ; (B: a pool cell seen)
            ld e, 20
.n:         ld a, [hl]
            cp U_T0
            jr c, .nn
            set 2, h
            ld a, [hl]
            and $F7
            or d
            ld [hl], a
            res 2, h
            ld b, 1
.nn:        inc l
            dec e
            jr nz, .n
            ld a, b
            and a
            jr z, .nr
            ld a, c
            call uf_rset
.nr:        inc c
            ld a, c
            cp 18
            jr nz, .r
            ret
; the checks of the canvas as it is now are those of what shows (WRAM 2)
uf_ckst:    ld a, 2
            ldh [rSVBK], a
            ld hl, UF_CKN
            ld de, UF_CK
            ld b, 3 * 18
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            ret
; the canvas as it is shows now (ui.s u_sout): its checks taken as shown
uf_ckmc:    ld a, $FF
            call uf_scan
            jr uf_ckst

; A = the bits set in the 23 bytes at HL (WRAM 2)
uf_pop:     ld a, 2
            ldh [rSVBK], a
            ld c, 0
            ld b, 23
.b:         ld a, [hl+]
.t:         and a
            jr z, .n
            ld e, a
            dec a
            and e                           ; (the lowest set bit off)
            inc c
            jr .t
.n:         dec b
            jr nz, .b
            ld a, c
            ret

; HL = the bitmap of bank A (UF_DB0 / UF_DB1)
uf_dbp:     and a
            ld hl, UF_DB0
            ret z
            ld hl, UF_DB1
            ret

; U_FL (WRAM 7) for the pool's 184 tiles: bit 3 where bank A's bitmap (WRAM 2) is set, else 0
uf_fl0:     ld d, a                         ; (the bitmaps: WRAM 2)
            ld a, 2
            ldh [rSVBK], a
            ld a, d
            call uf_dbp
            ld de, U_XB
            ld b, 23
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            ld a, 7
            ldh [rSVBK], a
            ld hl, U_FL
            ld de, U_XB
            ld c, 23
.byte:      ld a, [de]
            inc e
            ld b, 8
.bit:       rrca
            jr nc, .z
            ld [hl], 8
            jr .nx
.z:         ld [hl], 0
.nx:        inc hl
            dec b
            jr nz, .bit
            dec c
            jr nz, .byte
            ret

; the shown bank's missing tiles (U_FL bit 3) as runs -> UF_TRL (WRAM 7), uf_trn; carry if they, the
; rows (uf_rm) and the pictures fit the final V-Blank (blocks + 2 a DMA <= 70)
uf_cost:    ld a, 7
            ldh [rSVBK], a
            xor a
            ld [uf_trn], a
            ld e, 4                         ; E = the cost (the OAM, a margin)
            ld hl, UF_TRL
            ld b, 0
.t:         ld a, b
            cp U_NPOOL
            jr z, .td
            push hl
            ld l, b
            ld h, high(U_FL)
            bit 3, [hl]
            pop hl
            jr nz, .run
            inc b
            jr .t
.run:       ld a, [uf_trn]
            cp UF_TRMAX
            jr nc, .no
            inc a
            ld [uf_trn], a
            ld [hl], b
            inc hl
            ld c, 0
.rl:        inc c
            inc b
            ld a, b
            cp U_NPOOL
            jr z, .re
            push hl
            ld l, b
            ld h, high(U_FL)
            bit 3, [hl]
            pop hl
            jr nz, .rl
.re:        ld [hl], c
            inc hl
            ld a, e
            add a, c
            add a, 2
            jr c, .no
            ld e, a
            jr .t
.td:        ld c, 0                         ; the rows: 4 blocks each, 4 a run
.r:         ld a, c
            cp 18
            jr z, .rd
            call uf_rget
            jr z, .rn
            ld a, e
            add a, 4
            ld e, a
.rn:        inc c
            jr .r
.rd:        ld a, [uj_pend]                 ; the pictures: 6 + 2 each
            ld b, 4
.p:         rrca
            jr nc, .pn
            push af
            ld a, e
            add a, 8
            ld e, a
            pop af
.pn:        dec b
            jr nz, .p
            ld a, e
            cp 71
            ret
.no:        and a                           ; (no carry)
            ret

; every tile bank A lacks -> VRAM bank A, its bitmap cleared: by bitmap bytes (8 tiles each; a
; tile sent with others it did not need is only its current pixels again), as many blocks as each
; V-Blank takes (uf_vroom). For the bank not shown, or with the screen black: nothing shows meanwhile
uf_up:      ld [uf_ub], a
; the bitmap of bank uf_ub -> VRAM
uf_bytes:   ld a, [uf_ub]
            and a
            jr nz, .b1
            ld a, 1                         ; (bank 0: the field's tiles there gone till u_closeb)
            ld [uf_b0], a
            xor a
.b1:        ld a, 2
            ldh [rSVBK], a
            ld a, [uf_ub]
            call uf_dbp
            ld b, 0                         ; B = the byte
.t:         ld a, b
            cp 23
            jr z, .x
            ld a, [hl]
            and a
            jr nz, .run
            inc hl
            inc b
            jr .t
.run:       call uf_vroom
            ld d, a                         ; D = the room (blocks), C = the first byte, E = bytes
            ld c, b
            ld e, 0
.rl:        ld a, [hl]
            and a
            jr z, .re
            ld a, e
            inc a
            add a, a
            add a, a
            add a, a
            cp d
            jr z, .ok
            jr nc, .re
.ok:        ld [hl], 0
            inc hl
            inc b
            inc e
            ld a, b
            cp 23
            jr nz, .rl
.re:        ld a, e
            and a
            jr nz, .dma
            ei                              ; (less than 8 blocks of room: the next V-Blank)
            push hl
            push bc
            ld a, 2
            ldh [rSVBK], a
            call wait_vbl
            pop bc
            pop hl
            jr .t
.dma:       ld a, c                         ; U_BUF + 128 c (WRAM 7) -> VRAM bank uf_ub, tile U_T0 + 8 c
            rrca
            and $80
            ldh [rHDMA2], a
            ld a, c
            srl a
            add a, high(U_BUF)
            ldh [rHDMA1], a
            ld a, c
            rrca
            and $80
            add a, low(16 * U_T0)
            ldh [rHDMA4], a
            ld a, c
            srl a
            adc a, high($8000 + 16 * U_T0)
            ldh [rHDMA3], a
            ld a, 7
            ldh [rSVBK], a
            ld a, [uf_ub]
            ldh [rVBK], a
            ld a, e                         ; 8 E blocks
            add a, a
            add a, a
            add a, a
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ld a, 2
            ldh [rSVBK], a
            ei
            jr .t
.x:         ld a, 2
            ldh [rSVBK], a
            ret

; A = the blocks a DMA may still take in this V-Blank (ending by line 151: 14 a line, 2 kept), at
; least 8: else the next V-Blank first. Interrupts OFF on return (the caller's ei after its DMA);
; SVBK kept; B, C, D, E, H, L kept
uf_vroom:   di
            ldh a, [rLY]
            cp 144
            jr c, .w
            cp 151
            jr nc, .w
            push bc
            ld b, a
            ld a, 151
            sub b                           ; B = the lines left (1-7)
            ld b, a
            xor a
.m:         add a, 14                       ; (14 blocks a line at double speed)
            dec b
            jr nz, .m
            pop bc
            sub 2
            cp 8
            jr c, .w
            ret
.w:         ei
            push bc
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            call wait_vbl
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            jr uf_vroom

; A = the blocks a DMA needs: back inside a V-Blank with that much room, interrupts off (at most
; 96 a V-Blank: uf_vroom from line 144); all registers but A kept
uf_need:    push bc
            ld c, a
.l:         call uf_vroom
            cp c
            jr nc, .x
            ei
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            call wait_vbl
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            jr .l
.x:         pop bc
            ret

; row A's bit in uf_rm (18 bits) set / tested (NZ: set); A, HL kept / B, C kept
uf_rset:    push hl
            push bc
            call uf_rbit
            or [hl]
            ld [hl], a
            pop bc
            pop hl
            ret
uf_rget:    push hl
            push bc
            call uf_rbit
            and [hl]
            pop bc
            pop hl
            ret
uf_rbit:    ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and 3
            add a, low(uf_rm)
            ld l, a
            ld a, high(uf_rm)
            adc a, 0
            ld h, a
            ld a, 1
            inc c
.s:         dec c
            ret z
            add a, a
            jr .s

; until the V-Blank leaves room for a short DMA (lines 144-150): returns with interrupts OFF (an
; interrupt between the check and the DMA - the sound's timer, a gradient line - can take the rest
; of the V-Blank: the DMA then ran in the picture); the caller's ei after its DMA. SVBK kept.
uf_vb:      di
            ldh a, [rLY]
            cp 144
            jr c, .w
            cp 151
            ret c
.w:         ei
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            call wait_vbl
            pop af
            ldh [rSVBK], a
            jr uf_vb

; ---- after u_grbuild: the final V-Blank (WRAM 2 after). Everything worked out first: at double
; speed a line is 228 cycles, and the V-Blank's ten go fast
uf_final:   ld a, 2
            ldh [rSVBK], a
            call uf_runs                    ; uf_rm (uf_prep) -> UF_RL, uf_rn
            ld a, [uf_pal]                  ; (the pictures' colours with them)
            and a
            jr z, .np
            xor a
            ld [uf_pal], a
            ld a, 1
            ldh [pal_dirty], a
.np:        call uf_vbf                     ; the V-Blank's start (lines 144-146), interrupts off
            ld a, high(oam_buf)             ; the sprites first (held as shown until now: u_sout)
            ldh [hram_dma + 1], a
            call hram_dma
            ld a, [uf_fast]                 ; the fast way: the tiles first (UF_TRL), into the shown bank
            and a
            jr z, .nt
            ld a, [uf_trn]
            and a
            jr z, .nt
            ld b, a
            ld hl, UF_TRL
.tr:        ld a, 7
            ldh [rSVBK], a
            ld a, [hl+]                     ; C = the first tile, D = the run's length
            ld c, a
            ld a, [hl+]
            ld d, a
            call uf_need                    ; (inside the V-Blank, as the rows below)
            ld a, 7
            ldh [rSVBK], a
            ld a, c                         ; U_BUF + 16 c (WRAM 7)
            swap a
            ld e, a
            and $0F
            add a, high(U_BUF)
            ldh [rHDMA1], a
            ld a, e
            and $F0
            ldh [rHDMA2], a
            ld a, c
            add a, U_T0
            swap a
            ld e, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, e
            and $F0
            ldh [rHDMA4], a
            ld a, [uf_front]
            ldh [rVBK], a
            ld a, d
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            dec b
            jr nz, .tr
.nt:        ld a, 2
            ldh [rSVBK], a
            ld a, [uf_rn]
            and a
            jr z, .rd
            ld b, a
            ld hl, UF_RL
.r:         ld a, [hl+]                     ; map: MC_MAP + off -> $9C00 + off
            ld d, a
            ld e, [hl]
            inc hl
            ld c, [hl]
            inc hl
            ld a, c                         ; (the run's map and attributes inside the V-Blank: a
            inc a                           ;   send that runs long finishes in the next one, never
            add a, a                        ;   in drawing time)
            call uf_need
            ld a, d
            add a, high(MC_MAP)
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ldh [rHDMA4], a
            ld a, d
            add a, $9C
            ldh [rHDMA3], a
            ld a, c
            ldh [rHDMA5], a
            ld a, d                         ; attributes: MC_ATTR + off -> bank 1 $9C00 + off
            add a, high(MC_ATTR)
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ldh [rHDMA4], a
            ld a, d
            add a, $9C
            ldh [rHDMA3], a
            ld a, 1
            ldh [rVBK], a
            ld a, c
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            dec b
            jr nz, .r
.rd:        ld a, [uj_pend]                 ; the pictures chosen meanwhile
            and a
            call nz, uf_pics
            ei
            ld a, 2
            ldh [rSVBK], a
            ld a, [uf_fast]                 ; (the fast way: the shown bank has its tiles now)
            and a
            jr z, .nf
            ld a, [uf_front]
            call uf_dbp
            ld b, 23
            xor a
.cl:        ld [hl+], a
            dec b
            jr nz, .cl
.nf:        ld a, [uf_flip]                 ; (a flip: the banks swap roles)
            and a
            jr z, .ns
            ld a, [uf_front]
            xor 1
            ld [uf_front], a
.ns:        ld a, [u_dhi]
            ld [u_dlo], a
            call uf_ckst                    ; the rows' checks: the canvas as shown now
            ld a, 1
            ld [uf_shok], a
            xor a
            ld [m_dirty], a
            ret

; uf_rm's runs of rows -> UF_RL (offset 32 first: hi, lo; 2 blocks a row - 1), uf_rn
uf_runs:    xor a
            ld [uf_rn], a
            ld hl, UF_RL
            ld c, 0
.s:         ld a, c
            cp 18
            ret z
            call uf_rget
            jr nz, .run
            inc c
            jr .s
.run:       ld b, c
.l:         inc c
            ld a, c
            cp 18
            jr z, .e
            call uf_rget
            jr nz, .l
.e:         push hl
            ld l, b                         ; 32 first
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            pop hl
            ld a, d
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld a, c
            sub b
            add a, a
            dec a
            ld [hl+], a
            ld a, [uf_rn]
            inc a
            ld [uf_rn], a
            jr .s

; a V-Blank's start for the final step: lines 144-146 (its DMA ~78 blocks: ~5.5 lines)
uf_vbf:     call wait_vbl
            di                              ; (interrupts off until the step is done: uf_final's ei)
            ldh a, [rLY]
            cp 144
            jr c, .no
            cp 147
            ret c
.no:        ei
            jr uf_vbf

; the pictures chosen since the last send (u_mjob): ROM CHGFX_BANK uj_src + 2 m (96 bytes) -> VRAM
; bank 1 $8000 + 16 (U_PIC + 6 m)
uf_pics:    ld b, 0
.l:         ld a, [uj_pend]
            and a
            ret z
            srl a
            ld [uj_pend], a
            jr nc, .n
            ld a, 6                         ; (no room left in this V-Blank - or past it: lines
            call uf_need                    ;   0-143 passed "LY < 151" and the DMA lost bytes
            ld a, b                         ;   in drawing time, pictures garbled - the next one)
            add a, a
            add a, low(uj_src)
            ld l, a
            ld a, high(uj_src)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl]
            ldh [rHDMA1], a
            ld a, b                         ; 96 m
            add a, a
            add a, b
            add a, a
            add a, U_PIC
            swap a
            ld c, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, c
            and $F0
            ldh [rHDMA4], a
            ld a, 1
            ldh [rVBK], a
            ld c, 6 - 1
            ld a, CHGFX_BANK
            call dma_romb
            xor a
            ldh [rVBK], a
.n:         inc b
            jr .l

section wram, $C6E0                         ; (free: after mgm.s's, before eqm.s's $C6F8)
uf_shok:    ds 1                            ; 1: WRAM 6 holds what VRAM shows
uf_dark:    ds 1                            ; 1: the screen is black (a fade): a plain send
uj_pend:    ds 1                            ; the pictures chosen, not sent (bit m)
uf_pal:     ds 1                            ; their colours to upload with them
uj_src:     ds 8                            ; their tiles' ROM addresses (CHGFX_BANK)
uf_rm:      ds 3                            ; rows (18 bits)
uf_front:   ds 1                            ; the VRAM bank the shown canvas's pool cells use
uf_ub:      ds 1                            ; (uf_up: the bank)
uf_b0:      ds 1                            ; 1: bank 0's pool used (the field's tiles to load again)
uf_req:     ds 1                            ; (the screens' old copy requests: unused)
uf_rn:      ds 1
uf_fast:    ds 1
uf_trn:     ds 1
uf_flip:    ds 1
