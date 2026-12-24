section bank CARDB, ssram_end
; ---- the special stage's results (special_stage_messages.c SSRes_Init .. SSRes_Exit; special_stage.c SpcStg_ShowRes):
; run by ss.s ss_run after the stage's fade to white. The NGPC draws it on scroll plane 1 over a white backdrop and
; slides its rows in by scroll bands (SetScrlBands, SlideBands_In: a timer interrupt sets the plane's X for each band
; of lines); here the same map cells (ssres.py: tiles, pictures, labels, palettes made at build time from the owner's
; ROM) and SCX set for each band by line interrupts (sr_stat: LYC the line before a band's first, then its H-Blank).
; The slide's steps (each band's X, and which rows SSRes_Slide draws whole after it) are worked out at build time
; (ssres.py band_data). The map is written into a shadow (rows 1-16) and the rows that changed go up by general DMA
; in the V-Blank after the step, with the bands' new X and the sprites (emeralds 3-5: OBJ palettes 0-2).

SRT        = $C800                  ; the map's shadow: tiles, rows 1-16 (32 bytes a row; the tube's palette tables)
SRA        = $CA00                  ; their attributes (SRT + $200)
SRD        = $CC00                  ; the rows changed (16; ss.s SSRAM's place: its routines are done)
SRP        = $CC80                  ; the palettes to load (8 BG, 3 OBJ: 88 bytes)
SR_ISR     = $CD00                  ; the interrupt routines' copy (sr_isr .. sr_isr_end)
SR_TB      = $4000                  ; (bank SSR_B: the tiles, then the fade's 16 palette sets)
SR_PB      = $4000 + SSR_NT * 16

SR_INIT    = 0                      ; SSRes's states
SR_MUSIC   = 1
SR_SLIDE   = 2
SR_SEND    = 3
SR_TGO     = 4
SR_TALLY   = 5
SR_CONT    = 6
SR_WAIT    = 7
SR_EXIT    = 8

; the results: from the stage's rings (CurSSRings), EnoughSSRings and the flower (SpcStg's Angle: a continue)
ssr_run:
            call lcd_off                    ; (white on a Color, as the stage's end)
            di
            xor a
            ldh [rIE], a
            ldh [rSTAT], a
            ldh [rIF], a
            ldh [rVBK], a
            ld hl, SRT                      ; the shadows and the work cleared
            ld bc, SRP - SRT
            call memclr
            ld a, [ssp_rng]
            ld [sr_rng], a
            ld a, [ssp_rng + 1]
            ld [sr_rng + 1], a
            ld a, [ss_en]                   ; Signal: bit 0 cleared, bit 1 a continue (SpcStg_ShowRes)
            and 1
            ld b, a
            ld a, [ssp_flw]
            and a
            jr z, .nf
            set 1, b
            ld hl, conts                    ; AddContinue
            inc [hl]
.nf:        ld a, b
            ld [sr_sig], a
            ld hl, $9800                    ; the maps: tile 0 (empty), attributes 0
            ld bc, $0400
            call memclr
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $0400
            call memclr
            xor a
            ldh [rVBK], a
            ld hl, SR_TB                    ; the tiles (SSRes_Init: TDat_250462, the font's letters)
            ld de, $8000
            ld bc, SSR_NT * 16
            ld a, SSR_B
            call ss_rdf
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            ld a, 15                        ; the palettes (SetPaletteList), loaded now
            ld [sr_fl], a
            call sr_pal
            call sr_pup
            ld a, 200                       ; the clear bonus (SSRes_Slide: $C8 when cleared)
            ld b, a
            ld a, [sr_sig]
            rra
            jr c, .cb
            ld b, 0
.cb:        ld a, b
            ld [sr_clu], a
            ld hl, sr_bands0                ; the bands (SSRes_BandsIn, or _BandsOut when cleared)
            jr nc, .bi
            ld hl, sr_bands1
.bi:        ld de, sr_x
            ld bc, 12                       ; (their first X, the lines' LYC)
            call memcpy
            ld a, [hl+]
            ld [sr_n], a
            ld a, l
            ld [sr_sp], a
            ld a, h
            ld [sr_sp + 1], a
            ld hl, sr_x
            ld de, sr_xn
            ld bc, 6
            call memcpy
            ld a, $FF
            ld [sr_snd], a
            ld a, 1
            ld [sr_bon], a
            call sr_emo                     ; (the emerald sprites at the bands' first X)
            ld hl, sr_isr                   ; the interrupt routines
            ld de, SR_ISR
            ld bc, sr_isr_end - sr_isr
            call memcpy
            ld a, $C3
            ldh [vbl_vec], a
            ld [stat_vec], a
            ld a, low(SR_ISR + sr_vbl - sr_isr)
            ldh [vbl_vec + 1], a
            ld a, high(SR_ISR + sr_vbl - sr_isr)
            ldh [vbl_vec + 2], a
            ld a, low(SR_ISR + sr_stat - sr_isr)
            ld [stat_vec + 1], a
            ld a, high(SR_ISR + sr_stat - sr_isr)
            ld [stat_vec + 2], a
            ld a, 4                         ; LoadSoundGroup 4
            call snd_group
            ld a, 4                         ; (the NGPC's lines 4-147)
            ldh [rSCY], a
            ld a, [sr_x + 5]
            ldh [rSCX], a
            ld a, 1
            ld [sr_nf], a
            ld a, %10010111                 ; LCD on, BG tiles $8000, map $9800, 8 x 16 sprites
            ldh [rLCDC], a
            xor a
            ldh [rIF], a
            ld a, 3
            ldh [rIE], a
            ldh a, [vbl_cnt]
            ld [sr_vl], a
            ei
.loop:      call sr_wait
            call read_pad
            call sr_step
            ld a, 1                         ; (the step's map rows, X and sprites: up in the next V-Blank)
            ld [sr_nf], a
            ld a, [sr_done]
            and a
            jr z, .loop
.w:         di                              ; (as main.s wait_chg)
            ld a, [sr_nf]                   ; (the last one up)
            and a
            jr z, .wx
            halt
            nop
            ei
            jr .w
.wx:        reti

; the step's V-Blank (every second one: 30 steps a second)
sr_wait:    ld a, [sr_vl]
            add a, 2
            ld b, a
.w:         di                              ; (no V-Blank between the check and the halt)
            ldh a, [vbl_cnt]
            sub b
            bit 7, a
            jr z, .go
            halt
            nop
            ei
            jr .w
.go:        ei
            cp 2
            jr nc, .rs
            ld a, b
            ld [sr_vl], a
            ret
.rs:        ldh a, [vbl_cnt]
            ld [sr_vl], a
            ret

; ---- a step: SSRes's state, then the counting sound (TallySnd) and the fade (FadeOutToBlack), as the objects run
sr_step:    call .st
            ld a, [sr_snd]                  ; TallySnd_Main
            inc a
            jr z, .nt
            ld a, [sr_tsig]
            dec a
            jr nz, .tc
            ld a, $FF
            ld [sr_snd], a
            ld hl, $A6                      ; (Score Results Finished)
            call snd_play
            jr .nt
.tc:        ld hl, sr_snd
            inc [hl]
            ld a, [hl]
            cp 3
            jr c, .nt
            ld [hl], 0
            ld hl, $A8                      ; (Score Results Counting)
            call snd_play
.nt:        ld a, [sr_fon]                  ; FadeOutBlk_Main: a level after each delay of 1
            and a
            ret z
            ld hl, sr_fdl
            dec [hl]
            bit 7, [hl]
            ret z
            ld [hl], 1
            ld hl, sr_fl
            dec [hl]
            jr nz, .fp
            ld a, 1
            ld [sr_fdn], a
            xor a
            ld [sr_fon], a
.fp:        jp sr_pal

.st:        ld a, [sr_st]
            add a, a
            ld e, a
            ld d, 0
            ld hl, .tab
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
.tab:       dw .init, .music, .slide, .send, .tgo, .tally, .cont, .wait, .exit

.init:      ld a, SR_MUSIC                  ; (SSRes_Init: loaded before the display came on)
            ld [sr_st], a
            ret
.music:     ld hl, $24                      ; SSRes_Music: the Act Clear music
            call snd_play
            ld a, SR_SLIDE
            ld [sr_st], a
            ret

; SSRes_Slide: the titles (cut by the band's place), the emeralds, the labels; the bands a step on; the rows whole
; and the numbers once their bands are in range
.slide:     ld a, [sr_sig]
            rra
            jr c, .sc
            ld hl, sr_pic3                  ; SPECIAL STAGE from column 2, 12 columns at $90CA
            ld de, $9865
            ld bc, $020C
            call sr_pic
            jr .se
.sc:        ld hl, sr_pic1                  ; SONIC GOT A from column 1, 12 columns at $9048
            ld de, $9824
            ld bc, $010C
            call sr_pic
            ld hl, sr_pic2                  ; CHAOS EMERALD!, 12 columns at $9104
            ld de, $9882
            ld bc, $000C
            call sr_pic
.se:        call sr_emr
            ld hl, sr_labels                ; RING BONUS, CLEAR BONUS, TOTAL SCORE
            ld c, 3
.lb:        ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld b, a
            push hl
            push bc
            push de
            ld e, l
            ld d, h
            pop hl
            call sr_cells
            pop bc
            pop hl
            ld a, b
            add a, a
            add a, l
            ld l, a
            jr nc, .ln
            inc h
.ln:        dec c
            jr nz, .lb
            ld a, [sr_sp]                   ; SlideBands_In
            ld l, a
            ld a, [sr_sp + 1]
            ld h, a
            ld de, sr_xn
            ld bc, 6
            call memcpy
            ld a, [hl+]
            ld [sr_f], a
            ld a, l
            ld [sr_sp], a
            ld a, h
            ld [sr_sp + 1], a
            call sr_emo
            ld hl, sr_n
            dec [hl]
            jr nz, .sr
            ld a, SR_SEND
            ld [sr_st], a
.sr:        ld a, [sr_f]
            rra
            jr nc, .s1
            push af
            ld a, [sr_sig]
            rra
            jr c, .s1c
            ld hl, sr_pic3                  ; whole at $90C6
            ld de, $9863
            ld bc, $000E
            call sr_pic
            jr .s1x
.s1c:       ld hl, sr_pic1                  ; whole at $9046
            ld de, $9823
            ld bc, $000D
            call sr_pic
.s1x:       pop af
.s1:        rra
            jr nc, .s2
            push af
            ld hl, sr_pic2                  ; 15 columns
            ld de, $9882
            ld bc, $000F
            call sr_pic
            pop af
.s2:        rra
            jr nc, .s3
            push af
            call sr_nrng
            pop af
.s3:        rra
            jr nc, .s4
            push af
            call sr_nclr
            pop af
.s4:        rra
            ret nc
            jp sr_nsc

; SSRes_SlideEnd: the bands off, 60 steps (SSRes_TallyGo from this one)
.send:      xor a
            ld [sr_bon], a
            ld a, 60
            ld [sr_t], a
            ld a, SR_TGO
            ld [sr_st], a
.tgo:       ld hl, sr_t
            dec [hl]
            ret nz
            xor a                           ; TallySnd (its counter at 2)
            ld [sr_tsig], a
            ld a, 2
            ld [sr_snd], a
            ld a, SR_TALLY
            ld [sr_st], a
; SSRes_Tally: the rings a step at a time (GetCountStep's step is not read: one), the clear bonus 2 a step, into the
; score by 100s; A or B held: all at once
.tally:     ldh a, [pad]
            and $30
            jr z, .tn
            ld hl, sr_rng
            call sr_m100
            call sr_add
            ld hl, sr_clu
            call sr_m100b
            call sr_add
            xor a
            ld [sr_rng], a
            ld [sr_rng + 1], a
            ld [sr_clu], a
            call sr_nums
            jr .tend
.tn:        ld c, 2
            ld a, [sr_rng]
            ld b, a
            ld a, [sr_rng + 1]
            or b
            jr z, .tk
            ld hl, sr_rng
            ld a, [hl]
            sub 1
            ld [hl+], a
            jr nc, .tr
            dec [hl]
.tr:        ld hl, 100
            push bc
            call add_score
            pop bc
            dec c
.tk:        ld a, [sr_clu]
            and a
            jr nz, .tcl
            push bc
            call sr_nums
            pop bc
            ld a, c
            cp 2
            ret nz
            jr .tend
.tcl:       sub 2
            ld [sr_clu], a
            ld hl, 200
            call add_score
            jp sr_nums
.tend:      ld a, 45
            ld [sr_t], a
            ld a, 1
            ld [sr_tsig], a
            ld a, SR_CONT
            ld [sr_st], a
; SSRes_Continue: after 45 steps CONTINUE +1 with its sound when one was earned (blinking 120 steps), else 10
.cont:      ld hl, sr_t
            dec [hl]
            ret nz
            ld a, [sr_sig]
            and 2
            ld a, 10
            jr z, .cw
            ld a, $0B
            call snd_group
            ld hl, $C6
            call snd_play
            call sr_cshow
            ld a, 120
.cw:        ld [sr_t], a
            xor a
            ld [sr_bl], a
            ld a, SR_WAIT
            ld [sr_st], a
.wait:      call sr_blink
            ld hl, sr_t
            dec [hl]
            ret nz
            ld a, 1                         ; FadeOutToBlack (its delay 1: the first step none)
            ld [sr_fon], a
            ld [sr_fdl], a
            ld a, SR_EXIT
            ld [sr_st], a
.exit:      call sr_blink
            ld a, [sr_fdn]
            and a
            ret z
            ld [sr_done], a
            ret

; SSRes_BlinkCont: shown 15 steps, hidden 15
sr_blink:   ld a, [sr_sig]
            and 2
            ret z
            ld a, [sr_bl]
            inc a
            cp 30
            jr c, .b
            xor a
.b:         ld [sr_bl], a
            cp 15
            jr c, sr_cshow
            ld de, sr_zero
            jr sr_cput
sr_cshow:   ld de, sr_cont
sr_cput:    ld hl, $9A04                    ; ($9408)
            ld b, 12
            jp sr_cells

; the emeralds got (GetEmeraldBMask; DrawLargeNumber: $130 $131 over $140 $141, palette 16 - n): 0-2 in the map
; (palettes 5-7), 3-5 sprites (sr_emo)
sr_emr:     ld a, [ss_emr]
            ld c, a
            ld b, 0
            ld hl, $9904                    ; ($9208)
.l:         rr c
            jr nc, .n
            push bc
            push hl
            ld a, b
            add a, 5
            ld e, a
            ld hl, sr_ebuf
            ld a, [sr_emrt]
            ld [hl+], a
            ld [hl], e
            inc hl
            ld a, [sr_emrt + 1]
            ld [hl+], a
            ld [hl], e
            inc hl
            ld a, [sr_emrt + 2]
            ld [hl+], a
            ld [hl], e
            inc hl
            ld a, [sr_emrt + 3]
            ld [hl+], a
            ld [hl], e
            pop hl
            push hl
            ld de, sr_ebuf
            ld b, 2
            call sr_cells
            pop hl
            push hl
            ld de, 32
            add hl, de
            ld de, sr_ebuf + 4
            ld b, 2
            call sr_cells
            pop hl
            pop bc
.n:         inc hl
            inc hl
            inc b
            ld a, b
            cp 3
            jr c, .l
            ret
; emeralds 3-5 as sprites at their cells less band 2's X (OAM 0-5)
sr_emo:     ld a, [ss_emr]
            swap a
            rlca
            ld c, a                         ; (bit 3 -> bit 0)
            ld hl, OAMBUF
            ld b, 0
.l:         rr c
            jr nc, .h
            ld a, b                         ; x = (8 (10 + 2 k) - X) & 255, + 8
            add a, a
            add a, 10
            add a, a
            add a, a
            add a, a
            ld d, a
            ld a, [sr_xn + 2]
            ld e, a
            ld a, d
            sub e
            add a, 8
            ld d, a
            ld a, 60 + 16
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, [sr_emrt + 4]
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, 60 + 16
            ld [hl+], a
            ld a, d
            add a, 8
            ld [hl+], a
            ld a, [sr_emrt + 4]
            add a, 2
            ld [hl+], a
            ld a, b
            ld [hl+], a
            jr .n
.h:         xor a
            ld [hl+], a
            inc hl
            inc hl
            inc hl
            ld [hl+], a
            inc hl
            inc hl
            inc hl
.n:         inc b
            ld a, b
            cp 3
            jr c, .l
            ret

; a picture's 3 rows: HL the picture (w, h, then tile / attribute pairs), DE the map address, B the first column,
; C the columns (CopyTileMapBlk)
sr_pic:     ld a, [hl+]
            ld [sr_pw], a
            inc hl
            ld a, b
            add a, a
            add a, l
            ld l, a
            jr nc, .a
            inc h
.a:         ld a, 3
.r:         push af
            push bc
            push de
            push hl
            ld b, c
            ld a, l
            ld l, e
            ld e, a
            ld a, h
            ld h, d
            ld d, a
            call sr_cells
            pop hl
            pop de
            pop bc
            ld a, [sr_pw]                   ; the next row
            add a, a
            add a, l
            ld l, a
            jr nc, .b
            inc h
.b:         ld a, e
            add a, 32
            ld e, a
            jr nc, .c
            inc d
.c:         pop af
            dec a
            jr nz, .r
            ret

; B cells (tile, attribute pairs at DE) into the shadow at map address HL (one row); the row marked if one changed
sr_cells:   push bc
            ld bc, SRT - $9820
            add hl, bc
            pop bc
            ld c, 0
.l:         ld a, [de]
            inc de
            cp [hl]
            jr z, .t
            ld [hl], a
            ld c, 1
.t:         inc h
            inc h
            ld a, [de]
            inc de
            cp [hl]
            jr z, .a
            ld [hl], a
            ld c, 1
.a:         dec h
            dec h
            inc hl
            dec b
            jr nz, .l
            dec hl
            ld a, c
            and a
            ret z
            ld a, l                         ; the row: (HL - SRT) >> 5
            and $E0
            swap a
            rrca
            ld c, a
            ld a, h
            sub high(SRT)
            add a, a
            add a, a
            add a, a
            or c
            add a, low(SRD)
            ld l, a
            ld h, high(SRD)
            ld [hl], 1
            ret

; ---- the numbers (PrintBCDNum: 8 places, leading zeros as spaces): SSRes_DrawNums
sr_nums:    call sr_nclr
            call sr_nsc
sr_nrng:    ld hl, sr_rng                   ; the ring bonus: rings x 100 at $92D6
            call sr_m100
            ld hl, $996B
            jr sr_num
sr_nclr:    ld hl, sr_clu                   ; the clear bonus x 100 at $9316
            call sr_m100b
            ld hl, $998B
            jr sr_num
sr_nsc:     ld hl, score                    ; the score at $9396
            ld de, sr_v
            ld bc, 4
            call memcpy
            ld hl, $99CB
; sr_v (32 bits, below 10^8) at map address HL
sr_num:     push hl
            ld hl, sr_ebuf
            ld de, .pw
            ld b, 7                         ; the places 10^7 .. 10: subtractions
.p:         ld c, 0
.s:         push hl
            ld hl, sr_v
            ld a, [de]
            push de
            ld e, a
            ld a, [hl]
            sub e
            ld [hl+], a
            pop de
            push de
            inc de
            ld a, [de]
            ld e, a
            ld a, [hl]
            sbc e
            ld [hl+], a
            pop de
            push de
            inc de
            inc de
            ld a, [de]
            ld e, a
            ld a, [hl]
            sbc e
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl], a
            pop de
            pop hl
            jr c, .ov
            inc c
            jr .s
.ov:        push hl                         ; (back: + the place)
            ld hl, sr_v
            ld a, [de]
            add a, [hl]
            ld [hl+], a
            inc de
            ld a, [de]
            adc a, [hl]
            ld [hl+], a
            inc de
            ld a, [de]
            adc a, [hl]
            ld [hl+], a
            ld a, 0
            adc a, [hl]
            ld [hl], a
            inc de
            pop hl
            ld a, c
            ld [hl+], a
            dec b
            jr nz, .p
            ld a, [sr_v]
            ld [hl], a
            ld hl, sr_ebuf                  ; the digits -> cells (leading zeros: empty)
            ld de, sr_nbuf
            ld b, 8
            ld c, 0
.d:         ld a, [hl+]
            or c
            jr nz, .dg
            ld a, b
            dec a
            jr z, .dg                       ; (the last place: 0)
            xor a
            ld [de], a
            inc de
            ld [de], a
            inc de
            jr .dn
.dg:        ld c, 1
            dec hl
            ld a, [hl+]
            push hl
            add a, low(sr_dig)
            ld l, a
            ld a, 0
            adc a, high(sr_dig)
            ld h, a
            ld a, [hl]
            ld [de], a
            inc de
            ld a, [sr_dig + 10]
            ld [de], a
            inc de
            pop hl
.dn:        dec b
            jr nz, .d
            pop hl
            ld de, sr_nbuf
            ld b, 8
            jp sr_cells
.pw:        db $80, $96, $98                ; 10^7 .. 10 (24 bits each)
            db $40, $42, $0F
            db $A0, $86, $01
            db $10, $27, $00
            db $E8, $03, $00
            db $64, $00, $00
            db $0A, $00, $00

; [HL] (16 bits, below 1024) x 100 -> sr_v
sr_m100:    ld a, [hl+]
            ld h, [hl]
            ld l, a
            jr sr_mul
; [HL] (8 bits) x 100 -> sr_v
sr_m100b:   ld l, [hl]
            ld h, 0
sr_mul:     ld a, h                         ; (at most 1023: the counter shows 3 digits)
            cp 4
            jr c, .ok
            ld hl, 1023
.ok:        add hl, hl
            add hl, hl
            ld d, h
            ld e, l                         ; x 4
            add hl, hl
            add hl, hl
            add hl, hl
            ld b, h
            ld c, l                         ; x 32
            add hl, hl                      ; x 64
            xor a
            add hl, bc
            adc a, 0
            add hl, de
            adc a, 0
            ld [sr_v + 2], a
            ld a, l
            ld [sr_v], a
            ld a, h
            ld [sr_v + 1], a
            xor a
            ld [sr_v + 3], a
            ret
; score + sr_v (AddScoreLong)
sr_add:     ld hl, score
            ld de, sr_v
            ld b, 4
            and a
.l:         ld a, [de]
            inc de
            adc a, [hl]
            ld [hl+], a
            dec b
            jr nz, .l
            ret

; the palettes of the fade's level sr_fl (15 the colours, 0 black) -> SRP, loaded in the next V-Blank
sr_pal:     ld a, [sr_fl]
            ld l, a
            ld h, 0
            ld d, h                         ; x 88
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            add hl, hl
            add hl, de
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, SR_PB
            add hl, de
            ld de, SRP
            ld bc, 88
            ld a, SSR_B
            call ss_rdf
            ld a, 1
            ld [sr_pd], a
            ret
; (the display off: at once)
sr_pup:     xor a
            ld [sr_pd], a
            ld a, $80
            ldh [rBCPS], a
            ldh [rOCPS], a
            ld hl, SRP
            ld b, 64
.b:         ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .b
            ld b, 24
.o:         ld a, [hl+]
            ldh [rOCPD], a
            dec b
            jr nz, .o
            ret

; ---- the interrupt routines (copied to SR_ISR: relative jumps only)
sr_isr:
; the V-Blank: the step's X and sprites when it is over (sr_nf); the bands from the last one's X (the lines above the
; first), the palettes, the rows changed, the frame's sound
sr_vbl:     push af
            push bc
            push de
            push hl
            ldh a, [vbl_cnt]
            inc a
            ldh [vbl_cnt], a
            ld a, [sr_nf]
            and a
            jr z, .nn
            xor a
            ld [sr_nf], a
            ld hl, sr_xn
            ld de, sr_x
            ld b, 6
.x:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .x
            call hram_dma
.nn:        ld a, [sr_bon]
            and a
            jr z, .nb
            ld a, [sr_x + 5]
            ldh [rSCX], a
            ld a, [sr_lyc]
            ldh [rLYC], a
            xor a
            ld [sr_bi], a
            ld a, $40
            jr .st
.nb:        xor a
            ldh [rSCX], a
.st:        ldh [rSTAT], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ld a, [sr_pd]
            and a
            jr z, .np
            xor a
            ld [sr_pd], a
            ld a, $80
            ldh [rBCPS], a
            ldh [rOCPS], a
            ld hl, SRP
            ld c, low(rBCPD)
            ld b, 64
.pb:        ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .pb
            ld c, low(rOCPD)
            ld b, 24
.po:        ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .po
.np:        ld hl, SRD                      ; the rows changed: 32 tiles, 32 attributes each
            ld bc, $9820
            ld d, 16
.r:         ld a, [hl]
            and a
            jr z, .rn
            ldh a, [rLY]                    ; (only in lines 144-150: the rest in the next V-Blank)
            sub 144
            cp 151 - 144
            jr nc, .rx
            ld [hl], 0
            xor a                           ; (the shadow's row: map address + SRT - $9820)
            ldh [rVBK], a
            ld a, c
            ldh [rHDMA4], a
            add a, low(SRT - $9820)
            ldh [rHDMA2], a
            ld a, b
            ldh [rHDMA3], a
            adc a, high(SRT - $9820)
            ldh [rHDMA1], a
            ld e, a
            ld a, 1
            ldh [rHDMA5], a
            ldh [rVBK], a
            ld a, c
            ldh [rHDMA4], a
            add a, low(SRT - $9820)
            ldh [rHDMA2], a
            ld a, b
            ldh [rHDMA3], a
            ld a, e
            add a, high(SRA - SRT)
            ldh [rHDMA1], a
            ld a, 1
            ldh [rHDMA5], a
.rn:        inc hl
            ld a, c
            add a, 32
            ld c, a
            jr nc, .rc
            inc b
.rc:        dec d
            jr nz, .r
.rx:        xor a
            ldh [rVBK], a
            ld [MBC5_BANKH], a              ; the frame's sound (its banks 0-255), the line interrupts free
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop hl
            pop de
            pop bc
            pop af
            ret
; the line interrupt (LYC: the line before a band's first): in its H-Blank the band's X, then the next band's line
sr_stat:    push af
            push hl
.w:         ldh a, [rSTAT]
            and 3
            jr nz, .w
            ld a, [sr_bi]
            add a, low(sr_x)
            ld l, a
            ld h, high(sr_x)
            ld a, [hl]
            ldh [rSCX], a
            ld a, [sr_bi]
            inc a
            ld [sr_bi], a
            cp 6
            jr nc, .off
            add a, low(sr_lyc)
            ld l, a
            ld a, [hl]
            ldh [rLYC], a
            pop hl
            pop af
            reti
.off:       xor a
            ldh [rSTAT], a
            pop hl
            pop af
            reti
sr_isr_end:

; ---- the data (ssres.py, from the owner's ROM)
sr_pic1:    incbin_bytes SSR_PIC1
sr_pic2:    incbin_bytes SSR_PIC2
sr_pic3:    incbin_bytes SSR_PIC3
sr_labels:  incbin_bytes SSR_LABELS
sr_cont:    incbin_bytes SSR_CONT
sr_zero:    ds 24
sr_dig:     incbin_bytes SSR_DIGITS         ; (10 tiles, the attribute)
sr_emrt:    incbin_bytes SSR_EMR            ; (4 map tiles, the sprites' first tile)
sr_bands0:  incbin_bytes SSR_BANDS0
sr_bands1:  incbin_bytes SSR_BANDS1
ssr_end:

section wram, $CC10                 ; (after SRD)
sr_x:       ds 6                            ; the bands' X as shown (sr_stat; one page with sr_lyc)
sr_lyc:     ds 6
sr_v0:
sr_xn:      ds 6                            ; the step's X (shown from the next V-Blank)
sr_nf:      ds 1
sr_bi:      ds 1
sr_bon:     ds 1
sr_pd:      ds 1
sr_vl:      ds 1
sr_st:      ds 1
sr_t:       ds 1
sr_n:       ds 1
sr_sp:      ds 2
sr_f:       ds 1
sr_rng:     ds 2
sr_clu:     ds 1
sr_sig:     ds 1
sr_tsig:    ds 1
sr_snd:     ds 1
sr_bl:      ds 1
sr_fon:     ds 1
sr_fdl:     ds 1
sr_fl:      ds 1
sr_fdn:     ds 1
sr_done:    ds 1
sr_pw:      ds 1
sr_v:       ds 4
sr_ebuf:    ds 8
sr_nbuf:    ds 16
sr_v1:
