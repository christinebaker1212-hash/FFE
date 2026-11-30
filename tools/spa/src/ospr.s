section bank 0, obj2_end
; ---- the objects' sprites: the sprite collection pre-cut into 8 x 16 cells (build.py / sonic.py:
; COLL_BANK directory: sorted collection offsets, then per sprite bank, address, cell count; per
; sprite its cells' dy, dx, then their tiles). A frame (sprite) is kept in VRAM while drawn (Sonic:
; bank 1 tiles 0-25). A missing frame gets a run of free cells (round robin; never one drawn this step or the last) and
; goes up by DMA in the V-Blank; it shows from then on. (Only tiles 0-127 of each VRAM bank are
; sprite-only: 128-255 are the background's tiles $8800-$8FFF.) Cells 0-63: bank 0 tiles 2 c;
; cells 64-111: bank 1 tiles 2 (c - 64) + 32.
; WRAM 6 (the ring bitmap ends before $D180): FC $DE00, 48 frames of 8 bytes: sprite (2), cell,
; count | ready (bit 7), stamp, bank, the data's address (2); FC_OWN0: each cell's frame + 1; UPQ: the
; uploads (source bank, address (2), VRAM bank, tile, count, frame; 8 bytes)

FC         = $DE00
FC_N       = 48
FC_OWN0    = $D200
UPQ        = $D300
UPQ_N      = 32

; the sprite number of collection offset DE (binary search of the directory) -> HL (carry: none)
coll_find:  ld a, COLL_BANK
            ld [MBC5_BANKL], a
            ld bc, 0                        ; lo
            ld hl, NCOLL                    ; hi
.l:         ld a, l                         ; while lo < hi: mid = (lo + hi) / 2
            sub c
            ld a, h
            sbc b
            jr c, .no
            jr nz, .go
            ld a, l
            cp c
            jr z, .no
.go:        push hl
            add hl, bc
            srl h
            rr l
            push hl                         ; mid
            add hl, hl
            set 6, h                        ; $4000 + 2 mid: [mid] against DE, high byte first
            inc hl
            ld a, [hl-]
            cp d
            jr nz, .ne
            ld a, [hl]
            cp e
            jr z, .eq
.ne:        pop hl                          ; (flags kept)
            jr c, .lt
            pop af                          ; [mid] > DE: hi = mid
            jr .l
.lt:        inc hl                          ; [mid] < DE: lo = mid + 1
            ld b, h
            ld c, l
            pop hl
            jr .l
.eq:        pop hl
            pop af
            and a
            ret
.no:        scf
            ret

; ---- the frames of the step's requests made ready (spr_objs calls fc_get per request)
; fc_get: sprite DE (collection offset) -> A = its frame number (carry: not ready / not drawable)
fc_get:     ld a, 6
            ldh [rSVBK], a
            ld hl, FC                       ; cached?
            ld b, FC_N
.f:         ld a, [hl+]
            cp e
            jr nz, .n
            ld a, [hl]
            cp d
            jr nz, .n
            inc hl                          ; found: stamp, ready?
            inc hl
            ld a, [hl+]
            ld c, a
            ldh a, [fc_tick]
            ld [hl], a
            bit 7, c
            jr z, .nr
            ld a, FC_N
            sub b
            and a
            ret
.nr:        scf
            ret
.n:         ld a, l
            add a, 7
            ld l, a
            jr nc, .n2
            inc h
.n2:        dec b
            jr nz, .f
            jp fc_new
; a new frame for sprite DE: its number, cells, upload
fc_new:     push de
            call coll_find
            pop de
            ret c
            ld a, 6
            ldh [rSVBK], a
            ld a, l
            ld [fc_num], a
            ld a, h
            ld [fc_num + 1], a
            add hl, hl                      ; directory $5000 + 4 n: bank, address, count
            add hl, hl
            ld bc, $5000
            add hl, bc
            ld a, COLL_BANK
            ld [MBC5_BANKL], a
            ld a, [hl+]
            add a, COLL_BANK + 1
            ld [fc_sb], a
            ld a, [hl+]
            ld [fc_sa], a
            ld a, [hl+]
            ld [fc_sa + 1], a
            ld a, [hl]
            and a
            scf
            ret z                           ; (an empty sprite)
            ld [fc_cnt], a
            push de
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
; frame A - 1 forgotten: its entry cleared, every cell it owns freed, its queued upload void
fc_drop:    push af
            dec a
            call fc_void
            call fc_ent
            xor a
            ld [hl+], a
            ld [hl], a
            pop af
            ld hl, FC_OWN0
            ld e, 112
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
; FC entry A -> HL (8 A)
fc_ent:     add a, a
            add a, a
            ld l, a
            ld h, high(FC) >> 1
            add hl, hl
            ret
; a free FC entry (sprite 0, or the oldest unused for 2 steps, its cells freed) -> HL, A = its
; number (carry: none)
fc_slot:    push de
            ld a, $FF
            ld [fc_old], a
            xor a
            ld [fc_oage], a
            ld b, 0
.l:         ld a, b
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
            jr c, .y
            ld c, a
            ld a, [fc_oage]
            cp c
            jr nc, .y
            ld a, c
            ld [fc_oage], a
            ld a, b
            ld [fc_old], a
.y:         inc b
            ld a, b
            cp FC_N
            jr c, .l
            ld a, [fc_old]
            cp $FF
            jr nz, .ev
            pop de
            scf
            ret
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
            call fc_ent
            xor a
            ld [hl+], a
            ld [hl-], a
            ld a, b
            pop de
            and a
            ret

; ---- in the V-Blank: the queued frame uploads (general DMA) while the V-Blank lasts
fc_upload:  ld a, [upq_n]
            and a
            ret z
            ld a, 6
            ldh [rSVBK], a
            ld hl, UPQ
.u:         ldh a, [rHDMA5]                 ; (an H-Blank copy still running: next V-Blank)
            bit 7, a
            jr z, .stop
            ldh a, [rLY]
            cp 144
            jr c, .stop
            cp 150
            jr nc, .stop
            ld a, [hl+]
            ld [MBC5_BANKL], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl+]
            ldh [rHDMA1], a
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl+]                     ; tile -> $8000 + 16 tile
            ld e, a
            swap a
            and $0F
            or $80
            ldh [rHDMA3], a
            ld a, e
            swap a
            and $F0
            ldh [rHDMA4], a
            ld a, [hl+]                     ; count cells x 32 bytes: 2 count - 1 blocks
            and a
            jr z, .void
            add a, a
            dec a
            ldh [rHDMA5], a
            call dma_wait
            ei
            ld a, [hl+]                     ; ready (frame number)
            inc hl                          ; (8 bytes an entry)
            push hl
            call fc_ent
            ld a, l
            add a, 3
            ld l, a
            set 7, [hl]
            pop hl
.vn:        ld a, [upq_n]
            dec a
            ld [upq_n], a
            jr nz, .u
            jr .stop
.void:      ei                              ; (a void one: skipped)
            inc hl
            inc hl
            jr .vn
.stop:      xor a
            ldh [rVBK], a
            ld a, [upq_n]                   ; (the rest moved to the front)
            and a
            jr z, .x
            ld a, l
            and $F8
            ld l, a
            ld de, UPQ
            ld a, [upq_n]
            add a, a
            add a, a
            add a, a
            ld b, a
.mv:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .mv
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; ---- the OAM after Sonic: each request's frame, if ready (DE = the next OAM entry)
spr_objs:   ld a, [sprq_n]
            and a
            ret z
            ld [so_n], a
            xor a
            ld [so_i], a
.r:         ld a, e
            cp 160
            ret nc
            push de
            ld a, 4                         ; the request -> so_q (8 bytes)
            ldh [rSVBK], a
            ld a, [so_i]
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld de, so_q
            ld b, 8
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            ld a, [so_q]
            ld e, a
            ld a, [so_q + 1]
            ld d, a
            call fc_get                     ; -> A frame (carry: not ready)
            push af
            ld a, 1
            ldh [rSVBK], a
            pop af
            pop de
            jr c, .nx
            call so_emit
.nx:        ld hl, so_i
            inc [hl]
            ld a, [so_n]
            cp [hl]
            jr nz, .r
            ret
; frame A of request so_q into OAM at DE
so_emit:    push de
            ld b, a
            ld a, 6
            ldh [rSVBK], a
            ld a, b
            call fc_ent
            inc hl
            inc hl
            ld a, [hl+]
            ld [so_cell], a
            ld a, [hl+]                     ; (count | ready)
            and $7F
            ld [so_cnt], a
            inc hl
            ld a, [hl+]                     ; (bank)
            ld b, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, b
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [rSVBK], a
            pop de
.c:         ld a, e
            cp 160
            ret nc
            ld a, [hl+]                     ; dy (V: -(dy + 16)), dx (H: -(dx + 8))
            ld b, a
            ld a, [hl+]
            ld c, a
            push hl
            ld a, [so_q + 6]
            bit 6, a
            jr z, .v
            ld a, b
            add a, 16
            cpl
            inc a
            ld b, a
.v:         ld a, [so_q + 6]
            bit 7, a
            jr z, .h
            ld a, c
            add a, 8
            cpl
            inc a
            ld c, a
.h:         ld a, b                         ; y = request y + dy + 16 (on screen: 1-159)
            rla
            sbc a, a
            ld h, a
            ld l, b
            ld a, [so_q + 4]
            add a, l
            ld l, a
            ld a, [so_q + 5]
            adc a, h
            ld h, a
            ld a, l
            add a, 16
            ld l, a
            jr nc, .y2
            inc h
.y2:        ld a, h
            and a
            jr nz, .sk
            ld a, l
            and a
            jr z, .sk
            cp 160
            jr nc, .sk
            ldh [t_oy], a
            ld a, c                         ; x = request x + dx + 8 (1-167)
            rla
            sbc a, a
            ld h, a
            ld l, c
            ld a, [so_q + 2]
            add a, l
            ld l, a
            ld a, [so_q + 3]
            adc a, h
            ld h, a
            ld a, l
            add a, 8
            ld l, a
            jr nc, .x2
            inc h
.x2:        ld a, h
            and a
            jr nz, .sk
            ld a, l
            and a
            jr z, .sk
            cp 168
            jr nc, .sk
            ld c, a
            ldh a, [t_oy]
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            inc de
            ld a, [so_cell]                 ; tile: cell < 64: 2 c (bank 0), else 2 (c - 64) + 32
            cp 64
            jr nc, .t1
            add a, a
            ld b, 0
            jr .tt
.t1:        sub 64
            add a, a
            add a, 32
            ld b, $08
.tt:        ld [de], a
            inc de
            ld a, [so_q + 6]                ; attribute: palette, VRAM bank, flips
            ld c, 0
            bit 7, a
            jr z, .a1
            set 5, c
.a1:        bit 6, a
            jr z, .a2
            set 6, c
.a2:        ld a, [so_q + 7]
            and 7
            or c
            or b
            ld [de], a
            inc de
.sk:        pop hl
            ld a, [so_cell]
            inc a
            ld [so_cell], a
            ld a, [so_cnt]
            dec a
            ld [so_cnt], a
            jr nz, .c
            ret

ospr_end:

section wram, $C6C8
so_n:       ds 1
so_i:       ds 1
so_q:       ds 8
so_cell:    ds 1
so_cnt:     ds 1
fc_num:     ds 2
fc_sb:      ds 1
fc_sa:      ds 2
fc_cnt:     ds 1
fc_cell:    ds 1
fc_up:      ds 1
fc_rr:      ds 1
fc_try:     ds 1
fc_old:     ds 1
fc_oage:    ds 1
upq_n:      ds 1

section hram, $FFED
fc_tick:    ds 1
