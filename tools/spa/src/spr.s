section bank 0, coll_end
; ---- Sonic Pocket Adventure for Game Boy Color: sprites. OAM from a shadow at $C000 by DMA in the
; V-Blank; Sonics frame (tools/spa/sonic.py: 8x16 sprites, OBJ palettes 0-3) uploaded to VRAM bank 1
; tiles 0-25 by DMA when it changes, in the same V-Blank as the OAM that shows it.

OAMBUF     = $C000

; the OAM DMA routine, copied to HRAM
oam_init:   ld hl, .code
            ld de, hram_dma
            ld b, .end - .code
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            ld a, 1                         ; OBJ palettes 0-3: Sonics (bank 1 tables)
            ld [MBC5_BANKL], a
            ld a, $80
            ldh [rOCPS], a
            ld hl, T_OBJPAL
            ld b, 32
.p:         ld a, [hl+]
            ldh [rOCPD], a
            dec b
            jr nz, .p
            ld a, $FF
            ld [spr_cur], a
            ld [spr_cur + 1], a
            ret
.code:      ld a, high(OAMBUF)
            ldh [rDMA], a
            ld a, 40
.w:         dec a
            jr nz, .w
            ret
.end:

; in the V-Blank: the frames tiles when they changed
spr_upload: ld a, [spr_pend]
            and a
            ret z
            ldh a, [rLY]                    ; (only in the V-Blank, with room)
            cp 144
            ret c
            cp 151
            ret nc
            ldh a, [rHDMA5]                 ; (an H-Blank copy still running: a general DMA
            bit 7, a                        ;   would stop it instead; next V-Blank)
            ret z
            xor a
            ld [spr_pend], a
            ld a, [spr_n]                   ; (no sprites: nothing; 2 x 0 - 1 would start a 2 KB
            and a                           ;   H-Blank copy)
            ret z
            ld a, 1
            ldh [rVBK], a
            ld a, [spr_tb]
            ld [MBC5_BANKL], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, [spr_ta + 1]
            ldh [rHDMA1], a
            ld a, [spr_ta]
            ldh [rHDMA2], a
            ld a, $80
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, [spr_n]
            add a, a
            dec a
            ldh [rHDMA5], a
            call dma_wait
            ei
            xor a
            ldh [rVBK], a
            ret

; the OAM shadow: Sonic (plr_spr) at his screen position, the rest hidden
spr_build:  ld a, [plr_spr + 1]
            and $3F
            ld b, a
            ld a, [plr_spr]
            ld c, a                         ; BC = the frame
            ld a, [spr_cur]
            cp c
            jr nz, .new
            ld a, [spr_cur + 1]
            cp b
            jr z, .old
.new:       ld a, c
            ld [spr_cur], a
            ld a, b
            ld [spr_cur + 1], a
            ld a, SPR_BANK
            ld [MBC5_BANKL], a
            ld h, $40 >> 2                  ; directory: $4000 + 4 id
            ld l, c
            add hl, hl
            add hl, hl
            ld a, [hl+]
            add a, SPR_BANK + 1
            ld [spr_tb], a
            ld a, [hl+]
            ld [spr_ta], a
            ld a, [hl+]
            ld [spr_ta + 1], a
            ld a, [hl]
            ld [spr_n], a
            and a
            jr z, .old
            ld a, 1
            ld [spr_pend], a
.old:       ld a, [P_X]                     ; screen position: sx = X - cam_x,
            ld hl, cam_x                    ;   sy = (height - 1 - Y) - cam_y
            sub [hl]
            ld [spr_sx], a
            ld a, [P_X + 1]
            inc hl
            sbc [hl]
            ld [spr_sx + 1], a
            ld a, [lv_h]
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            dec hl
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld [spr_sy], a
            ld a, h
            sbc d
            ld [spr_sy + 1], a
            ld de, OAMBUF                   ; the HUD's entries first (ospr.s hud_go)
            ld a, [hud_on]
            and a
            jr z, .nhud
            ld b, a
            ld hl, HUDOAM
.hc:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .hc
.nhud:      ld a, [spr_n]
            and a
            jr z, .hide
            ld b, a
            ld a, SPR_BANK
            ld [MBC5_BANKL], a
            ld a, [spr_cur]                 ; the entries: $4300 + 2 id
            ld l, a
            ld h, 0
            add hl, hl
            ld bc, $4300
            add hl, bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            xor a
            ldh [t_tile], a
.e:         ld a, [hl+]                     ; dy (V flip: -(dy + 16))
            ld c, a
            ld a, [plr_spr + 1]
            bit 6, a
            ld a, c
            jr z, .dy
            add a, 16
            cpl
            inc a
.dy:        push hl                         ; y = sy + dy + 16 (16 bits): on screen?
            ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [spr_sy]
            add a, c
            ld l, a
            ld a, [spr_sy + 1]
            adc a, b
            ld h, a
            ld bc, 16
            add hl, bc
            ld a, h
            and a
            jr nz, .skip
            ld a, l
            cp 160
            jr nc, .skip
            and a
            jr z, .skip
            ldh [t_oy], a
            pop hl
            push hl
            ld a, [hl]                      ; dx (H flip: -(dx + 8))
            ld c, a
            ld a, [plr_spr + 1]
            bit 7, a
            ld a, c
            jr z, .dx
            add a, 8
            cpl
            inc a
.dx:        ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [spr_sx]
            add a, c
            ld l, a
            ld a, [spr_sx + 1]
            adc a, b
            ld h, a
            ld bc, 8
            add hl, bc
            ld a, h
            and a
            jr nz, .skip
            ld a, l
            cp 168
            jr nc, .skip
            and a
            jr z, .skip
            ld c, a
            ldh a, [t_oy]
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            inc de
            ldh a, [t_tile]
            ld [de], a
            inc de
            pop hl
            push hl
            inc hl
            ld a, [plr_spr + 1]             ; attribute: palette, VRAM bank 1, flips
            bit 7, a
            ld a, [hl]
            jr z, .nh
            or $20
.nh:        ld c, a
            ld a, [plr_spr + 1]
            bit 6, a
            ld a, c
            jr z, .nv
            or $40
.nv:        or $08
            ld [de], a
            inc de
.skip:      pop hl
            inc hl
            inc hl
            ldh a, [t_tile]
            add a, 2
            ldh [t_tile], a
            ld a, [spr_n]
            ld b, a
            ldh a, [t_tile]
            srl a
            cp b
            jp c, .e
.hide:      call spr_objs                   ; the objects' sprites
.hide2:     ld a, e                         ; the rest hidden
            cp 160
            ret nc
            xor a
            ld [de], a
            inc de
            inc de
            inc de
            inc de
            jr .hide2

spr_end:

section wram, $C4C0
spr_cur:    ds 2
spr_pend:   ds 1
spr_tb:     ds 1
spr_ta:     ds 2
spr_n:      ds 1
spr_sx:     ds 2
spr_sy:     ds 2

section hram, $FFC0
t_tile:     ds 1
t_oy:       ds 1
hram_dma:   ds 12
