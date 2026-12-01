section bank 0, ring_end
; ---- Sonic Pocket Adventure for Game Boy Color: the objects, written from spa.asm's object system
; (LoadLvlObjects / LoadObjects, InitializeObj, the generic object loop, DoAnimScript,
; AddSpriteObject, CheckCollision and the Coll_* checks, BadnikDestroy, DeactivateObj, KillObject).
;
; Object RAM keeps the original's layout (XIZ + offset), with its pointers as the original's
; addresses (4 bytes, $2xxxxx); the data they point at (object structures, scripts, hit boxes, the
; level object lists) is the original's own, copied from the owner's ROM by 16 KB chunk (build.py
; ngp_chunks; ngp_map converts an address). Exception: +00, the program: our routine (address, bank).
; Programs found in the original's data (an object structure's program, a script's call) are looked
; up by original address in NGP_CODE (build.py: every label ngp_XXXXXX).
;
; 28 objects (WRAM 4 $D100 + $80 n), LvlObjFlags (WRAM 4 $D000), the sprite requests ($DF00);
; they run with WRAM 4 mapped.

LVLOBJF    = $D000
SPRQ       = $DF00          ; (WRAM 4) the step's sprite requests: sprite (2), x (2), y (2), flags,
SPRQ_MAX   = 30             ;   palette (8 bytes)

; ---- original addresses: B = bits 16-23 ($20-$3F), HL = bits 0-15 -> HL in its GBC bank (mapped)
ngp_map:    ld a, b
            sub $20
            add a, a
            add a, a
            ld c, a
            ld a, h
            rlca
            rlca
            and 3
            or c
            push hl
            ld l, a
            ld h, 0
            ld bc, chunkmap
            add hl, bc
            ld a, [hl]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh [dbank], a
            pop hl
            ld a, h
            and $3F
            or $40
            ld h, a
            ret
; the next byte of mapped data: A = [HL+], over a chunk's end into the next bank
ngp_rd:     ld a, [hl+]
            bit 7, h
            ret z
            push af
            ld h, $40
            ldh a, [dbank]
            inc a
            ldh [dbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ret
; the 4-byte original pointer at [DE] -> B:HL (DE kept)
ngp_ld:     ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            inc de
            ld a, [de]
            ld b, a
            dec de
            dec de
            ret

; the current object's field A -> HL
ozf:        ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ret

; ---- the level's objects: the list (LvlObjList), no object loaded
obj_level_init:
            ld a, 1                         ; (the first step reads the lists)
            ld [ld_all], a
            ld a, 4
            ldh [rSVBK], a
            ld hl, $D000
            ld bc, $1000
            call memclr
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [sprq_n], a
            ld [pal_dirty], a
            ld hl, pal_ids                  ; (4 x: id $FFFF, no users)
            ld b, 4
.pz:        ld a, $FF
            ld [hl+], a
            ld [hl+], a
            xor a
            ld [hl+], a
            dec b
            jr nz, .pz
            ld a, [lvl_bank]                ; the object index's bank (level header $4052)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [$4052]
            ld [lv_oidx], a
            ld a, [cur_level]               ; LVLOBJS: the 13 lists' addresses
            add a, a
            add a, a
            ld l, a
            ld h, 0
            ld de, lvlobjs
            add hl, de
            ld a, [hl+]
            ld [lol + 0], a
            ld e, a
            ld a, [hl+]
            ld [lol + 1], a
            ld d, a
            ld a, [hl]
            ld [lol + 2], a
            ld b, a
            ld h, d
            ld l, e
            call ngp_map
            ld a, [hl+]                     ; screens across, down
            ld [lol_w], a
            ld a, [hl]
            ld [lol_h], a
            ld a, [lol]                     ; the pointer table: list + 2
            add a, 2
            ld [lol], a
            ret nc
            ld hl, lol + 1
            inc [hl]
            ret nz
            inc hl
            inc [hl]
            ret

; the original's camera: X = cam_x, Y (bottom-up, the 152-line screen's bottom) = height - 152 - cam_y
ngp_cam:    ld a, [cam_x]
            ld [ncam_x], a
            ld a, [cam_x + 1]
            ld [ncam_x + 1], a
            ld a, [lv_h]
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            ld de, -152
            add hl, de
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld [ncam_y], a
            ld a, h
            sbc d
            ld [ncam_y + 1], a
            ret

; ---- the objects' step: load what comes near (LoadObjects), then run every object
obj_tick:   call ngp_cam
            ld a, 4
            ldh [rSVBK], a
            call obj_load
            call prof_mk
            xor a
            ld [sprq_n], a
            ldh [oi], a
            ld hl, OBJS
.o:         ld a, [hl+]                     ; (a free slot: program 0)
            or [hl]
            jr z, .nx
            ld a, l
            and $80
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            ld a, T_PROFO                    ; (test builds: the object's lines)
            and a
            call nz, prof_o0
            call obj_go
.ret:       ld a, 4                         ; (KillObject comes back here)
            ldh [rSVBK], a
            ld a, T_PROFO
            and a
            call nz, prof_o1
.nx:        ldh a, [oi]                     ; (the next slot: base + $80)
            inc a
            ldh [oi], a
            cp NOBJ
            jr nc, .done
            rrca                            ; (OBJS + $80 oi: OBJS is page-aligned)
            ld l, a
            and $7F
            add a, high(OBJS)
            ld h, a
            ld a, l
            and $80
            ld l, a
            jr .o
.done:
            ld a, 1
            ldh [rSVBK], a
            xor a
            ldh [hbank], a
            ret
#if T_PROFO
; test builds (--prof): the object's program before its run, its lines added up by program
prof_o0:    ld a, T_PROFO
            and a
            ret z
            ld a, l                         ; (HL = base + 1)
            dec l
            ld a, [hl+]
            ld [po_a], a
            ld a, [hl+]
            ld [po_a + 1], a
            ld a, [hl]
            ld [po_a + 2], a
            ldh a, [rLY]
            ld [po_t], a
            ret
prof_o1:    ld a, T_PROFO
            and a
            ret z
            ldh a, [rLY]
            ld hl, po_t
            sub [hl]
            jr nc, .p
            add a, 154
.p:         ld c, a                         ; C = lines
            ld a, 7
            ldh [rSVBK], a
            ld hl, $DC00
            ld b, 64
.f:         ld a, [hl]                      ; (this program's entry, or a free one)
            inc hl
            or [hl]
            dec hl
            jr z, .new
            ld a, [po_a]
            cp [hl]
            jr nz, .n
            inc hl
            ld a, [po_a + 1]
            cp [hl]
            dec hl
            jr nz, .n
            inc hl
            inc hl
            ld a, [po_a + 2]
            cp [hl]
            dec hl
            dec hl
            jr z, .add
.n:         ld de, 8
            add hl, de
            dec b
            jr nz, .f
            jr .x
.new:       ld a, [po_a]
            ld [hl+], a
            ld a, [po_a + 1]
            ld [hl+], a
            ld a, [po_a + 2]
            ld [hl-], a
            dec hl
.add:       inc hl
            inc hl
            inc hl
            ld a, [hl]                      ; (+3: the most lines in one step)
            cp c
            jr nc, .mx
            ld [hl], c
.mx:        inc hl
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl+], a
            inc [hl]
            jr nz, .x
            inc hl
            inc [hl]
.x:         ld a, 4
            ldh [rSVBK], a
            ret
#else
prof_o0:
prof_o1:    ret
#endif
; slot oi -> HL = its base
oi_base:    ldh a, [oi]                     ; (OBJS + $80 oi: OBJS is page-aligned)
            rrca
            ld l, a
            and $7F
            add a, high(OBJS)
            ld h, a
            ld a, l
            and $80
            ld l, a
            ret
; the object's program: [+0] address, [+2] bank
obj_go:     ld [obj_sp], sp                 ; (SP at the return into the loop, for KillObject)
            ldh a, [oz]
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl]
            ldh [hbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld h, d
            ld l, e
            jp hl
; the current object's program from now: HL, bank A
obj_setprg: push hl
            push af
            ld a, 0
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop af
            pop de
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], a
            ret
; KillObject: the object gone (its palettes given back), straight back to the object loop
obj_kill:   xor a
            call pal_rem
            ld a, 1
            call pal_rem
            ld a, 0
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld [hl+], a
            ld [hl], a
            ld a, [obj_sp]
            ld l, a
            ld a, [obj_sp + 1]
            ld h, a
            ld sp, hl
            ret
; a new object (AddObjToGblList): the first free slot with program HL in bank A, base -> DE;
; carry: none free
obj_new:    ld c, a
            push hl
            ld a, 4
            ldh [rSVBK], a
            ld de, OBJS
            ld b, NOBJ
.f:         ld a, [de]
            inc de
            ld l, a
            ld a, [de]
            dec de
            or l
            jr z, .got
            ld a, e
            add a, $80
            ld e, a
            jr nc, .n
            inc d
.n:         dec b
            jr nz, .f
            pop hl
            scf
            ret
.got:       push de                         ; cleared, then the program
            ld h, d
            ld l, e
            ld b, $80
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            pop de
            pop hl
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            dec de
            dec de
            ld hl, $27                      ; (palettes: none: $FF)
            add hl, de
            ld a, $FF
            ld [hl+], a
            ld [hl], a
            ld hl, 8                        ; +8 the creator (AddToGlobalList), +0A its depth + 1
            add hl, de
            ldh a, [oz]
            ld [hl+], a
            ld c, a
            ldh a, [oz + 1]
            ld [hl+], a
            ld b, a
            push hl
            ld hl, $0A
            add hl, bc
            ld a, [hl]
            pop hl
            inc a
            ld [hl], a
            and a
            ret

; ---- LoadObjects: the 3 x 3 screens (192 px) round the screen's centre; an object of a screen not
; loaded yet is loaded when it is outside the view (+64) or always active (structure +8 bit 1)
obj_load:   ld a, [ncam_x]                  ; centre screen: (cam + 80) / 192, (cam_y + 76) / 192
            add a, 80
            ld l, a
            ld a, [ncam_x + 1]
            adc a, 0
            ld h, a
            call div192
            ld [ld_sx0], a
            ld a, [ncam_y]
            add a, 76
            ld l, a
            ld a, [ncam_y + 1]
            adc a, 0
            ld h, a
            call div192
            ld [ld_sy0], a
            inc a
            ld [ld_sy], a
            call ob_bounds
            xor a                           ; (the lists every step, as the original: an object's
                                            ;   first step decides its phase)
            ld [ld_all], a
            ld [ld_cnt], a
            ld a, [lv_oidx]                 ; the level's object index (build.py obj_index)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, 3
            ld [ld_cy], a
.y:         ld a, [ld_sy]
            ld c, a
            ld a, [$4001]
            dec a
            cp c
            jr c, .ny                       ; (row >= height, or below 0: $FF)
            ld a, [ld_sx0]
            inc a
            ld [ld_x], a
            ld a, 3
            ld [ld_cx], a
.x:         ld a, [ld_x]
            ld b, a
            ld a, [$4000]
            dec a
            cp b
            jr c, .nx
            call ld_screen
.nx:        ld hl, ld_x
            dec [hl]
            ld hl, ld_cx
            dec [hl]
            jr nz, .x
.ny:        ld hl, ld_sy
            dec [hl]
            ld hl, ld_cy
            dec [hl]
            jr nz, .y
            ret
; HL / 192 -> A (HL < 49152)
div192:     ld b, 0
            ld de, -192
.d:         add hl, de
            jr nc, .x
            inc b
            jr .d
.x:         ld a, b
            ret
; one screen (ld_x, ld_sy) of the index: $4002 + 2 (64 y + x)
ld_screen:  ld a, [ld_sy]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [ld_x]
            add a, l
            ld l, a
            add hl, hl
            ld de, $4002
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            ret z
            ld a, [hl+]                     ; count, first slot
            ld [ld_n], a
            ld a, [hl+]
            ld [ld_slot], a
.e:         ld a, [ld_slot]                 ; LvlObjFlags & 5: loaded, or gone
            ld e, a
            ld d, high(LVLOBJF)
            ld a, [de]
            and 5
            jr nz, .nx
            push hl
            call ld_entry
            pop hl
.nx:        ld de, 8
            add hl, de
            ld a, [ld_slot]
            inc a
            ld [ld_slot], a
            ld a, [ld_n]
            dec a
            ld [ld_n], a
            jr nz, .e
            ret
; one level object at HL (X, Y, always active, the entry's address), slot ld_slot
ld_entry:   ld a, [hl+]
            ld [ld_e + 2], a
            ld a, [hl+]
            ld [ld_e + 3], a
            ld a, [hl+]
            ld [ld_e + 4], a
            ld a, [hl+]
            ld [ld_e + 5], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld [ld_p], a
            ld a, [hl+]
            ld [ld_p + 1], a
            ld a, [hl]
            ld [ld_p + 2], a
            ld a, c
            and a
            jr nz, .load                    ; always active
            ld a, T_LOADALL                 ; (test builds: objects in view load too)
            and a
            jr nz, .load
            ld a, [ld_e + 2]                ; X - camera X + 64 < 288: in view
            ld hl, ncam_x
            sub [hl]
            ld l, a
            ld a, [ld_e + 3]
            ld h, a
            ld a, [ncam_x + 1]
            ld d, a
            ld a, h
            sbc d
            ld h, a
            ld de, 64
            add hl, de
            ld de, -288
            add hl, de
            jr c, .load                     ; (>= 288: outside)
            ld a, [ld_e + 4]                ; Y - camera Y + 64 < 280: in view: not now
            ld hl, ncam_y
            sub [hl]
            ld l, a
            ld a, [ld_e + 5]
            ld h, a
            ld a, [ncam_y + 1]
            ld d, a
            ld a, h
            sbc d
            ld h, a
            ld de, 64
            add hl, de
            ld de, -280
            add hl, de
            ret nc
.load:      ld hl, obj_init
            xor a
            call obj_new
            jr c, .bk
            ld hl, 8                        ; (the level's objects: no creator, depth 2)
            add hl, de
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl], 2
            ld a, [ld_slot]                 ; loaded
            ld l, a
            ld h, high(LVLOBJF)
            set 0, [hl]
            ld hl, $2A                      ; +2A the entry's address, +3C the slot
            add hl, de
            ld a, [ld_p]
            ld [hl+], a
            ld a, [ld_p + 1]
            ld [hl+], a
            ld a, [ld_p + 2]
            ld [hl+], a
            ld [hl], 0
            ld hl, $3C
            add hl, de
            ld a, [ld_slot]
            ld [hl], a
.bk:        ld a, [lv_oidx]                 ; (the index's bank again)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret

; ---- InitializeObj (a new level object's first step)
obj_init:   ld a, $3C                       ; +3D = ~+3C
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            cpl
            ld [hl], a
            ld a, $2A                       ; the entry: X, Y
            ld l, a
            ldh a, [oz]
            or l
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
            ld a, $11
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld [hl+], a
            ld a, [t_ent + 2]
            ld [hl+], a
            ld a, [t_ent + 3]
            ld [hl+], a
            inc hl
            xor a
            ld [hl+], a
            ld a, [t_ent + 4]
            ld [hl+], a
            ld a, [t_ent + 5]
            ld [hl], a
            ld a, $2E                       ; +2E, +32: no hit boxes
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld b, 8
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld a, [t_ent]                   ; the structure: ObjectPtrList[id - 1] -> +38
            dec a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, OBJPTRLIST & $FFFF
            add hl, de
            ld b, OBJPTRLIST >> 16
            call ngp_map
            push hl
            ld a, $38
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld d, h
            ld e, l
            pop hl
            ld c, 4
.s:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .s
            ld a, $14                       ; sprite flags $10
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], $10
            call st_read                    ; the structure's 13 bytes -> t_st
            ld a, [t_st + 3]                ; the script (3 bytes)
            ld l, a
            ld a, [t_st + 4]
            ld h, a
            ld a, [t_st + 5]
            ld b, a
            or h
            or l
            jr z, .prg
            call set_script
            ld a, [t_st + 6]                ; the palette (FFFF: none) into slot 0
            ld l, a
            ld a, [t_st + 7]
            ld h, a
            and l
            inc a
            jr z, .pr
            xor a
            call pal_add
.pr:        ld a, $0E                       ; priority $1000
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld [hl+], a
            ld [hl], $10
.prg:       ld a, [t_st]                    ; its own program, by its original address
            ld l, a
            ld a, [t_st + 1]
            ld h, a
            ld a, [t_st + 2]
            ld b, a
            or h
            or l
            jr z, .gen
            call code_find
            jr c, .unp
            jp obj_setprg
.unp:       ld hl, obj_draw                 ; (a program not written yet: drawn only)
            xor a
            jp obj_setprg
.gen:       ld a, [t_st + 12]               ; GenericObjPrgs[id]: load, then the loop with unload
            ld [t_gen], a
            ld a, $3E
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [t_gen]
            ld [hl], a
            call gen_load
            ld hl, gen_loop
            xor a
            jp obj_setprg
; an object whose program is not written yet: shown, nothing else
obj_draw:   call obj_offkill
            call is_on_screen
            ret c
            jp do_sprite_anim
; the structure (+38) -> t_st (16 bytes)
st_read:    ld a, $38
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld d, h
            ld e, l
            call ngp_ld
            call ngp_map
            ld de, t_st
            ld c, 16
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            ret

; the generic loop (InitializeObj loc_39F265): off the 3 x 3 screens: deactivated; hit boxes; the
; unload program; drawn when on screen
gen_loop:   call obj_offkill
            call coll_touch
            call coll_atkby
            jp c, badnik_destroy
            call coll_atkhurt
            ld a, $3E
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            call gen_unload
            call is_on_screen
            ret c
            jp do_sprite_anim

; GenericObjPrgs 1 (sub_39F4D5 / sub_39F4EA): moving at the structure's speed (+0A), left unless the
; level entry's parameter +6 is set (then mirrored, right); 2 (sub_39F505 / sub_39F52E): the same,
; turning at +/- the parameter +7 pixels from the start
gen_load:   cp 1
            jr z, .g1
            cp 2
            ret nz
.g1:        ld a, [t_st + 10]
            ld c, a
            ld a, [t_st + 11]
            ld b, a
            ld a, [t_ent + 6]
            and a
            jr nz, .r
            xor a
            sub c
            ld c, a
            ld a, 0
            sbc b
            ld b, a
            jr .s
.r:         ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            set 7, [hl]
.s:         ld a, $1A
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, [t_gen]
            cp 2
            ret nz
            ld a, [t_ent + 7]               ; +42 = X - p, +44 = X + p
            ld c, a
            ld a, $12
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld a, l
            sub c
            ld e, a
            ld a, h
            sbc 0
            ld d, a
            ld a, $42
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            pop hl
            ld a, l
            add a, c
            ld e, a
            ld a, h
            adc a, 0
            ld d, a
            ld a, $44
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            ret
gen_unload: cp 1
            jr z, obj_addspd
            cp 2
            ret nz
            ld a, $12                       ; X < +42: right; X >= +44: left
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $42
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, e
            sub [hl]
            inc hl
            ld a, d
            sbc [hl]
            jr nc, .a
            ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            set 7, [hl]
            call negx
.a:         ld a, $44
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, e
            sub [hl]
            inc hl
            ld a, d
            sbc [hl]
            jr c, .b
            ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            res 7, [hl]
            call negx
.b:         jp obj_addx
negx:       ld a, $1A
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc [hl]
            ld [hl], a
            ret
; Obj_AddSpeedXY (Y += +1C, X += +1A; 8.8)
obj_addspd: ld a, $1C
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, $15
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            call add_83
obj_addx:   ld a, $1A
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, $11
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
add_83:     ld a, [hl]                      ; [HL] (fraction, 16-bit) += BC (8.8)
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl+], a
            bit 7, b                        ; (the sign: BIT keeps the carry)
            ld a, [hl]
            jr nz, .n
            adc a, 0
            ld [hl], a
            ret
.n:         adc a, $FF
            ld [hl], a
            ret

; ---- off the 3 x 3 screens: deactivated (Obj_OffScrnKill: IsInObjectRange, DeactivateObj)
obj_offkill:
            call obj_blk                    ; |object block - centre block| > 1 (either way)
            ret nc
            call obj_deact
            jp obj_kill
; carry: off range
obj_blk:    ld a, $12                       ; (bounds from obj_load: ob_x0 <= X < ob_x1, unsigned)
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, ob_x0
            call .in
            ret c
            ld a, $16
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, ob_y0
.in:        ld a, [de]                      ; HL < [DE]: carry (out)
            inc de
            ld c, a
            ld a, [de]
            inc de
            ld b, a
            ld a, l
            sub c
            ld a, h
            sbc b
            ret c
            ld a, [de]                      ; HL >= [DE + 2]: carry (out)
            inc de
            ld c, a
            ld a, [de]
            ld b, a
            ld a, l
            sub c
            ld a, h
            sbc b
            ccf
            ret
; A x 192 -> HL (A < 256)
mul192:     ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ret
; the block bounds of the 3 x 3 screens round (ld_sx0, ld_sy0) -> ob_x0 .. ob_y1
ob_bounds:  ld a, [ld_sx0]
            ld hl, ob_x0
            call .b
            ld a, [ld_sy0]
            ld hl, ob_y0
.b:         push hl
            push af
            and a
            jr z, .z
            dec a
            call mul192
            jr .s
.z:         ld hl, 0
.s:         ld b, h
            ld c, l
            pop af
            add a, 2
            call mul192
            ld d, h
            ld e, l
            pop hl
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            ld [hl], e
            inc hl
            ld [hl], d
            ret
; DeactivateObj: its level slot may load again
obj_deact:  ld a, $3C
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            cp $FE
            ret nc
            ld c, a
            ld a, [hl]
            cpl
            cp c
            ret nz
            ld l, c
            ld h, high(LVLOBJF)
            res 0, [hl]
            ret

; IsOnScreen: carry when off (X - camera X + 64 >= 288, or Y - camera Y + 64 >= 280)
is_on_screen:
            ld a, $12
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [ncam_x]
            ld l, a
            ld a, [ncam_x + 1]
            ld h, a
            ld a, e
            sub l
            ld l, a
            ld a, d
            sbc h
            ld h, a
            ld de, 64 - 288
            add hl, de
            ret c
            ld a, $16
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [ncam_y]
            ld l, a
            ld a, [ncam_y + 1]
            ld h, a
            ld a, e
            sub l
            ld l, a
            ld a, d
            sbc h
            ld h, a
            ld de, 64 - 280
            add hl, de
            ret

obj_end:

section wram, $C600
lol:        ds 3
lol_w:      ds 1
lol_h:      ds 1
ncam_x:     ds 2
ncam_y:     ds 2
ld_sx:      ds 1
ld_sy:      ds 1
ld_sy0:     ds 1
ld_sx0:     ds 1
ld_x:       ds 1
ld_cx:      ds 1
ld_cy:      ds 1
ld_p:       ds 3
ld_slot:    ds 1
ld_n:       ds 1
ld_e:       ds 10
t_ent:      ds 10
t_st:       ds 16
t_gen:      ds 1
obj_sp:     ds 2
sprq_n:     ds 1

section hram, $FFE8
oz:         ds 2
oi:         ds 1
dbank:      ds 1

section wram, $C363                 ; (after objs.s's variables; out of the stack's page $C780-$C7FF)
po_a:       ds 3
lv_oidx:    ds 1
ld_cnt:     ds 1
ld_all:     ds 1
ob_x0:      ds 2
ob_x1:      ds 2
ob_y0:      ds 2
ob_y1:      ds 2
po_t:       ds 1
