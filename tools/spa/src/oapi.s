section bank 0, ospr_end
; ---- the objects' push boxes (spa.asm PushPlrOutOfBox, sub_39BF02 / sub_39BEBF / sub_39BF45 /
; sub_39BF88): an object near the player puts its body box on a list of up to 10 each step, with
; solidity flags (bit 0 top, 1 bottom, 2 left side, 3 right side; mirrored with the object); the
; player's collision scans fall back to the list when the background has nothing in range, and the
; list is cleared after the player's step (sub_39BE0E). A record (11 bytes): x0, x1, y1 (top), y0
; (bottom) (16 bits each), the object (2), the flags.
; Bank-0 services called from object code in another bank give it back (hbank).

PB_N       = 10

; carry: HL < DE (signed); BC kept
cps:        push bc
            ld a, d
            xor $80
            ld b, a
            ld a, h
            xor $80
            ld c, a
            ld a, l
            sub e
            ld a, c
            sbc b
            pop bc
            ret
; the caller's bank back (flags kept)
rbank:      push af
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ret

; PushPlrOutOfBox for the current object: its body box (+2E) at its position (+12, +16) with its
; flags (+14); A = the solidity flags (pb_add2: B = the box's offset, +2E or +32)
pb_add:     ld b, $2E
pb_add2:    ld c, a
            ld a, b
            ld [pb_box], a
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            ret z
            ld a, [pb_n]
            cp PB_N
            ret nc
            push bc                         ; (the player beyond 64 px of the box's radius either
            dec hl                          ;   way: no record; the box not decoded)
            dec hl
            call hb_rad
            call rbank
            push de
            ld b, d
            ld c, 64
            ld a, $12
            ld de, P_X
            call hb_near
            pop de
            jr nc, .far
            ld b, e
            ld c, 64
            ld a, $16
            ld de, P_Y
            call hb_near
.far:       pop bc
            ret nc
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld b, [hl]
            bit 7, b                        ; mirrored: left / right sides swap
            jr z, .h
            ld a, c
            and $0C
            jr z, .h
            cp $0C
            jr z, .h
            ld a, c
            xor $0C
            ld c, a
.h:         bit 6, b                        ; flipped: top / bottom swap
            jr z, .v
            ld a, c
            and $03
            jr z, .v
            cp $03
            jr z, .v
            ld a, c
            xor $03
            ld c, a
.v:         ld a, c
            ld [pb_c], a
            ld a, b
            ld [pb_pos + 4], a
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [pb_pos], a
            ld a, [hl]
            ld [pb_pos + 1], a
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [pb_pos + 2], a
            ld a, [hl]
            ld [pb_pos + 3], a
            ld a, [pb_box]
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld de, pb_pos
            ld bc, pb_t
            call hb_box
            call rbank
            ret nc
            ld a, [P_X]                     ; the player within 64 px of it
            add a, 64
            ld l, a
            ld a, [P_X + 1]
            adc a, 0
            ld h, a
            ld a, [pb_t]
            ld e, a
            ld a, [pb_t + 1]
            ld d, a
            call cps                        ; X + 64 < x0: no
            ret c
            ld a, [P_X]
            sub 64
            ld e, a
            ld a, [P_X + 1]
            sbc 0
            ld d, a
            ld a, [pb_t + 2]
            ld l, a
            ld a, [pb_t + 3]
            ld h, a
            call cps                        ; x1 < X - 64: no
            ret c
            ld a, [P_Y]
            add a, 64
            ld l, a
            ld a, [P_Y + 1]
            adc a, 0
            ld h, a
            ld a, [pb_t + 4]
            ld e, a
            ld a, [pb_t + 5]
            ld d, a
            call cps                        ; Y + 64 < y0: no
            ret c
            ld a, [P_Y]
            sub 64
            ld e, a
            ld a, [P_Y + 1]
            sbc 0
            ld d, a
            ld a, [pb_t + 6]
            ld l, a
            ld a, [pb_t + 7]
            ld h, a
            call cps                        ; y1 < Y - 64: no
            ret c
            ld a, [pb_n]                    ; the record: x0, x1, y1, y0, object, flags
            ld c, a
            inc a
            ld [pb_n], a
            ld a, c
            add a, a
            ld b, a
            add a, a
            add a, a
            add a, b
            add a, c                        ; 11 n
            ld l, a
            ld h, 0
            ld de, pb_list
            add hl, de
            ld de, pb_t
            ld b, 4
.c4:        ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .c4
            ld a, [pb_t + 6]
            ld [hl+], a
            ld a, [pb_t + 7]
            ld [hl+], a
            ld a, [pb_t + 4]
            ld [hl+], a
            ld a, [pb_t + 5]
            ld [hl+], a
            ldh a, [oz]
            ld [hl+], a
            ldh a, [oz + 1]
            ld [hl+], a
            ld a, [pb_c]
            ld [hl], a
            ret

; the checks: position (pb_x, pb_y) -> HL = the push (0: none), E = the angle; carry when one;
; pb_u also gives the object stood on (pb_obj)
pb_ld:      ld a, [pb_n]                    ; -> B records, HL the first
            ld b, a
            ld hl, pb_list
            ret
pb_nx:      ld de, 11
            add hl, de
            ret
; [HL] (16 bits) -> DE; HL kept
pb_w:       push hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            pop hl
            ret
; y0 <= pb_y <= y1 for the record HL (carry: outside)
pb_yin:     push hl
            ld de, 6                        ; y0 > y: no
            add hl, de
            call pb_w
            ld a, [pb_y]
            ld l, a
            ld a, [pb_y + 1]
            ld h, a
            call cps
            pop hl
            ret c
            push hl
            inc hl
            inc hl
            inc hl
            inc hl
            call pb_w                       ; y1 < y: no
            ld h, d
            ld l, e
            ld a, [pb_y]
            ld e, a
            ld a, [pb_y + 1]
            ld d, a
            call cps
            pop hl
            ret
; x0 <= pb_x <= x1 (carry: outside)
pb_xin:     push hl
            call pb_w                       ; x0 > x: no
            ld a, [pb_x]
            ld l, a
            ld a, [pb_x + 1]
            ld h, a
            call cps
            pop hl
            ret c
            push hl
            inc hl
            inc hl
            call pb_w
            ld h, d
            ld l, e
            ld a, [pb_x]
            ld e, a
            ld a, [pb_x + 1]
            ld d, a
            call cps
            pop hl
            ret
; DE = the edge, BC = the position: carry when edge - 16 < pos <= edge (DE, BC kept)
pb_near:    push hl
            push de
            ld h, d
            ld l, e
            ld d, b
            ld e, c
            call cps                        ; edge < pos: no
            pop de
            jr c, pb_nn
            ld a, e
            sub 16
            ld l, a
            ld a, d
            sbc 0
            ld h, a
            push de
            ld d, b
            ld e, c
            call cps                        ; edge - 16 < pos
            pop de
            pop hl
            ret
pb_nn:      pop hl
            and a
            ret
; DE = the edge, BC = the position: carry when edge <= pos < edge + 16 (DE, BC kept)
pb_nearlo:  push hl
            ld h, b
            ld l, c
            call cps                        ; pos < edge: no
            jr c, pb_nn
            push de
            ld a, e
            add a, 16
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            call cps                        ; pos < edge + 16
            pop de
            pop hl
            ret
; HL = DE - BC + A (A: +1 / -1 as $01 / $FF)
pb_res:     ld l, a
            rla
            sbc a, a
            ld h, a
            add hl, de
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            ret

; sub_39BF02 (left: bit 2): HL = x0 - x - 1, E = $40
pb_l:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 2, [hl]
            pop hl
            jr z, .n
            call pb_yin
            jr c, .n
            call pb_w                       ; x0
            ld a, [pb_x]
            ld c, a
            ld a, [pb_x + 1]
            ld b, a
            push bc
            call pb_nearlo                  ; (x0 <= x < x0 + 16)
            pop bc
            jr nc, .n
            ld a, $FF
            call pb_res
            ld e, $40
            scf
            ret
.n:         call pb_nx
            jr .l
pb_no:      ld hl, 0
            and a
            ret
; sub_39BEBF (right: bit 3): HL = x1 - x + 1, E = $C0
pb_r:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 3, [hl]
            pop hl
            jr z, .n
            call pb_yin
            jr c, .n
            push hl
            inc hl
            inc hl
            call pb_w                       ; x1
            pop hl
            ld a, [pb_x]
            ld c, a
            ld a, [pb_x + 1]
            ld b, a
            push bc
            call pb_near                    ; (x1 - 16 < x <= x1)
            pop bc
            jr nc, .n
            ld a, 1
            call pb_res
            ld e, $C0
            scf
            ret
.n:         call pb_nx
            jr .l
; sub_39BF45 (down onto the bottom: bit 1): HL = y0 - y - 1, E = $80
pb_d:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 1, [hl]
            pop hl
            jr z, .n
            call pb_xin
            jr c, .n
            push hl
            ld de, 6
            add hl, de
            call pb_w                       ; y0
            pop hl
            ld a, [pb_y]
            ld c, a
            ld a, [pb_y + 1]
            ld b, a
            push bc
            call pb_nearlo                  ; (y0 <= y < y0 + 16)
            pop bc
            jr nc, .n
            ld a, $FF
            call pb_res
            ld e, $80
            scf
            ret
.n:         call pb_nx
            jr .l
; sub_39BF88 (onto the top: bit 0): HL = y1 - y + 1, E = 0, pb_obj = the object
pb_u:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 0, [hl]
            pop hl
            jr z, .n
            call pb_xin
            jr c, .n
            push hl
            inc hl
            inc hl
            inc hl
            inc hl
            call pb_w                       ; y1
            pop hl
            ld a, [pb_y]
            ld c, a
            ld a, [pb_y + 1]
            ld b, a
            push bc
            call pb_near                    ; (y1 - 16 < y <= y1)
            pop bc
            jr nc, .n
            push hl
            ld a, l
            add a, 8
            ld l, a
            jr nc, .o
            inc h
.o:         ld a, [hl+]
            ld [pb_obj], a
            ld a, [hl]
            ld [pb_obj + 1], a
            pop hl
            ld a, 1
            call pb_res
            ld e, 0
            scf
            ret
.n:         call pb_nx
            jr .l

; ---- small services for the object programs (any bank)
; the object's word at offset A -> HL (BC, DE kept)
og16:       ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
; the object's word at offset A <- DE (BC kept)
os16:       ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            ret
; the object's byte at offset A -> A (BC, DE kept)
og8:        ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ret
; the object's byte at offset A <- E (BC, DE kept)
os8:        ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            ret
; the level entry (+2A) -> t_ent (10 bytes)
o_ent:      ldh a, [oz]
      or $2A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld d, h
            ld e, l
            call ngp_ld
            call ngp_map
            ld de, t_ent
            ld c, 10
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            jp rbank
; the structure (+38) -> t_st (13 bytes)
o_st:       call st_read
            jp rbank
o_anim:     call do_sprite_anim
            jp rbank
; a routine that switches banks (HL), then the caller's bank back
b0_call:    call .j
            jp rbank
.j:         jp hl
o_pal:      call pal_add
            jp rbank
o_touch:    call coll_touch
            jp rbank
o_atkby:    call coll_atkby
            jp rbank
o_hurt:     call coll_atkhurt
            jp rbank
; Coll_AtkPlr: the object's attack box (+32) on the player's body
o_atkplr:   ld a, $32
            ld c, $2E
            call coll_gen
            jp rbank
o_script:   call set_script
            jp rbank
; a pointer (24 bits) from the original table at B:HL + 4 A -> B:HL
o_ptr4:     add a, a
            add a, a
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         call ngp_map
            call ngp_rd
            ld e, a
            call ngp_rd
            ld d, a
            call ngp_rd
            ld b, a
            ld h, d
            ld l, e
            jp rbank
; a word from the original table at B:HL + 2 A -> HL
o_word2:    add a, a
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         call ngp_map
            call ngp_rd
            ld e, a
            call ngp_rd
            ld h, a
            ld l, e
            jp rbank
; DoSineLookup: angle A, radius DE -> HL = cos x r, DE = sin x r (/ 256)
o_sine:     ld [sn_ang], a
            ld a, e
            ld [sn_f], a
            ld a, d
            ld [sn_f + 1], a
            ld hl, sine_far
            ld a, 1
            call far_call
            ld a, [sn_s]
            ld e, a
            ld a, [sn_s + 1]
            ld d, a
            ld a, [sn_c]
            ld l, a
            ld a, [sn_c + 1]
            ld h, a
            ret
; sub_2915B7: the angle of (HL, DE) -> A
o_atan:     ld a, l
            ld [at_x], a
            ld a, h
            ld [at_x + 1], a
            ld a, e
            ld [at_y], a
            ld a, d
            ld [at_y + 1], a
            ld hl, atan
            ld a, 1
            jp far_call
; ConvertToScrPos: the object's position -> o_sx, o_sy (screen)
o_scr:      ld a, $12
            call og16
            ld a, [scam_x]
            ld e, a
            ld a, [scam_x + 1]
            ld d, a
            ld a, l
            sub e
            ld [o_sx], a
            ld a, h
            sbc d
            ld [o_sx + 1], a
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, [scam_y]
            add a, 151
            ld l, a
            ld a, [scam_y + 1]
            adc a, 0
            ld h, a
            ld a, l
            sub e
            ld [o_sy], a
            ld a, h
            sbc d
            ld [o_sy + 1], a
            ret
; AddSpriteObject: sprite DE at (o_sx, o_sy), flags A, GBC palette C
o_putspr:   ld b, a
            ld a, b
            and $18
            ret z
            ld a, [sprq_n]
            cp SPRQ_MAX
            ret nc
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
            ld a, [o_sx]
            ld [hl+], a
            ld d, a
            ld a, [o_sx + 1]
            ld [hl+], a
            ld a, [o_sy]
            ld [hl+], a
            ld e, a
            ld a, [o_sy + 1]
            ld [hl+], a
            ld [hl], b
            inc l
            ld a, c                         ; the palette, the object in bits 3-7 (ospr.s spr_q)
            and 7
            ld c, a
            ldh a, [oi]
            add a, a
            add a, a
            add a, a
            or c
            ld [hl], a
            ; (fall through)
; the object's half move on screen for the picture between two steps (main.s pres_mid), once a step from
; its first request: D, E = that one's screen x, y (low bytes). Record +7A the step's stamp, +7B / +7C
; the position then, +7D / +7E the half move (x, y); +7F set: a part of the boss in the background, which
; shows a V-Blank later (the whole move, less the camera's half). A new object, a jump: as what stands still.
o_hd:       ldh a, [oi]
            cp NOBJ
            ret nc
            ldh a, [oz]
            or $7A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ldh a, [fstep]
            cp [hl]
            ret z
            ld b, [hl]
            ld [hl+], a
            ldh a, [fprev]
            cp b
            jr nz, .new
            ld a, d
            sub [hl]
            ld [hl], d
            inc l
            ld b, a
            ld a, e
            sub [hl]
            ld [hl], e
            inc l
            ld c, a                         ; B, C = the moves
            inc l
            inc l
            ld a, [hl]
            dec l
            dec l
            and a
            jr nz, .att
            ld a, b
            add a, 32
            cp 64
            jr nc, .st
            ld a, b
            sra a
            ld b, a
            ld a, c
            add a, 32
            cp 64
            jr nc, .st
            ld a, c
            sra a
            ld [hl], b
            inc l
            ld [hl], a
            ret
.att:       ld a, [ha_x]
            add a, b
            ld [hl+], a
            ld a, [ha_y]
            add a, c
            ld [hl], a
            ret
.new:       ld [hl], d
            inc l
            ld [hl], e
            inc l
.st:        ld a, [hs_x]
            ld [hl+], a
            ld a, [hs_y]
            ld [hl], a
            ret

; the HUD's request (as o_putspr): sprite DE at (C, o_sy), flags $18, palette hud_pal -> HUDQ; a request
; unlike the last step's marks it (hud_pd) for ospr.s hud_go
hq_put:     ld a, [hud_qn]
            cp HUD_N
            ret nc
            ld b, a
            inc a
            ld [hud_qn], a
            ld a, b
            add a, a
            add a, a
            add a, a
            add a, low(HUDQ)
            ld l, a
            ld h, high(HUDQ)
            ld a, e
            cp [hl]
            jr nz, .d0
            inc l
            ld a, d
            cp [hl]
            jr nz, .d1
            inc l
            ld a, c
            cp [hl]
            jr nz, .d2
            inc l
            inc l
            ld a, [o_sy]
            cp [hl]
            jr nz, .d4
            inc l
            inc l
            inc l
            ld a, [hud_pal]
            cp [hl]
            ret z
            ld [hl], a
            jr .m
.d0:        ld [hl], e
            inc l
.d1:        ld [hl], d
            inc l
.d2:        ld [hl], c
            inc l
            ld [hl], 0
            inc l
.d4:        ld a, [o_sy]
            ld [hl+], a
            ld a, [o_sy + 1]
            ld [hl+], a
            ld [hl], $18
            inc l
            ld a, [hud_pal]
            ld [hl], a
.m:         ld a, b
            add a, low(hud_pd)
            ld l, a
            ld h, high(hud_pd)
            ld [hl], 1
            ret

; 4 bytes of original data at B:HL -> pt_buf (any bank's caller)
ngp_get4:   call ngp_map
            ld de, pt_buf
            ld c, 4
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            jp rbank

; AddObjToGblList from an object: program HL (this bank) -> DE the new one (carry: none)
o_new:      ldh a, [hbank]
            jp obj_new


; ---- the puzzle parts (PuzzleMemory: a byte per part, $FF not found, $FE found; WRAM 7 $D000; the
; save keeps it, with the sound driver's task S9)
PUZMEM     = $D000
puz_init:   ld a, 7
            ldh [rSVBK], a
            ld hl, PUZMEM
            ld a, $FF
.f:         ld [hl+], a
            bit 0, h
            jr z, .f
            ld a, 1
            ldh [rSVBK], a
            ret
; CheckPuzzlePart A -> Z: not found yet (object service: WRAM 4 after)
puz_chk:    ld l, a
            ld h, high(PUZMEM)
            ld a, 7
            ldh [rSVBK], a
            ld a, [hl]
            cp $FF
            push af
            ld a, 4
            ldh [rSVBK], a
            pop af
            ret
; SetPuzzlePart A
puz_set:    ld l, a
            ld h, high(PUZMEM)
            ld a, 7
            ldh [rSVBK], a
            ld a, [hl]
            cp $FF
            jr nz, .x
            ld [hl], $FE
.x:         ld a, 4
            ldh [rSVBK], a
            ret

; SetRNGState HL (0: $1999)
rng_seed:   ld a, h
            or l
            jr nz, .s
            ld hl, $1999
.s:         ld a, l
            ld [rng_s1], a
            ld a, h
            ld [rng_s1 + 1], a
            add hl, hl
            ld a, l
            ld [rng_s2], a
            ld a, h
            ld [rng_s2 + 1], a
            ret
; AdvanceRNG -> HL: s1, s2 = rotl16(s1 + s2), s1 (BC kept)
rng_next:   ld a, [rng_s1]
            ld e, a
            ld a, [rng_s1 + 1]
            ld d, a
            ld a, [rng_s2]
            ld l, a
            ld a, [rng_s2 + 1]
            ld h, a
            add hl, de
            ld a, e
            ld [rng_s2], a
            ld a, d
            ld [rng_s2 + 1], a
            add hl, hl
            jr nc, .n
            inc l
.n:         ld a, l
            ld [rng_s1], a
            ld a, h
            ld [rng_s1 + 1], a
            ret
; after a general DMA's start: until it is done (HDMA5 reads $FF) before VRAM's bank changes (the
; instruction after the HDMA5 write can run before the copy)
dma_wait:   ldh a, [rHDMA5]
            inc a
            jr nz, dma_wait
            ret

oapi_end:

section wram, $C200
pb_n:       ds 1
pb_k:       ds 1
pb_box:     ds 1
pb_c:       ds 1
pb_pos:     ds 5
pb_t:       ds 8
pb_x:       ds 2
pb_y:       ds 2
pb_obj:     ds 2
pb_list:    ds 110
sn_ang:     ds 1
pt_buf:     ds 4
            ds 4
o_sx:       ds 2
o_sy:       ds 2

section wram, $C0F6                 ; (after obj2.s's pn_s; outside the level's RAM, cleared at each load: the
rng_s1:     ds 2                    ;   generator's state lasts the whole game, as the original's)
rng_s2:     ds 2
