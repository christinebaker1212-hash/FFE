; FF2 native engine: Super Game Boy. Our own code (FF1's native sgb.s, adapted). On a Super Game
; Boy the plain Game Boy picture's shades (0 white .. 3 black after BGP) become colours: each
; screen sends a palette whose colour n is the colour its shade n stands for, worked out at build
; time from the user's ROM (sgb2.py): the menus (white letters, grey labels, FF2's window blue),
; each map's tile set and the world map (the field's shading by brightness, a colour per shade),
; each battle (its monsters' colours; the windows below in the menus' colours). The border: our
; own drawing (tools/gb/sgb_border.py), no game graphics. Packets wait in a queue and go out from
; the frame wait, SGB_GAP frames apart.

SGB_GAP    = 4
SG_CHR     = $4000          ; (SGB_BANK) the border's tiles
SG_PCT     = $5000          ;   its map and palettes
SG_MENU    = $5900          ;   the menus' four colours
SG_WORLD   = $5908          ;   the world map's
SG_COMBO   = $5A00          ;   per tile-set combination (8 bytes)
SG_BTL     = $6000          ;   per battle (128 x 8)

section wram, $CEA0
sgb_q:      ds 6 * 16       ; (6 slots, in one page)
section wram, $CDC0
sgb_on:     ds 1
sgb_qn:     ds 1
sgb_qi:     ds 1
sgb_gap:    ds 1            ; (tm_cnt when the last packet went out)
tm_cnt:     ds 1            ; the music timer's ticks (snd.s timer_int: 60 a second, the LCD on or off)
sgb_mode:   ds 1            ; what the palettes show: 1 menus, 2 a map (sgb_cur its combination), 3 battle
sgb_cur:    ds 1
sgb_arg:    ds 1
sgb_tmp:    ds 1            ; (the mask mode)
sgb_tk:     ds 1            ; frame waits / ticks still to pass before the next packet (0: free)
sgb_atr:    ds 1            ; the last attributes sent: 0 the whole screen palette 0 (SG_ALL0), else other / unknown
sgb_mk:     ds 1            ; the screen masked black (sgb_mask 2)

section bank 0, $3E00
; HL = a 16-byte packet, sent bit by bit through P1 (each pulse low 6 cycles, high 8 or more: a
; real SGB wants about 5 us). Keeps BC, DE
sgb_send:   push bc
            push de
            xor a
            ldh [rP1], a
            nop
            nop
            nop
            nop
            ld a, $30
            ldh [rP1], a
            nop
            nop
            nop
            nop
            ld b, 16
.byte:      ld e, [hl]
            inc hl
            ld c, 8
.bit:       ld a, $10
            rr e
            jr c, .one
            ld a, $20
.one:       ldh [rP1], a
            nop
            nop
            nop
            nop
            ld a, $30
            ldh [rP1], a
            nop
            nop
            dec c
            jr nz, .bit
            dec b
            jr nz, .byte
            ld a, $20
            ldh [rP1], a
            nop
            nop
            nop
            nop
            ld a, $30
            ldh [rP1], a
            pop de
            pop bc
            ret
; the frame wait's turn: the next queued packet, SGB_GAP frames apart
sgb_tick:   ld a, [sgb_on]
            and a
            ret z
            call sg_rdy
            jr nc, sg_next
            ld a, [sgb_tk]                  ; (not yet: one tick counted)
            dec a
            ld [sgb_tk], a
            ret
; the next queued packet out (none: nothing)
sg_next:    ld a, [sgb_qi]
            ld hl, sgb_qn
            cp [hl]
            jr c, .q
            xor a                           ; (none: the next may go at once, sgb_tk 0)
            ld [sgb_tk], a
            ret
.q:
            inc a
            ld [sgb_qi], a
            dec a
            swap a
            add a, low(sgb_q)
            push hl
            ld l, a
            ld h, high(sgb_q)
            ld a, [hl]                      ; (ATTR_BLK: which one, sgb_atr)
            cp $21
            jr nz, .sd
            push hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]                     ; (the palettes byte | the top row: 0 only for SG_ALL0)
            inc hl
            or [hl]
            ld [sgb_atr], a
            pop hl
.sd:        call sgb_send
            pop hl
            jp sg_stamp
; C: not yet SGB_GAP + 1 music timer ticks since the last packet (time spent loading counts too, the
; LCD on or off; + 1: the last one may have gone just before a tick) nor SGB_GAP ticks / frame waits
; counted (sgb_tk: while interrupts are held, as in the encounter transition). Keeps BC, DE, HL
sg_rdy:     ld a, [sgb_tk]
            and a
            ret z
            push hl
            ld hl, sgb_gap
            ld a, [tm_cnt]
            sub [hl]
            cp SGB_GAP + 1
            pop hl
            ret
; the time of a packet sent (keeps BC, DE, HL)
sg_stamp:   ld a, SGB_GAP
            ld [sgb_tk], a
            ld a, [tm_cnt]
            ld [sgb_gap], a
            ret
; the queue's next packet now if its time has come, from long loads (keeps every register but F)
sgb_pump:   push af
            ld a, [sgb_on]
            and a
            jr z, .x
            call sg_rdy                     ; (only the timer: no tick counted, it may run often)
            jr c, .x
            push hl
            call sg_next
            pop hl
.x:         pop af
            ret
; B frames of busy waiting (boot: about 4 frames between packets)
sgb_delay:  push bc
.f:         ld de, 1750
.l:         dec de
            ld a, d
            or e
            jr nz, .l
            dec b
            jr nz, .f
            pop bc
            ret
; MASK_EN (A = 0 shown, 2 black) once the packets before it are out: a fade's black on the Super Game
; Boy whatever the palette's darkest colour is (the menus' is FF2's window blue). Keeps BC, DE, HL
sgb_mask0:  push hl                         ; (masking: only the gap waited for, before the
            ld [sgb_tmp], a            ;   packets queued)
            ld l, a
.g:         call sg_rdy
            jr nc, sgb_mask.s
            call wait_vbl
            ld a, [sgb_tk]
            dec a
            ld [sgb_tk], a
            jr .g
sgb_mask:   push hl
            ld [sgb_tmp], a            ; (the mode, kept for sgb_mk)
            ld l, a
            ld a, [sgb_on]
            and a
            jr z, .x
.w:         call sg_rdy                     ; (the queue and the gap first)
            jr c, .f
            ld a, [sgb_qi]
            ld h, a
            ld a, [sgb_qn]
            cp h
            jr z, .s
.f:         call wait_vbl
            call sgb_tick
            jr .w
.s:         ld a, [sgb_tmp]            ; (the mode again: sgb_tick takes L)
            and a
            ld hl, sg_mk0
            jr z, .p
            ld hl, sg_mk2
.p:         call sgb_send
            call sg_stamp
            ld a, [sgb_tmp]
            ld [sgb_mk], a
.x:         pop hl
            ret
; the mask taken off if a fade put it on (every fade-in)
sgb_unmask: ld a, [sgb_mk]
            and a
            ret z
            xor a
            jr sgb_mask
sg_mk0:     db $B9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
sg_mk2:     db $B9, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
; screens: the menus' palette (scr_show), a map's (A = its combination; $FF the world map), a
; battle's (A = its id)
sgb_menu:   push hl
            ld hl, sg_menu
            jr sgb_go
sgb_map:    push hl
            ld hl, sg_map
            jr sgb_go
sgb_btl:    push hl
            ld hl, sg_btl
; HL = the SGB bank's routine, A its argument: run on a Super Game Boy (every register kept)
sgb_go:     push af
            ld [sgb_arg], a
            ld a, [sgb_on]
            and a
            jr z, .x
            push bc
            push de
            ld a, SGB_BANK
            call bank_call
            pop de
            pop bc
.x:         pop af
            pop hl
            ret

section bank SGB_BANK, $7000
; ---- boot (not a Color; LCD off, interrupts off): a Super Game Boy answers MLT_REQ; then the
; border (screen frozen; tiles by CHR_TRN, map and palettes by PCT_TRN, each shown as BG tiles)
sgb_detect: xor a
            ld [sgb_on], a
            ld [sgb_qn], a
            ld [sgb_qi], a
            ld [sgb_mode], a
            ld [sgb_tk], a                  ; (0: the first packet at once)
            inc a
            ld [sgb_atr], a                 ; (the attributes unknown)
            ld b, 6
            call sgb_delay
            ld hl, SG_MLT2
            call sgb_send
            ld b, 4
            call sgb_delay
            ld c, 4                         ; two players: the joypad ID changes when P15 pulses
.try:       ld a, $20
            ldh [rP1], a
            ld a, $30
            ldh [rP1], a
            ld a, $10
            ldh [rP1], a
            ld a, $30
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            and 3
            cp 3
            jr nz, .sgb
            dec c
            jr nz, .try
            ret
.sgb:       ld a, 1
            ld [sgb_on], a
            ld hl, SG_MLT1
            call sgb_send
            ld b, 4
            call sgb_delay
            ld hl, SG_FRZ
            call sgb_send
            ld b, 2
            call sgb_delay
            ld hl, SG_CHR
            ld bc, $1000
            ld de, SG_CHRTRN
            call .trn
            ld hl, SG_PCT
            ld bc, $0880
            ld de, SG_PCTTRN
            call .trn
            ld hl, SG_UNM
            jp sgb_send
.trn:       push de
            push bc
            push hl
            ld hl, $8000                    ; tiles cleared
            ld bc, $1800
            xor a
            call memset
            pop hl
            pop bc
            ld de, $8000
            call memcpy
            ld hl, $9800                    ; the map: tiles 0-255 in order, 20 a row
            ld d, 0
            ld b, 13
.r:         ld c, 20
.c:         ld a, d
            ld [hl+], a
            inc d
            dec c
            jr nz, .c
            ld a, l
            add a, 12
            ld l, a
            jr nc, .nh
            inc h
.nh:        dec b
            jr nz, .r
            ld a, %11100100
            ldh [rBGP], a
            xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ld a, %10010001                 ; LCD on, BG tiles $8000, map $9800
            ldh [rLCDC], a
            ld b, 2
            call sgb_delay
            pop hl
            call sgb_send
            ld b, 4
            call sgb_delay
.wv:        ldh a, [rLY]
            cp 144
            jr c, .wv
            xor a
            ldh [rLCDC], a
            ld hl, $8000
            ld bc, $2000
            xor a
            jp memset

; a new screen's packets: the queue restarted
sg_new:     xor a
            ld [sgb_qi], a
            ld [sgb_qn], a
            ret
; DE = the next queue slot, counted
sg_slot:    ld a, [sgb_qn]
            cp 6
            jr c, .ok
            dec a
            ld [sgb_qn], a
.ok:        inc a
            ld [sgb_qn], a
            dec a
            swap a
            add a, low(sgb_q)
            ld e, a
            ld d, high(sgb_q)
            ret
; a 16-byte packet from HL queued
sg_put:     call sg_slot
            ld b, 16
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ret
; PAL01 from four colours at HL (palettes 0 and 1 alike) and the second palette from four at DE
sg_pal01:   push hl
            push de
            call sg_slot
            ld a, $01
            ld [de], a
            inc de
            pop bc                          ; (BC = palette 1's colours)
            pop hl
            push bc
            ld b, 8                         ; colour 0, palette 0's 1-3
.a:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .a
            pop hl
            inc hl
            inc hl
            ld b, 6                         ; palette 1's 1-3
.b:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .b
            xor a
            ld [de], a
            ret
sg_menu:    ld a, [sgb_mode]
            cp 1
            ret z
            call sg_new
            ld a, 1
            ld [sgb_mode], a
            ld hl, SG_MENU
            ld de, SG_MENU
            call sg_pal01
            jr sg_all0
; the combination ($FF the world)
sg_map:     ld a, [sgb_arg]
            ld b, a
            ld a, [sgb_mode]
            cp 2
            jr nz, .n
            ld a, [sgb_cur]
            cp b
            ret z
.n:         ld a, b
            ld [sgb_cur], a
            ld a, 2
            ld [sgb_mode], a
            call sg_new
            ld a, b
            ld hl, SG_WORLD
            inc a
            jr z, .w
            dec a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, SG_COMBO
            add hl, de
.w:         ld d, h
            ld e, l
            call sg_pal01
; the whole screen palette 0 queued, unless the last attributes sent were those (sg_new dropped any
; not sent yet: sgb_atr is what the Super Game Boy has)
sg_all0:    ld a, [sgb_atr]
            and a
            ret z
            ld hl, SG_ALL0
            jp sg_put
; A = the battle: palette 0 its monsters' colours, 1 the menus' (the windows: rows 12-17)
sg_btl:     ld a, [sgb_arg]
            and $7F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, SG_BTL
            add hl, de
            push hl
            call sg_new
            ld a, 3
            ld [sgb_mode], a
            pop hl
            ld de, SG_MENU
            call sg_pal01
            ld hl, SG_BTLATR
            jp sg_put

SG_MLT2:    db $89, $01, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
SG_MLT1:    db $89, $00, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
SG_FRZ:     db $B9, $01, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
SG_UNM:     db $B9, $00, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
SG_CHRTRN:  db $99, $00, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
SG_PCTTRN:  db $A1, $00, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
SG_ALL0:    db $21, $01, $07, $00, 0, 0, 19, 17, 0, 0, 0, 0, 0, 0, 0, 0
SG_BTLATR:  db $21, $01, $07, $05, 0, 12, 19, 17, 0, 0, 0, 0, 0, 0, 0, 0
