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
UF_BUSY    = $D780              ; WRAM 2: VRAM bank 1 tiles the field's held sprites use (32: fd_open)
UF_TRL     = U_RM + $B8         ; WRAM 7: the fast way's tile runs: start, length (36 at most)
UF_TRMAX   = 36

; ---- before u_grbuild: the tiles (WRAM 2 after)
uf_prep:    call uf_prep0                   ; (the rows' runs now, not at the send: uf_final)
            call uf_runs
            ld a, 1
            ld [uf_rdy], a
            ret
uf_prep0:   xor a
            ld [m_dirty], a                 ; (the copy is ours: none from menu_vbl meanwhile)
            ld [uf_fast], a
            ld [uf_flip], a
            ld a, 2
            ldh [rSVBK], a
            ld a, [fd_flip]                 ; (after a background fade - running or done: the hidden
            ld b, a                         ;   bank now, unseen, then flipped to; ui.s u_flush0 waits
            xor a                           ;   for black before uf_final. The field ran since: as
            ld [fd_flip], a                 ;   below)
            or b
            jr z, .nb
            ld a, [uf_shok]
            and a
            jr nz, .flip
.nb:        ld a, [uf_dark]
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
            push af                         ;   pool cells, and the rest that changed: the checks
            call uf_onb                     ;   leave the bank bit out, so uf_onb adds the rows
            pop af                          ;   whose cells only change bank - left out, they kept
                                            ;   showing the old bank, garbage once it was refilled)
            call uf_up
            ld a, 2
            ldh [rSVBK], a
            ret
.plain:     ld a, 2                         ; (from the field in a background fade: its held sprites
            ldh [rSVBK], a                  ;   use bank 1 - only the tiles they leave free are sent
            ld a, 1                         ;   before black, by uf_vup)
            ld [uf_front], a                ; (bank 1 shown from now; bank 0 not known)
            ld hl, UF_DB0
            ld b, 23
            ld a, $FF
.p0:        ld [hl+], a
            dec b
            jr nz, .p0
            ld hl, u_opend                  ; (from the field - u_openb: bank 1 not known either: the
            bit 0, [hl]                     ;   field's sprite tiles went over the pool at the last
            jr z, .p2                       ;   close, and tiles drawn with the same pixels as before
            ld hl, UF_DB1                   ;   are not marked - a menu opened again soon showed the
            ld b, 23                        ;   field's tiles in its names)
.p1:        ld [hl+], a
            dec b
            jr nz, .p1
.p2:
            ld hl, hufl                     ; (bank 0 filled by the V-Blanks from now on, while the
            set 0, [hl]                     ;   menu shows: the next change's flip finds it ready)
            ld a, 1                         ; (the rows scanned now - WRAM only - not after black)
            call uf_scan
            ld a, $FF                       ; (all rows)
            ld [uf_rm], a
            ld [uf_rm + 1], a
            ld a, 3
            ld [uf_rm + 2], a
            call hb_up                      ; (bank 1's tiles in the fade's lines too: H-Blank DMA)
            call fi_pre9                    ; (the fade-in's first step in the fade's last frame; black)
            call hb_upb                     ; (black: the rest in the lines too)
            ld a, 2
            ldh [rSVBK], a
            ld a, 1                         ; (bank 1's tiles by the V-Blank meanwhile, from its start:
            ld [uf_pl], a                   ;   uf_vup - the copies here wait for what it leaves)
            call uf_up
            xor a
            ld [uf_pl], a
            ld hl, hufl                     ; (uf_vup ends its bitmap with bit 0 cleared: bank 0's fill
            set 0, [hl]                     ;   after this send needs it)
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
.rd:        ld a, [uj_pend]                 ; the pictures: 6 + 2 each (4: the guest's)
            ld b, 5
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
            ei                              ; (none: uf_vroom leaves room for a byte, so the V-Blank's
            jr .t                           ;   uf_vup sent this one meanwhile - on with the next; a
                                            ;   wait here lost a V-Blank at each such byte)
.dma:       call uf_s128                    ; U_BUF + 128 c (or the kept main menu's) -> VRAM bank
            ld a, c                         ;   uf_ub, tile U_T0 + 8 c
            rrca
            and $80
            add a, low(16 * U_T0)
            ldh [rHDMA4], a
            ld a, c
            srl a
            adc a, high($8000 + 16 * U_T0)
            ldh [rHDMA3], a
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

; (uf_prep's plain send, from the field while its fade runs) bank 1's tiles by H-Blank DMA in the frame's
; visible lines - 16 bytes a line, 144 blocks a frame, besides the V-Blank's copies (uf_vup) - those the
; field's held sprites leave free (UF_BUSY). Safe here only: nothing switches the WRAM bank during the
; lines (the field has no window gradient - its line handler does - and the sound keeps WRAM 0), and each
; run ends by line 140, before the V-Blank's own DMAs. Until the fade's last step (fd_n 1)
hb_up:      xor a
            jr hb_go
; (the same once black - the fade's last step shown, the fade-in's not yet: every byte, the sprites
; unseen too) until the bitmap is empty
hb_upb:     ld a, 1
hb_go:      ld [hb_m], a
            ld a, [wp_on]
            and a
            ret nz
.l:         ld a, [hb_m]
            and a
            jr nz, .w
            ld a, [fd_n]
            cp 2
            ret c
.w:         ldh a, [rLY]                    ; (a frame's start: lines 0-99)
            cp 100
            jr c, .go
            cp 144
            call c, wait_vbl
.wv:        ldh a, [rLY]                    ; (the V-Blank's end: line 0)
            cp 144
            jr nc, .wv
            jr .l
.go:        di
            ld a, 2
            ldh [rSVBK], a
            ld hl, UF_DBM                   ; the first byte to send: marked, its tiles not busy
            ld b, 0
.t:         ld a, [hl]
            and a
            jr z, .tn
            ld a, [hb_m]
            and a
            jr nz, .run
            push hl
            ld de, UF_BUSY + 9 - UF_DBM
            add hl, de
            ld a, [hl]
            pop hl
            and a
            jr z, .run
.tn:        inc hl
            inc b
            ld a, b
            cp 23
            jr nz, .t
            ei                              ; (none: the rest by the V-Blank's copies / the send)
            ret
.run:       ld c, b                         ; C = the first byte, E = bytes (up to the lines left / 8)
            ldh a, [rLY]
            ld d, a
            ld a, 136
            sub d
            srl a
            srl a
            srl a
            cp 17                           ; (16 at most: 17 bytes, 136 blocks, overflowed the
            jr c, .dm                       ;   length's 7 bits - 8 blocks went, 17 bytes were marked
            ld a, 16                        ;   sent: a menu opened again soon showed the field's
.dm:        ld d, a                         ;   tiles in its names) D = the most bytes (8 lines each)
            ld e, 0
.cn:        ld a, e
            cp d
            jr nc, .cd
            ld a, [hl]
            and a
            jr z, .cd
            ld a, [hb_m]
            and a
            jr nz, .cs
            push hl
            push de
            ld de, UF_BUSY + 9 - UF_DBM
            add hl, de
            ld a, [hl]
            pop de
            pop hl
            and a
            jr nz, .cd
.cs:        ld [hl], 0                      ; (marked sent)
            inc hl
            inc e
            ld a, c
            add a, e
            cp 23
            jr nz, .cn
.cd:        ld a, e
            and a
            jr z, .ex
            call uf_s128                    ; the source (its WRAM bank selected: kept there till done)
            ld a, c
            rrca
            and $80
            add a, low(16 * U_T0)
            ldh [rHDMA4], a
            ld a, c
            srl a
            adc a, high($8000 + 16 * U_T0)
            ldh [rHDMA3], a
            ld a, 1                         ; (VRAM bank 1 kept till the last block: each block goes
            ldh [rVBK], a                   ;   to the bank selected when it is copied)
            ld a, e                         ; 8 E blocks, a line each: H-Blank mode
            add a, a
            add a, a
            add a, a
            dec a
            or $80
            ldh [rHDMA5], a
            ei
.hw:        ldh a, [rHDMA5]                 ; (done: $FF)
            inc a
            jr nz, .hw
            ldh [rVBK], a
            ld a, 2
            ldh [rSVBK], a
            jr .l
.ex:        ei
            ld a, 2
            ldh [rSVBK], a
            ret

; (uf_final, black with the gradient paused: wp_on 0) the canvas's rows by H-Blank DMA in the frame's lines
; - unseen, every colour black - so the V-Blank of the send has room for the fade-in's first step too
; (fi_vup); WRAM 2 selected throughout (nothing switches it in the lines then); uf_rn 0 after
hb_rows:    ld a, [uf_dark]
            and a
            ret z
            ld a, [wp_on]
            and a
            ret nz
            ld a, [uf_rn]
            and a
            ret z
            ld b, a
            ld hl, UF_RL
.r:         ld a, [hl+]                     ; DE = the run's first row's offset, C = its rows
            ld d, a
            ld e, [hl]
            inc hl
            ld a, [hl+]
            inc a
            srl a
            ld c, a
            push hl
            push bc
            sla c                           ; (2 blocks a row)
            ld a, d                         ; the map: MC_MAP + off -> $9C00 + off, bank 0
            add a, high(MC_MAP)
            ld h, a
            ld l, e
            push de
            ld a, d
            add a, $9C
            ld d, a
            ld a, 2                         ; (the canvas: WRAM 2)
            ld [hb_sb], a
            xor a
            call hb_xf
            pop de
            ld a, d                         ; the attributes: MC_ATTR + off -> bank 1
            add a, high(MC_ATTR)
            ld h, a
            ld l, e
            ld a, d
            add a, $9C
            ld d, a
            ld a, 1
            call hb_xf
            pop bc
            pop hl
            dec b
            jr nz, .r
            xor a
            ld [uf_rn], a
            ret
; (uf_final, as hb_rows) the fast way's tiles (UF_TRL: first tile, count; WRAM 7) from U_BUF - or the kept
; main menu's copy, WRAM 4 - into the shown bank, 64 a run at most; uf_trn 0 after
hb_trl:     ld a, [uf_dark]
            and a
            ret z
            ld a, [wp_on]
            and a
            ret nz
            ld a, [uf_fast]
            and a
            ret z
            ld a, [uf_trn]
            and a
            ret z
            ld b, a
            ld hl, UF_TRL
.r:         ld a, 7
            ldh [rSVBK], a
            ld a, [hl+]
            ld [hb_t], a
            ld a, [hl+]
            ld [hb_r], a
            push hl
            push bc
.c:         ld a, [hb_r]                    ; this part: 64 at most
            cp 65
            jr c, .n
            ld a, 64
.n:         ld [hb_n], a
            ld a, [hb_t]                    ; HL = the source + 16 t
            swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld a, [uf_cm]
            and a
            ld a, 7
            ld de, U_BUF
            jr z, .s
            ld a, 4
            ld de, $D480                    ; (MC_BUF + 1152)
.s:         ld [hb_sb], a
            add hl, de
            ld a, [hb_t]                    ; DE = $8000 + 16 (U_T0 + t)
            add a, U_T0
            swap a
            ld e, a
            and $0F
            add a, $80
            ld d, a
            ld a, e
            and $F0
            ld e, a
            ld a, [hb_n]
            ld c, a
            ld a, [uf_front]
            call hb_xf
            ld a, [hb_n]
            ld c, a
            ld a, [hb_t]
            add a, c
            ld [hb_t], a
            ld a, [hb_r]
            sub c
            ld [hb_r], a
            jr nz, .c
            pop bc
            pop hl
            dec b
            jr nz, .r
            xor a
            ld [uf_trn], a
            ret
; (uf_final, as hb_rows) the pictures chosen meanwhile (uj_pend: ROM CHGFX_BANK uj_src + 2 m, 96 bytes ->
; VRAM bank 1 $8000 + 16 (U_PIC + 6 m)) by H-Blank DMA - main.s hb_romb
hb_pics:    ld a, [uf_dark]
            and a
            ret z
            ld a, [wp_on]
            and a
            ret nz
            ld b, 0
.l:         ld a, [uj_pend]
            and a
            ret z
            srl a
            ld [uj_pend], a
            jr nc, .n
            push bc
            ld a, b
            add a, a
            add a, low(uj_src)
            ld l, a
            ld a, high(uj_src)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld c, a
            ld h, [hl]
            ld l, c
            ld a, b                         ; DE = $8000 + 16 (U_PIC + 6 m)
            add a, a
            add a, b
            add a, a
            add a, U_PIC
            ld c, a
            swap a
            and $0F
            add a, $80
            ld d, a
            ld a, c
            swap a
            and $F0
            ld e, a
            ld a, 6
            ld [vc_left], a
            pop bc                          ; (picture 4, the guest: VRAM bank 0 - uf_pics)
            push bc
            ld a, b
            cp 4
            ld a, 1
            jr c, .vb
            xor a
.vb:        ld [vc_bank], a
            ld a, CHGFX_BANK
            call hb_romb
            pop bc
.n:         inc b
            jr .l
; C blocks (1-127) HL (WRAM 2) -> DE (VRAM bank A) by H-Blank DMA, a block a line, ending by line 140
hb_xf:      push af
.w:         di                              ; (the line read and the start together: an interrupt
            ldh a, [rLY]                    ;   between them started one in the V-Blank)
            ld b, a                         ; (a frame's start with room: line 139 - C at the latest)
            ld a, 139
            sub c
            cp b
            jr nc, .go
            ei
            ld a, b
            cp 144
            call c, wait_vbl
.v:         ldh a, [rLY]
            cp 144
            jr nc, .v
            jr .w
.go:        ld a, [hb_sb]                   ; (the source's WRAM bank)
            ldh [rSVBK], a
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            pop af
            ldh [rVBK], a
            ld a, c
            dec a
            or $80
            ldh [rHDMA5], a
            ei
.p:         ldh a, [rHDMA5]
            inc a
            jr nz, .p
            ldh [rVBK], a
            ret

; the pool tiles' DMA source (HDMA1-2) and its WRAM bank (selected): U_BUF (WRAM 7) + 128 C (uf_s128: C a
; bitmap byte, 8 tiles) or + 16 C (uf_s16: C a tile); with uf_cm set the kept main menu's copy instead (WRAM 4
; MC_BUF + 1152: mc_put leaves the tiles there and sends them from there; mc_step9 copies them back to U_BUF
; after). B, C, D, E, H, L kept
uf_s128:    push bc
            ld a, c
            rrca
            and $80
            ld b, a
            ld a, c
            srl a
            ld c, a
            jr uf_sx
uf_s16:     push bc
            ld a, c
            swap a
            ld b, a
            and $0F
            ld c, a
            ld a, b
            and $F0
            ld b, a
uf_sx:      ld a, [uf_cm]
            and a
            jr z, .p
            ld a, b
            add a, low($D480)               ; (MC_BUF + 1152, defined below)
            ld b, a
            ld a, c
            adc a, high($D480)
            ld c, a
            ld a, 4
            jr .s
.p:         ld a, c
            add a, high(U_BUF)
            ld c, a
            ld a, 7
.s:         ldh [rSVBK], a
            ld a, c
            ldh [rHDMA1], a
            ld a, b
            ldh [rHDMA2], a
            pop bc
            ret

; A = the blocks a DMA may take in this V-Blank, ending by line 152 (the send's last step: the V-Blank
; lasts to 153; 14 a line, 2 kept), at least 8 - else the next V-Blank first; interrupts off; all
; registers but A kept
uf_room:    di
            ldh a, [rLY]
            cp 144
            jr c, .w
            cp 152
            jr nc, .w
            push bc
            ld b, a
            ld a, 152
            sub b
            ld b, a
            xor a
.m:         add a, 14
            dec b
            jr nz, .m
            pop bc
            sub 2
            cp 8
            ret nc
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
            jr uf_room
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
uf_final:   call fi_mprep                   ; (black: the fade-in's first step goes with the send)
            ld a, 2
            ldh [rSVBK], a
            ld hl, uf_rdy                   ; uf_rm (uf_prep) -> UF_RL, uf_rn: made by uf_prep already
            ld a, [hl]
            ld [hl], 0
            and a
            call z, uf_runs
            call hb_rows                    ; (black: the rows in the frame's lines, unseen)
            call hb_pics                    ; (and the pictures)
            call hb_trl                     ; (and the fast way's tiles)
            ld a, [uf_pal]                  ; (the pictures' colours with them)
            and a
            jr z, .np
            xor a
            ld [uf_pal], a
            ld a, [fi_m]                    ; (the fade-in's first step goes with the send: below)
            and a
            jr nz, .np
            inc a
            ldh [pal_dirty], a
.np:        call uf_totc                    ; (all of it in one V-Blank: a send split over two
            ld a, 1                         ;   showed half of the change for a frame)
            ld [uf_go], a                   ; (the V-Blank handler leaves the sprites to us: its
            ld a, 2                         ;   own copy took the lines the rows need - main.s)
            push af                         ; (2 tries: a V-Blank whose start comes too late every
.vb:        call uf_vbf                     ;   time must not hold the send for ever - a hang)
            xor a                           ; the V-Blank's start (lines 144-146), interrupts off;
            ld [uf_whole], a                ;   room for the whole send, else the next one (more
            ld a, [uf_tot]                  ;   than any V-Blank takes, or no room twice: in parts)
            cp 105
            jr nc, .g0
            ld b, a
            call uf_room
            cp b
            jr c, .nr
            ld a, 1                         ; (it fits: every copy below whole, no checks between -
            ld [uf_whole], a                ;   their own counts, kept short of the time the copies'
            jr .g0                          ;   set-up takes, split the rows over two V-Blanks)
.nr:        pop af
            dec a
            push af
            jr z, .g0
            ei
            jr .vb
.g0:        pop af
            xor a
            ld [uf_go], a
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
.tc:        ld a, [uf_whole]
            and a
            ld a, d
            jr nz, .tk
            call uf_room                    ; (as many tiles as this V-Blank has room for, as the
            cp d                            ;   rows: a whole run asked for at once could wait for
            jr c, .tk                       ;   room no V-Blank had left - a hang)
            ld a, d
.tk:        push af
            call uf_s16                     ; U_BUF + 16 c (WRAM 7; or the kept main menu's)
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
            pop af
            push af
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            pop af
            ld e, a
            add a, c
            ld c, a
            ld a, d
            sub e
            ld d, a
            jr nz, .tc
            dec b
            jr nz, .tr
.nt:        ld a, 2
            ldh [rSVBK], a
            ld a, [uf_rn]
            and a
            jr z, .rd
            ld b, a
            ld hl, UF_RL
.r:         ld a, [hl+]                     ; DE = the run's first row's offset, C = its rows
            ld d, a
            ld e, [hl]
            inc hl
            ld a, [hl+]
            inc a
            srl a
            ld c, a
            push hl
.rr:        ld a, [uf_whole]
            and a
            ld a, c
            jr nz, .rk
            call uf_room                    ; (as many rows as this V-Blank has room for - all of
            srl a                           ;   them normally, one step; a send that runs long ends
            srl a                           ;   in the next V-Blank, never in drawing time)
            cp c
            jr c, .rk
            ld a, c
.rk:        ld h, a                         ; H = the rows now
            ld a, h
            add a, a
            dec a
            ld l, a                         ; L = their blocks - 1 (map, attributes each)
            ld a, d                         ; map: MC_MAP + off -> $9C00 + off
            add a, high(MC_MAP)
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ldh [rHDMA4], a
            ld a, d
            add a, $9C
            ldh [rHDMA3], a
            ld a, l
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
            ld a, l
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ld a, c                         ; C -= rows, DE += 32 rows (16 bits: as swap + add it
            sub h                           ;   was right below 8 rows only - a run split over two
            ld c, a                         ;   V-Blanks sent its rest to the wrong rows: the title's
            push af                         ;   file screen lost its last row)
            ld l, h
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld d, h
            ld e, l
            pop af
            jr nz, .rr
            pop hl
            dec b
            jr nz, .r
.rd:        ld a, [uj_pend]                 ; the pictures chosen meanwhile
            and a
            call nz, uf_pics
            ld a, [fi_m]                    ; (black: the fade-in's first step shown with the view -
            and a                           ;   fi_mprep - if this V-Blank has the lines for it)
            call nz, fi_vup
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

; uf_tot = the blocks the final V-Blank copies (the sprites' copy counted as 20; 255: too many)
uf_totc:    ld e, 20                        ; (each DMA's set-up counted as 3 blocks: at 14 a line
            ld a, [uf_rn]                   ;   alone a send judged to fit ran to line 153 and on
            and a                           ;   into line 0's drawing, where a CGB's DMA writes go
            jr z, .t                        ;   to the address the PPU reads - the Equip list's
            ld b, a                         ;   window corner turned to garbage; SameBoy measures
            ld hl, UF_RL + 2                ;   ~10.5 blocks a line with the set-ups)
.r:         ld a, [hl]                      ; the rows: map and attributes
            inc a
            add a, a
            add a, 6
            jr c, .big
            add a, e
            jr c, .big
            ld e, a
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .r
.t:         ld a, [uf_fast]                 ; the fast way's tiles
            and a
            jr z, .p
            ld a, [uf_trn]
            and a
            jr z, .p
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld hl, UF_TRL + 1
.tl:        ld a, [hl]
            add a, 3
            add a, e
            jr c, .big2
            ld e, a
            inc hl
            inc hl
            dec b
            jr nz, .tl
            ld a, 2
            ldh [rSVBK], a
.p:         ld a, [uj_pend]                 ; the pictures: 6 each
            ld b, 8
.pl:        srl a
            jr nc, .pn
            ld c, a
            ld a, e
            add a, 9
            jr c, .big
            ld e, a
            ld a, c
.pn:        dec b
            jr nz, .pl
            ld a, e
            ld [uf_tot], a
            ret
.big2:      ld a, 2
            ldh [rSVBK], a
.big:       ld a, 255
            ld [uf_tot], a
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
            ld a, [uf_whole]
            and a
            jr nz, .pw
            ld a, 6                         ; (no room left in this V-Blank - or past it: lines
            call uf_need                    ;   0-143 passed "LY < 151" and the DMA lost bytes
.pw:        ld a, b                         ;   in drawing time, pictures garbled - the next one)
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
            ld a, b                         ; (VRAM bank 1; picture 4, the main menu's guest: bank 0
            cp 4                            ;   tiles $18-$1D, the field's - ui.s u_closeb loads them
            ld a, 1                         ;   again; mm.s mn_guest)
            jr c, .vb
            xor a
.vb:        ldh [rVBK], a
            ld c, 6 - 1
            ld a, CHGFX_BANK
            call dma_romb
            xor a
            ldh [rVBK], a
.n:         inc b
            jr .l

; the main menu's guest (mm.s mn_guest): its picture (FF3 3F/E034: CHGFX_BANK $7C00 + $60 ((guest - 1) & 7))
; sent with the canvas as picture 4 (uf_pics: VRAM bank 0 tiles $18-$1D), its colours (ui.py U_GCOL; all
; members toads: U_GTOAD) -> OBJ palette 4 colours 1-3
ug_req:     ld a, [GUEST]
            dec a
            push af
            and 7                           ; $7C00 + 96 i
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $7C00
            add hl, de
            ld a, l
            ld [uj_src + 8], a
            ld a, h
            ld [uj_src + 9], a
            ld a, [uj_pend]
            or $10
            ld [uj_pend], a
            pop af
            and $0F
            ld e, a
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, U_GCOL
            add hl, de
            ld a, [GS + $102]
            ld b, a
            ld a, [GS + $142]
            and b
            ld b, a
            ld a, [GS + $182]
            and b
            ld b, a
            ld a, [GS + $1C2]
            and b
            bit 5, a
            jr z, .c
            ld hl, U_GTOAD
.c:         ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld de, u_palt + 64 + 4 * 8 + 2
            ld b, 3
.o:         push bc
            push de
            call nes_col                    ; ([HL++] -> A, D)
            ld b, d
            pop de
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            pop bc
            dec b
            jr nz, .o
            pop af
            ldh [rSVBK], a
            ret
; (ui.s u_closeb, black, the menu's sprites gone) with a guest the main menu's picture was in VRAM bank 0's
; tiles $18-$1D: the field's again (as load_map), the world map's water redrawn whole
ug_back:    ld a, [GUEST]
            and a
            ret z
            xor a
            ldh [wa_ok], a
            ldh [wa_hi], a
            ld a, [uf_dark]
            ld [vc_blk], a
            ld a, [M_ENT + 2]
            ld [vc_src], a
            ld a, [M_ENT + 3]
            add a, high(16 * $18)
            ld h, a
            ld l, low(16 * $18)
            ld de, $8000 + 16 * $18
            ld b, 6
            xor a
            call vcopyx
            xor a
            ld [vc_blk], a
            ret

; ---- V-Blank (the handler's end, main.s uf_vbl: this bank mapped): a menu's hidden VRAM bank gets the
; pool tiles it lacks in what is left of this V-Blank (the flip then has little to send), then a
; background fade's step (fd_tick). Bitmap bytes of 8 tiles; not while a send runs (hufl bit 1), nothing
; marked (bit 0), nothing shown yet (U_BUF $D000 in WRAM 7, pool tiles from U_T0 $48: ui.s)
uf_vblb:    ei                              ; (the line interrupts on: copies that run on into the
                                            ;   frame's first lines held the gradient's first line
                                            ;   back - a line of the window's top shown a line late)
            ld a, 154                       ; (ending inside line 153: the handler's last VRAM work;
                                            ;   the fades' palettes went in before it)
            ld [uf_vend], a
            call uf_vup
            call fp_vbl
            jp fd_tick
uf_vble:    ldh a, [pal_dirty]              ; (early, a background fade or a plain send running: its
            and a                           ;   copies end before line 149 with the palettes due -
            ld a, 149                       ;   their 2.4 lines after must end inside the V-Blank:
            jr nz, .e                       ;   started at 151 the sprite colours went in after it and
            ld a, [q_n]                     ;   were lost, the hand stayed lit on the black screen -
            and a                           ;   151 with the VRAM queue to copy, else inside line 153
            ld a, 151                       ;   (menu_vbl / win_vbl check the line themselves: they
            jr nz, .e                       ;   wait a V-Blank)
            ld a, 154
.e:         ld [uf_vend], a
uf_vup:     xor a
            ld [uf_bz], a
            ldh a, [hufl]
            bit 0, a                        ; (tiles marked)
            ret z
            ld a, [uf_pl]                   ; (uf_prep's plain send: bank 1's tiles)
            and a
            jr nz, .pl
            ld a, [menu_on]                 ; (ui.s u_openb, from the field: bank 1's tiles - during
            and a                           ;   the field's fade those its held sprites leave free,
            jr nz, .nop                     ;   UF_BUSY - while the view is still drawn. Tiles are
            ld a, [u_opend]                 ;   marked once their pixels are in - uts.s ut_dirty,
            and a                           ;   ul.s ul_sums - so none goes early)
            jr z, .nop
            ld a, [fd_n]
            and a
            jr z, .pl
            ld a, 1
            ld [uf_bz], a
            jr .pl
.nop:       ldh a, [hufl]
            ldh a, [hufl]
            bit 1, a                        ; (a send being made: only while a background fade
            jr z, .sn                       ;   runs - its tiles into the hidden bank meanwhile)
            ld a, [fd_n]
            and a
            ret z
.sn:
            ld a, [menu_on]
            and a
            ret z
            ld a, [uf_dark]                 ; (black: into bank 1, where the plain send puts the
            and a                           ;   view - its V-Blanks used while the view is drawn,
            jr nz, .dk                      ;   not waited for after)
            ld a, [uf_shok]
            and a
            ret z
.dk:        ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, UF_DBM + $20             ; (bank 0's bitmap; bank 1's at UF_DBM)
            ld a, [uf_dark]                 ; (the hidden bank; black with nothing shown yet - from
            and a                           ;   the field: bank 1, as with bank 0 in front, where the
            ld a, [uf_front]                ;   plain send puts the view)
            jr z, .fr
            ld a, [uf_shok]
            and a
            ld a, [uf_front]
            jr nz, .fr
            xor a
.fr:        and a
            jr nz, .h0
.b1:        ld hl, UF_DBM
.h0:        xor 1
            ld [uf_ub], a
            jr nz, .h1
            ld a, 1
            ld [uf_b0], a
.h1:        ld b, 0                         ; B = the byte
.t:         ld a, b
            cp 23
            jr z, .done
            ld a, [hl]
            and a
            jr z, .tn
            call .bz
            jr z, .run
.tn:        inc hl
            inc b
            jr .t
.run:       ld c, b                         ; C = the run's first byte, E = its bytes (12 at most)
            ld a, [uf_bz]                   ; (D: the busy tiles checked - a call per byte otherwise
            ld d, a                         ;   cost lines of the V-Blank's start)
            ld e, 0
            push hl
.cn:        ld a, [hl]
            and a
            jr z, .cd
            ld a, d
            and a
            jr z, .cy
            call .bz
            jr nz, .cd
.cy:        inc hl
            inc e
            ld a, e
            cp 12
            jr z, .cd
            ld a, c
            add a, e
            cp 23
            jr nz, .cn
.cd:        pop hl
            call uf_s128                    ; U_BUF + 128 c (or the kept main menu's) -> the hidden
            ld a, c                         ;   bank, tile U_T0 + 8 c
            rrca
            and $80
            add a, low(16 * $48)
            ldh [rHDMA4], a
            ld a, c
            srl a
            adc a, high($8000 + 16 * $48)
            ldh [rHDMA3], a
            ld a, 2                         ; (the bitmap again)
            ldh [rSVBK], a
            ldh a, [rLY]                    ; the bytes that fit before line uf_vend, the line read only
            cp 144                          ;   now: 2 lines kept for the rest of a line, the steps
            jr c, .x                        ;   below and the DMA's start (read before the run was
            ld d, a                         ;   picked, a run started 3 lines late and ran past the
            ld a, [uf_vend]                 ;   V-Blank)
            sub 2
            sub d
            jr c, .x
            jr z, .x
            cp 8
            jr c, .l8
            ld a, 7
.l8:        ld d, a                         ; 14 blocks a line: lines x 7 / 4 bytes of 8
            add a, a
            add a, a
            add a, a
            sub d
            srl a
            srl a
            jr z, .x
            cp e
            jr nc, .ce
            ld e, a
.ce:        ld d, e                         ; those bytes marked sent (B, HL past them)
.z:         xor a
            ld [hl+], a
            inc b
            dec d
            jr nz, .z
            ld a, [uf_cm]                   ; the source's bank again
            and a
            ld a, 7
            jr z, .sb
            ld a, 4
.sb:        ldh [rSVBK], a
            ld a, [uf_ub]
            ldh [rVBK], a
            ld a, e
            add a, a
            add a, a
            add a, a
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ld a, 2
            ldh [rSVBK], a
            jr .t
.done:      ld a, [uf_bz]                   ; (all there: nothing pending - but the busy bytes skipped)
            and a
            jr nz, .x
            ld hl, hufl
            res 0, [hl]
.x:         pop af
            ldh [rSVBK], a
            ret
; NZ: byte HL (a bitmap of UF_DBM) not to be sent now - its tiles busy (uf_bz; UF_BUSY + 9: pool tile $48)
.bz:        ld a, [uf_bz]
            and a
            ret z
            push hl
            ld a, l
            add a, low(UF_BUSY + 9 - UF_DBM)
            ld l, a
            ld a, h
            adc a, high(UF_BUSY + 9 - UF_DBM)
            ld h, a
            ld a, [hl]
            pop hl
            and a
            ret
.pl:        ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            xor a
            jr .b1

; (V-Blank, main.s via cx10) the UI's 48 tiles (ui.s u_tiles: MENU_BANK $7000 -> VRAM bank 1 U_ICON)
; once the field's fade is black (its sprites gone), ahead of the hidden bank's tiles: u_opdo found them
; there instead of waiting itself for a V-Blank begun before line 148 - the handler's copies ran past
; it, two frames lost at every menu open. 48 blocks: 3.5 lines, begun by line 148
; fd_open (ui.s u_openb): the UI's tiles left to ut_vbl9 - into vcopy's sprite tile mirror now (WRAM 6), as
; u_tiles' copy puts them - then the field's fade (fd_prep)
fd_open:    call fd_prep                    ; (the fade first: the icons' copy before it held its
            ldh a, [rSVBK]                  ;   start a third of a frame)
            push af
            ld a, 6
            ldh [rSVBK], a
            ld a, MENU_BANK
            ld hl, $7000
            ld de, S16_MIR + 16 * $18       ; (ui.s U_ICON)
            ld bc, 48 * 16
            call rd_copy
            pop af
            ldh [rSVBK], a
            ldh a, [rSVBK]                  ; the field's sprites as held (qbuf): their VRAM bank 1 tiles
            push af                         ;   busy (UF_BUSY) - the rest of bank 1 takes the menu's
            ld a, 2                         ;   tiles during the fade already, not only at black (the
            ldh [rSVBK], a                  ;   field draws no BG from bank 1; with its window on, all
            ld hl, UF_BUSY                  ;   busy)
            ldh a, [rLCDC]
            bit 5, a
            ld a, $FF
            jr nz, .z
            xor a
.z:         ld b, 32
.zl:        ld [hl+], a
            dec b
            jr nz, .zl
            and a
            jr nz, .bd
            ld hl, qbuf
            ld b, 40
.sp:        ld a, [hl+]                     ; y, x: shown at all?
            ld c, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]                     ; the tile
            ld e, a
            ld a, [hl+]                     ; the attributes: bank 1?
            bit 3, a
            jr z, .sn
            ld a, c
            and a
            jr z, .sn
            cp 160
            jr nc, .sn
            ld a, d
            and a
            jr z, .sn
            cp 168
            jr nc, .sn
            push hl
            ldh a, [rLCDC]                  ; (8 x 16: the pair)
            bit 2, a
            ld a, e
            jr z, .s8
            res 0, e
            call .mk
            set 0, e
.s8:        call .mk
            pop hl
.sn:        dec b
            jr nz, .sp
.bd:        pop af
            ldh [rSVBK], a
            ld a, $3F                       ; (the UI's six 8-tile bytes: ut_vbl9)
            ld [ut_due], a
            ret
; tile E busy
.mk:        ld a, e
            rrca
            rrca
            rrca
            and $1F
            add a, low(UF_BUSY)
            ld l, a
            ld h, high(UF_BUSY)
            ld a, e
            and 7
            ld c, a
            ld a, 1
            inc c
.mb:        dec c
            jr z, .mo
            add a, a
            jr .mb
.mo:        or [hl]
            ld [hl], a
            ret
; fd_close (ui.s u_closeb): the menu's fade-out in the background (fd_prep), the field's pool tiles (VRAM
; bank 0 $48-$FF) copied in meanwhile (uf_b0 = 2), not at black after a fade (three V-Blanks more of black
; at every close); the menu flipped to bank 1 first if it showed from bank 0; the hidden bank's fill stopped
fd_close:   ld a, [menu_on]
            and a
            ret z
            ld a, [uf_shok]
            and a
            ret z
            ld a, [uf_dark]
            and a
            ret nz
            call fd_wait
            ldh a, [rSVBK]
            push af
            ld a, [uf_front]                ; (bank 0 in front - the shops: flipped to bank 1 first, the
            and a                           ;   same view - bank 1 holds its tiles from the idle
            jr nz, .f1                      ;   V-Blanks - the canvas sent pointing at it, as after a
            ld hl, hufl                     ;   background fade: fd_flip)
            set 1, [hl]
            ld a, 1
            ld [fd_flip], a
            call uf_prep
            call uf_final
            ld hl, hufl
            res 1, [hl]
.f1:        ld hl, hufl
            res 0, [hl]
            call fd_prep
            ld a, 1                         ; (the field fades in next: no menu step - fd_tick)
            ld [fd_nofi], a
            ld a, [uf_b0]
            and a
            jr z, .w
            ld a, 2
            ld [uf_b0], a
            xor a
            ldh [wa_ok], a
            ldh [wa_hi], a
            ld a, 1
            ldh [rSVBK], a
            ld a, [M_ENT + 2]               ; (the job: fp_vbl's, in the V-Blanks after the fade's
            ld [fp_bank], a                 ;   palettes - the handler leaves no V-Blank start to
            ld a, [M_ENT + 3]               ;   a copy waiting here)
            add a, high(16 * U_T0)
            ld [fp_src + 1], a
            ld a, low(16 * U_T0)
            ld [fp_src], a
            ld [fp_dst], a
            ld a, high($8000 + 16 * U_T0)
            ld [fp_dst + 1], a
            ld a, U_NPOOL
            ld [fp_n], a
.w:         ld a, 1                         ; (while the fade runs: the field's sprite tiles into the
            ldh [rSVBK], a                  ;   8 x 16 mirror - WRAM only, nothing reads it in a menu;
            ld a, 2                         ;   fld_gfx copies them to VRAM once black)
            call fld_mir
            xor a
            ld [vc_mode], a
            inc a
            ld [fld_md], a
            call fd_wait
            ld a, [fp_n]                    ; (what the V-Blanks had no room for: now, black)
            and a
            jr z, .x
            ld b, a
            xor a
            ld [fp_n], a
            ld a, [fp_bank]
            ld [vc_src], a
            ld a, [fp_src]
            ld l, a
            ld a, [fp_src + 1]
            ld h, a
            ld a, [fp_dst]
            ld e, a
            ld a, [fp_dst + 1]
            ld d, a
            ld a, 1                         ; (black: by H-Blank DMA too - main.s vc_hb)
            ld [vc_blk], a
            xor a
            call vcopyx
            xor a
            ld [vc_blk], a
.x:         pop af
            ldh [rSVBK], a
            ret
; (ui.s u_closeb, the menu black) the menu's sprites hidden and the field's put in their place, as the main
; loop draws them - the party, the guest, the people (not moved), the vehicles, a world map's objects - so
; they fade in with the map (they appeared after the fade-in, once the main loop ran)
fld_spr:    xor a                           ; (the kept main menu's copy back no longer needed: U_BUF
            ld [uf_cm], a                   ;   the pool tiles' source again)
            ld [mc_rp], a
            call oam_hide
            ldh a, [rSVBK]
            push af
            ld a, 1
            ldh [rSVBK], a
            call calc_pp
            call make_oam
            call g_draw
            call npc_drawall
            call veh_late
            ldh a, [is_world]
            and a
            jr z, .x
            ld a, CODE6
            ld hl, w_objs
            call far_call
.x:         pop af
            ldh [rSVBK], a
            ret
; (ui.s u_grsw0) the new records into GR_REC: inside the V-Blank, the first line's interrupt aimed again,
; while the gradient runs; at once while it is paused (black: wp_on not 2 - ui.s u_fadein0 starts it again
; and gr_vbl aims its line; the wait held every send from black a V-Blank)
gr_swap9:   ld a, [wp_on]
            cp 2
            jr nz, .go
.w:         call wait_vbl
            ldh a, [rLY]
            cp 144
            jr c, .w
            cp 150
            jr nc, .w
.go:        ld a, 2
            ldh [rSVBK], a
            di
            ld hl, $DC00                    ; (ui.s GR_TMP, up to the end mark: a few lines)
            ld de, GR_REC
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            ld b, a
            ld a, [hl+]
            ld [de], a
            inc de
            and b
            inc a
            jr nz, .cp
            ld a, [wp_on]
            cp 2
            jr nz, .x
            ld a, [GR_REC]
            dec a
            ldh [rLYC], a
.x:         ei
            ret
; (ui.s u_closeb, black) the field's sprite tiles (its people, the party's leader, the vehicles) into VRAM
; bank 1: every copy first, chained in the V-Blanks (vc_win), then vcopy's mirror of them all (made after
; each copy, it ran past the V-Blank: a V-Blank for each of the field's people at every close)
fld_gfx:    ld a, [uf_dark]                 ; (black: the copies by H-Blank DMA too - main.s vc_hb)
            ld [vc_blk], a
            ld a, 1
            call fld_gp
            ld hl, fld_md                   ; (the mirror made during the fade already: fd_close)
            ld a, [hl]
            ld [hl], 0
            and a
            ld a, 2
            call z, fld_gp
            xor a
            ld [vc_mode], a
            ld [vc_blk], a
            ret
fld_gp:     ld [vc_mode], a
            call npc_gfx
            call char_gfx
            call g_tiles
            jp veh_gfx
; (fd_close, during the fade) the mirror-only pass: as fld_gp 2, the vehicles' tiles from $80 left out - they
; have no mirror, and vcopy sent them to VRAM by the V-Blanks: into the menu's bank 1 while it showed, and
; two black frames late; fld_gfx's copy pass at black sends them by H-Blank DMA
fld_mir:    ld a, 2
            ld [vc_mode], a
            call npc_gfx
            call char_gfx
            call g_tiles
            ldh a, [is_world]               ; (veh.s veh_gfx's lists)
            and a
            ret z
            ld hl, veh_gfx.base
            call .list
            ld a, [GS + $20]
            bit 6, a
            ld hl, veh_gfx.alt6
            call nz, .list
            ld a, [GS + $20]
            bit 0, a
            ld hl, veh_gfx.alt0
            call nz, .list
            ld a, [cur_world]
            srl a
            ld hl, veh_gfx.surf
            jr nz, .list
            ld a, [GS + $20]
            and $0C
            ld hl, veh_gfx.bah
            jr z, .list
            ld hl, veh_gfx.hein
.list:      ld a, [hl+]                     ; 0B tile (16 bits), VRAM tile, count; 0 count ends
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            and a
            ret z
            bit 7, e                        ; (tiles from $80: none mirrored)
            jr nz, .list
            push hl
            push af
            ld l, c                         ; source $4000 + 16 tile
            ld h, b
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $40
            ld h, a
            ld a, e                         ; destination $8000 + 16 tile
            swap a
            ld d, a
            and $F0
            ld e, a
            ld a, d
            and $0F
            or $80
            ld d, a
            pop af
            ld b, a
            ld a, W0B_BANK
            ld [vc_src], a
            ld a, 1
            call vcopyx
            pop hl
            jr .list
; (V-Blank, uf_vblb: after the fade's palettes) fd_close's job: as many blocks as fit by line 151 (14 a
; line), ROM bank fp_bank fp_src -> VRAM bank 0 fp_dst
fp_vbl:     ld a, [fp_n]
            and a
            ret z
            ldh a, [rLY]
            cp 144
            ret c
            ld c, a
            ld a, 150
            sub c
            ret c
            ret z
            ld b, a                         ; B = lines left before 151
            xor a
.m:         add a, 14
            dec b
            jr nz, .m
            sub 2
            ld b, a                         ; B = the room (blocks)
            ld a, [fp_n]
            cp b
            jr c, .k
            ld a, b
.k:         ld c, a                         ; C = the blocks now
            ld a, [fp_src + 1]
            ldh [rHDMA1], a
            ld a, [fp_src]
            ldh [rHDMA2], a
            ld a, [fp_dst + 1]
            ldh [rHDMA3], a
            ld a, [fp_dst]
            ldh [rHDMA4], a
            xor a
            ldh [rVBK], a
            push bc
            dec c
            ld a, [fp_bank]
            call dma_romr
            pop bc
            ld a, [fp_n]
            sub c
            ld [fp_n], a
            ld a, c                         ; DE = 16 C
            swap a
            ld d, a
            and $F0
            ld e, a
            ld a, d
            and $0F
            ld d, a
            ld hl, fp_src
            call .ad
            ld hl, fp_dst
.ad:        ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ret
; (V-Blank, main.s via cx10, after the sprites) the UI's tiles (ut_vbl9), then while a background fade
; runs the hidden bank's tiles first - its palette and ramp copies left them no room at the end (uf_vble)
uf_vbe:     call rf_vbl                     ; (the reflection's tiles: reflv.s)
            ld a, [ut_due]
            and a
            call nz, ut_vbl9
            ld a, [uf_pl]
            and a
            jr nz, .go
            ld a, [fd_n]
            and a
            ret z
.go:        ldh a, [hufl]
            bit 0, a
            ret z
            jp uf_vble
ut_vbl9:    ld a, [fd_n]                    ; (black: all; during the field's fade the bytes whose tiles
            and a                           ;   none of its held sprites use - UF_BUSY, fd_open)
            ld c, 0                         ; C = 1: the busy tiles checked
            jr z, .bk
            inc c
            jr .go
.bk:        ld a, [uf_dark]                 ; (uf_dark alone is left 1 on the field by map loads: with
            and a                           ;   fd_n 0 only after the fade)
            ret z
.go:        ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld b, 0                         ; B = the byte (tiles $18 + 8 B)
.l:         ld a, [ut_due]
            ld e, a
            ld a, b
            inc a
            ld d, a
            ld a, e
.r:         dec d
            jr z, .rb
            rrca
            jr .r
.rb:        bit 0, a
            jr z, .n
            ld a, c
            and a
            jr z, .ok
            ld a, b
            add a, low(UF_BUSY + 3)
            ld l, a
            ld a, high(UF_BUSY + 3)
            adc a, 0
            ld h, a
            ld a, [hl]
            and a
            jr nz, .n
.ok:        ldh a, [rLY]                    ; (8 blocks: begun by line 150)
            cp 144
            jr c, .x
            cp 151
            jr nc, .x
            ld a, b                         ; MENU_BANK $7000 + 128 B -> VRAM bank 1 tile $18 + 8 B
            rrca
            ld e, a
            and $80
            ldh [rHDMA2], a
            ld a, e
            and $7F
            add a, $70
            ldh [rHDMA1], a
            ld a, b                         ; ($8180 + 128 B: B even $81 + B / 2, $80; odd $82 +
            inc a                           ;   B / 2, $00 - ui.s U_ICON $18)
            srl a
            add a, $81
            ldh [rHDMA3], a
            ld a, b
            rrca
            and $80
            xor $80
            ldh [rHDMA4], a
            ld a, 1
            ldh [rVBK], a
            push bc
            ld c, 7
            ld a, MENU_BANK
            call dma_romr
            pop bc
            xor a
            ldh [rVBK], a
            ld a, b                         ; its bit cleared
            inc a
            ld d, a
            ld a, $FE
.cb:        dec d
            jr z, .cc
            rlca
            jr .cb
.cc:        ld e, a
            ld a, [ut_due]
            and e
            ld [ut_due], a
.n:         inc b
            ld a, b
            cp 6
            jr nz, .l
.x:         pop af
            ldh [rSVBK], a
            ret

; ---- the background fade (owner: "No loads should be present ANYWHERE for ANY menu"): a menu change's
; fade-out run by the V-Blank (fd_tick) while the next view is drawn - into the hidden VRAM bank, the
; sprites held as shown (qbuf) - instead of a fade-out first and the drawing on a black screen after.
; fd_prep (ui.s u_fadeoutb, far_call): the four steps worked out at once into WRAM 6 (free outside
; battles: btlbase.s's 8 x 16 staging), as ui.s u_fadeout / u_pstep would make them: the palettes
; shown now (pal_sh, also into u_palt as u_fadeout) and the gradient's ramps (GR_BASE) x k / 4,
; k = 3, 2, 1, 0. uf_prep waits for the end (black), then flips to the hidden bank.
FD_BUF     = $D000              ; WRAM 6: step s at + 256 s: the palettes (128), the ramps (128)
FD_RB      = $D400              ;   GR_BASE's ramps (copied out of WRAM 2)
FD_C       = $D480              ;   (fd_scl: the colour)
FD_K       = $D482              ;   (fd_scl: the step's table, 32 (k - 1))
FD_RN      = $D483              ;   the ramps' colours (u_grramp's count)
FD_PB      = $D500              ;   the palettes as shown at the start (128: the steps' source)
fd_prep:    xor a                           ; (fd_close sets it after: the field fades in next)
            ld [fd_nofi], a
.q:         ld a, [q_n]                     ; (from the field: its VRAM queue empty first - qbuf
            and a                           ;   takes the sprites below)
            jr z, .q0
            call wait_vbl
            jr fd_prep
.q0:        ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, pal_sh                   ; (from what shows now, as u_fadeout)
            ld de, u_palt
            ld bc, 128
            call memcpy
            ld a, [wp_on]                   ; (no window gradient showing - the field: no ramps)
            cp 2
            ld a, 0
            jr nz, .l0
            ld a, [u_gnr]                   ; the ramps in use (as u_grramp)
            and a
            jr nz, .l1
            ld a, 16
.l1:        cp 65
            jr c, .l0
            ld a, 64
.l0:        ld e, a
            add a, a
            ld b, a                         ; (2 bytes each: WRAM 2 -> WRAM 6)
            ld a, 6
            jr z, .rz
            ld hl, GR_BASE
            ld c, low(FD_RB)
.rb:        ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]
            ld d, a
            ld a, 6
            ldh [rSVBK], a
            ld a, d
            push hl
            ld h, high(FD_RB)
            ld l, c
            ld [hl], a
            pop hl
            inc c
            dec b
            jr nz, .rb
            ld a, 6
.rz:        ldh [rSVBK], a
            ld a, e
            ld [FD_RN], a                   ; (WRAM 6 from here)
            ld hl, pal_sh                   ; the palettes as shown: the steps' source (pal_sh
            ld de, FD_PB                    ;   itself takes the steps; u_palt the next view's)
            ld bc, 128
            call memcpy
            xor a                           ; step 0 now (k = 3); 1 and 2 by fd_tick, each after
            call fd_step                    ;   the step before is shown (a frame and more of work
                                            ;   here before the fade began - felt as a lag)
            ld hl, FD_BUF + 3 * 256         ; step 3: black
            xor a
            ld b, a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld hl, oam_buf                  ; the sprites held as shown (as u_sout): the V-Blank's
            ld de, qbuf                     ;   DMA from a copy until black
            ld bc, 160
            call memcpy
            ld a, high(qbuf)
            ldh [hram_dma + 1], a
            ld a, 1
            ld [fd_t], a
            ld [fd_flip], a
            ld a, 5
            ld [fd_n], a
            pop af
            ldh [rSVBK], a
            ret
; step A (0-2: k = 3 - A) -> FD_BUF + 256 A: the palettes (FD_PB) and the ramps (FD_RB) x k / 4
; (WRAM 6 selected)
fd_step:    ld b, a                         ; FD_K = 32 (k - 1) = 32 (2 - A)
            ld a, 2
            sub b
            swap a
            add a, a
            ld [FD_K], a
            ld a, b
            add a, high(FD_BUF)
            ld d, a
            ld e, 0
            push de
            ld hl, FD_PB
            ld b, 64
            call fd_scl
            pop de
            ld e, 128
            ld hl, FD_RB
            ld a, [FD_RN]
            ld b, a
            jp fd_scl
; B colours HL -> DE (RGB555) x k / 4 by FD_K (as ui.s u_scale: each component d >> 2, d >> 1,
; d - d >> 2 - here on the whole colour at once: the shifted bits of one component masked off the next;
; WRAM 6 selected; B = 0: none)
fd_scl:     ld a, b
            and a
            ret z
            add a, a
            add a, l
            ld [FD_C], a                    ; (L at the end)
            ld a, [FD_K]
            cp 32
            jr z, .k2
            jr nc, .k3
.k1:        ld a, [hl+]                     ; d >> 2
            ld c, a
            ld a, [hl+]
            ld b, a
            srl b
            rr c
            srl b
            rr c
            ld a, c
            and $E7
            ld [de], a
            inc de
            ld a, b
            and $1C
            ld [de], a
            inc de
            ld a, [FD_C]
            cp l
            jr nz, .k1
            ret
.k2:        ld a, [hl+]                     ; d >> 1
            ld c, a
            ld a, [hl+]
            ld b, a
            srl b
            rr c
            ld a, c
            and $EF
            ld [de], a
            inc de
            ld a, b
            and $3D
            ld [de], a
            inc de
            ld a, [FD_C]
            cp l
            jr nz, .k2
            ret
.k3:        ld a, [hl+]                     ; d - d >> 2 (no borrow between the components)
            ld c, a
            ld a, [hl-]
            ld b, a
            srl b
            rr c
            srl b
            rr c
            ld a, b
            and $1C
            ld b, a
            ld a, c
            and $E7
            ld c, a
            ld a, [hl+]
            sub c
            ld [de], a
            inc de
            ld a, [hl+]
            sbc a, b
            ld [de], a
            inc de
            ld a, [FD_C]
            cp l
            jr nz, .k3
            ret
; V-Blank (uf_vblb): the next step every two frames - the palettes into pal_sh, the ramps into
; GR_RMPN (wipe.s gr_vbl takes them in), with the line interrupts on (the copies take a few lines);
; one frame after the black step: done (uf_dark, the gradient paused as u_fadeout does, the sprites
; from oam_buf again)
fd_tick:    ld a, [fd_n]
            and a
            ret z
            ld hl, fd_t
            dec [hl]
            ret nz
            ld [hl], 2
            dec a
            ld [fd_n], a
            jr z, .fin
            cp 1
            jr nz, .s
            ld [hl], 1
.s:         ld b, a                         ; step 4 - n
            ld a, 4
            sub b
            add a, high(FD_BUF)
            ld h, a
            ld l, 0
            ldh a, [rSVBK]
            push af
            ei
            ld a, 6
            ldh [rSVBK], a
            ld de, pal_sh
            ld b, 16
.p:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .p
            ld a, [FD_RN]                   ; (L = 128: the ramps - none from the field)
            ld c, a
            add a, a
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            jr z, .r0
            xor a                           ; (no copy while it is written)
            ld [GR_RNEW], a
            ld de, GR_RMPN
.r:         ld a, 6
            ldh [rSVBK], a
            ld a, [hl+]
            push af
            ld a, 2
            ldh [rSVBK], a
            pop af
            ld [de], a
            inc de
            dec b
            jr nz, .r
            ld a, c
            ld [GR_RNEW], a
.r0:        ld a, 1
            ldh [pal_dirty], a
            ld a, [fd_n]                    ; the next step worked out now (n 4, 3: steps 1, 2), with
            cp 3                            ;   the line interrupts on, while this one shows
            jr c, .nx
            ld b, a
            ld a, 6
            ldh [rSVBK], a
            ld a, 5
            sub b
            call fd_step
.nx:        ld a, [fd_n]                    ; (the black step shown - the steps' buffers free: the
            dec a                           ;   fade-in's first step worked out now, for the palettes
            jr nz, .nx2                     ;   the next view fades in to - fi_pre9 / fi_mprep, which
            ld a, [fd_nofi]                 ;   check them - also when its drawing outlasts the fade)
            and a
            jr nz, .nx2
            call fi_src
            ld a, 2
            call fd_step
            ld a, 1
            ld [fi_rdy], a
.nx2:       pop af
            ldh [rSVBK], a
            ret
.fin:       ld a, 1
            ld [uf_dark], a
            ld a, high(oam_buf)
            ldh [hram_dma + 1], a
            ldh a, [rSVBK]                  ; (the ramp shown black too: the black step's ramp waits
            push af                         ;   a V-Blank behind its palettes - wipe.s gr_vbl - and
            ld a, 2                         ;   the gradient pauses below; left at the step before,
            ldh [rSVBK], a                  ;   the fade-in's first frame showed the windows' fill
            ld hl, GR_RMP                   ;   over black letters and frames)
            xor a
            ld b, 128
.fz:        ld [hl+], a
            dec b
            jr nz, .fz
            pop af
            ldh [rSVBK], a
            ld a, [wp_on]                   ; (the gradient's line interrupts paused while black,
            cp 2                            ;   back at the fade-in: as u_fadeout)
            ret nz
            xor a
            ld [wp_on], a
            ld a, WIN_LINE - 1
            ldh [rLYC], a
            ld a, 1
            ldh [gr_held], a
            ret
; (svm.s svm_scr) the gradient on for the files' colours - at the fade-in if the view before is
; fading out now (switched on mid-fade its lines showed ramps the fade had not made)
fd_wpon:    ld a, [wp_on]
            and a
            ret nz
            ld a, [fd_n]
            and a
            jr nz, .h
            ld a, 2
            ld [wp_on], a
            ret
.h:         ld a, 1
            ldh [gr_held], a
            ret
; until a background fade is done
fd_wait:    ld a, [fd_n]
            and a
            ret z
            call wait_vbl
            jr fd_wait
; (ui.s u_fadein0) the fade-in from black: pal_sh = u_palt x k / 4 and the ramps (GR_BASE) at the step,
; k = 1-4, two frames each, as ui.s u_pstep made them - but each step worked out (fd_step) while
; the one before shows, and shown by a copy just after the V-Blank: worked out at the step, with a menu's
; gradient interrupts it ran past a frame (Config faded in three frames a step)
fi_run:     ldh a, [rSVBK]
            push af
            ld a, [fi_m]                    ; (2: its first step shown with the send - uf_final)
            ld b, a
            xor a
            ld [fi_m], a
            ld a, b
            cp 2
            jr z, .m2
            call fi_chk                     ; (worked out ahead by fi_pre9, for these palettes: on)
            jr z, .pre
            call fi_src
            ld a, 2                         ; k = 1 (fd_step's A = 3 - k)
            call fd_step
.pre:       ld c, 2                         ; C = fd_step's A of the step shown
            jr .s
.m2:        ld c, 2                         ; (on from its second frame)
            jr .nx
.s:         push bc
            ld a, c
            call fi_show
            call wait_vbl                   ; (its colours in at this V-Blank)
            pop bc
.nx:        ld a, c                         ; the next step meanwhile, in the step's second frame (k + 1
            and a                           ;   while k shows; k = 4 is the target itself)
            jr z, .w
            ld a, 6
            ldh [rSVBK], a
            push bc
            ld a, c
            dec a
            call fd_step
            pop bc
.w:         push bc
            call wait_vbl
            pop bc
            dec c
            bit 7, c
            jr z, .s
            ld a, 2                         ; k = 4: the target itself (as u_pstep's)
            ldh [rSVBK], a
            ld hl, u_palt
            ld de, pal_sh
            ld bc, 128
            call memcpy
            ld a, 6                         ; (the ramps' count: WRAM 6)
            ldh [rSVBK], a
            ld a, [FD_RN]
            ld c, a
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [GR_RNEW], a
            ld a, c
            add a, a
            ld b, 0
            push bc
            ld c, a
            ld hl, GR_BASE
            ld de, GR_RMPN
            call memcpy
            pop bc
            ld a, c
            ld [GR_RNEW], a
            ld a, 1
            ldh [pal_dirty], a
            ld a, 4                         ; (as u_pstep leaves it)
            ld [u_k], a
            call wait_vbl
            call wait_vbl
            pop af
            ldh [rSVBK], a
            ret
; (ui.s u_flush0, black, before uf_final) the fade-in's first step - fi_pre9's, for these palettes - put
; where uf_final shows it in the send's own V-Blank (one black frame less): its palettes in pal_sh (not
; marked due: uf_final uploads them), its ramps in GR_RMP (the gradient paused while black: unseen)
fi_mprep:   xor a
            ld [fi_m], a
            ld a, [uf_dark]
            and a
            ret z
            ldh a, [rSVBK]
            push af
            call fi_chk
            jr nz, .x
            ld a, 1                         ; (kept: fi_run's if the send has no room for it)
            ld [fi_rdy], a
            ld a, 6
            ldh [rSVBK], a
            ld hl, FD_BUF + 512             ; (fd_step 2: k = 1)
            ld de, pal_sh
            ld bc, 128
            call memcpy
            ld a, [FD_RN]
            add a, a
            jr z, .nr
            ld b, a
            ld de, GR_RMP
.r:         ld a, 6
            ldh [rSVBK], a
            ld a, [hl+]
            ld c, a
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .r
.nr:        ld a, 1
            ld [fi_m], a
.x:         pop af
            ldh [rSVBK], a
            ret
; (uf_final's last V-Blank, interrupts off) fi_mprep's step: its palettes, and the gradient on again if it
; was paused, as the V-Blank handler's gr_vbl would - if 2.4 lines are left; else fi_run's way
fi_vup:     ld a, [uf_dark]                 ; (shown already: nothing - fi_run as before)
            and a
            jr nz, .d
            ld [fi_m], a
            ret
.d:         ld a, 1                         ; (fi_m 1: not shown - uf_final's caller fades in as before)
            ld [fi_m], a
            ldh a, [rLY]                    ; (3.5 lines: the palettes, the gradient's start)
            cp 144
            ret c
            cp 150
            ret nc
            call pal_up
            ld a, 2
            ld [fi_m], a
            ldh a, [gr_held]
            and a
            ret z
            xor a
            ldh [gr_held], a
            ld a, [wp_on]
            and a
            ret nz
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [GR_RNEW], a
            ld a, 2
            ld [wp_on], a
            jp wp_vbl0
; (ui.s u_fadein0) the fade-in: the gradient back if paused at the fade-out, then fi_run; first, fi_mprep's
; step not shown with the send after all: its ramps out of GR_RMP again (the gradient, on before fi_run's
; first step, showed them over the black screen for a frame)
fi_in9:     ld a, [fi_m]
            cp 1
            call z, fi_unst
            ldh a, [gr_held]
            and a
            jr z, .h
            xor a
            ldh [gr_held], a
            ld a, [wp_on]
            and a
            jr nz, .h
            ld a, 2
            ld [wp_on], a
.h:         call fi_run
            xor a                           ; (shown again)
            ld [uf_dark], a
            ret
fi_unst:    xor a
            ld [fi_m], a
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, GR_RMP
            ld b, 128
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            pop af
            ldh [rSVBK], a
            ret
; B bytes HL (WRAM 2) -> DE (WRAM 6); WRAM 6 selected after
fi_x26:     ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]
            ld c, a
            ld a, 6
            ldh [rSVBK], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, fi_x26
            ret
; step A (fd_step's: k = 3 - A) shown: FD_BUF + 256 A -> pal_sh, its ramps -> GR_RMPN (gr_vbl takes them in)
fi_show:    add a, high(FD_BUF)
            ld h, a
            ld l, 0
            ld a, 6
            ldh [rSVBK], a
            ld de, pal_sh
            ld bc, 128
            call memcpy                     ; (HL = FD_BUF + 256 A + 128: the ramps)
            ld a, [FD_RN]
            ld c, a
            add a, a
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [GR_RNEW], a
            ld de, GR_RMPN
.r:         ld a, 6
            ldh [rSVBK], a
            ld a, [hl+]
            push af
            ld a, 2
            ldh [rSVBK], a
            pop af
            ld [de], a
            inc de
            dec b
            jr nz, .r
            ld a, c
            ld [GR_RNEW], a
            ld a, 1
            ldh [pal_dirty], a
            ret
; (ui.s u_flush0, a background fade running) the fade-in's first step worked out in the fade-out's last
; frame - once fd_n is 1 its buffers are free (the black step copied) - instead of after the send; then
; as u_fdw. fi_run checks the palettes are still these
fi_pre9:    ld a, [fd_n]
            and a
            ret z
.w:         ld a, [fd_n]
            cp 2
            jr c, .go
            call wait_vbl
            jr .w
.go:        and a                           ; (black already: no gain, fi_run works it out)
            jr z, .x
            ld a, [fi_rdy]                  ; (fd_tick made it at the black step)
            and a
            jr nz, .x
            ldh a, [rSVBK]
            push af
            call fi_src
            ld a, 2
            call fd_step
            ld a, 1
            ld [fi_rdy], a
            pop af
            ldh [rSVBK], a
.x:         jp fd_wait
; Z: fi_pre9's step 1 is there and the target palettes / ramps are those it was made from (FD_PB / FD_RB);
; fi_rdy cleared either way
fi_chk:     ld hl, fi_rdy
            ld a, [hl]
            ld [hl], 0
            and a
            jr z, .no
            ld hl, u_palt
            ld de, FD_PB
            ld b, 128
            call .cmp
            ret nz
            call fi_gn                      ; (the count too: the file screen's 64 set after
            ld c, a                         ;   the step was made from 16)
            ld a, 6
            ldh [rSVBK], a
            ld a, [FD_RN]
            cp c
            ret nz
            add a, a
            ld b, a
            ld hl, GR_BASE
            ld de, FD_RB
            jr .cmp
.no:        inc a                           ; (NZ)
            ret
; B bytes HL (WRAM 2) = DE (WRAM 6)? Z if so
.cmp:       ld a, 2
            ldh [rSVBK], a
            ld c, [hl]
            inc hl
            ld a, 6
            ldh [rSVBK], a
            ld a, [de]
            inc de
            cp c
            ret nz
            dec b
            jr nz, .cmp
            ret
; A = the ramps in use (as u_grramp: 16 if none, 64 at most; WRAM 2 selected after)
fi_gn:      ld a, 2
            ldh [rSVBK], a
            ld a, [u_gnr]
            and a
            jr nz, .g1
            ld a, 16
.g1:        cp 65
            ret c
            ld a, 64
            ret
; the fade-in's source: the target palettes (u_palt) and ramps (GR_BASE, u_gnr of them) -> FD_PB / FD_RB /
; FD_RN (WRAM 6 selected after)
fi_src:     ld hl, u_palt                   ; the source: the target palettes (WRAM 2 -> 6)
            ld de, FD_PB
            ld b, 128
            call fi_x26
            call fi_gn
            push af
            add a, a
            ld b, a
            ld hl, GR_BASE
            ld de, FD_RB
            call fi_x26
            pop af
            ld [FD_RN], a                   ; (WRAM 6 selected by .x26)
            ret
; ---- the main menu kept (owner: no loads in any menu): coming back to it from Item, Magic, ... with
; nothing it shows changed (mc_sig: the save block's first 512 bytes - Gil, Capacity, the members -
; and the place), the view is put back as it was sent instead of drawn again (its names, numbers and
; the pictures' outlines took most of a fade). WRAM 4 (idle in menus: battles and cutscenes use it,
; so a new menu starts with nothing kept): the canvas's rows (map, attributes) and the 184 pool tiles,
; copied 512 bytes a frame while the menu waits for a key (mc_step); WRAM 6 $D600 (idle outside
; battles, after uflush.s's fade area): the rest the view needs.
MC_BNC     = qbuf + $C0         ; WRAM 0: the copies' bounce (64)
MC_BUF     = $D000              ; WRAM 4: MC_MAP rows 0-17 (576), MC_ATTR (576), U_BUF (2944)
MC_LEN     = $D634              ; WRAM 6 (2): 1152 + 16 MC_NS (the slots the view shows: the highest +
MC_NS      = $D636              ;   1, rounded up to 4 - not all 184: the copies took five frames)
MC_V       = $D600              ; WRAM 6: 0 nothing, 1 being copied, 2 kept
MC_SIG     = $D601              ;   (2)
MC_POS     = $D603              ;   (2) bytes copied
MC_POOL    = $D605              ;   u_pool
MC_UN      = $D606              ;   ul_n
MC_TOP     = $D607              ;   ul_top
MC_UJ      = $D608              ;   UL_JOB (4)
MC_GR      = $D610              ;   GR_WIN .. GR_WR + 7: the windows' rows, their count, their ramps (32;
                                ;   not the window colour after them - Config may have changed it)
MC_GRN     = 32
MC_GNR     = $D630              ;   u_gnr (the ramps in use: 16 here, 64 after the file screen)
MC_GRL     = $D637              ; WRAM 6: 1 the gradient's records kept (MC_GRR), 0 not
MC_GRR     = $D730              ;   GR_REC as made (MC_GRM bytes, its end mark inside: to $D7EF)
MC_GRM     = 192
MC_UC      = $D640              ;   UL_CELL (240)
mc_off9:    xor a
            ld [mc_ok], a
            ld a, 6
            ldh [rSVBK], a
            xor a
            ld [MC_V], a
            ld a, 2
            ldh [rSVBK], a
            ret
; DE = the check of what the main menu shows
mc_sig:     ld hl, GS                       ; (the play time's frames and seconds, $6038 / $6039 -
            ld de, 0                        ;   and $6138 / $6139, MP the menu does not show - left
            ld b, 0                         ;   out: its minutes count)
.l:         ld a, l
            cp $38
            jr nz, .w
            inc l
            inc l
            jr .n
.w:         ld a, [hl+]
            add a, e
            ld e, a
            xor d
            rlca
            ld d, a
            ld a, [hl+]
            add a, e
            ld e, a
            xor d
            rlca
            ld d, a
.n:         dec b
            jr nz, .l
            ld a, [m_place]                 ; (the place: main.s mp_set)
            add a, e
            ld e, a
            ldh a, [is_world]
            xor d
            ld d, a
            ret
; C bytes (1-64) from HL in WRAM bank [mc_sb] to DE in bank [mc_db] (through MC_BNC, qbuf's last 64
; bytes: its first 160 hold the sprites during a background fade, uflush.s fd_prep - a bounce there
; showed garbage sprites over the fading view - then UF_RL); HL, DE advanced
mc_xf:      push de
            ld a, [mc_sb]
            ldh [rSVBK], a
            ld de, MC_BNC
            ld b, c
.a:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .a
            pop de
            ld a, [mc_db]
            ldh [rSVBK], a
            push hl
            ld hl, MC_BNC
            ld b, c
.b:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .b
            pop hl
            ret
; UL_CELL's 240 bytes, HL -> DE, in four parts
mc_uc:      ld b, 4
.l:         push bc
            ld c, 60
            call mc_xf
            pop bc
            dec b
            jr nz, .l
            ret
; 64 bytes HL (bank [mc_sb]) -> DE (bank [mc_db]) through MC_BNC, unrolled
mc_x64:     push de
            ld a, [mc_sb]
            ldh [rSVBK], a
            ld de, MC_BNC
            ld c, 8
.a:
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .a
            pop de
            ld a, [mc_db]
            ldh [rSVBK], a
            push hl
            ld hl, MC_BNC
            ld c, 8
.b:
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .b
            pop hl
            ret
; after a fresh draw's send: what the view needs besides its canvas and tiles, now; those by mc_step
mc_begin9:  xor a
            ld [mc_drawn], a
            ld a, 2                         ; C = the highest pool slot the canvas shows + 1
            ldh [rSVBK], a
            ld hl, MC_MAP
            ld c, 0
            ld d, 18
.r:         ld e, 20
.cl:        ld a, [hl+]
            sub U_T0
            jr c, .n
            inc a
            cp c
            jr c, .n
            ld c, a
.n:         dec e
            jr nz, .cl
            ld a, l
            add a, 12
            ld l, a
            jr nc, .k
            inc h
.k:         dec d
            jr nz, .r
            ld a, c                         ; (rounded up to 4: whole 64-byte parts)
            add a, 3
            and $FC
            ld [mc_ns], a
            call mc_sig
            ld a, 6
            ldh [rSVBK], a
            ld a, e
            ld [MC_SIG], a
            ld a, d
            ld [MC_SIG + 1], a
            xor a
            ld [MC_POS], a
            ld [MC_POS + 1], a
            ld a, [mc_ns]
            ld [MC_NS], a
            ld l, a                         ; MC_LEN = 1152 + 16 NS
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, 1152
            add hl, de
            ld a, l
            ld [MC_LEN], a
            ld a, h
            ld [MC_LEN + 1], a
            ld a, [u_pool]
            ld [MC_POOL], a
            ld a, 7                         ; the outlines' state (WRAM 7 -> 6)
            ld [mc_sb], a
            ld a, 6
            ld [mc_db], a
            ld hl, ul_n
            ld de, MC_UN
            ld c, 1
            call mc_xf
            ld hl, ul_top
            ld de, MC_TOP
            ld c, 1
            call mc_xf
            ld hl, UL_JOB
            ld de, MC_UJ
            ld c, 4
            call mc_xf
            ld hl, UL_CELL
            ld de, MC_UC
            call mc_uc
            ld a, 2                         ; the windows and the gradient's colours (WRAM 2 -> 6)
            ld [mc_sb], a
            ld hl, GR_WIN
            ld de, MC_GR
            ld c, MC_GRN
            call mc_xf
            ld hl, u_gnr
            ld de, MC_GNR
            ld c, 1
            call mc_xf
            ld a, 2                         ; the gradient's records as made (GR_REC to its end mark,
            ldh [rSVBK], a                  ;   if they fit MC_GRR): put back, not made again
            ld hl, GR_REC
            ld b, MC_GRM / 2
.gl:        ld a, [hl+]
            and [hl]
            inc hl
            inc a
            jr z, .gk
            dec b
            jr nz, .gl
            xor a                           ; (too long: made again on the way back)
            jr .gs
.gk:        ld hl, GR_REC
            ld de, MC_GRR
            ld b, MC_GRM / 64
.gc:        push bc
            ld c, 64
            call mc_xf
            pop bc
            dec b
            jr nz, .gc
            ld a, 1
.gs:        ld b, a
            ld a, 6
            ldh [rSVBK], a
            ld a, b
            ld [MC_GRL], a
            ld a, 1                         ; (copying: kept once the last part is in)
            ld [MC_V], a
            ld a, 2
            ldh [rSVBK], a
            ret
; (the main menu's loop, each frame) the pool tiles of a kept main menu put back into U_BUF, 16 x 64 bytes a
; frame (mc_put sends them from WRAM 4 meanwhile: uf_cm); then (below) the copy into WRAM 4 of a fresh draw
mc_step9:   ld a, [mc_rp]
            and a
            jr z, .k
            ld b, 16
            call mc_rst
.k:         ld a, 6
            ldh [rSVBK], a
            ld a, [MC_V]
            cp 1
            jr nz, .x
            ld a, 8
.c:         push af
            ld a, 6
            ldh [rSVBK], a
            ld a, [MC_POS]
            ld e, a
            ld a, [MC_POS + 1]
            ld d, a                         ; DE = the position
            ld a, [MC_LEN]
            cp e
            jr nz, .go
            ld a, [MC_LEN + 1]
            cp d
            jr nz, .go
            ld a, 2                         ; (all in: kept)
            ld [MC_V], a
            ld [mc_ok], a
            pop af
            jr .x
.go:        ld a, e                         ; next position (+64)
            add a, 64
            ld [MC_POS], a
            ld a, d
            adc a, 0
            ld [MC_POS + 1], a
            ld hl, MC_BUF                   ; the destination: MC_BUF + pos (WRAM 4)
            add hl, de
            push hl
            ld hl, -1152                    ; the source: the pool tiles from 1152, the canvas below
            add hl, de
            jr nc, .cv
            ld a, 7
            ld bc, U_BUF
            jr .src
.cv:        ld hl, -576
            add hl, de
            jr nc, .mp
            ld a, 2
            ld bc, MC_ATTR
            jr .src
.mp:        ld h, d
            ld l, e
            ld a, 2
            ld bc, MC_MAP
.src:       ld [mc_sb], a
            add hl, bc
            pop de
            ld a, 4
            ld [mc_db], a
            call mc_x64
            pop af
            dec a
            jr nz, .c
.x:         ld a, 2
            ldh [rSVBK], a
            ret
; B parts (64 bytes) of the pool tiles' copy back (WRAM 4 MC_BUF + 1152 -> U_BUF); the last one ends uf_cm
mc_rst:     ld a, [mc_rp]
            and a
            ret z
            push bc
            ld a, [mc_rk]                   ; HL = MC_BUF + 1152 + 64 k, DE = U_BUF + 64 k
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, U_BUF
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld bc, MC_BUF + 1152
            add hl, bc
            ld a, 4
            ld [mc_sb], a
            ld a, 7
            ld [mc_db], a
            call mc_x64
            ld hl, mc_rk
            inc [hl]
            ld hl, mc_rp
            dec [hl]
            pop bc
            jr nz, .n
            xor a                           ; (all back: U_BUF the source again)
            ld [uf_cm], a
            ld a, 2
            ldh [rSVBK], a
            ret
.n:         dec b
            jr nz, mc_rst
            ld a, 2
            ldh [rSVBK], a
            ret
; (mm.s, before an action draws) the copy back finished now
mc_fin9:    ld b, 0
            call mc_rst
            ld a, 2
            ldh [rSVBK], a
            ret
; the kept main menu put back if unchanged (mc_drawn 0; mm.s draws its pictures), else mc_drawn 1
mc_put:   ld a, [mc_ok]                    ; (WRAM 4 / 6 not used since by a battle, a cutscene, ...)
            and a
            jp z, .no
            call mc_sig
            ld a, 6
            ldh [rSVBK], a
            ld a, [MC_V]
            cp 2
            jr nz, .no
            ld a, [MC_SIG]
            cp e
            jr nz, .no
            ld a, [MC_SIG + 1]
            cp d
            jr nz, .no
            ld a, 4                         ; the canvas and the tiles back (WRAM 4 -> 2 / 7)
            ld [mc_sb], a
            ld a, 2
            ld [mc_db], a
            ld hl, MC_BUF
            ld de, MC_MAP
            ld b, 9
            call .cp64
            ld de, MC_ATTR
            ld b, 9
            call .cp64
            ld a, 6                         ; the pool tiles stay in WRAM 4: sent from there (uf_cm),
            ldh [rSVBK], a                  ;   put back into U_BUF by the main menu's loop after
            ld a, [MC_NS]                   ;   (mc_step9: NS / 4 parts) - copied here first, they
            srl a                           ;   held the way back by about three frames
            srl a
            ld [mc_rp], a
            xor a
            ld [mc_rk], a
            ld a, [mc_rp]
            and a
            jr z, .nt
            ld a, 1
            ld [uf_cm], a
.nt:
            ld a, 6                         ; the outlines' state
            ld [mc_sb], a
            ld a, 7
            ld [mc_db], a
            ld hl, MC_UN
            ld de, ul_n
            ld c, 1
            call mc_xf
            ld hl, MC_TOP
            ld de, ul_top
            ld c, 1
            call mc_xf
            ld hl, MC_UJ
            ld de, UL_JOB
            ld c, 4
            call mc_xf
            ld hl, MC_UC
            ld de, UL_CELL
            call mc_uc
            ld a, 2                         ; the windows and the gradient's colours
            ld [mc_db], a
            ld hl, MC_GR
            ld de, GR_WIN
            ld c, MC_GRN
            call mc_xf
            ld hl, MC_GNR
            ld de, u_gnr
            ld c, 1
            call mc_xf
            ld a, 6
            ldh [rSVBK], a
            ld a, [MC_POOL]
            ld [u_pool], a
            ld a, [MC_GRL]                  ; the gradient's records as kept (SVBK 6 here), pending
            and a                           ;   for u_grswap - else made again for these windows
            jr z, .gd
            ld a, 6
            ld [mc_sb], a
            ld a, 2
            ld [mc_db], a
            ld hl, MC_GRR
            ld de, $DC00                    ; (ui.s GR_TMP)
            ld b, MC_GRM / 64
.gc:        push bc
            ld c, 64
            call mc_xf
            pop bc
            dec b
            jr nz, .gc
            ld a, 1
            ld [u_grpend], a
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [GR_DIRTY], a
            jr .ge
.gd:        ld a, 2
            ldh [rSVBK], a
            ld a, 1                         ; (the records made again for these windows)
            ld [GR_DIRTY], a
.ge:
            ld a, 6                         ; the tiles put back to send, in both banks (the copies'
            ldh [rSVBK], a                  ;   marks: whole bytes, NS / 8 rounded up)
            ld a, [MC_NS]
            add a, 7
            srl a
            srl a
            srl a
            ld c, a
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            and a
            jr z, .mkd
            ld hl, UF_DB1
            ld de, UF_DB0
.mk:        ld a, $FF
            ld [hl+], a
            ld [de], a
            inc de
            dec c
            jr nz, .mk
.mkd:
            ld hl, hufl
            set 0, [hl]
            xor a
            ld [u_dlo], a
            ld a, U_NPOOL
            ld [u_dhi], a
            ld a, 1                         ; (the outlines are in the canvas already: u_ul skips once)
            ld [u_ulskip], a
            xor a
            ld [mc_drawn], a
            ld a, 2
            ldh [rSVBK], a
            ret
.no:        ld a, 1
            ld [mc_drawn], a
            ld a, 2
            ldh [rSVBK], a
            ret
.cp64:      push bc
            call mc_x64
            pop bc
            dec b
            jr nz, .cp64
            ret

section wram, $C620                         ; (free: after main.s EV_DLG's 32 bytes, before EV_TRIG $C640;
                                            ;   $C6E0 was magic.s SPL's: the Magic screen overwrote these)
uf_shok:    ds 1                            ; 1: WRAM 6 holds what VRAM shows
uf_dark:    ds 1                            ; 1: the screen is black (a fade): a plain send
uj_pend:    ds 1                            ; the pictures chosen, not sent (bit m)
uf_pal:     ds 1                            ; their colours to upload with them
uj_src:     ds 10                           ; their tiles' ROM addresses (CHGFX_BANK; 4: the guest's, mm.s)
uf_rm:      ds 3                            ; rows (18 bits)
uf_front:   ds 1                            ; the VRAM bank the shown canvas's pool cells use
uf_ub:      ds 1                            ; (uf_up: the bank)
uf_b0:      ds 1                            ; 1: bank 0's pool used (the field's tiles to load again)
uf_req:     ds 1                            ; (the screens' old copy requests: unused)
uf_rn:      ds 1
uf_fast:    ds 1
uf_trn:     ds 1
uf_flip:    ds 1
section wram, $C36D                         ; (free: after text.s's typewriter, before wipe.s's $C370)
fi_m:       ds 1                            ; (fi_mprep: 1 its first step ready for uf_final, 2 shown)
fd_nofi:    ds 1                            ; (fd_close: no menu fades in after this fade - fd_tick)
section wram, $C37B                         ; (free: after extras.s's $C377-$C37A, before event.s's $C380)
hb_sb:      ds 1                            ; (hb_xf: the source's WRAM bank)
hb_n:       ds 1                            ; (hb_trl: this part's tiles, the next tile, those left)
hb_t:       ds 1
hb_r:       ds 1
fld_md:     ds 1                            ; (fd_close: the field's sprite mirror made - fld_gfx)

section wram, $C3FD                         ; (free: after guest.s's spin_c, before N_OBJ $C400)
fd_n:       ds 1                            ; the background fade: steps left + 1 (0: none)
fd_t:       ds 1                            ;   frames to the next
fd_flip:    ds 1                            ;   1: the send after it flips to the hidden bank
section wram, $CC2D                         ; (free: after snd.s's o_lastv; ui.s's u_grsw after)
uf_vend:    ds 1                            ; (uf_vup: its copies end before this line)
section wram, $CC2C                         ; (free: after snd.s's o_lastv)
uf_go:      ds 1                            ; (uf_final: the V-Blank's sprite copy left to it)
section wram, $CC2A                         ; (free: after snd.s's o_lastv)
uf_tot:     ds 1                            ; (uf_final: the blocks it copies)
section wram, $CC2B                         ; (free: after snd.s's o_lastv)
uf_whole:   ds 1                            ; (uf_final: the whole send fits this V-Blank)
section wram, $C3A9                         ; (free: after snd.s's o_trig, before shop.s's $C3B0)
mc_sb:      ds 1                            ; (mc_xf: the source's WRAM bank, the destination's)
mc_db:      ds 1
mc_drawn:   ds 1                            ; (mn_drawc: 1 drawn afresh, to be kept)
mc_ns:      ds 1                            ; (mc_begin: the slots the view shows)
u_ulskip:   ds 1                            ; (ui.s u_ul: the outlines already in the canvas)
pal_late:   ds 1                            ; (main.s vblank: the palettes put off once, too late)
ut_due:     ds 1                            ; (ut_vbl9: the UI's tiles to copy once black)
section wram, $C638                         ; (free: after uts.s's ut_n, before main.s EV_TRIG $C640)
fp_n:       ds 1                            ; (fd_close / fp_vbl: the field's pool tiles still to copy,
fp_bank:    ds 1                            ;   from ROM bank fp_bank fp_src to VRAM bank 0 fp_dst)
fp_src:     ds 2
fp_dst:     ds 2
vc_mode:    ds 1                            ; (main.s vcopy: 1 the copies only, 2 the mirror only)
uf_pl:      ds 1                            ; (uf_prep's plain send: bank 1's tiles by uf_vup too)
section wram, $C337                         ; (free: after mc_ok, before btlui.s's $C33A)
uf_bz:      ds 1                            ; (uf_vup: busy tiles skipped - UF_BUSY)
hb_m:       ds 1                            ; (hb_up: 0 while the fade runs, 1 once black)
vc_blk:     ds 1                            ; (main.s vcopy: the screen black - its DMAs in the lines too)
section wram, $C336                         ; (free: after wipe.s's $C321-$C335, before btlui.s's $C33A)
mc_ok:      ds 1                            ; (the kept main menu valid: battles, cutscenes, fx_flash use
                                            ;   WRAM 4 / 6 and clear it)
section wram, $C39B                         ; (free: after guest.s's, before snd.s's $C3A0)
uf_cm:      ds 1                            ; (uf_s128 / uf_s16: the pool tiles sent from the kept main menu)
uf_rdy:     ds 1                            ; (uf_prep: the rows' runs made; uf_final: not again)
fi_rdy:     ds 1                            ; (fi_pre9: the fade-in's first step made)
mc_rp:      ds 1                            ; (mc_rst: the parts still to copy back, the next one)
mc_rk:      ds 1
