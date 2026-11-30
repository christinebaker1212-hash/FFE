; ---- a pre-drawn line (prerender.py; this bank's copy at $4000). pr_try: DE = an entry here
; (length, codes, cells, pen, tiles), C = the first cell (from u_bx); the key at UT_L (WRAM 2), its
; length u_nc + 3. Not the key: B = 0. Else its cells into the pool and the canvas as uts.s ut_emit
; (a pool tile each, not marked when the slot holds the same pixels; row u_by, palette u_pal), B = the
; pen after it. WRAM 2 after.
pr_try:     ld a, [u_nc + 3]
            ld b, a
            ld a, [de]
            cp b
            jr nz, .no
            inc de
            ld hl, UT_L
.c:         ld a, [de]
            cp [hl]
            jr nz, .no
            inc de
            inc l
            dec b
            jr nz, .c
            ld a, [de]                      ; B = cells, pen kept on the stack
            ld b, a
            inc de
            ld a, [de]
            inc de
            push af
            call pr_emit
            pop bc
            ret
.no:        ld b, 0
            ret
pr_emit:    ld a, [u_pool]
            cp U_NPOOL
            jr nc, .x
            ld [u_t], a
            inc a
            ld [u_pool], a
            push bc
            ld a, [u_t]                     ; HL = U_BUF + 16 t (WRAM 7)
            swap a
            ld l, a
            and $0F
            add a, high(U_BUF)
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld a, 7
            ldh [rSVBK], a
            push de
            push hl
            ld b, 16
.q:         ld a, [de]
            cp [hl]
            jr nz, .df
            inc de
            inc l
            dec b
            jr nz, .q
            pop hl                          ; (the same: nothing to send)
            pop de
            ld a, e
            add a, 16
            ld e, a
            jr nc, .cv
            inc d
            jr .cv
.df:        pop hl
            pop de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            call pr_mark
.cv:        ld a, 2
            ldh [rSVBK], a
            pop bc
            push bc
            push de
            ld a, [u_by]                    ; the canvas cell (u_bx + C, u_by)
            rrca
            rrca
            rrca
            ld h, a
            and $E0
            ld l, a
            ld a, [u_bx]
            add a, c
            or l
            ld l, a
            ld a, h
            and 3
            add a, high(MC_MAP)
            ld h, a
            ld a, [u_t]
            add a, U_T0
            ld [hl], a
            set 2, h
            ld a, [u_pal]
            or 8
            ld [hl], a
            pop de
            pop bc
            inc c
            dec b
            jr nz, pr_emit
.x:         ld a, 2
            ldh [rSVBK], a
            ret
pr_bits:    db 1, 2, 4, 8, 16, 32, 64, 128
; pool tile u_t marked (both banks' bitmaps, hufl bit 0; u_dlo / u_dhi): as ui.s dbm_set / uts.s
; ut_dirty. DE kept.
pr_mark:    ld a, 2
            ldh [rSVBK], a
            ld a, [u_t]
            ld c, a
            rrca
            rrca
            rrca
            and $1F
            ld b, a                         ; B = the bitmap byte's offset
            ld a, c                         ; C = its bit (pr_bits)
            and 7
            add a, low(pr_bits)
            ld l, a
            adc a, high(pr_bits)
            sub l
            ld h, a
            ld c, [hl]
            ld a, b
            add a, low(UF_DBM)
            ld l, a
            ld h, high(UF_DBM)
            ld a, c
            or [hl]
            ld [hl], a
            ld a, l
            add a, $20
            ld l, a
            ld a, c
            or [hl]
            ld [hl], a
            ld hl, hufl
            set 0, [hl]
            ld a, [u_dlo]
            ld b, a
            ld a, [u_dhi]
            cp b
            jr nz, .r
            ld a, [u_t]
            ld [u_dlo], a
            inc a
            ld [u_dhi], a
            ret
.r:         ld a, [u_t]
            cp b
            jr nc, .h
            ld [u_dlo], a
.h:         ld a, [u_t]
            inc a
            ld b, a
            ld a, [u_dhi]
            cp b
            ret nc
            ld a, b
            ld [u_dhi], a
            ret
