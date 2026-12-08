; FF2 native engine: black outlines around the portraits on the menu screens (owner, 2026-12-04: a 1 px
; outline to portraits using FF1 and FF3's implementation). Our own code, FF1's rule (gbn ul.s): every
; see-through pixel touching the figure above, below, left or right (not on a diagonal: rounded corners)
; turns black, and so does every see-through pixel inside the figure (the hair's and face's gaps). FF1's
; pictures are sprites with the outline in the background under them; FF2's portraits are background
; cells whose palettes hold three colours and the window's (no room for black), so here the outline is
; the sprite layer over them: per portrait six 8 x 16 sprites (OBJ palette 7 colour 1 black, tiles in
; VRAM bank 1 at 12 k, k = the portrait's place on the screen), made at build time from each portrait
; (build.py ol_tiles). The Color only: the plain Game Boy's and Super Game Boy's windows are black, where
; there is nothing to draw (FF1's rule). While outlines show, sprites are 8 x 16 (four portraits are 24
; sprites) and the hands take two sprites each in OAM 0-9 (ui.s hand_put / handx_at); outlines use OAM
; 10-33. Shown from scr_show; off when the menus hand back to the field, the title or a battle.

OL_PAL     = 7
OL_OAM     = 10             ; the first outline sprite
OL_TILES   = $6000          ; (this bank) 12 portraits x 12 tiles
OL_HAND    = $6900          ; the hand in 8 x 16 order: TL, BL, TR, BR (sprite tiles $7C-$7F)

section hram, $FFD0         ; (free)
ol_on:      ds 1            ; 1 while outlines (and 8 x 16 sprites) are in use
ol_ids:     ds 4            ; the portrait whose outline is in VRAM bank 1 at 12 k ($FF: none)
ol_k:       ds 1
ms_in:      ds 1            ; the main menu's snapshot put back for this drawing (ms_pre)
section hram, $FF9D         ; (free) the main menu's snapshot (ms_save)
ms_val:     ds 1            ;   taken since the boot
ms_ok:      ds 1            ;   the screen shows it (no other drawing since)
ms_on:      ds 1            ;   this drawing is the main menu's (mm_draw; tiles kept: ms_tee)

section hram, $FFDD         ; (free) the gradient lists kept (gq_look)
gq_init:    ds 1            ;   the cache cleared since the boot
gq_vic:     ds 1            ;   the next entry to replace
gq_slot:    ds 1            ;   the entry being filled ($FF: none)

section hram, $FFF8         ; (free) the field's VRAM kept through the menus (fs_save)
fs_ok:      ds 1            ;   in cartridge RAM bank 4
fs_key:     ds 3            ;   its map, x, y
fs_did:     ds 1            ;   map_load: put back (fs_rest)
fs_src:     ds 2            ;   the next byte copied (fs_step)
section hram, $FFD7         ; (free)
fs_ph:      ds 1            ;   0 none, 1 tiles and map, 2 the Color's attributes, 3 done

section bank OL_BANK, $4000
; scr_show (the display list drawn): the outlines of its portraits
ol_show:    ldh a, [is_cgb]
            and a
            ret z
            ld a, [dl_n]                    ; any portrait?
            and a
            jr z, .none
            ld b, a
            ld hl, dl
.f:         ld a, [hl]
            cp 3
            jr z, .some
            ld de, 8
            add hl, de
            dec b
            jr nz, .f
.none:      jp ol_off
.some:      ldh a, [ol_on]
            and a
            jr nz, .on
            call ol_oamclr                  ; (sprites to 8 x 16: every hand and outline off first)
            ld a, $FF
            ld hl, ol_ids
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld hl, OL_HAND
            ld de, $8000 + 16 * $7C
            ld bc, 64
            call vram_copy
            ld a, 1
            ldh [ol_on], a
            ldh a, [rLCDC]
            or 4
            ldh [rLCDC], a
.on:        ld hl, oam_buf + 4 * OL_OAM     ; the outline sprites off, then each portrait's
            ld b, 40 - OL_OAM
            xor a
.cl:        ld [hl+], a
            inc l
            inc l
            inc l
            dec b
            jr nz, .cl
            xor a
            ldh [ol_k], a
            ld a, [dl_n]
            ld b, a
            ld hl, dl
.p:         ld a, [hl]
            cp 3
            jr nz, .pn
            push bc
            push hl
            call ol_one
            pop hl
            pop bc
            ldh a, [ol_k]
            cp 4
            ret z
.pn:        ld de, 8
            add hl, de
            dec b
            jr nz, .p
            ret
; the display list's portrait item at HL: its outline as portrait ol_k
ol_one:     inc hl
            ld a, [hl+]
            add a, a
            add a, a
            add a, a
            add a, 8
            ld d, a                         ; OAM x of its left column
            ld a, [hl+]
            add a, a
            add a, a
            add a, a
            add a, 16
            ld e, a                         ; OAM y of its top
            inc hl
            ld a, [hl]
            and $0F                         ; (status.s's dead / stone bits: the same picture)
            ld c, a
            ldh a, [ol_k]
            add a, low(ol_ids)
            ld l, a
            ld h, $FF
            ld a, [hl]
            cp c
            jr z, .have
            ld [hl], c                      ; its tiles -> VRAM bank 1 at 12 k
            push de
            ld a, c                         ; source: OL_TILES + 192 id
            ld l, a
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
            ld de, OL_TILES
            add hl, de
            push hl
            ldh a, [ol_k]                   ; destination: $8000 + 192 k
            ld l, a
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
            ld de, $8000
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, 1
            ldh [rVBK], a
            ld bc, 192
            call vram_copy
            xor a
            ldh [rVBK], a
            pop de
.have:      ldh a, [ol_k]                   ; its six sprites: OAM OL_OAM + 6 k
            ld b, a
            add a, a
            add a, b
            add a, a                        ; 6 k
            push af
            add a, OL_OAM
            add a, a
            add a, a
            ld l, a
            ld h, high(oam_buf)
            pop af
            add a, a                        ; 12 k: the first tile
            ld c, a
            ld b, 0                         ; sprite s = 2 column + half
.s:         ld a, b
            and 1
            swap a                          ; (16 half)
            add a, e
            ld [hl+], a
            ld a, b
            and $FE
            add a, a
            add a, a                        ; (8 column)
            add a, d
            ld [hl+], a
            ld a, c
            ld [hl+], a
            add a, 2
            ld c, a
            ld a, $08 | OL_PAL              ; (VRAM bank 1)
            ld [hl+], a
            inc b
            ld a, b
            cp 6
            jr nz, .s
            ld hl, ol_k
            inc [hl]
            ret
; outlines off: 8 x 8 sprites again, every hand and outline sprite hidden (the screens draw their
; hands again after scr_show)
ol_off:     ldh a, [ol_on]
            and a
            ret z
            xor a
            ldh [ol_on], a
            ldh a, [rLCDC]
            and $FB
            ldh [rLCDC], a
ol_oamclr:  ld hl, oam_buf
            ld b, 40
            xor a
.c:         ld [hl+], a
            inc l
            inc l
            inc l
            dec b
            jr nz, .c
            ret

; ---- (moved from vwf.s: bank 2 full) the Color's zombie-mode test (FF1's, docs/gb-lessons.md): volume changes inside a note use
; NRx2 = $08 (+1 to the playing volume: no restart, no click). Hardware and accurate emulators do
; it; some emulators ignore it on the Color (mGBA 0.10: the envelopes are lost). A silent note at
; volume 1, its level read back from PCM12 ($FF76), one $08 write, read again: 1 then 2 = zombie
; mode works; 1 then 1 = it does not (volume changes restart the note instead); anything else
; (PCM12 unreadable, as on some Color revisions in double speed): kept as the hardware's rule. The
; two-write step down ($F7, $F8) checked too (else fifteen steps up)
snd_ztest:  xor a
            ldh [$FF25], a                  ; (nothing to the speakers)
            ldh [$FF10], a
            ld a, $80
            ldh [$FF11], a                  ; 50 % duty
            ld a, $18
            ldh [$FF12], a                  ; volume 1, up, no envelope steps
            ld a, $C0
            ldh [$FF13], a
            ld a, $87
            ldh [$FF14], a                  ; frequency $7C0, restart
            call .zwait                     ; (the hardware ignores a write until the envelope
            call .zmax                      ;   clock's first tick, 1/64 s)
            ld d, b                         ; D = the level before
            ld a, $08
            ldh [$FF12], a                  ; zombie: + 1
            call .zmax                      ; B = after
            push bc
            ld hl, $FF12                    ; a step down as two writes: back to 1?
            ld [hl], $F7
            ld [hl], $F8
            call .zmax
            ld a, b
            cp 1
            jr z, .pk
            xor a
            ld [snd_pair], a                ; (no: steps down by fifteen steps up)
.pk:        pop bc
            xor a
            ldh [$FF12], a                  ; (channel 1 off again)
            ld a, $FF
            ldh [$FF25], a
            ld a, d
            cp 1
            ret nz
            ld a, b
            cp 1
            ret nz
            xor a
            ld [snd_zmb], a
            ret
.zwait:     ld de, $4000                    ; (~55 ms at double speed's worst)
.zw:        dec de
            ld a, d
            or e
            jr nz, .zw
            ret
.zmax:      ld bc, 0                        ; B = the highest level of 256 reads
.zr:        ldh a, [$FF76]
            and $0F
            cp b
            jr c, .zn
            ld b, a
.zn:        dec c
            jr nz, .zr
            ret


; ---- the main menu's snapshot (owner, 2026-12-07: menus instant). Opening the menu from the field
; drew it from nothing: 38 frames of black on the Color, 54 on the plain Game Boy (every letter
; plotted, every tile checked and sent). The last main-menu drawing is kept in cartridge RAM bank 2
; (on only around each copy; the boot checks the Game Pak banks its RAM, title.s t_ramchk): the
; tiles it took (MS_IMG + 16 id: each tile vw_take gave it, ms_tee), its cells and attributes, its
; rows' signatures, the tiles' checks and which tiles it used. The next main-menu drawing with a fade
; (from the field, back from a sub-screen) puts that back while the screen is black (ms_rest) and is
; drawn in place on it: rows whose contents did not change keep their tiles (vwf.s vw_skip); the
; rest is drawn as usual and the snapshot is taken again (ms_save). The snapshot stands alone: a
; drawing in between (another screen, the field) never touches it. Kept in high RAM: ms_val (a
; snapshot taken since the boot), ms_ok (the screen shows the snapshot's picture: no other drawing
; since), ms_on (this drawing is the main menu's), ms_in (put back for this drawing).
MS_IMG     = $A000          ; the tiles' pictures (ids $00-$DF)
MS_MAP     = $B000          ; cells, rows 0-17 x columns 0-19
MS_ATR     = MS_MAP + 360   ;   their attributes
MS_SIG     = MS_ATR + 360   ;   sattr columns 28-30 (the rows' signatures)
MS_TS      = MS_SIG + 54    ; tsum
MS_T3      = MS_TS + 2 * T_PRIV ; tsum3
MS_CUR     = MS_T3 + T_PRIV ; vw_cur (28), vw_rid (18), vw_gen
MS_RID     = MS_CUR + 28
MS_GEN     = MS_RID + 18

ms_ron:     ld a, $0A
            ld [$0000], a
            ld a, 2
            ld [$4000], a
            ret
ms_roff:    xor a
            ld [$4000], a
            ld [$0000], a
            ret

; ---- the main menu put back (ms_in) with every row's signature its stored one (vwf.s vw_sgall): each
; cell's last tile back in one pass, as vw_skip / vw_pdo gave them back row by row. Carry: done (vwf.s
; goes on after its row loop); no carry: the rows as usual
ms_fast:    ldh a, [is_cgb]                 ; (plain Game Boy / SGB only: the Color's copy is quick)
            and a
            jr nz, .no
            ld a, [vw_sgu]
            and 3
            jr z, .no
            ld a, [vw_kept]
            and a
            jr z, .no
            ld a, [vw_r1]
            cp 18
            jr nz, .no
            ld a, [vw_r0]
            ld hl, vw_row
            or [hl]
            ld hl, vw_kc
            or [hl]
            ld hl, vw_sgw
            or [hl]
            ld hl, vw_dt1
            or [hl]
            jr nz, .no
            ld hl, vw_sgm                   ; (rows 0-17 all as stored)
            ld a, [hl+]
            and [hl]
            inc hl
            inc a
            jr nz, .no
            ld a, [hl]
            and 3
            cp 3
            jr nz, .no
            ld a, [vw_id]                   ; (each row's first tile: as the loop leaves it)
            ld hl, vw_rid
            ld b, 18
.id:        ld [hl+], a
            dec b
            jr nz, .id
            xor a
            ld [vw_sgr], a
            ld hl, smap
.r:         call sgb_pump
            push hl
            ldh a, [is_cgb]
            and a
            jr z, .d
            di
            ld a, 2
            ldh [rSVBK], a
.d:         ld d, h                         ; DE = the row's cells; last tiles: columns 0-11 at
            ld e, l                         ;   smap + 20, 12-19 at sattr + 20
            ld bc, 20
            add hl, bc
            ld b, 12
.c1:        ld a, [hl+]                     ; (the last tile: the drawing's -> the cell, marked)
            push hl
            ld hl, vw_lo
            cp [hl]
            jr c, .n1
            inc hl
            cp [hl]
            jr nc, .n1
            ld [de], a
            push af
            rrca
            rrca
            rrca
            and $1F
            add a, low(vw_cur)
            ld l, a
            ld a, high(vw_cur)
            adc a, 0
            ld h, a
            pop af
            push hl
            and 7
            add a, low(ms_bits)
            ld l, a
            ld a, high(ms_bits)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            or [hl]
            ld [hl], a
            ldh a, [is_cgb]                 ; (the Color: its attribute from smap_keep's copy, WRAM
            and a                           ;   bank 2 at the cell + $1000)
            jr z, .k1
            ld a, d
            add a, high($1000)
            ld h, a
            ld l, e
            ld l, [hl]
            ld a, d
            add a, high(SATTR_OFS)
            ld h, a
            ld a, l
            ld l, e
            ld [hl], a
.k1:        ld a, [vw_sgr]
            ld [vw_lrow], a
.n1:        pop hl
            inc de
            dec b
            jr nz, .c1
            ld bc, SATTR_OFS - 12
            add hl, bc
            ld b, 8
.c2:        ld a, [hl+]                     ; (the last tile: the drawing's -> the cell, marked)
            push hl
            ld hl, vw_lo
            cp [hl]
            jr c, .n2
            inc hl
            cp [hl]
            jr nc, .n2
            ld [de], a
            push af
            rrca
            rrca
            rrca
            and $1F
            add a, low(vw_cur)
            ld l, a
            ld a, high(vw_cur)
            adc a, 0
            ld h, a
            pop af
            push hl
            and 7
            add a, low(ms_bits)
            ld l, a
            ld a, high(ms_bits)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            or [hl]
            ld [hl], a
            ldh a, [is_cgb]                 ; (the Color: its attribute from smap_keep's copy, WRAM
            and a                           ;   bank 2 at the cell + $1000)
            jr z, .k2
            ld a, d
            add a, high($1000)
            ld h, a
            ld l, e
            ld l, [hl]
            ld a, d
            add a, high(SATTR_OFS)
            ld h, a
            ld a, l
            ld l, e
            ld [hl], a
.k2:        ld a, [vw_sgr]
            ld [vw_lrow], a
.n2:        pop hl
            inc de
            dec b
            jr nz, .c2
            ldh a, [is_cgb]
            and a
            jr z, .e
            ld a, 1
            ldh [rSVBK], a
            ei
.e:         pop hl
            ld bc, 32
            add hl, bc
            ld a, [vw_sgr]
            inc a
            ld [vw_sgr], a
            cp 18
            jr nz, .r
            scf
            ret
.no:        and a
            ret
ms_bits:    db 1, 2, 4, 8, 16, 32, 64, 128

; the LCD off inside a V-Blank (Lot Check), waiting with interrupts on (the music's timer); nothing
; if off already
ms_loff:    ldh a, [rLCDC]
            bit 7, a
            ret z
.v:         di                              ; (in a V-Blank already: now)
            ldh a, [rLY]
            cp 144
            jr c, .n
            cp 153
            jr c, .ok
.n:         ei
            call wait_vbl
            jr .v
.ok:        ldh a, [rLCDC]
            res 7, a
            ldh [rLCDC], a
            xor a                           ; (no V-Blank flag left over for after)
            ld [vbl_done], a
            ei
            ret

; scr_show, a main-menu drawing, the screen dark: put the snapshot back (a drawing with a fade), go on
; in place on it (no other drawing since the last one), or leave it out (ms_on 0)
ms_pre:     xor a
            ldh [ms_in], a
            ld a, [scr_quiet]
            and a
            jr nz, .q
            ldh a, [ms_val]
            and a
            ret z                           ; (none yet: drawn whole, taken after)
            call ms_rest
            ld a, 1
            ldh [ms_in], a
            ret
.q:         ldh a, [ms_ok]
            and a
            ret nz
            xor a
            ldh [ms_on], a
            ret

; 18 rows of 20 cells: HL = the screen's (rows of 32), DE = the snapshot's (rows of 20); B = 1: to the
; snapshot, 0: from it
ms_rows:    ld c, 18
.r:         push bc
            push hl
            ld c, 20
.c:         bit 0, b
            jr z, .f
            ld a, [hl+]
            ld [de], a
            jr .n
.f:         ld a, [de]
            ld [hl+], a
.n:         inc de
            dec c
            jr nz, .c
            pop hl
            ld bc, 32
            add hl, bc
            pop bc
            dec c
            jr nz, .r
            ret

; the drawing just made, as the snapshot (vw_render's view: before the outlines and gradient)
ms_save:    call ms_ron
            ld hl, smap
            ld de, MS_MAP
            ld b, 1
            call ms_rows
            ld hl, sattr
            ld de, MS_ATR
            ld b, 1
            call ms_rows
            ld hl, sattr + 28               ; the signatures
            ld de, MS_SIG
            ld c, 18
.sg:        ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, l
            add a, 29
            ld l, a
            jr nc, .s1
            inc h
.s1:        dec c
            jr nz, .sg
            ld hl, tsum
            ld de, MS_TS
            ld bc, 2 * T_PRIV
            call memcpy
            ld hl, tsum3
            ld de, MS_T3
            ld bc, T_PRIV
            call memcpy
            ld hl, vw_cur
            ld de, MS_CUR
            ld bc, 28
            call memcpy
            ld hl, vw_rid
            ld de, MS_RID
            ld bc, 18
            call memcpy
            ld a, [vw_gen]
            ld [MS_GEN], a
            call ms_roff
            ld a, 1
            ldh [ms_val], a
            ldh [ms_ok], a
            xor a
            ldh [ms_on], a
            ret

; the snapshot back, as the last drawing: its tiles to VRAM, its cells as the old cells scr_new keeps
; (vwf.s vw_old_at: columns 0-11 in smap's 20-31, 12-19 in sattr's 20-27; the Color's attributes in
; WRAM bank 2 at sattr + $D00), its signatures, checks and tiles in use; the other tiles' checks
; unknown (the field drew over them)
ms_rest:    call ms_ron
            ldh a, [is_cgb]                 ; (the Color: all 224 tiles by H-Blank DMA, ids $00-$7F
            and a                           ;   now, $80-$DF after; the CPU meanwhile on the rest;
            jr z, .t00                      ;   the ones not the snapshot's are unknown anyway)
            ld a, high(MS_IMG)
            ld b, $10
            ld c, $7F
            call .dma
            jr .t0
.t00:       ld a, [fade_lv]                 ; (the plain Game Boy white, the Super Game Boy masked:
            cp 4                            ;   the LCD off meanwhile, each tile copied at once
            call nc, ms_loff                ;   instead of a few bytes an H-Blank)
.t0:        ld c, 0                         ; tiles: each one the snapshot used
.t:         call sgb_pump                   ; (a Super Game Boy: the menus' packets meanwhile)
            push bc
            ld a, c
            srl a
            srl a
            srl a
            ld e, a
            ld d, 0
            ld hl, MS_CUR
            add hl, de
            ld a, c
            and 7
            ld b, a
            ld a, [hl]
            inc b
.tb:        rrca
            dec b
            jr nz, .tb
            jr nc, .tn
            ld a, c                         ; HL = MS_IMG + 16 id, DE = its VRAM
            swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            push hl
            ld de, MS_IMG
            add hl, de
            pop de
            ld a, c
            cp $80
            jr c, .lo
            ld a, d
            add a, high($8800 - $800)
            ld d, a
            jr .cp
.lo:        ld a, d
            add a, high($9000)
            ld d, a
.cp:        ldh a, [is_cgb]
            and a
            jr nz, .tx
            ldh a, [rLCDC]                  ; (the LCD off: 16 bytes straight, tiles 16-aligned)
            bit 7, a
            jr z, .c16
            ld bc, 16
            call vram_copy
            jr .tx
.c16:
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            jr .tx
.tn:        ld hl, tsum                     ; (not the snapshot's: unknown)
            ld b, 0
            add hl, bc
            add hl, bc
            xor a
            ld [hl+], a
            ld [hl], a
            pop bc
            push bc
            jr .tz
.tx:        pop bc
            push bc
            ld hl, MS_TS                    ; (the snapshot's: its check)
            ld b, 0
            add hl, bc
            add hl, bc
            ld e, l
            ld d, h
            ld hl, tsum
            add hl, bc
            add hl, bc
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl], a
            ld hl, MS_T3
            add hl, bc
            ld a, [hl]
            ld hl, tsum3
            add hl, bc
            ld [hl], a
.tz:        pop bc
            inc c
            ld a, c
            cp T_PRIV
            jp nz, .t
            ldh a, [is_cgb]
            and a
            jr z, .t1
            call .dw
            ld a, high(MS_IMG) + 8
            ld b, $08
            ld c, $5F
            call .dma
.t1:        ld de, MS_MAP                   ; the old cells
            ld hl, smap + 20
            ld c, 18
.om:        push bc
            push hl
            ld b, 12
.o1:        ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .o1
            ld bc, SATTR_OFS - 12           ; (sattr's 20-27)
            add hl, bc
            ld b, 8
.o2:        ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .o2
            pop hl
            ld bc, 32
            add hl, bc
            pop bc
            dec c
            jr nz, .om
            ldh a, [is_cgb]                 ; (the Color: the old attributes)
            and a
            jr z, .na
            ld hl, sattr + $D00
            ld de, MS_ATR
            ld c, 18
.ar:        push bc
            push hl
            ld b, 20
.a1:        ld a, [de]
            inc de
            ld c, a
            di
            ld a, 2
            ldh [rSVBK], a
            ld [hl], c
            ld a, 1
            ldh [rSVBK], a
            ei
            inc hl
            dec b
            jr nz, .a1
            pop hl
            ld bc, 32
            add hl, bc
            pop bc
            dec c
            jr nz, .ar
.na:        ld hl, sattr + 28               ; the signatures
            ld de, MS_SIG
            ld c, 18
.sg:        ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, l
            add a, 29
            ld l, a
            jr nc, .s1
            inc h
.s1:        dec c
            jr nz, .sg
            ld hl, MS_CUR
            ld de, vw_cur
            ld bc, 28
            call memcpy
            ld hl, MS_RID
            ld de, vw_rid
            ld bc, 18
            call memcpy
            ld a, [MS_GEN]
            ld [vw_gen], a
            ldh a, [is_cgb]
            and a
            call nz, .dw
            jp ms_roff                      ; (the LCD off still: scr_show switches it on, built)
.dma:       ldh [rHDMA1], a                 ; A = the source's high byte, B the VRAM offset's,
            xor a                           ;   C = blocks - 1: H-Blank DMA started
            ldh [rHDMA2], a
            ld a, b
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, c
            or $80
            ldh [rHDMA5], a
            ret
.dw:        ldh a, [rHDMA5]                 ; (until it is done: $FF; the Color only)
            inc a
            jr nz, .dw
            ret

; (moved from vwf.s: bank 2 full)
; ---- the Color's LCD colours (FF1's correction, src/cc.s there; Config: Default, GBC Corrected, GBA
; Corrected): each channel through the mode's curve (GBC deepens the mid-tones its panel washes out,
; GBA lifts them for its darker screen), then the saturation raised (GBC by half the distance from the
; channels' grey, GBA by a quarter). pal_upd runs it over the faded palettes (pal_out), grad.s over the
; gradient's ramp
cc_pal:     ld hl, pal_out
            ld b, 64
; B colours at HL corrected in place
cc_run:     ld a, [hl+]
            ld e, a
            ld a, [hl-]
            ld d, a
            push hl
            push bc
            call cc_fix
            pop bc
            pop hl
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            dec b
            jr nz, cc_run
            ret
cc_ramp:    ld hl, gr_ramp
            ld b, 32
            ld a, [CF_LCD]
            and a
            ret z
            jr cc_run
; DE = an RGB555 colour -> DE corrected (CF_LCD 1 / 2)
cc_fix:     ld a, [CF_LCD]
            and a
            ret z
            cp 3
            ret nc
            dec a
            swap a
            add a, a                        ; 32 (mode - 1)
            ld c, a
            ld a, e                         ; red
            and 31
            call .lut
            ld [cc_rgb], a
            ld a, d                         ; green: E bits 5-7, D bits 0-1
            and 3
            ld b, a
            ld a, e
            swap a
            rrca
            and 7
            ld e, a
            ld a, b
            add a, a
            add a, a
            add a, a
            or e
            call .lut
            ld [cc_rgb + 1], a
            ld a, d                         ; blue
            rrca
            rrca
            and 31
            call .lut
            ld [cc_rgb + 2], a
            ld hl, cc_rgb                   ; the grey: (r + g + b) / 3
            ld a, [hl+]
            add a, [hl]
            inc hl
            add a, [hl]
            ld b, 0
.d3:        sub 3
            jr c, .dx
            inc b
            jr .d3
.dx:        ld hl, cc_rgb                   ; each channel: c + (c - grey) / 2 (GBC) or / 4 (GBA)
            ld e, 3
.s:         ld a, [hl]
            sub b
            sra a
            ld d, a
            ld a, c
            and a
            ld a, d
            jr z, .k
            sra a
.k:         add a, [hl]
            bit 7, a
            jr z, .pz
            xor a
.pz:        cp 32
            jr c, .w
            ld a, 31
.w:         ld [hl+], a
            dec e
            jr nz, .s
            ld a, [cc_rgb + 1]              ; packed again
            ld b, a
            swap a
            add a, a
            and $E0
            ld e, a
            ld a, [cc_rgb]
            or e
            ld e, a
            ld a, b
            rrca
            rrca
            rrca
            and 3
            ld d, a
            ld a, [cc_rgb + 2]
            add a, a
            add a, a
            or d
            ld d, a
            ret
.lut:       push hl                         ; A = cc_lut[mode][A]
            add a, c
            ld l, a
            ld h, 0
            push de
            ld de, cc_lut
            add hl, de
            pop de
            ld a, [hl]
            pop hl
            ret
cc_lut:     db 0, 0, 1, 2, 2, 3, 4, 5, 6, 7, 8, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21, 23, 24, 25, 26, 27, 29, 30, 31
            db 0, 3, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 20, 21, 22, 23, 24, 24, 25, 26, 27, 27, 28, 29, 30, 30, 31

; ---- the gradient's line lists kept (the Color): grad.s gr_build makes the same list from the same
; records (gw_s, after gr_recs) and ramp, so the last GQ_N lists are kept in cartridge RAM bank 3 with
; those inputs and taken back when they match (64k instructions a list). Entry (GQ_SZ bytes): $A5,
; check (2), key length, list length (2); key from +$10 (the records, their count, the ramp's 64
; bytes); the list from +$100. Cleared once after each boot (gq_init)
GQ_N       = 8
GQ_SZ      = $400
GQ_KEY     = $10
GQ_LIST    = $100
gq_ron:     ld a, $0A
            ld [$0000], a
            ld a, 3
            ld [$4000], a
            ret
; -> carry: the list for these records is in the page not shown (gr_next set); NC: none (its key
; written into the entry to fill: gq_store after the list is made)
gq_look:    ld a, [ram_nb]                  ; (bank 3 missing: never kept, NC)
            cp 4
            jr nc, .ram
            ld a, $FF
            ldh [gq_slot], a
            and a
            ret
.ram:       call gq_ron
            ldh a, [gq_init]
            and a
            jr nz, .i
            ld hl, $A000
            ld b, GQ_N
.c:         ld [hl], a
            ld a, h
            add a, high(GQ_SZ)
            ld h, a
            xor a
            dec b
            jr nz, .c
            inc a
            ldh [gq_init], a
.i:         call gq_sum                     ; DE: the key's check, B its length
            ld hl, $A000
            ld c, GQ_N
.e:         ld a, [hl+]
            cp $A5
            jr nz, .en
            ld a, [hl+]
            cp e
            jr nz, .en1
            ld a, [hl+]
            cp d
            jr nz, .en2
            ld a, [hl]
            cp b
            jr nz, .en2
            push bc
            push de
            push hl
            call gq_cmp
            pop hl
            pop de
            pop bc
            jr z, .hit
.en2:       dec hl
.en1:       dec hl
.en:        dec hl
            ld a, h
            add a, high(GQ_SZ)
            ld h, a
            dec c
            jr nz, .e
            ldh a, [gq_vic]                 ; none: the key into the next entry
            ldh [gq_slot], a
            inc a
            and GQ_N - 1
            ldh [gq_vic], a
            call gq_ent
            xor a
            ld [hl+], a                     ; (not valid until gq_store)
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, b
            ld [hl], a
            ld a, l
            and $F0
            add a, GQ_KEY
            ld l, a
            ld d, h
            ld e, l
            ld hl, gw_s
            ld a, [gr_rn]
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, c                        ; (9 bytes a record)
            ld c, a
            call .cp
            ld a, [gr_rn]
            ld [de], a
            inc de
            ld hl, gr_ramp
            ld c, 64
            call .cp
            call ms_roff
            and a
            ret
.cp:        ld a, c
            and a
            ret z
.cl:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .cl
            ret
.hit:       ld a, l                         ; HL = the entry + 3
            and $F0
            ld l, a
            inc l
            inc l
            inc l
            inc l
            ld a, [hl+]                     ; the list's length
            ld c, a
            ld b, [hl]
            ld l, low(GQ_LIST)
            inc h
            ld a, [gr_cur]                  ; into the page not shown
            cp GR_BUF_A
            ld a, GR_BUF_A
            jr nz, .pg
            ld a, GR_BUF_B
.pg:        ld [gr_next], a
            ld d, a
            ld e, 0
.hl:        ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .hl
            ld a, $FF
            ldh [gq_slot], a
            call ms_roff
            scf
            ret
; HL = entry gq_slot's start
gq_ent:     ldh a, [gq_slot]
            add a, a
            add a, a
            add a, high($A000)
            ld h, a
            ld l, 0
            ret
; the key (records, count, ramp) -> DE its check, B its length
gq_sum:     ld de, 0
            ld a, [gr_rn]
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, c
            ld c, a
            add a, 65
            ld b, a
            ld hl, gw_s
            call .s
            ld a, [gr_rn]
            call .b
            ld hl, gr_ramp
            ld c, 64
.s:         ld a, c
            and a
            ret z
.sl:        ld a, [hl+]
            call .b
            dec c
            jr nz, .sl
            ret
.b:         xor e                           ; (DE rotated left, the byte added)
            ld e, a
            sla e
            rl d
            jr nc, .b1
            inc e
.b1:        ret
; Z when the key at entry HL & $FFF0 + GQ_KEY equals the records', count's and ramp's
gq_cmp:     ld a, l
            and $F0
            add a, GQ_KEY
            ld l, a
            ld de, gw_s
            ld a, [gr_rn]
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, c
            ld c, a
            call .c
            ret nz
            ld a, [gr_rn]
            cp [hl]
            ret nz
            inc hl
            ld de, gr_ramp
            ld c, 64
.c:         ld a, c
            and a
            ret z
.cl:        ld a, [de]
            cp [hl]
            ret nz
            inc de
            inc hl
            dec c
            jr nz, .cl
            ret
; the list just made (page gr_next, DE at its $FF) into entry gq_slot, made valid
gq_store:   ldh a, [gq_slot]
            cp $FF
            ret z
            ld a, [ram_nb]                  ; (bank 3 missing: never written)
            cp 4
            ret c
            push de
            call gq_ron
            pop de
            inc de                          ; length = DE + 1 - the page
            ld a, [gr_next]
            ld b, a
            ld a, d
            sub b
            ld b, a
            ld c, e
            call gq_ent
            ld l, 4
            ld a, c
            ld [hl+], a
            ld a, b
            ld [hl], a
            push hl
            ld l, low(GQ_LIST)
            inc h
            ld a, [gr_next]
            ld d, a
            ld e, 0
.c:         ld a, [de]
            ld [hl+], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .c
            pop hl
            ld l, 0
            ld [hl], $A5
            ld a, $FF
            ldh [gq_slot], a
            jp ms_roff

; ---- the field's VRAM kept through the menus: tiles $8000-$97FF and the BG map $9800-$9BFF (the Color:
; also its attributes, VRAM bank 1) copied to cartridge RAM bank 1 while the field fades out (fs_step:
; a few bytes in each line's H-Blank and OAM search, the frame's lines 0-135 each fade frame), the rest
; once it is dark (fs_save: the plain Game Boy / Super Game Boy with the LCD off from a V-Blank, the
; screen white or masked; the Color on in the same way, the screen black). Back on the same map with the
; party where it was (map_load: fs_rest), copied back (the LCD off again / H-Blank DMA), and the tile
; set, people's graphics, shared tiles and rows not made again (fs_did)
FS_BANK     equ 1                       ; (needs ram_nb 2: fs_init)
FS_END      equ $9C                         ; (the source's end: high byte)

; from fld_input, the menus asked for: the copy begins with the fade (not on the world map, nor while
; the place name's banner shows: its split would wait for the copy's lines)
fs_init:    xor a
            ldh [fs_ok], a
            ldh [fs_ph], a
            ld a, [bn_on]
            and a
            ret nz
            ld a, [ram_nb]                  ; (a Game Pak with fewer RAM banks: the map is loaded again)
            cp FS_BANK + 1
            ret c
            xor a
            ldh [fs_src], a
            ld a, $80
            ldh [fs_src + 1], a
            ld a, 1
            ldh [fs_ph], a
            ret
; (fld_fadeout, after each V-Blank: lines 0-135 of this frame)
fs_step:    ldh a, [fs_ph]
            and a
            ret z
            cp 3
            ret z
            ldh a, [is_cgb]                 ; (the plain Game Boy white already: the rest at once,
            ld hl, sgb_on                   ;   the LCD off; not the Super Game Boy: its mask comes
            or [hl]                         ;   by packet)
            jr nz, .nw
            ld a, [fade_lv]                 ; (level 3: every shade white already)
            cp 3
            jr nc, fs_rest4
.nw:        ld a, $0A
            ld [$0000], a
            ld a, FS_BANK
            ld [$4000], a
            ldh a, [fs_src]
            ld l, a
            ldh a, [fs_src + 1]
            ld h, a
            ld c, low(rSTAT)
            ld b, 0                         ; (B: lines copied in this call)
.ln:        ldh a, [fs_ph]                  ; DE = the copy's place: + $2000 (bank 1: + $2400)
            cp 1
            ld a, $20
            jr z, .o0
            ld a, $24
.o0:        add a, h
            ld d, a
            ld e, l
            ldh a, [rLY]
            cp 136
            jr c, .hb
            cp 145                          ; (the V-Blank, its handler done: 16 at a time; else
            jr c, .wt                       ;   wait: up to line 135 once, then the frame is over)
            cp 152
            jr c, .vb
.wt:        bit 0, b
            jr z, .ln
            jr .out
.vb:        di
            ldh a, [is_cgb]
            and a
            jr z, .v0
            ldh a, [fs_ph]
            dec a
            ldh [rVBK], a
.v0:
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ldh a, [is_cgb]
            and a
            jr z, .v1
            xor a
            ldh [rVBK], a
.v1:        ei
            jr .nx
.hb:        ld b, 1
.m3:        ldh a, [c]                      ; (a line's drawing, then its H-Blank: with the OAM search
            and 3                           ;   after it, at least 41 cycles with 10 sprites on the
            cp 3                            ;   line, 82 in double speed)
            jr nz, .m3
            di
            ldh a, [c]
            and 3
            cp 3
            jr nz, .rt
            ldh a, [is_cgb]
            and a
            jr nz, .c
.m0:        ldh a, [c]
            bit 1, a
            jr nz, .m0
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ei
            jr .nx
.c:         ldh a, [fs_ph]
            cp 1
            jr z, .m1
            ld a, 1
            ldh [rVBK], a
.m1:        ldh a, [c]
            bit 1, a
            jr nz, .m1
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            xor a
            ldh [rVBK], a
            ei
.nx:        ld a, h
            cp FS_END
            jr nz, .ln
            ld h, $98                       ; (the BG map's end: the Color its attributes next, else
            ldh a, [is_cgb]                 ;   done)
            and a
            ldh a, [fs_ph]
            jr z, .dm
            inc a
            jr .ph
.dm:        ld a, 3
.ph:        ldh [fs_ph], a
            cp 3
            jr nz, .ln
.out:       ld a, l
            ldh [fs_src], a
            ld a, h
            ldh [fs_src + 1], a
            xor a
            ld [$4000], a
            ld [$0000], a
            ret
.rt:        ei
            jr .m3
; (fld_input, the field faded out: the copy finished, kept for map_load)
fs_save:    ldh a, [fs_ph]
            and a
            ret z
            cp 3
            jr z, .k
            ldh a, [is_cgb]
            and a
            jr z, .d
.cl:        call fs_step                    ; (the Color: as in the fade, the screen black)
            ldh a, [fs_ph]
            cp 3
            jr nz, .cl
            jr .k
.d:         call fs_rest4
.k:         xor a
            ldh [fs_ph], a
            ld a, [f_map]
            ldh [fs_key], a
            ld a, [f_x]
            ldh [fs_key + 1], a
            ld a, [f_y]
            ldh [fs_key + 2], a
            ld a, [f_wld]                   ; (1 a map, 2 the world map)
            inc a
            ldh [fs_ok], a
            ldh a, [is_cgb]                 ; (the plain Game Boy white, the Super Game Boy masked:
            and a                           ;   the LCD off until the menu is built, its loads at full
            ret nz                          ;   speed; scr_show switches it on)
            ld a, [fade_lv]
            cp 4
            ret c
            jp ms_loff
fs_rest4:   call fs_loff                    ; (the plain Game Boy: the rest with the LCD off)
            ldh a, [fs_src]
            ld l, a
            ldh a, [fs_src + 1]
            ld h, a
            ld a, h
            add a, $20
            ld d, a
            ld e, l
            ld a, l                         ; (to the page's end 4 at a time, then whole pages)
            and a
            jr z, .pg
.r:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            jr nz, .r
            inc d
.pg:        ld a, h
            cp FS_END
            jr z, .e
.c:
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            jr nz, .c
            inc d
            jr .pg
.e:         ld a, 3
            ldh [fs_ph], a
            jp fs_lon
fs_rest:    xor a
            ldh [fs_did], a
            ldh a, [fs_ok]
            and a
            ret z
            dec a
            ld b, a
            xor a
            ldh [fs_ok], a
            ld a, [f_wld]
            cp b
            ret nz
            ld a, [f_map]
            ld b, a
            ldh a, [fs_key]
            cp b
            ret nz
            ld a, [f_x]
            ld b, a
            ldh a, [fs_key + 1]
            cp b
            ret nz
            ld a, [f_y]
            ld b, a
            ldh a, [fs_key + 2]
            cp b
            ret nz
            ldh a, [is_cgb]
            and a
            jr z, .d
            ld a, $0A                       ; (the Color: H-Blank DMA, the screen black)
            ld [$0000], a
            ld a, FS_BANK
            ld [$4000], a
            ld hl, $A000
            ld de, $8000
            ld bc, $1C00
            call vram_copy
            ld a, 1
            ldh [rVBK], a
            ld hl, $BC00
            ld de, $9800
            ld bc, $0400
            call vram_copy
            xor a
            ldh [rVBK], a
            ld [$4000], a
            ld [$0000], a
            jr .y
.d:         call fs_loff
            ld hl, $A000
            ld de, $8000
            ld b, 28
.c:
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            jr nz, .c
            inc d
            call sgb_pump                   ; (a Super Game Boy: the map's colours meanwhile)
            dec b
            jr nz, .c
            call fs_lon
.y:         ld a, 1
            ldh [fs_did], a
            ret
; the LCD off at line 144 itself (Lot Check), cartridge RAM bank 4 on; fs_lon: back
fs_loff:    di
.w:         ldh a, [rLY]                    ; (in a V-Blank already: now)
            cp 144
            jr c, .w
            cp 153
            jr nc, .w
            ldh a, [rLCDC]
            res 7, a
            ldh [rLCDC], a
            ei
            ld a, $0A
            ld [$0000], a
            ld a, FS_BANK
            ld [$4000], a
            ret
fs_lon:     xor a
            ld [$4000], a
            ld [$0000], a
            ldh a, [rLCDC]
            set 7, a
            ldh [rLCDC], a
            ret

; ---- the field's place-name banner (FF1's rule; ol.s's bank: vwf.s's bank 2 is full): entering a map of a place other than the last one
; named (the Words screen's map -> place table, kwmem.py), its name centred in a 3-row window at the top
; for 150 frames; the window layer from line 0, cut at line 24 (core.s gr_frame / stat_isr)
bn_check:   ld a, [f_wld]
            and a
            jr z, .t
            xor a                           ; (the world map: the next place is named again)
            ld [bn_last], a
            ret
.t:         ld a, [f_map]
            ld l, a
            ld h, 0
            ld de, KM_BASE + 96
            add hl, de
            ld a, TALK_BANK
            call far_byte
            and a
            ret z
            ld hl, bn_last
            cp [hl]
            ret z
            ld [hl], a
            ld l, a                         ; the name -> str_buf
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, KM_PLACES - 32
            add hl, de
            ld de, str_buf
            ld bc, 24
            ld a, TALK_BANK
            call far_copy
            ld hl, smap + 32 * 11           ; rows 11-13 built (the dialogue's rows and tiles)
            ld c, 3
            call smap_keep
            xor a
            ld [wl_n], a
            ld [dl_n], a
            ld [vw_lim], a
            ld a, low(heap)
            ld [heap_p], a
            ld a, high(heap)
            ld [heap_p + 1], a
            ld bc, 0 * 256 + 11
            ld de, 20 * 256 + 3
            call fcall
            db UI_BANK
            dw win
            ld hl, UG_GLYPH                 ; centred: x = (160 - width) / 2 (the regular letters)
            ld a, l
            ld [vw_fnt], a
            ld a, h
            ld [vw_fnt + 1], a
            ld hl, str_buf
            call fcall
            db UIGFX_BANK
            dw vw_width
            ld b, a
            ld a, 160
            sub b
            srl a
            ld b, a
            ld c, 12
            ld hl, str_buf
            xor a                           ; (S_WHITE)
            call fcall
            db UI_BANK
            dw tx
            ld a, $80
            ld [vw_base], a
            ld a, 11
            ld [vw_from], a
            call fcall
            db UIGFX_BANK
            dw vw_render
            xor a
            ld [vw_from], a
            ld [vw_base], a
            ld a, 11
            call fcall
            db UIGFX_BANK
            dw ty_mrow
            ld a, 12
            call fcall
            db UIGFX_BANK
            dw ty_mrow
            ld a, 13
            call fcall
            db UIGFX_BANK
            dw ty_mrow
            ld a, 150
            ld [bn_t], a
            ld a, 71                        ; (sprites above line 24 hidden: NES y 71)
            ld [f_wbot], a
            ld a, 1
            ld [bn_on], a
            xor a
            ldh [rWY], a
            ld a, 7
            ldh [rWX], a
            ldh a, [rLCDC]
            or $60
            ldh [rLCDC], a
            ret
