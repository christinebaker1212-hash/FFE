; FF2 native engine (docs/ff2-native.md): core in bank 0. Our own code.
; Boot (memory cleared, Color detected, double speed on the Color), the V-Blank handler (OAM DMA,
; the screen flip, Color palettes), the frame wait, the joypad, copies, VRAM writes with the LCD on
; (only in STAT mode 0 / 1, interrupts off from the test to the write: docs/gb-lessons.md).

LCDC_BASE  = $83            ; LCD on, BG on, sprites on (8 x 8); bit 4 / bit 3 set by the screen page
rKEY1      = $FF4D
rVBK       = $FF4F
rSVBK      = $FF70
rBCPS      = $FF68
rBCPD      = $FF69
rOCPS      = $FF6A
rOCPD      = $FF6B
SAVE_PAGE  = $D000          ; FF2's save page ($6000-$62FF on the NES) lives here

section wram, $C000
smap:       ds 32 * 18      ; the screen being built: tile ids (rows of 32, 20 used)
section wram, $C300
sattr:      ds 32 * 18      ;   and its Color attributes (palette, VRAM bank): smap + $300 (ui.s
                            ;   put_cell reaches it by adding 3 to the high byte)
section wram, $C600
pool:       ds 128 * 16     ; the screen's own tiles (ids 0-127): $C600-$CDFF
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
pool_n:     ds 1            ; pool tiles used by the screen being built
scr_page:   ds 1            ; 0: map $9800 + tiles $8000 shown; 1: $9C00 + $9000
pal_buf:    ds 128          ; Color palettes: BG 0-7, OBJ 0-7 (sent when pal_pend)
pad_rep:    ds 1            ; frames a direction has been held
section wram, $D000
save_page:  ds $300         ; FF2's save page (the NES's $6000-$62FF)
section wram, $D300
ext_page:   ds $100         ; the native game's own part of a save (Config, keyword memory, Bestiary, ...)

section hram, $FF80
hram_dma:   ds 10
is_cgb:     ds 1
tmp:        ds 4

section bank 0, $0040
            jp vblank
section bank 0, $0048
            reti
section bank 0, $0050
            reti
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
            ld a, %00111011                 ; DMG (FF2's indices): 0 outside black, 1 grey dark grey,
            ldh [rBGP], a                   ;   2 window inside black, 3 white
            ld a, %00011100                 ; the hand: 1 black outline, 2 light grey, 3 white
            ldh [rOBP0], a
            ldh [rOBP1], a
            xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ld a, UI_BANK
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
            ld a, [vb_lcdc]
            and a
            jr z, .nf
            ldh [rLCDC], a
            xor a
            ld [vb_lcdc], a
.nf:        ld a, [pal_pend]
            and a
            call nz, pal_send
            ld hl, frames
            inc [hl]
            jr nz, .f
            inc hl
            inc [hl]
.f:         ld a, 1
            ld [vbl_done], a
            pop hl
            pop de
            pop bc
            pop af
            reti

; Color palettes from pal_buf (V-Blank only)
pal_send:   xor a
            ld [pal_pend], a
            ldh a, [is_cgb]
            and a
            ret z
            ld a, $80
            ldh [rBCPS], a
            ld hl, pal_buf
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

; ---- the next frame: wait for the V-Blank handler, then read the joypad. The check and the halt
; with interrupts off: an interrupt between them cannot make the wait miss a frame.
wait_frame: di
            ld a, [vbl_done]
            and a
            jr nz, .got
            halt
            nop
            ei
            jr wait_frame
.got:       xor a
            ld [vbl_done], a
            ei
            ; fall through
read_pad:   push bc
            push de
            call .rd
            pop de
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
            ld a, $30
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
            ret
.h:         ld a, [pad_rep]
            inc a
            ld [pad_rep], a
            cp 18
            ret c
            sub 4
            ld [pad_rep], a
            ld a, [pad_new]
            or d
            ld [pad_new], a
            ret

; ---- copies
; HL -> DE, BC bytes
memcpy:     ld a, b
            or c
            ret z
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .l
            ret
; HL, BC bytes of A
memset:     ld d, a
            ld a, b
            or c
            ret z
.l:         ld a, d
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .l
            ret
; from ROM bank A: HL -> DE, BC bytes (returns with the caller's bank mapped)
far_copy:   push af
            ld a, [rombank]
            ld [tmp], a
            pop af
            ld [MBC5_BANKL], a
            call memcpy
            ld a, [tmp]
            ld [MBC5_BANKL], a
            ret
; one byte from ROM bank A at HL -> A (HL kept)
far_byte:   push bc
            ld b, a
            ld a, [rombank]
            ld c, a
            ld a, b
            ld [MBC5_BANKL], a
            ld b, [hl]
            ld a, c
            ld [MBC5_BANKL], a
            ld a, b
            pop bc
            ret

; ---- VRAM with the LCD on: HL -> DE, BC bytes (BC even), two bytes per check of STAT mode 0 / 1,
; interrupts off from the check to the writes. With the LCD off: straight copy.
vram_copy:  ldh a, [rLCDC]
            bit 7, a
            jr z, memcpy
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
