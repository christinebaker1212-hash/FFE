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

