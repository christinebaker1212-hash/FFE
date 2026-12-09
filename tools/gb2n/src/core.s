; FF2 native engine (docs/ff2-native.md): core in bank 0. Our own code.
; Boot (memory cleared, Color detected, double speed on the Color), the V-Blank handler (OAM DMA,
; the screen flip, Color palettes), the frame wait, the joypad, copies, VRAM writes with the LCD on
; (only in STAT mode 0 / 1, interrupts off from the test to the write: docs/gb-lessons.md).

LCDC_BASE  = $83            ; LCD on, BG on, sprites on (8 x 8); bit 4 / bit 3 set by the screen page
rKEY1      = $FF4D
rHDMA1     = $FF51
rHDMA2     = $FF52
rHDMA3     = $FF53
rHDMA4     = $FF54
rHDMA5     = $FF55
rVBK       = $FF4F
rSVBK      = $FF70
rBCPS      = $FF68
rBCPD      = $FF69
rOCPS      = $FF6A
rOCPD      = $FF6B
SAVE_PAGE  = $D000          ; FF2's save page ($6000-$62FF on the NES) lives here
SATTR_OFS  = $300           ; sattr - smap
CF_CODE    = $D30A          ; secret codes (ext_page + 10): bit 7 unlocked, 0-1 gil x 2^n, 2-3 growth x 2^n,
                            ;   4 no encounters, 6 the Konami Code (Config's LCD colours)
CF_RWD     = $D30B          ; Bestiary rewards (ext_page + 11): bit 0 the gift taken, bit 1 gold windows
CF_RUSH    = $D30C          ; the Boss Rush's best time (ext_page + 12-14: frames, 24 bits; 0 none)
CF_LCD     = $D309          ; Config's LCD colours (ext_page + 9): 0 Default, 1 GBC Corrected, 2 GBA Corrected
CF_TSPD    = $D308          ; Config's Text Speed (ext_page + 8): 0 Normal, 1 Fast, 2 Faster, 3 Instant, 4 Slow
PT_F       = $D304          ; play time (the save's native part: ext_page + 4-7)
PT_M       = $D306
PT_H       = $D307
WL_MAX     = 12             ; windows recorded per screen (ui.s, grad.s)

PROP_BANK  = 5              ; bank with FF2's equipment tables (build.py: ROM bank 12 $8000-$8359)
PR_ARMOR   = $4000          ;   armour, 6 bytes each
PR_WEAPON  = $40F6          ;   weapons, 9 bytes each

section wram, $C000
smap:       ds 32 * 18      ; the screen being built: tile ids (rows of 32, 20 used)
section wram, $C300
sattr:      ds 32 * 18      ;   and its Color attributes (palette, VRAM bank): smap + $300 (ui.s
                            ;   put_cell reaches it by adding 3 to the high byte)
section wram, $CE00
oam_buf:    ds 160          ; sprites (OAM DMA source, page aligned)
section wram, $D400
rombank:    ds 1            ; ROM bank mapped at $4000
frames:     ds 2            ; V-Blanks since boot
vbl_done:   ds 1            ; set by the V-Blank handler
vb_lcdc:    ds 1            ; LCDC to write at the next V-Blank's start (0: none)
pal_pend:   ds 1            ; Color palettes to send at the next V-Blank
pad:        ds 1            ; buttons held (bit 7 Down .. bit 0 A, as rP1 order: D U L R St Se B A)
pad_new:    ds 1            ;   newly pressed this frame
fade_lv:    ds 1            ; 0 shown, 1-3 darker (fades), 4 black
scr_page:   ds 1            ; 0: map $9800 + tiles $8000 shown; 1: $9C00 + $9000
pal_buf:    ds 128          ; Color palettes: BG 0-7, OBJ 0-7 (sent when pal_pend)
pad_rep:    ds 1            ; frames a direction has been held
menu_snd:   ds 1            ; 1: read_pad plays the menus' cursor sounds
gr_cur:     ds 1            ; the shown screen's gradient list (its page: $D9 / $DC; 0: none)
gr_next:    ds 1            ;   the next screen's (shown with it)
gr_ptr:     ds 2            ; the next line's entry (the STAT handler)
dmg_b0:     ds 1            ; the plain Game Boy's BGP, OBP0, OBP1 when shown (pal_send darkens
dmg_o0:     ds 1            ;   them by fade_lv)
dmg_o1:     ds 1
scx_v:      ds 1            ; SCX / SCY written by the V-Blank handler (the field's camera)
scy_v:      ds 1
fc_a:       ds 1            ; fcall: A, HL, the bank and the target being called
fc_hl:      ds 2
fc_b:       ds 1
fc_t:       ds 2
bub_on:     ds 1            ; the battle's status bubbles (OAM 32-39): bit k member k's shown, bit 4 + k
bub_cnt:    ds 1            ;   its every 5 frames (confusion; others every 10); 0 outside battles
bub_ph:     ds 1
dmg_spl:    ds 1            ; the plain Game Boy: BGP from line 96 down (the battle's windows under
                            ;   a flash of the field above; 0 none)
section wram, $CD40
pal_out:    ds 128          ; the palettes sent (pal_buf at the fade's level)
section wram, $D000
save_page:  ds $300         ; FF2's save page (the NES's $6000-$62FF)
section wram, $D56C           ; the menus' cursor memory (kept across battles: not in the battle's shared RAM)
mm_cur:     ds 1            ; the command under the hand (kept: cursor memory)  (menu.s)
mm_mem:     ds 1            ; the member under the hand (kept)  (menu.s)
st_page:    ds 1            ; 0 / 1 (kept: cursor memory)  (status.s)
mg_cur:     ds 1            ; slot under the hand (kept)  (magic.s)
tg_cur:     ds 1            ; target hand (kept)  (magic.s)
it_cur:     ds 1            ; slot under the hand (kept)  (items.s)
eq_cur:     ds 1            ; slot under the hand (kept)  (equip.s)
or_k:       ds 1            ; member under the hand (kept: cursor memory)  (order.s)
wd_k:       ds 1            ; word under the hand (kept)  (words.s)
sv_k:       ds 1            ; file under the hand (kept)  (save.s)
section wram, $D563           ; (free single bytes)
pt_hold:    ds 1            ; 1: the play time not counted (a save being summed and written)
tr_wh:      ds 1            ; the Color's palettes mixed towards white: 1-8 that level, $80 fade_lv x 2 (trans.s)
tr_mute:    ds 1            ; 1: the music held (the encounter transition: its noise alone)
section wram, $CDD5           ; (free)
ram_nb:     ds 1            ; the Game Pak's cartridge RAM banks that work (title.s t_ramchk: 0-4)
sk_cp:      ds 1            ; smap_snap: the cells only copied (not cleared)
section wram, $D576           ; (free single bytes)
dmg_fx:     ds 1            ; 1: the plain Game Boy darkens for a fade_lv effect (FF2's flash), else
                            ;   its fades lighten to white
pad_aon:    ds 1            ; 1: A held repeats (battle selections: 18 frames, then every 6th)
pad_arc:    ds 1            ;   frames A has been held
tg_what:    ds 1            ; the target window's bottom row: 0 none, 1 the caster's MP, 2 the item's count
it_slot:    ds 1            ; the bag slot being used up (items used again and again)
scr_hold:   ds 1            ; 1: scr_show only builds (a screen rebuilt under a window drawn next)
bn_on:      ds 1            ; the place-name banner is up (the window layer at the top, cut at line 24)
bn_t:       ds 1            ;   frames left
bn_last:    ds 1            ;   the place it named (0: the world map since)
f_wbot:     ds 1            ; sprites above this NES y hidden (the banner; 0 none)
section wram, $D300
ext_page:   ds $100         ; the native game's own part of a save (Config, keyword memory, Bestiary, ...)

section hram, $FF80
hram_dma:   ds 10
is_cgb:     ds 1
tmp:        ds 4
hrx:        ds 1            ; the encounter transition: the SCX page the STAT handler reads (0: off; trans.s)

            if TRAP38
section bank 0, $0038
            jp trap38
            endif
section bank 0, $0040
            jp vblank
section bank 0, $0048
            jp stat_isr
section bank 0, $0050
            jp timer_int
section bank 0, $0100
            nop
            jp start

section bank 0, $0150
start:      di
            ld b, a                         ; A = $11 on a Game Boy Color / Advance
            ldh a, [rLCDC]                  ; the LCD goes off only in V-Blank
            bit 7, a
            jr z, .lo
.vw:        ldh a, [rLY]
            cp 144
            jr c, .vw
            xor a
            ldh [rLCDC], a
.lo:        ld hl, $C000                    ; work RAM cleared (Lot Check), inline: no stack yet
            ld de, $2000
.wc:        xor a
            ld [hl+], a
            dec de
            ld a, d
            or e
            jr nz, .wc
            ld hl, $FF80                    ; high RAM cleared
            ld c, $7F
.hc:        ld [hl+], a
            dec c
            jr nz, .hc
            ld sp, $E000
            ld a, b
            cp $11
            ld a, 0
            jr nz, .nc
            inc a
.nc:        ldh [is_cgb], a
            and a
            jr z, .ds
            ldh a, [rKEY1]                  ; Color: double speed
            bit 7, a
            jr nz, .ds
            ld a, $30
            ldh [rP1], a
            xor a
            ldh [rIE], a
            ld a, 1
            ldh [rKEY1], a
            stop
.ds:        ld hl, $8000                    ; VRAM cleared (both banks on the Color)
            ld bc, $2000
            xor a
            call memset
            ldh a, [is_cgb]
            and a
            jr z, .v1
            ld a, 1
            ldh [rVBK], a
            ld hl, $8000
            ld bc, $2000
            xor a
            call memset
            xor a
            ldh [rVBK], a
.v1:        ld hl, $FE00                    ; OAM cleared (LCD off)
            ld b, 160
            xor a
.oc:        ld [hl+], a
            dec b
            jr nz, .oc
            ld hl, dma_code                 ; the OAM DMA routine in high RAM
            ld de, hram_dma
            ld bc, dma_end - dma_code
            call memcpy
            ld a, %00110110                 ; DMG (FF2's indices): 0 dark grey (portraits' darkest,
            ldh [rBGP], a                   ;   bar tracks; the outside tile is index 2 there), 1
            ld a, %00110110                 ;   grey light grey, 2 window inside black, 3 white
            ld [dmg_b0], a
            ld a, %00011000                 ; the hand (FF2's menu sprite palette 3: $00, $10, $30):
                                            ;   1 dark grey, 2 light grey, 3 white
            ldh [rOBP0], a
            ldh [rOBP1], a
            ld [dmg_o0], a
            ld [dmg_o1], a
            xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ldh a, [is_cgb]                 ; not a Color: a Super Game Boy? (its border)
            and a
            jr nz, .nsg
            ld a, SGB_BANK
            ld hl, sgb_detect
            call bank_call
.nsg:       ld a, UI_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, $01                       ; V-Blank interrupt only
            ldh [rIE], a
            xor a
            ldh [rIF], a
            jp ui_boot                      ; (bank 1: LCD still off)

dma_code:   ld a, high(oam_buf)
            ldh [rDMA], a
            ld a, 40
.w:         dec a
            jr nz, .w
            ret
dma_end:

; ---- V-Blank: OAM, the screen flip, Color palettes (short: VRAM uploads run in the main loop)
vblank:     push af
            push bc
            push de
            push hl
            call hram_dma
            ld a, [rf_pend]                 ; (the town reflection's tiles: refl.s)
            and a
            call nz, rf_vcopy
            ld a, [scx_v]
            ldh [rSCX], a
            ld a, [scy_v]
            ldh [rSCY], a
            ld a, [bb_on]                   ; (the battle's top window, btl5.s: lines 0-23 from BG
            and a                           ;   rows 24-26, the sprites off; the STAT handler puts
            jr z, .nbb                      ;   the scroll and the sprites back at line 23)
            cp 3                            ; (the target's name window: at the top, its rows
            jr nz, .nb3                     ;   from line 0 (the STAT handler puts the scroll
            ld a, [bb_ty]                   ;   back at line 23); at the bottom: nothing here,
            and a                           ;   the STAT handler at line 71)
            jr nz, .nbb
            ld a, [bb_sy]
            ldh [rSCY], a
            jr .nbb
.nb3:       dec a
            jr nz, .bbg
            ldh [rSCX], a
            ld a, 192                       ; (btl5.s BB_SCY)
            ldh [rSCY], a
            ldh a, [rLCDC]
            and $FD
            ldh [rLCDC], a
            jr .nbb
.bbg:       xor a                           ; (going: the sprites back, the split over)
            ld [bb_on], a
            ldh a, [rLCDC]
            or 2
            ldh [rLCDC], a
.nbb:       ld a, [vb_lcdc]
            and a
            jr z, .nf
            ldh [rLCDC], a
            xor a
            ld [vb_lcdc], a
            ld a, [gr_next]                 ; (the new screen's gradient with it)
            ld [gr_cur], a
.nf:        ld a, [pal_pend]                ; (the plain Game Boy's battle split: BGP above line 95
            ld hl, dmg_spl                  ;   written again each frame, line 95 changed it)
            or [hl]
            call nz, pal_send
            call gr_frame
            ld a, [bb_on]                   ; (the top window: LYC 23 first; the target's name
            cp 1                            ;   window at the bottom: 71)
            ld a, 23
            jr z, .lyb
            ld a, [bb_on]
            cp 3
            jr nz, .nb2
            ld a, [bb_ty]
            and a
            ld a, 23
            jr z, .lyb
            ld a, 71
.lyb:       ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ldh a, [rIE]
            or 2
            ldh [rIE], a
.nb2:
            ld hl, frames
            inc [hl]
            jr nz, .f
            inc hl
            inc [hl]
.f:         ld a, [pt_hold]                 ; (held while a save sums and copies it: save.s)
            and a
            jr nz, .pt
            ld hl, PT_F                     ; play time: frames, seconds, minutes, hours (99:59)
            inc [hl]
            ld a, [hl]
            cp 60
            jr c, .pt
            ld [hl], 0
            inc hl
            inc [hl]
            ld a, [hl]
            cp 60
            jr c, .pt
            ld [hl], 0
            inc hl
            inc [hl]
            ld a, [hl]
            cp 60
            jr c, .pt
            ld [hl], 0
            inc hl
            ld a, [hl]
            cp 99
            jr nc, .pt
            inc [hl]
.pt:         ld a, 1
            ld [vbl_done], a
            pop hl
            pop de
            pop bc
            pop af
            reti

; ---- the reflection's tiles (refl.s rf_buf, 64 bytes) into the hidden set, which is then shown: in
; the V-Blank handler, right after the OAM that points at it
rf_vcopy:   ldh a, [is_cgb]
            and a
            jr z, .d
            ldh a, [rVBK]
            push af
            xor a
            ldh [rVBK], a
            call .d
            pop af
            ldh [rVBK], a
            ret
.d:         ld a, [rf_set]
            xor 4
            and 4                           ; (0 / 4 only: never another tile range)
            ld [rf_set], a
            swap a
            ld e, a
            ld d, $87                       ; (refl.s RF_T $70: $8700)
            ld hl, rf_buf
            ld b, 16
.l:         ld a, [hl+]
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
            dec b
            jr nz, .l
            xor a
            ld [rf_pend], a
            ret

; ---- the windows' gradient (the Color): a list per screen (grad.s gr_build): the colours for line
; 0, written here in V-Blank, then entries (LYC line, count, (BCPS, low, high) x count) up to $FF;
; the STAT handler writes an entry's colours in the H-Blank before its line
gr_frame:   ld a, [gr_cur]
            and a
            jr nz, .on
            ld a, [bn_on]                   ; (the field's place-name banner: the window from line
            and a                           ;   0, hidden from line 24 by the STAT handler)
            jr z, .nb
            ld a, 7
            ldh [rWX], a
            ld a, 23
            ldh [rLYC], a
            jr .lyc2
.nb:        ld a, [dmg_spl]                 ; (the plain Game Boy's split: LYC 95 kept)
            and a
            jr z, .off
            ldh a, [is_cgb]
            and a
            jr nz, .off
            ld a, 95
            ldh [rLYC], a
            ret
.off:       ldh a, [hrx]                    ; (the encounter transition's lines: trans.s)
            and a
            ret nz
            ldh a, [rIE]
            and $FD
            ldh [rIE], a
            ret
.on:        ld h, a
            ld l, 0
            ld b, [hl]                      ; line 0's colours
            inc hl
            ldh a, [rLY]                    ; (a late V-Blank, drawing begun: not written this
            cp 144                          ;   frame; Lot Check: palettes only outside mode 3)
            jr nc, .w
.sk:        inc hl
            inc hl
            inc hl
            dec b
            jr nz, .sk
            jr .lyc
.w:         ld a, [hl+]
            ldh [rBCPS], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .w
.lyc:       ld a, [hl]                      ; the first entry's line
            ldh [rLYC], a
            ld a, l
            ld [gr_ptr], a
            ld a, h
            ld [gr_ptr + 1], a
.lyc2:      ld a, $40                       ; LYC interrupt
            ldh [rSTAT], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ldh a, [rIE]
            or $02
            ldh [rIE], a
            ret

; STAT (LYC, the line before the entry's): the entry read while that line is fetched, then its
; H-Blank awaited and the colours written at its start (at most GR_WMAX: they end within H-Blank
; and the next line's OAM scan, never in drawing time); LYC set to the next entry's line ($FF:
; none). Entered late (H-Blank already begun): a fresh H-Blank, a line later
stat_rx:    push hl                         ; (the encounter transition: line LY + 1's SCX / SCY
            ld h, a                         ;   from pages hrx / hrx + 1, in this H-Blank: trans.s)
            ldh a, [rLY]
            inc a
            ld l, a
            ld a, [hl]
            ldh [rSCX], a
            inc h
            ld a, [hl]
            ldh [rSCY], a
            pop hl
            pop af
            reti
stat_isr:   push af
            ldh a, [hrx]
            and a
            jr nz, stat_rx
            ld a, [bb_on]                   ; (the battle's top window: line 23's H-Blank, the
            cp 3                            ;   battle's scroll and the sprites back; then the
            jr z, .bbt                      ;   gradient's first entry / the plain Game Boy's 95)
            cp 1
            jr nz, .nbb
            ldh a, [rLY]
            cp 24
            jr nc, .nbb
.bbw:       ldh a, [rSTAT]
            and 3
            jr nz, .bbw
            ld a, [scy_v]
            ldh [rSCY], a
            ld a, [scx_v]
            ldh [rSCX], a
            ldh a, [rLCDC]
            or 2
            ldh [rLCDC], a
.bbn:       push hl
            ld l, $FF
            ldh a, [is_cgb]
            and a
            jr z, .bbd
            ld a, [gr_cur]
            and a
            jr z, .bbl
            ld hl, gr_ptr
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld l, [hl]
            jr .bbl
.bbd:       ld a, [dmg_spl]
            and a
            jr z, .bbl
            ld l, 95
.bbl:       ld a, l
            ldh [rLYC], a
            pop hl
            pop af
            reti
.bbt:       ldh a, [rLY]                    ; (the target's name window, btl5.s bb_tname: at the
            cp 80                           ;   top, line 23's H-Blank puts the scroll back; at
            jr nc, .nbb                     ;   the bottom, line 71's shows BG rows 24-26 / 27-29
            push bc                         ;   on lines 72-95)
            ld b, a
            ld a, [scy_v]
            ld c, a
            ld a, b
            cp 30
            jr c, .btw
            ld a, [bb_ty]
            and a
            jr z, .btw
            ld a, [bb_sy]
            ld c, a
.btw:       ldh a, [rSTAT]
            and 3
            jr nz, .btw
            ld a, c
            ldh [rSCY], a
            pop bc
            jr .bbn
.nbb:
            ld a, [bn_on]                   ; (the banner: the window hidden from line 24, by WX in
            and a                           ;   line 23's H-Blank: FF1's rule, not LCDC)
            jr z, .nb
.bw:        ldh a, [rSTAT]
            and 3
            jr nz, .bw
            ld a, 167
            ldh [rWX], a
            pop af
            reti
.nb:        ldh a, [is_cgb]                 ; (the plain Game Boy: dmg_spl at line 95's H-Blank)
            and a
            jr nz, .cgb
            ld a, [dmg_spl]                 ; (none: an interrupt left armed, nothing to do)
            and a
            jr z, .dx
.dw:        ldh a, [rSTAT]
            and 3
            jr nz, .dw
            ld a, [dmg_spl]
            ldh [rBGP], a
.dx:        pop af
            reti
.cgb:       ld a, [gr_cur]                  ; (no gradient: an interrupt left armed)
            and a
            jr z, .dx
            push bc
            push hl
            ld hl, gr_ptr
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            inc hl                          ; (its line)
            ld b, [hl]
            inc hl
            ldh a, [rSTAT]
            and 3
            jr nz, .w0
.w3:        ldh a, [rSTAT]                  ; (late: this H-Blank's start is gone)
            and 3
            cp 3
            jr nz, .w3
.w0:        ldh a, [rSTAT]
            and 3
            jr nz, .w0
.wr:        ldh a, [rSTAT]                  ; (each colour from H-Blank: its three writes end
            and 3                           ;   within it or the next line's OAM scan; past it,
            jr z, .g                        ;   the next H-Blank; in V-Blank: no more this frame)
            dec a
            jr z, .vb
.x3:        ldh a, [rSTAT]
            and 3
            cp 3
            jr nz, .x3
.x0:        ldh a, [rSTAT]
            and 3
            jr nz, .x0
.g:         ld a, [hl+]
            ldh [rBCPS], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .wr
            ld a, [hl]                      ; the next entry's line ($FF: none)
            ld b, a
            ldh a, [rLY]                    ; (already there: this entry's writes ran into the
            cp b                            ;   next line, a sprite on the line shortening its
            jr c, .arm                      ;   H-Blank; its LYC would never come this frame and
            inc hl                          ;   the gradient stopped there, owner 2026-12-03: the
            ld b, [hl]                      ;   entry now, from the next H-Blank)
            inc hl
            jr .wr
.arm:       ld a, b
            ldh [rLYC], a
            ldh a, [rLY]                    ; (the line came while LYC was written, its interrupt
            cp b                            ;   not raised: the entry now too)
            jr c, .ok
            ldh a, [rIF]
            bit 1, a
            jr nz, .ok
            inc hl
            ld b, [hl]
            inc hl
            jr .wr
.ok:        ld a, l
            ld [gr_ptr], a
            ld a, h
            ld [gr_ptr + 1], a
            pop hl
            pop bc
            pop af
            reti
.vb:        ld a, $FF
            ldh [rLYC], a
            pop hl
            pop bc
            pop af
            reti

; ---- A = LCDC: written now if this is still V-Blank (LY 144-151), with the next screen's gradient
; list (carry), else NC (the caller leaves it to the next V-Blank)
flip_now:   ld b, a
            di
            ldh a, [rLY]
            cp 144
            jr c, .no
            cp 152
            jr nc, .no
            ld a, b
            ldh [rLCDC], a
            ld a, [gr_next]
            ld [gr_cur], a
            push hl
            call gr_frame
            pop hl
            ei
            scf
            ret
.no:        ei
            ld a, b
            and a
            ret

; ---- the next V-Blank (no joypad read: loads do not eat presses)
wait_vbl:   ldh a, [rLCDC]                  ; (FF1's wait: HALT with interrupts on, so no halt
            bit 7, a                        ;   bug; the LCD off: at once, never a hang)
            ret z
.w:         ld a, [vbl_done]
            and a
            jr nz, .got
            halt
            jr .w
.got:       xor a
            ld [vbl_done], a
            ld a, [vb_lcdc]                 ; (a screen switch pending (vb_lcdc): the V-Blank that
            and a                           ;   set vbl_done came before it, so one more: the old
            ret z                           ;   screen never shows what is drawn for the new one;
.w2:        ld a, [vbl_done]                ;   owner 2026-12-04, the title shown for a frame)
            and a
            jr nz, .g2
            halt
            jr .w2
.g2:        xor a
            ld [vbl_done], a
            ret

; ---- the Color: B blocks of 16 bytes HL -> DE by general DMA, 8 blocks at a time in V-Blank (LY
; 144-151); waits for V-Blanks as needed. HL, DE 16-aligned
gdma_vbl:   ldh a, [rLY]
            cp 144
            jr c, .wt
            cp 152
            jr c, .go
.wt:        push bc
            push de
            push hl
            call wait_vbl
            pop hl
            pop de
            pop bc
            jr gdma_vbl
.go:        ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ld a, b
            cp 9
            jr c, .n
            ld a, 8
.n:         ld c, a
            dec a
            ldh [rHDMA5], a                 ; (general DMA: the CPU waits for it)
            ld a, b
            sub c
            ld b, a
            swap c                          ; 16 c bytes on
            ld a, c
            and $F0
            ld c, a                         ; (c <= 8: 16 c < 256)
            ld a, l
            add a, c
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, e
            add a, c
            ld e, a
            jr nc, .d
            inc d
.d:         ld a, b
            and a
            jr nz, gdma_vbl
            ret

; Color palettes from pal_buf (V-Blank only)
pal_send:   xor a                           ; (V-Blank only)
            ld [pal_pend], a
            ldh a, [is_cgb]
            and a
            jr nz, .c
            ld a, [fade_lv]                 ; the plain Game Boy: BGP, OBP0, OBP1 lightened by the
            ld e, a                         ;   fade's level (its switched-off colour, FF1's rule);
            ld a, [dmg_fx]                  ;   the Super Game Boy and FF2's flash darkened
            ld hl, sgb_on
            or [hl]
            ld hl, dmg_lite
            jr z, .dl
            ld hl, dmg_dark
.dl:        ld a, [dmg_b0]
            call .f
            ldh [rBGP], a
            ld a, [dmg_o0]
            call .f
            ldh [rOBP0], a
            ld a, [dmg_o1]
            call .f
            ldh [rOBP1], a
            ret
.f:         push hl
            push de
            call .j
            pop de
            pop hl
            ret
.j:         jp hl
.c:         ld a, $80
            ldh [rBCPS], a
            ld hl, pal_out
            ld b, 64
.b:         ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .b
            ld a, $80
            ldh [rOCPS], a
            ld b, 64
.o:         ld a, [hl+]
            ldh [rOCPD], a
            dec b
            jr nz, .o
            ret
fmask:      dw $3DEF, $1CE7, $0C63
; A = a DMG palette, E = levels -> A with each shade + E (at most 3)
dmg_lite:   ld d, a                         ; each shade - level, at least white
            ld c, 0
            ld b, 4
.l:         ld a, d
            and 3
            sub e
            jr nc, .s
            xor a
.s:         or c
            rrca
            rrca
            ld c, a
            srl d
            srl d
            dec b
            jr nz, .l
            ld a, c
            ret
dmg_dark:   ld d, a
            ld c, 0
            ld b, 4
.l:         ld a, d
            and 3
            add a, e
            cp 4
            jr c, .s
            ld a, 3
.s:         or c
            rrca
            rrca
            ld c, a
            srl d
            srl d
            dec b
            jr nz, .l
            ld a, c
            ret
; pal_out = pal_buf at fade_lv (each component >> level), sent at the next V-Blank
pal_upd:    ld a, [sgb_on]                  ; (the Super Game Boy: full dark = masked black, as
            and a                           ;   its darkest shade may be a colour; lighter again:
            jr z, .ns                       ;   shown once the new screen's packets are out)
            ld a, [fade_lv]
            cp 4
            jr c, .um
            ld a, [sgb_mk]
            and a
            jr nz, .ns
            ld a, 2
            call sgb_mask0
            jr .ns
.um:        call sgb_unmask
.ns:        ldh a, [is_cgb]
            and a
            jr z, .p
            ld a, [tr_wh]                   ; (the encounter transition's white: trans.s)
            and a
            jr z, .nw
            ld a, BTL_BANK
            ld hl, tr_white
            call bank_call
            jr .cc
.nw:        ld a, [fade_lv]
            ld c, a
            ld hl, pal_buf
            ld de, pal_out
            ld b, 64
.l:         ld a, [hl+]
            ldh [tmp + 3], a
            ld a, [hl+]
            push hl
            ld h, a
            ldh a, [tmp + 3]
            ld l, a                         ; HL = the colour
            ld a, c
            and a
            jr z, .w
            cp 4                            ; (level 4: black)
            jr c, .sh
            ld hl, 0
            jr .w
.sh:        push bc
.s:         srl h                           ; >> level, then the bits that crossed into the
            rr l                            ;   next component cleared
            dec c
            jr nz, .s
            pop bc
            push de
            push hl
            ld a, c
            dec a
            add a, a
            ld e, a
            ld d, 0
            ld hl, fmask
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            pop hl
            ld a, l
            and e
            ld l, a
            ld a, h
            and d
            ld h, a
            pop de
.w:         ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            pop hl
            dec b
            jr nz, .l
.cc:        ld a, [CF_LCD]                  ; (the Color's LCD colours: FF1's correction)
            and a
            jr z, .p
            ld a, OL_BANK
            ld hl, cc_pal
            call bank_call
.p:         ld a, 1
            ld [pal_pend], a
            ret

; ---- the next frame: wait for the V-Blank handler, then read the joypad. The check and the halt
; with interrupts off: an interrupt between them cannot make the wait miss a frame.
wait_frame: call wait_vbl
            push hl                         ; (HL kept: sgb_tick takes it when a packet goes out,
            call sgb_tick                   ;   an SGB-only fault for callers holding a pointer)
            pop hl
            call bub_tick
            ; fall through
read_pad:   push bc
            push de
            call .rd
            ld a, [pad]                     ; A + B + Select + Start: a soft reset (Lot Check)
            and $0F
            cp $0F
            jr nz, .nsr
.rl:        call .rd                        ; (the buttons let go first: none carried into the
            ld a, [pad]                     ;   title, FF1's rule)
            and a
            jr nz, .rl
            jp restart
.nsr:       ld a, [menu_snd]                ; (menus: FF2's cursor sounds: the confirm sound for
            and a                           ;   A / B (0E/905E), the move sound for a direction)
            jr z, .ns
            ld a, [pad_new]
            and $03                         ; (A / B)
            ld a, 2                         ; (SFX_OK)
            jr nz, .ps
            ld a, [pad_new]
            and $F0
            jr z, .ns
            ld a, 1                         ; (SFX_MOVE)
.ps:        ld [sfx_req], a
.ns:        pop de
            pop bc
            ret
.rd:        ld a, $20                       ; direction keys (low nibble: R L U D, active low)
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            swap a
            ld b, a
            ld a, $10                       ; buttons (A B Select Start)
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            or b                            ; bits 7-4 D U L R, 3-0 St Se B A
            ld b, a
            and $C0                         ; (Up + Down held: neither; Left + Right: neither)
            cp $C0
            jr nz, .o1
            ld a, b
            and $3F
            ld b, a
.o1:        ld a, b
            and $30
            cp $30
            jr nz, .o2
            ld a, b
            and $CF
            ld b, a
.o2:        ld a, $30
            ldh [rP1], a
            ld a, [pad]
            ld c, a
            cpl
            and b
            ld [pad_new], a
            ld a, b
            ld [pad], a
            and $F0                         ; a direction held: repeats after 18 frames,
            jr z, .r0                       ;   every 4th frame (lists, values)
            ld d, a
            ld a, c
            and $F0
            cp d
            jr z, .h
.r0:        xor a
            ld [pad_rep], a
            jr .ar
.h:         ld a, [pad_rep]
            inc a
            ld [pad_rep], a
            cp 18
            jr c, .ar
            sub 4
            ld [pad_rep], a
            ld a, [pad_new]
            or d
            ld [pad_new], a
.ar:        ld a, [pad_aon]                 ; (battle: A held selects quickly, FF1's rule)
            and a
            ret z
            bit 0, b
            jr nz, .ah
            xor a
            ld [pad_arc], a
            ret
.ah:        ld a, [pad_arc]
            inc a
            ld [pad_arc], a
            cp 18
            ret c
            sub 6
            ld [pad_arc], a
            ld a, [pad_new]
            or 1
            ld [pad_new], a
            ret

            if TRAP38
trap38:     di                              ; (debug builds: where an rst $38 came from -> $DFF0)
            ld [$DFF6], sp
            pop hl
            ld a, l
            ld [$DFF0], a
            ld a, h
            ld [$DFF1], a
            pop hl
            ld a, l
            ld [$DFF2], a
            ld a, h
            ld [$DFF3], a
            ld a, [rombank]
            ld [$DFF4], a
.h:         jr .h
            endif
; ---- copies
; HL -> DE, BC bytes
memcpy:     ld a, b                         ; (BC mod 8 bytes one by one, then 8 at a time;
            or c                            ;   ends as before: BC 0, A 0, Z, no carry)
            ret z
            ld a, c
            and 7
            jr z, .e
.o:         push af
            ld a, [hl+]
            ld [de], a
            inc de
            pop af
            dec a
            jr nz, .o
.e:         srl b
            rr c
            srl b
            rr c
            srl b
            rr c
            ld a, b
            or c
            ret z
            ld a, c
            and a
            jr z, .b
            inc b
.b:
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .b
            dec b
            jr nz, .b
            xor a
            ret
; HL, BC bytes of A (8 at a time, as memcpy; ends BC 0, D = A, E kept, A 0, Z)
memset:     ld d, a
            ld a, b
            or c
            ret z
.o:         ld a, c                         ; (E kept)
            and 7
            jr z, .e
            ld a, d
            ld [hl+], a
            dec bc
            jr .o
.e:         srl b
            rr c
            srl b
            rr c
            srl b
            rr c
            ld a, b
            or c
            ret z
            ld a, c
            and a
            jr z, .p
            inc b
.p:         ld a, d
.b:
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            dec c
            jr nz, .b
            dec b
            jr nz, .b
            xor a
            ret
; from ROM bank A: HL -> DE, BC bytes (returns with the caller's bank mapped; rombank always
; names the bank mapped, so an interrupt that switches banks puts the right one back)
far_copy:   push af
            ld a, [rombank]
            ld [tmp], a
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            call memcpy
            ld a, [tmp]
            ld [rombank], a
            ld [MBC5_BANKL], a
            ret
; one byte from ROM bank A at HL -> A (HL kept)
; ---- the battle's status bubbles: their two frames swapped (0B/AFCB: every 10 frames, confusion 5)
bub_tick:   ld a, [bub_on]
            and a
            ret z
            push bc
            push hl
            ld b, a
            ld hl, bub_cnt
            dec [hl]
            jr nz, .x
            ld [hl], 5
            inc hl
            ld a, [hl]
            xor 1
            ld [hl], a
            ld c, a
            ld hl, oam_buf + 4 * 32 + 2
.m:         srl b
            jr nc, .n
            bit 3, b                        ; (after the shift: this member's fast bit)
            jr nz, .t
            bit 0, c
            jr nz, .n
.t:         ld a, [hl]
            xor 2
            ld [hl], a
            ld a, l
            add a, 4
            ld l, a
            ld a, [hl]
            xor 2
            ld [hl], a
            ld a, l
            sub 4
            ld l, a
.n:         ld a, l
            add a, 8
            ld l, a
            cp low(oam_buf + 4 * 40 + 2)
            jr nz, .m
.x:         pop hl
            pop bc
            ret

far_byte:   push bc
            ld b, a
            ld a, [rombank]
            ld c, a
            ld a, b
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld b, [hl]
            ld a, c
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, b
            pop bc
            ret

; ---- a restart from the title (soft reset, a lost battle): start reads A, $11 on a Color
restart:    ldh a, [is_cgb]
            and a
            ld a, $01
            jp z, start
            ld a, $11
            jp start

; ---- C rows of smap from HL cleared for a new drawing (T_OUTS, attributes 0), each cell's tile kept
; for the renderer (vw_old_at: columns 0-11 in smap's columns 20-31, 12-19 in sattr's 20-27)
smap_keep:  xor a
            jr smap_k
; the same without clearing (the cells and attributes stay): the last drawing's tiles as they are now
smap_snap:  ld a, 1
smap_k:     ld [sk_cp], a
.r:         push hl
            ld d, h
            ld e, l
            ld b, 12
.k1:        ld a, [hl]
            push hl
            ld hl, 20
            add hl, de
            ld [hl], a
            pop hl
            ld a, [sk_cp]
            and a
            jr nz, .s1
            ld [hl], T_OUTS
.s1:        inc hl
            inc de
            dec b
            jr nz, .k1
            ld b, 8
.k2:        ld a, [hl]
            push hl
            ld hl, SATTR_OFS + 8
            add hl, de
            ld [hl], a
            pop hl
            ld a, [sk_cp]
            and a
            jr nz, .s2
            ld [hl], T_OUTS
.s2:        inc hl
            inc de
            dec b
            jr nz, .k2
            pop hl
            push hl
            ld de, SATTR_OFS
            add hl, de
            ldh a, [is_cgb]                 ; (the Color: the old attributes into WRAM bank 2 at
            and a                           ;   sattr + $D00, for the renderer's rows not drawn
            jr z, .nk                       ;   again: vwf.s vw_skip; four at a time, interrupts
            push hl                         ;   held only that long)
            push bc
            ld d, h
            ld e, l
            ld a, d
            add a, $0D
            ld d, a
            ld b, 5
.kc:        di
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, 1
            ldh [rSVBK], a
            ei
            dec b
            jr nz, .kc
            pop bc
            pop hl
.nk:        ld a, [sk_cp]
            and a
            jr nz, .s3
            ld b, 20
            xor a
.k3:        ld [hl+], a
            dec b
            jr nz, .k3
.s3:        pop hl
            ld de, 32
            add hl, de
            dec c
            jr nz, .r
            ret

; ---- HL = smap + 32 C + B (B = x, C = y); keeps B, C, DE (bank 0: the renderer uses it too)
cell:       push de
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld e, b
            ld d, 0
            add hl, de
            ld de, smap
            add hl, de
            pop de
            ret

; ---- call HL in ROM bank A (from any bank; rombank put back)
bank_call:  ld b, a
            ld a, [rombank]
            push af
            ld a, b
            ld [rombank], a
            ld [MBC5_BANKL], a
            call .go
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            ret
.go:        jp hl

; ---- call fcall / db bank / dw target: the target in that bank with A, BC, DE, HL kept both ways
; (and the flags it returns); the caller's bank mapped again after
fcall:      ld [fc_a], a
            ld a, l
            ld [fc_hl], a
            ld a, h
            ld [fc_hl + 1], a
            pop hl
            ld a, [hl+]
            ld [fc_b], a
            ld a, [hl+]
            ld [fc_t], a
            ld a, [hl+]
            ld [fc_t + 1], a
            push hl
            ld a, [rombank]
            push af
            ld hl, .ret
            push hl
            ld a, [fc_t]
            ld l, a
            ld a, [fc_t + 1]
            ld h, a
            push hl
            ld a, [fc_b]
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, [fc_hl]
            ld l, a
            ld a, [fc_hl + 1]
            ld h, a
            ld a, [fc_a]
            ret
.ret:       push af
            push hl
            ld hl, sp + 5
            ld a, [hl]
            ld [rombank], a
            ld [MBC5_BANKL], a
            pop hl
            pop af
            inc sp
            inc sp
            ret

; ---- VRAM with the LCD on: HL -> DE, BC bytes (BC even), two bytes per check of STAT mode 0 / 1,
; interrupts off from the check to the writes; the Color with no gradient being played (its colours
; are written in H-Blank too), all 16-aligned, from ROM bank 0 / cartridge RAM / work RAM bank 0: by
; H-Blank DMA, a block a line.
; With the LCD off: straight copy. HL, DE end past the bytes, BC 0
vram_copy:  ldh a, [rLCDC]
            bit 7, a
            jr z, memcpy
            ldh a, [is_cgb]
            and a
            jr z, .l
            ld a, [gr_cur]
            and a
            jr nz, .l
            ld a, l
            or e
            or c
            and $0F
            jr nz, .l
            ld a, h                         ; (from ROM bank 0, cartridge RAM or work RAM bank 0:
            cp $40                          ;   memory no interrupt maps another bank over while
            jr c, .h0                       ;   the blocks go, one an H-Blank; the music switches
            cp $A0                          ;   ROM banks)
            jr c, .l
            cp $D0
            jr nc, .l
.h0:        ld a, b
            or c
            ret z
.h:         ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ld a, b
            cp 8
            jr c, .hs
            ld a, $FF                       ; (2 KB a run)
            ldh [rHDMA5], a
            ld a, h
            add a, 8
            ld h, a
            ld a, d
            add a, 8
            ld d, a
            ld a, b
            sub 8
            ld b, a
            call .hw
            ld a, b
            or c
            jr nz, .h
            ret
.hs:        push bc
            swap a
            ld b, a
            ld a, c
            swap a
            and $0F
            or b
            dec a
            or $80
            ldh [rHDMA5], a
            pop bc
            add hl, bc
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            ld bc, 0
.hw:        ldh a, [rHDMA5]
            inc a
            jr nz, .hw
            ret
.l:         di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ei
            dec bc
            dec bc
            ld a, b
            or c
            jr nz, .l
            ret
; ---- the main menu's snapshot (ol.s): tile vw_tid's picture at HL (16 bytes) into cartridge RAM
; bank 2 at $A000 + 16 id (RAM on only for the copy); registers kept but A
ms_tee:     push hl
            push de
            push bc
            ld a, [vw_tid]
            swap a
            ld e, a
            and $0F
            add a, $A0
            ld d, a
            ld a, e
            and $F0
            ld e, a
            ld a, $0A
            ld [$0000], a
            ld a, 2
            ld [$4000], a
            ld b, 16
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            xor a
            ld [$4000], a
            ld [$0000], a
            pop bc
            pop de
            pop hl
            ret
; ---- VRAM fill (as memset) with the LCD on or off: HL, BC bytes (even), A; two bytes per check
vram_set:   ld d, a
            ldh a, [rLCDC]
            bit 7, a
            ld a, d
            jr z, memset
.l:         di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, d
            ld [hl+], a
            ld [hl+], a
            ei
            dec bc
            dec bc
            ld a, b
            or c
            jr nz, .l
            ret
