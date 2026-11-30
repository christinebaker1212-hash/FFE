; ---- the pre-drawn lines' index (prerender.py; this bank at $4400): ui.s u_prtry looks a line up.
; prx_find: DE = the key's hash -> its bucket's (DE & 511, PRX_TAB) first candidate; prx_next: DE =
; the chain -> B = the candidate's data bank (0: none left), DE = its entry there, HL = the next
prx_find:   ld a, d
            and 1
            ld h, a
            ld l, e
            add hl, hl
            ld de, PRX_TAB
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jr prx_nx
prx_next:   ld h, d                         ; (DE = the chain, from the caller: far_call takes HL)
            ld l, e
prx_nx:     ld a, [hl+]
            ld b, a
            and a
            ret z
            ld e, [hl]
            inc hl
            ld d, [hl]
            inc hl
            ret
