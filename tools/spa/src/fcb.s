section bank OBJ4B, $4000
; ---- the sprite frame cache's misses (ospr.s fc_new goes on here: sprite DE, fc_num / fc_sb / fc_sa / fc_cnt its data;
; WRAM 6): the cells, the entry, the upload queued. (Out of the fixed bank; the cache itself: ospr.s)
; (the queue and the entries locked meanwhile, FC_BZ: in the special stage the V-Blank's fc_upload runs at any point
; of the step, and one in here sent up a half-written entry, marked ready: garbage for as long as it was shown)
fc_new2:    ld a, [FC_BZ]
            push af
            ld a, 1
            ld [FC_BZ], a
            call .n2
            pop af
            ld [FC_BZ], a
            scf                             ; (not ready this step, whatever came of it)
            ret
.n2:        push de
            call fc_alloc                   ; -> A = first cell (carry: none)
            pop de
            ret c
            ld [fc_cell], a
            ld a, [upq_n]                   ; the upload queue full: not now
            cp UPQ_N
            ccf
            ret c
            call fc_slot                    ; a free FC entry (evicting the oldest) -> HL, A = number
            ret c
            push hl                         ; (the hint)
            ld b, a
            ld a, [fc_hp]
            ld l, a
            ld h, high(FCH)
            ld [hl], b
            pop hl
            ld a, b
            push af
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, [fc_cell]
            ld [hl+], a
            ld a, [fc_cnt]
            ld [hl+], a
            ldh a, [fc_tick]
            ld [hl+], a
            ld a, [fc_sb]
            ld [hl+], a
            ld a, [fc_sa]
            ld [hl+], a
            ld a, [fc_sa + 1]
            ld [hl], a
            pop af
            push af
            add a, low(FCK)                 ; (its key)
            ld l, a
            ld h, high(FCK)
            ld [hl], e
            pop af
            push af
            inc a                           ; the cells' owner
            ld b, a
            ld a, [fc_cell]
            ld l, a
            ld h, high(FC_OWN0)
            ld a, [fc_cnt]
            ld c, a
.o:         ld [hl], b
            inc l
            dec c
            jr nz, .o
            pop af                          ; the upload: tiles after the 2 x count bytes, aligned
            ld [fc_up], a
            ld a, [fc_cnt]
            add a, a
            ld c, a
            ld a, [fc_sa]
            add a, c
            ld l, a
            ld a, [fc_sa + 1]
            adc a, 0
            ld h, a
            ld a, l
            add a, 15
            ld l, a
            jr nc, .al
            inc h
.al:        ld a, l
            and $F0
            ld l, a
            ld a, [upq_n]
            ld c, a
            inc a
            ld [upq_n], a
            ld a, c
            add a, a                        ; 8 bytes an entry
            add a, a
            add a, a
            ld c, a
            ld b, high(UPQ)
            ld a, [fc_sb]
            ld [bc], a
            inc c
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
            inc c
            ld a, [fc_cell]                 ; VRAM: cells < 64: bank 0 tile 2 c; else bank 1
            cp 64                           ;   tile 2 (c - 64) + 32
            jr nc, .b1
            add a, a
            ld h, 0
            jr .vt
.b1:        sub 64
            add a, a
            add a, 32
            ld h, 1
.vt:        ld l, a
            ld a, h
            ld [bc], a
            inc c
            ld a, l
            ld [bc], a
            inc c
            ld a, [fc_cnt]
            ld [bc], a
            inc c
            ld a, [fc_up]
            ld [bc], a
            scf                             ; (not ready this step)
            ret
; a run of fc_cnt free cells -> A (round robin over the two pools; carry: none)
fc_alloc:   ld a, 3
            ld [fc_try], a
.t:         ld a, [fc_rr]
            ld c, a
            ld a, [fc_cnt]
            add a, c                        ; crossing a pool's end (64 / 112): from its start
            ld b, a
            ld a, c
            cp 64
            jr nc, .p1
            ld a, b
            cp 65
            jr c, .chk
            ld c, 64
            jr .re
.p1:        ld a, b
            cp 113
            jr c, .chk
            ld c, 0
.re:        ld a, c
            ld [fc_rr], a
            ld a, [fc_cnt]
            add a, c
            ld b, a
.chk:       ld l, c                         ; any cell owned by a frame used this step or the last?
            ld h, high(FC_OWN0)
            ld a, [fc_cnt]
            ld e, a
.c:         ld a, [hl]
            and a
            jr z, .cn
            push hl
            dec a
            call fc_ent                     ; HL = its entry
            ld a, l
            add a, 4
            ld l, a
            ldh a, [fc_tick]
            sub [hl]
            pop hl
            cp 2
            jr c, .busy
.cn:        inc l
            dec e
            jr nz, .c
            ld l, c                         ; free: evict the owners
            ld a, [fc_cnt]
            ld e, a
.ev:        ld a, [hl]
            and a
            jr z, .en
            push hl
            push de
            call fc_drop                    ; (the frame forgotten, all its cells free)
            pop de
            pop hl
.en:        ld [hl], 0
            inc l
            dec e
            jr nz, .ev
            ld a, b
            ld [fc_rr], a
            ld a, c
            and a
            ret
.busy:      ld a, l                         ; past the busy cell
            inc a
            ld [fc_rr], a
            ld hl, fc_try
            dec [hl]
            jr nz, .t
            scf
            ret
; frame A - 1 forgotten: its entry cleared, its run of cells freed, its queued upload void
fc_drop:    push af
            dec a
            call fc_void
            call fc_ent
            xor a
            ld [hl+], a
            ld [hl+], a
            ld e, [hl]                      ; (its cells: a run, as fc_slot frees them)
            inc hl
            ld a, [hl]
            and $7F
            ld d, a
            pop af
            push af
            add a, low(FCK) - 1
            ld l, a
            ld h, high(FCK)
            ld [hl], 0
            pop af
            ld l, e
            ld h, high(FC_OWN0)
            ld e, d
.d:         cp [hl]
            jr nz, .dn
            ld [hl], 0
.dn:        inc l
            dec e
            jr nz, .d
            ret
; the queued uploads of frame A made void (count 0: skipped); A, BC, DE kept
fc_void:    push af
            push bc
            ld c, a
            ld a, [upq_n]
            and a
            jr z, .x
            ld b, a
            ld hl, UPQ + 6
.l:         ld a, [hl]
            cp c
            jr nz, .n
            ld [hl], $FF
            dec hl
            ld [hl], 0
            inc hl
.n:         ld a, l
            add a, 8
            ld l, a
            dec b
            jr nz, .l
.x:         pop bc
            pop af
            ret
; a free FC entry (sprite 0, or the oldest unused for 2 steps, its cells freed) -> HL, A = its
; number (carry: none)
fc_slot:    push de                         ; (round robin from fc_rs: the first free one, or
            ld a, [fc_rs]                   ;   the first unused for 2 steps)
            ld b, a
            ld e, FC_N
.l:         inc b
            ld a, b
            cp FC_N
            jr c, .w
            ld b, 0
.w:         ld a, b
            call fc_ent
            ld a, [hl+]
            or [hl]
            jr z, .got
            inc hl
            inc hl
            inc hl
            ldh a, [fc_tick]
            sub [hl]
            cp 2
            jr nc, .old
            dec e
            jr nz, .l
            pop de
            scf
            ret
.old:       ld a, b
.ev:        ld b, a                         ; the oldest: its cells free, its upload void
            call fc_void
            ld a, b
            call fc_ent
            inc hl
            inc hl
            ld a, [hl+]
            ld e, a                         ; (cell)
            ld a, [hl]                      ; (count)
            and $7F
            ld c, a
            ld l, e
            ld h, high(FC_OWN0)
            ld a, b
            inc a
            ld e, a
.fr:        ld a, [hl]
            cp e
            jr nz, .fn
            ld [hl], 0
.fn:        inc l
            dec c
            jr nz, .fr
.got:       ld a, b
            ld [fc_rs], a
            call fc_ent
            xor a
            ld [hl+], a
            ld [hl-], a
            ld a, b
            pop de
            and a
            ret

fcb_end:
