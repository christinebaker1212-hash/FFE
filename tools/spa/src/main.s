; ---- Sonic Pocket Adventure for Game Boy Color: boot, interrupts, frame wait, joypad.
; Our own code (no game code); the game's data comes from the owner's ROM at build time.

section bank 0, $0040
            jp vbl_isr
section bank 0, $0048
            jp stat_isr
section bank 0, $0050
#if T_SAMP
; test builds (--samp): the timer samples where the CPU is: 8-byte entries in WRAM 7 $D400-$DEFF (PC, ROM bank,
; LY, the word above the interrupted stack, oi), the next entry's address at $DFF0 (vectors $58-$60 unused)
samp_isr:   push af
            push hl
            ldh a, [rSVBK]
            push af
            push de
            push bc
            ld a, 7
            ldh [rSVBK], a
            ld hl, $DFF0
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h
            sub $D4
            cp $0B
            jr c, .k
            ld hl, $D400
.k:         ld d, h
            ld e, l
            ld hl, sp + 10
            ld b, 4
.c:         ld a, [hl+]                     ; (PC, then the stack word above; then the object running)
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ldh a, [oi]                     ; (NOBJ outside the object loop)
            ld [de], a
            inc de
            inc de
            ldh a, [cur_rb]
            ld [de], a
            inc de
            ldh a, [rLY]
            ld [de], a
            inc de
            ld a, e
            ld [$DFF0], a
            ld a, d
            ld [$DFF1], a
            pop bc
            pop de
            pop af
            ldh [rSVBK], a
            pop hl
            pop af
            reti
samp_init:  ld a, T_SAMP
            and a
            ret z
            ld a, 256 - 125                 ; (every 2000 M-cycles: 65536 Hz x 2)
            ldh [rTMA], a
            ld a, 6
            ldh [rTAC], a
            ret
#else
samp_init:  ret
; ---- the boss (boss.s, bow.s; bo_v bit 0: its map composited into the background): the step's
; overlay (BOW_BUILD, WRAM 7), a map copy every step, and the step's sprites, Sonic's tiles and scroll
; held for the V-Blank whose flip shows that copy (bo_vblk), so the boss's parts never part
bo_step:    ldh a, [bo_v]
            rra
            ret nc
            ld a, 7
            ldh [rSVBK], a
            call BOW_BUILD
            ld a, 1
            ldh [rSVBK], a
            ld [map_dirty], a
            ld a, [cam_x]
            ldh [bo_scx], a
            ldh a, [bo_shk]
            ld b, a
            ld a, [cam_y]
            add a, b
            ldh [bo_scy], a
            ret
bo_oam:     ldh a, [bo_v]
            rra
            jp nc, hram_dma
            ret
bo_sprup:   ldh a, [bo_v]
            rra
            jp nc, spr_upload
            ret
bo_scroll:  ldh a, [bo_v]
            rra
            jp nc, set_scroll
            ret
bo_vblk:    push bc
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            ldh a, [cur_rb]
            push af
            ldh a, [bo_flp]
            and a
            jr z, .v
            ldh a, [bo_v]
            rra
            jr nc, .v
            call hram_dma
            call spr_upload
            ldh a, [bo_scx]
            ldh [rSCX], a
            ldh a, [bo_scy]
            ldh [rSCY], a
.v:         ld a, 7
            ldh [rSVBK], a
            call BOW_VBL
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            ret
#endif
section bank 0, $0100
            nop
            jp start

section bank 0, $0150
; boot: A = $11 on a Game Boy Color; anything else gets the "Color only" screen (Lot Check)
start:      di
            ld sp, $C800
            cp $11
            jp nz, not_cgb
            ld a, [rKEY1]                   ; double speed
            bit 7, a
            jr nz, .ds
            ld a, 1
            ld [rKEY1], a
            xor a
            ldh [rIE], a
            ld a, $30
            ldh [rP1], a
            stop
.ds:        call lcd_off
            call clear_ram
            call snd_init
            call opt_init
            xor a
            ldh [rIF], a
            ld a, 1                         ; V-Blank only
            ldh [rIE], a
            ei
            jp title_far

; the LCD off, in V-Blank (Lot Check)
lcd_off:    ldh a, [rLCDC]
            bit 7, a
            ret z
.w:         ldh a, [rLY]
            cp 144
            jr c, .w
            ldh a, [rLCDC]
            res 7, a
            ldh [rLCDC], a
            ret

; work RAM $C000-$CFFF and banks 1-7 cleared, HRAM too (Lot Check: memory cleared at boot)
; the level's start (game.s level_load): the boss's VRAM slots (the last CW x CH tiles of VRAM bank 1
; $9000-$97FF: slots 383 down) kept out of the tile cache, nothing shown
bo_lvl:     xor a
            ldh [bo_v], a
            ldh [bo_flp], a
            ldh [bo_shk], a
            ld [bo_shp + 2], a
            ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [$4F00]
            dec a
            ret nz
            ld a, [$4F03]
            ld b, a
            ld a, [$4F04]
            ld c, a
            xor a
.m:         add a, b                        ; CW x CH
            dec c
            jr nz, .m
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld hl, SLOT_REF + 383
.r:         ld [hl], $FF
            dec hl
            dec b
            jr nz, .r
            ld a, 1
            ldh [rSVBK], a
            ret
; HL -> DE, BC bytes from ROM bank A; the caller's bank (hbank) back
bo_bcopy:   ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call memcpy
            jp rbank
clear_ram:  ld hl, $C000                    ; (the stack: $C780-$C7FF, in use)
            ld bc, $0780
            call memclr
            ld hl, $C800
            ld bc, $0800
            call memclr
            ld a, 1
.b:         ldh [rSVBK], a
            push af
            ld hl, $D000
            ld bc, $1000
            call memclr
            pop af
            inc a
            cp 8
            jr nz, .b
            ld a, 1
            ldh [rSVBK], a
            ld hl, $FF80
            ld b, $7F
            xor a
.h:         ld [hl+], a
            dec b
            jr nz, .h
            ret

memclr:     xor a
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, memclr
            ret
memcpy:     ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, memcpy
            ret

; ---- V-Blank: counted; the main loop does the frame's VRAM work right after its wait
vbl_isr:    push af
            ldh a, [vbl_cnt]
            inc a
            ldh [vbl_cnt], a
            ldh a, [map_fl]                  ; the hidden BG map whole (view.s map_copy): shown
            and a
            jr z, .nf
            ldh a, [rHDMA5]
            bit 7, a
            jr z, .nf
            xor a
            ldh [map_fl], a
            ldh a, [map_bk]
            xor $98 ^ $9C
            ldh [map_bk], a
            ldh a, [rLCDC]
            xor 8
            ldh [rLCDC], a
            ld a, 1                         ; (boss.s: the copy that carries the boss is up)
            ldh [bo_flp], a
.nf:        ldh a, [bo_v]
            and a
            call nz, bo_vblk
            ldh a, [rLCDC]                  ; the HUD's top lines: sprites over the foreground
            res 0, a                        ;   (stat_isr: the BG's priority back at HUD_TOP)
            ldh [rLCDC], a
            ld a, HUD_TOP
            ldh [rLYC], a
            ldh a, [in_step]                ; the V-Blank in the middle of a step: tile uploads
            and a                           ;   (view.s flush; the staging ring is in WRAM: no ROM
            jr z, .x                        ;   bank needed; WRAM and VRAM banks kept)
            push bc
            ldh a, [vbl_last]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            pop bc
            dec a
            jr nz, .x
            xor a
            ldh [in_step], a
            push bc
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            call flush                      ; (it maps the step's bank back: cur_rb)
            pop af
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
.x:         pop af
            reti

; wait for the game step: the NGPC game runs at 30 steps a second (spa.asm WaitSomeFrames with
; FrameWaitCnt 2), so a step starts at every second V-Blank. A step that ran past it: a lag
; frame, counted (lag_n), and the step starts at once.
wait_vbl:   call oq_idle                    ; (released lines' counts in the spare time)
            ldh a, [vbl_last]
            add a, 2
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            jr nz, .nz
            ldh a, [rLY]                    ; (its V-Blank already over: late too)
            cp 144
            jr nc, .go
            ld a, 1
.nz:        bit 7, a
            jr nz, .w
            ldh a, [lag_n]                  ; (late: the next V-Blank, for the V-Blank work)
            inc a
            ldh [lag_n], a
            ldh a, [vbl_cnt]
            inc a
            ld b, a
.w:         ldh a, [rHDMA5]                 ; (an H-Blank DMA does not run while halted)
            bit 7, a
            jr z, .b
            ld a, [tq_n]                    ; (the free lines: queued tiles in the H-Blanks)
            and a
            jr z, .h
            ldh a, [rLY]
            cp 141
            jr nc, .h
            push bc
            call idle_up
            pop bc
            jr .b
.h:         halt
.b:         ldh a, [vbl_cnt]
            cp b
            jr nz, .w
.go:        ld a, b
            ldh [vbl_last], a
            ret
; wait for the next V-Blank only (loads, screens outside the game step)
wait_one:   ldh a, [vbl_cnt]
            ld b, a
.w:         halt
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
            ldh [vbl_last], a
            ret

; the joypad -> pad (held: bit 0 right, 1 left, 2 up, 3 down, 4 A, 5 B, 6 Select, 7 Start), pad_new
read_pad:   ld a, $20
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            ld b, a
            ld a, $10
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            swap a
            or b
            ld b, a
            ld a, $30
            ldh [rP1], a
            ldh a, [pad]
            cpl
            and b
            ldh [pad_new], a
            ld a, b
            ldh [pad], a
            ret

; ---- not a Game Boy Color: the message (bank 2, with the font it uses)
not_cgb:    ld a, 2
            ld [MBC5_BANKL], a
            jp ncg_b2
main_end:

section hram, $FF80
vbl_cnt:    ds 1
pad:        ds 1
pad_new:    ds 1
vbl_last:   ds 1
lag_n:      ds 1
in_step:    ds 1
cur_rb:     ds 1                            ; (the ROM bank mapped: interrupts restore it)
map_fl:     ds 1                            ; 1: the hidden BG map whole once the H-Blank copy ends
map_bk:     ds 1                            ; the hidden BG map's address high ($98 / $9C; view.s)
bo_v:       ds 1                            ; the boss (boss.s): bit 0 its map shown, bit 1 palettes due
bo_flp:     ds 1                            ; (a map flip in this V-Blank)
bo_scx:     ds 1                            ; (the scroll held for that flip)

section bank 2, $4000
; ---- not a Game Boy Color: the message (the game's own font from the ROM, this bank's $7000)
ncg_b2:     ld sp, $C800
            call lcd_off
            ld a, 2
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld hl, $7000
            ld de, $8000 + 16 * $20
            ld bc, 16 * $60
            call memcpy
            ld hl, $9800
            ld bc, 32 * 32
.c:         ld a, $20
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .c
            ld hl, ncg_txt
            ld de, $9800 + 32 * 7 + 1
.t:         ld a, [hl+]
            and a
            jr z, .d
            cp 1
            jr z, .nl
            ld [de], a
            inc de
            jr .t
.nl:        ld a, e
            and $E0
            add a, 32 + 1
            ld e, a
            jr nc, .t
            inc d
            jr .t
.d:         ld a, %11100100
            ldh [rBGP], a
            ld a, $91
            ldh [rLCDC], a
.s:         halt
            jr .s
ncg_txt:    db "This Game Pak works", 1, "only on the Game Boy", 1, "Color.", 0
