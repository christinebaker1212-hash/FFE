section bank 0, coll_end
; ---- Sonic Pocket Adventure for Game Boy Color: sprites. OAM from a shadow at $C000 by DMA in the
; V-Blank; Sonics frame (tools/spa/sonic.py: 8x16 sprites, OBJ palettes 0-3) uploaded to VRAM bank 1
; tiles 0-25 by DMA when it changes, in the same V-Blank as the OAM that shows it.


; the OAM DMA routine into HRAM, the OAM shadows cleared, Sonic's palettes (tails.s oam_init_b: the fixed bank's room)
oam_init:   ld hl, oam_init_b
            ld a, OBJ2B
            jp far_call

; in the V-Blank: the frames tiles when they changed
spr_upload: ld a, [spr_pend]                ; (1: due; 2: held, the OAM on the screen still shows the tiles
            dec a                           ;   there: res.s spr_held)
            ret nz
            ldh a, [rLY]                    ; (only in the V-Blank, with room)
            cp 144
            ret c
            cp 153                          ; (8 tiles at most: well under a line at double speed)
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
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, [spr_th]                  ; (Super's tiles: banks 256 +; back before ei)
            ld [MBC5_BANKH], a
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
            xor a
            ld [MBC5_BANKH], a
            ei
            ldh [rVBK], a
            ret

; the OAM shadow: Sonic (plr_spr) at his screen position, the rest hidden
spr_build:  ld a, [SUP_PS]                  ; Super's palettes shown: Super's frames, ids $100 +
            and $0F                         ;   (1-4 -> 1, else 0; Sonic's frames are all below $100; 5-7: his
            dec a                           ;   underwater and spin dash palettes, plr.s plr_pal)
            cp 4
            ld a, 0
            adc a, a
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
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, b                         ; directory: $4000 + 4 id (Super's, ids $100 +: $4400, tiles in
            ld [spr_th], a                  ;   banks 256 +)
            add a, $40 >> 2
            ld h, a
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
            ld a, [hud_on]                  ; the HUD's entries are first (ospr.s hud_go writes
            ld e, a                         ;   them there when they change: then copied to the
            ld d, high(OAMBUF)              ;   picture between as they are)
            ld hl, hud_md
            ld a, [hl]
            and a
            jr z, .nh
            xor a
            ld [hl], a
            ldh [m_st], a
            ldh [m_hy], a
            ldh [m_hx], a
            call mid_seg
.nh:        ld a, e
            ldh [m_st], a
            ld hl, p_psx                    ; Sonic's half move on screen
            ld a, [spr_sx]
            ld c, a
            sub [hl]
            ld [hl], c
            inc hl
            call half8
            ldh [m_hx], a
            ld a, [spr_sy]
            ld c, a
            sub [hl]
            ld [hl], c
            call half8
            ldh [m_hy], a
            ld a, [ss_go]                   ; (the special stage's ring touched: not drawn, ss.s)
            and a
            jr nz, .hide
            ld a, [P_SF]                    ; (blinking: plr.s plr_tail)
            bit 1, a
            jr nz, .hide
            ld a, [spr_n]
            and a
            jr z, .hide
            ld a, [plr_spr + 1]             ; the bases: sy + 16 + dy, or sy + 1 + ~dy (V);
            ld b, a                         ;   sx + 8 + dx, or sx + 1 + ~dx (H)
            ld a, [spr_sy]
            ld l, a
            ld a, [spr_sy + 1]
            ld h, a
            ld c, 16
            xor a
            bit 6, b
            jr z, .v
            ld c, 1
            dec a
.v:         ldh [s_ym], a
            ld a, l
            add a, c
            ldh [s_yl], a
            ld a, h
            adc a, 0
            ldh [s_yh], a
            ld a, [spr_sx]
            ld l, a
            ld a, [spr_sx + 1]
            ld h, a
            ld c, 8
            xor a
            bit 7, b
            jr z, .h
            ld c, 1
            dec a
.h:         ldh [s_xm], a
            ld a, l
            add a, c
            ldh [s_xl], a
            ld a, h
            adc a, 0
            ldh [s_xh], a
            ld c, $08                       ; the attribute: VRAM bank 1, flips
            bit 7, b
            jr z, .a1
            set 5, c
.a1:        bit 6, b
            jr z, .a2
            set 6, c
.a2:        ld a, c
            ldh [s_attr], a
            ld a, SPR_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [spr_cur]                 ; the entries: $4800 + 2 id (dy, dx, palette)
            ld l, a
            ld a, [spr_cur + 1]
            ld h, a
            add hl, hl
            ld bc, $4800
            add hl, bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            xor a
            ldh [s_tile], a
            ld a, [spr_n]
            ldh [s_cnt], a
            ldh a, [s_yh]                   ; (the usual case, as ospr.s spr_q's: on the screen, not mirrored:
            ld c, a                         ;   the places in 8 bits)
            ldh a, [s_xh]
            or c
            ld c, a
            ldh a, [s_ym]
            or c
            ld c, a
            ldh a, [s_xm]
            or c
            jr nz, .e
            ldh a, [s_yl]
            cp 192
            jr nc, .e
            ldh a, [s_xl]
            cp 192
            jr nc, .e
            ldh a, [s_cnt]
            ld b, a
            ld c, 0                         ; C = the tile
.k:         ldh a, [s_yl]
            add a, [hl]
            inc hl
            ld [de], a
            dec a
            cp 159
            jr nc, .k1
            ldh a, [s_xl]
            add a, [hl]
            inc hl
            dec a
            cp 167
            jr nc, .k2
            inc a
            inc e
            ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            ldh a, [s_attr]
            or [hl]
            ld [de], a
            inc e
.k2:        inc hl
            inc c
            inc c
            dec b
            jr nz, .k
            jr .hide
.k1:        inc hl
            jr .k2
.e:         ldh a, [s_ym]                   ; y = base + (dy ^ mask): 1-159
            xor [hl]
            inc hl
            ld c, a
            ldh a, [s_yl]
            add a, c
            ld b, a
            ldh a, [s_yh]
            adc a, 0
            bit 7, c
            jr z, .y1
            dec a
.y1:        jr nz, .sk1
            ld a, b
            dec a
            cp 159
            jr nc, .sk1
            ld a, b
            ld [de], a
            ldh a, [s_xm]                   ; x = base + (dx ^ mask): 1-167
            xor [hl]
            inc hl
            ld c, a
            ldh a, [s_xl]
            add a, c
            ld b, a
            ldh a, [s_xh]
            adc a, 0
            bit 7, c
            jr z, .x1
            dec a
.x1:        jr nz, .sk2
            ld a, b
            dec a
            cp 167
            jr nc, .sk2
            inc e
            ld a, b
            ld [de], a
            inc e
            ldh a, [s_tile]
            ld [de], a
            inc e
            ldh a, [s_attr]
            or [hl]
            ld [de], a
            inc e
            jr .sk2
.sk1:       inc hl
.sk2:       inc hl
            ldh a, [s_tile]
            add a, 2
            ldh [s_tile], a
            ldh a, [s_cnt]
            dec a
            ldh [s_cnt], a
            jr nz, .e
.hide:      ld a, e                         ; (Sonic's entries end: objs.s sp_ovf)
            ld [sp_se], a
            call mid_seg
            ld b, low(CE_LF)
            call cs_oamf
            ld a, 1
            ld [so_mid], a
            ld hl, so_objs                  ; the objects' sprites (ar.s)
            ld a, OBJ3B
            call far_call
            ld b, low(CE_LB)
            call cs_oamf
            xor a
            ld [so_mid], a
            ld a, e                         ; (a line with more than 10 sprites: the units rotated in the
            ld [sp_end], a                  ;   spare time, objs.s sp_ovf from game.s)
            ld a, [spr_le]                  ; the rest hidden: only those shown last time
            ld c, a
            ld a, e
            ld [spr_le], a
            cp 160
            ret nc
            xor a                           ; (a cell cut off by the screen's side left its y here)
            ld [de], a
            ld a, e
            cp c
            ret nc
            ld a, 2
            ldh [rSVBK], a
            ld l, e
            ld h, high(OAMMID)
.hide2:     xor a
            ld [de], a
            ld [hl], a
            ld a, e
            add a, 4
            ld e, a
            ld l, a
            cp c
            jr c, .hide2
            ld a, 1
            ldh [rSVBK], a
            ret

; Chaotic Space's end: its entries at HL = B in the lists' page (csend.s)
cs_oamf:    ld a, [P_3C]
            cp K6P_CS
            ret c
            ld hl, ce_oam
            ld a, MOVB
            jp far_call
; the OAM shadow's entries from m_st up to E into the picture between (OAMMID, WRAM 2), moved back by
; (m_hx, m_hy); DE kept, WRAM 1 left
mid_seg:    ldh a, [m_st]
            cp e
            ret nc
            ld l, a
            ld h, high(OAMMID)
            ld a, e
            ldh [m_end], a
            ld e, l
            ld a, 2
            ldh [rSVBK], a
            ldh a, [m_hy]
            ld b, a
            ldh a, [m_hx]
            ld c, a
.l:         ld a, [de]
            inc e
            sub b
            ld [hl+], a
            ld a, [de]
            inc e
            sub c
            ld [hl+], a
            ld a, [de]
            inc e
            ld [hl+], a
            ld a, [de]
            inc e
            ld [hl+], a
            ldh a, [m_end]
            cp e
            jr nz, .l
            ld a, 1
            ldh [rSVBK], a
            ret

spr_end:

section wram, $C0FA                 ; (stat_vec is at $C0A4-$C0AF)
sp_se:      ds 1                            ; (objs.s sp_ovf) Sonic's entries' end, the shadow's end, the rotation
sp_end:     ds 1
sp_rc:      ds 1

section wram, $C4C0
spr_cur:    ds 2
spr_pend:   ds 1
spr_tb:     ds 1
spr_ta:     ds 2
spr_n:      ds 1
spr_sx:     ds 2
spr_sy:     ds 2
spr_le:     ds 1

section hram, $FFC0
t_tile:     ds 1
t_oy:       ds 1
hram_dma:   ds 12                           ; (11 bytes)

section wram, $C1FF
spr_th:     ds 1                            ; the frame's tile bank's high byte (Super's: 1)
