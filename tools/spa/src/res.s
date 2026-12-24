section bank CARDB, cram_end
; ---- Sonic Pocket Adventure for Game Boy Color: the act results (the end-of-act title card), written from what
; the original does (title_cards.c LoadTitleCard .. TCard_Idle, TallySnd_*). The NGPC prints SONIC GOT /
; THROUGH and the three lines on scroll plane 1 and slides plane 1's bands in (SlideBands_In, a band's X a step);
; the Game Boy Color's one background gets, at build time (results.py), the picture of every step of the slide
; drawn into the level's cells for the camera the act ends at:
; - each step's picture: its cells into the map mirror with slots of a pool kept out of the cache from the
;   results' start, their new tiles through the tile queue (from banks 256+: view.s tq_prep), one picture a
;   step, never skipped (the slots' plan keeps the two pictures before);
; - two spare palettes P and Q rewritten in H-Blank along the rows (the line interrupt in WRAM 2, rsisr), from
;   the map copy that shows the first picture on;
; - the numbers (time bonus, ring bonus, score: PrintBCDNum) are sprites (sonic.py's digit frames), placed
;   with their bands; the ACT sprite is the object's own animation (TCard_ShowSpr).
; An act without a picture (bosses' acts, Sky Chase; or the camera elsewhere): the numbers and ACT only.
; Data: results.py pack (the level header's $4055: the first bank, 256 + it).


; WRAM 2 (the title card's area, free while the level plays; SLOT_REF ends at $D5FF, OAMMID starts at $DE00)
RS_HDR     = $D600                 ; the header (16 bytes: states, pool, P, Q, camera x, y, events, row, rows, ..)
RS_BAND    = $D610                 ; the bands (TCard_BandsIn: the first line, then delay, speed, X, lines)
RS_RAM     = $D800                 ; the RAM code (rsram, up to 768 bytes; stat_vec: card.s stat_ent jumps to $D800)
RS_SLL     = $DB00                 ; the pool's slots: low bytes (from the pool number RS_K1 on: VRAM bank 1)
RS_CEL     = $DC00                 ; a picture's cells that change (row | $80 for Q, column | $80 for the level's, pool number;
                                   ;   48 at a time)
RS_PQ      = $DCA0                 ; the new cells' loop (rspq, up to 96 bytes; after RS_CEL; rs_cp)
RS_UPS     = $DC00                 ; its new tiles' pool numbers (rs_ups: before or after the cells, never with them)
RS_RUN     = $DD00                 ; the tile runs to upload (2 bytes: rs_cnv; up to 88:
                                   ;   kept while the next picture's cells are written)
RS_ON      = $DDB0                 ; the colour lines on (the map copy with the first picture shown)
RS_CNT     = $DDB1                 ; the map flips to that one (0: not armed)
RS_BK      = $DDB2                 ; map_bk at the last line HUD_TOP
RS_EVP     = $DDB3                 ; the next event (2)
RS_CX8     = $DDB5                 ; the camera's cell column, row (& 31)
RS_CY8     = $DDB6
RS_RB      = $DDB7                 ; the first bank (low byte; 256 +)
RS_BP      = $DDD6                 ;   and its page (then RS_HB: rs_cp)
RS_HB      = $DDD7                 ; 1: banks 256 +, 0: a trial's card (banks below 256)
RS_K1      = $DDB9                 ; the pool's first slot in VRAM bank 1 (its number; the pool in slot order)
RS_UQ      = $DDBA                 ; the pictures whose tiles are queued
RS_QN      = $DDBB                 ; the tile runs still to upload (rsvbl), their ROM bank (256 +), the next's place
RS_QB      = $DDBC
RS_QP      = $DDBD
RS_OZ      = $DDCC                 ; the results object (oz: rs_gl)
RS_SB      = $DDD0                 ; Sonic's cells (rs_sbox: first column, columns, first row, rows; from the camera's)
RS_DRW     = $DDD4                 ; 1: a picture drawn at this step's start (rs_gl): its next one's tiles not queued
                                   ;   in the step too (rs_pic)
RS_SVD     = $DDD5                 ; 1: the rows under the pictures kept (rs_rsave; no picture drawn before)
RS_SG      = $DDD8                 ; the map copy's H-Blank DMAs (5 bytes: VRAM bank, source high, low, map offset high,
                                   ;   HDMA5; up to 4: rs_mcp), the next one's low byte, whole copies still to make
RS_SGP     = $DDEC
RS_MF      = $DDED
RS_SKIP    = 2                     ; the slide's first pictures left out (results.py SKIP)
RS_WT      = $DDEE                 ; 1: the step over, waiting for its V-Blank (0: from its start on)
RS_SEGC    = $DBC0                 ; (after RS_SLL's pool: 64 bytes) rssegc
RS_NP      = $DDBE                 ; the pool's slots taken (rs_setup; rs_gone frees them)
RS_PRP     = $DDCF                 ; the level | $80 when rs_prep made rs_load's copies
RS_LW      = $DDCE                 ; (rsrec) the event's line when it was waited for, else $FF; (rsoam) its last line
RS_PEND    = $DDCB                 ; 1: the picture's map copy due once the runs are up (rsvbl)
RS_QS      = $DDBF                 ; the next run's source (2)
RS_PV      = $DDC1                 ; 1: the pictures (the camera is the record's)
RS_DGP     = $DDC2                 ; 1: a new list of digits made (rsvbl shows it)
RS_DGL     = $DDC3                 ; the digits' list shown, the one being made (low bytes: RS_DGA / RS_DGB)
RS_DGW     = $DDC4
RS_OJ      = $DDC5                 ; the frame's OAM plan made (rsoam)
RS_OP      = $DDC6                 ; the plan's next entry, its end of the HUD rows' part, its end (low bytes in RS_OW)
RS_OWA     = $DDC7
RS_OWE     = $DDC8
RS_DP      = $DDC9                 ; the next digit's entry (low byte)
RS_PH      = $DDCA                 ; (rsoam: the record's phase)
RS_TT      = $DEA0                 ; the time limits (to $FFFF), then at + 32 the bonus entries (bonus, step)
RS_ST      = $DF00                 ; a picture's record (10 bytes)
RS_DGA     = $DF10                 ; the digits' lists (a count, then up to 24 OAM entries: y, x, tile, attribute)
RS_DGB     = $DF72
RS_OW      = $DFD4                 ; the frame's OAM plan: the entries the digits take (low bytes)
RS_DT      = $DFEC                 ; the digits' tiles (8x16 pairs: the glyph, a blank tile), their VRAM banks (8: 1)
RS_DA      = $DFF6
RS_DN      = 24                    ; (digits at most; a trial's card: letters, tend.s)
; the Trial Room's card (tend.s)
TE_DT      = $DEA0                 ; (WRAM 2, in RS_TT's room: the tally's tables, none here) the letters' tiles (8x16
TE_DA      = $DEB8                 ;   pairs), their VRAM banks (8: 1; $FF none): res.s rs_digs
TE_G       = $DED0                 ; the letters: 0 none, 1-10 the high digits, else the small font's (ASCII)
TE_GO      = $DEE8                 ; the act's goals: platinum, gold, silver, bronze (3 bytes each: hundredths, seconds,
TE_T       = $DEF4                 ;   minutes, packed decimal); the act's time, the best one so far, the goal of the rank
TE_BT      = $DEF7                 ;   after the best one's
TE_UG      = $DEFA
TE_RK      = $DEFD                 ; the time's rank (0 platinum - 4 none)
TE_UP      = $DEFE                 ; 1: a better rank than the best one's
TE_BK      = $DEFF                 ; the blink's step
TE_BP      = TE_GO                 ; (after te_calc) the blink's object palette
TE_RT      = TE_GO + 1             ; the time's first letter in the list (te_nums)
TE_N       = 24
; WRAM 7 (free on a level without a boss)
RS_SAVE    = $D400                 ; the rows' mirror cells under the pictures (tile, attribute; 21 a row)

rs_rcopy   = RS_RAM + rsrc - rsram
rs_isr     = RS_RAM + rsisr - rsram
rs_top     = RS_RAM + rstop - rsram
rs_rec     = RS_RAM + rsrec - rsram
rs_bot     = RS_RAM + rsbot - rsram
rs_vbl     = RS_RAM + rsvbl - rsram
rs_oam     = RS_RAM + rsoam - rsram
rs_plan    = RS_RAM + rsplan - rsram
rs_nx      = RS_RAM + rsnx - rsram
rs_vbd     = RS_RAM + rsvbl.d - rsram

; header offsets
H_N        = 0
H_POOL     = 1
H_P        = 2
H_Q        = 3
H_CX       = 4
H_CY       = 6
H_ROW      = 9
H_ROWS     = 10
H_DGS      = 15                    ; (the picture whose upload brings the digits' tiles)
H_DPAL     = 11
H_SCR      = 13
H_NO       = $3C                   ; (after the bands: the pictures with the way out's)

; the object's fields (TCard: +38 .. ; +7A .. the half move, obj.s)
F_J        = $38                   ; the slide's step (the picture due)
F_TMR      = $3A                   ; a timer (TCard +44 / +45)
F_SHOW     = $3B                   ; the lines printed (bit 0 time, 1 rings, 2 score)
F_TB       = $3C                   ; the time bonus left (+3C)
F_RG       = $3E                   ; the rings left (+3E)
F_TS       = $40                   ; the time bonus's step (+40)
F_CNT      = $42                   ; (TCard +43)
F_SND      = $43                   ; the counting sound's counter (TallySnd +38; $FF none)
F_SIG      = $44                   ; the card's signal (TallySnd reads it)
F_BG       = $45                   ; the pictures shown (1)
F_DT       = $46                   ; the numbers as printed: time bonus (2), ring bonus (4), score (4)
F_DR       = $48
F_DS       = $4C
F_TMP      = $50                   ; (rs_num: the value, 4)
F_DIG      = $54                   ; (rs_num: 8 digits)
F_NC       = $5C                   ; (rs_num: the numbers' cache, 8 bytes a line: the value, its digits in BCD; to $73)

; ---- the results (LoadTitleCard): from objs.s results (signpost) / boss.s (capsule)
rs_load:    call rs_l7                      ; TCard_SetAni: palette $4D, the level's ACT script (a slot
            jr z, .p7                       ;   handed over if none is free: objs.s)
            ld de, $4D
            ld hl, pal_mkf
            ld a, OBJB
            call far_call
            ld hl, $4D
            xor a
            call o_pal
.p7:
            ld a, 2
            ldh [rSVBK], a
            call rs_prk                     ; (the copies made already: rs_prep)
            ld hl, RS_PRP
            cp [hl]
            call nz, rs_cp
            ld a, 2
            ldh [rSVBK], a
            jp rs_ld2

; after Knuckles (Aquatic Relix 2) six object palettes would be needed and four are there: Knuckles' two, the ring's, the
; emerald's, the card's. The card's $4D goes into Sonic's fourth, which his Act Clear pose does not use (rs_ap3, from the
; ACT sprite's first step on; the scene after the results gives Sonic his own again: rs_gone).
; -> Z: that act, the object's palette A set to it
rs_l7:      xor a
rs_l7a:     add a, $27
            ld c, a
            ld a, [cur_level]
            cp 7 - LVL_BASE
            ret nz
            ld a, c
            ld e, 3
            call os8
            xor a
            ret
rs_ap3:     ld a, [cur_level]
            cp 7 - LVL_BASE
            ret nz
            ld hl, rs_ap3c
            ld b, 26                        ; (OBJ palette 3's colour 1; not while a line is drawn)
.l:         di
            ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, b
            ldh [rOCPS], a
            ld a, [hl+]
            ldh [rOCPD], a
            ei
            inc b
            bit 5, b
            jr z, .l
            ret
.w:         ei
            jr .l
rs_ap3c:    incbin_bytes ACT_PAL
rs_sp3:     incbin_bytes SON_PAL3

; the camera's Y in a cleared boss act (plr.s cam_follow): from where it was (ow_cy) a pixel a step, two from 32 away,
; to the height the pictures are made for (results.py CAP_CAMS / BOSS_CAMS). The NGPC's words are on a plane of their
; own; there the camera stays where the fight left it
rs_pull:    ld a, [cur_level]
            add a, LVL_BASE
            ld c, a
            ld hl, .t
.f:         ld a, [hl+]
            cp $FF
            ret z
            cp c
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a                         ; DE = the height
            jr nz, .f
            ld a, [ow_cy]                   ; DE = the way there
            ld c, a
            ld a, [ow_cy + 1]
            ld b, a
            ld a, e
            sub c
            ld e, a
            ld a, d
            sbc b
            ld d, a
            ld hl, 0
            or e
            jr z, .s
            bit 7, d
            jr nz, .u
            inc hl
            ld a, e                         ; (32 or more)
            and $E0
            or d
            jr z, .s
            inc hl
            jr .s
.u:         dec hl
            ld a, e
            and $E0
            cp $E0
            jr nz, .u2
            inc d
            jr z, .s
.u2:        dec hl
.s:         add hl, bc
            ld a, l
            ld [cam_y], a
            ld a, h
            ld [cam_y + 1], a
            ret
.t:         db 1
            dw RC_Y1
            db 3
            dw RC_Y3
            db 5
            dw RC_Y5
            db 7
            dw RC_Y7
            db 9
            dw RC_Y9
            db 11
            dw RC_Y11
            db 12
            dw RC_Y12
            db $FF

; ---- the copies of rs_load, made ahead (objs.s: the signpost's wait, 20 steps before; the step's load
; spread out): the RAM code, the header, the bands, the time tables, the events
rs_prep:    ld a, 2
            ldh [rSVBK], a
            call rs_cp
            call rs_prk
            ld [RS_PRP], a
            xor a                           ; (objs.s: the sign's sprites until the pictures have it)
            ld [RS_PIC], a
            ld a, 4
            ldh [rSVBK], a
            ret

; carry: an ADVANCED act with fewer than 50 rings (tend.s te_n5; HL, DE, BC kept)
rs_n50:     ld a, [gmode]
            and 3
            cp 2
            jr nz, .no
            ld a, [rings + 1]
            and a
            ret nz
            ld a, [rings]
            cp 50
            ret
.no:        and a
            ret
rs_prk:     call rs_n50                     ; (what rs_prep's copies are for)
            sbc a, a
            and $40
            ld b, a
            ld a, [cur_level]
            or $80
            or b
            ret
rs_cp:      ld a, 2
            ldh [rSVBK], a
            ld hl, rsram                    ; the RAM code
            ld de, RS_RAM
            ld bc, rsram_end - rsram
            call memcpy
            ld hl, rspq                     ; the new cells' loop (RS_PQ)
            ld de, RS_PQ
            ld bc, rspq_end - rspq
            call memcpy
            ld hl, rssegc                   ; the map copy's next DMA (RS_SEGC)
            ld de, RS_SEGC
            ld bc, rssegc_end - rssegc
            call memcpy
            ld a, 1                         ; the first bank (the level header's $4055, 256 +) and page
            ld [RS_HB], a
            ld a, $40
            ld [RS_BP], a
            ld hl, $4055
            ld de, RS_RB
            ld bc, 1
            ld a, [gmode]                   ; (a trial's card: $4059, the page and the bank)
            and 3
            jr z, .st
            ld l, $59
            call rs_n50                     ; ($405B: NOT ENOUGH RINGS)
            jr nc, .nt
            ld l, $5B
.nt:
            ld de, RS_BP
            inc c
.st:        ld a, [lvl_bank]
            call bo_bcopy
            ld a, 2
            ldh [rSVBK], a
            ld a, [gmode]
            and 3
            jr z, .s1
            ld hl, RS_HB                    ; (= RS_BP + 1: the bank for now)
            ld a, [hl]
            ld [RS_RB], a
            ld [hl], 0
.s1:
            ld l, 0                         ; the header, the bands, the time tables
            ld a, [RS_BP]
            ld h, a
            ld de, RS_HDR
            ld bc, $40
            ld a, [RS_RB]
            call rs_rcopy
            ld a, [RS_BP]
            add a, 3
            ld h, a
            ld l, $A0
            ld de, RS_TT
            ld bc, $60
            ld a, [RS_RB]
            call rs_rcopy
            ld a, [RS_BP]                   ; the events
            ld h, a
            ld l, $40
            ld de, RS_EV
            ld bc, $1C0
            ld a, [RS_RB]
            jp rs_rcopy

rs_ld2:     ld a, [RS_HDR + H_SCR]
            ld l, a
            ld a, [RS_HDR + H_SCR + 1]
            ld h, a
            ld a, 4
            ldh [rSVBK], a
            ld b, $3C
            call o_script
            ld e, $10                       ; SprFlags $10, PosY $40
            ld a, $14
            call os8
            ld de, $40
            ld a, $16
            call os16
            ld de, 0
            ld a, F_J
            call os16                       ; (J, and +39)
            ld a, F_SHOW
            call os16                       ; (SHOW, TB low)
            ld a, F_TB + 1
            call os16
            ld a, F_RG + 1
            call os16
            ld a, F_TS + 1
            call os16
            ld a, F_DT
            call os16
            ld a, F_DR
            call os16
            ld a, F_DR + 2
            call os16
            ld a, F_DS
            call os16
            ld a, F_DS + 2
            call os16
            ld e, $FF
            ld a, F_SND
            call os8
            ld a, F_NC                      ; (the numbers' cache: none)
            call ozf
            ld b, 24
.nc:        ld [hl], $FF
            inc hl
            dec b
            jr nz, .nc
            call rs_setup                   ; the pictures, when the camera is the record's
            ld e, a
            ld a, F_BG
            call os8
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [RS_PRP], a
            ld a, 4
            ldh [rSVBK], a
            ld a, [gmode]                   ; (a trial's card: tend.s)
            and 3
            ld hl, rs_text
            ld a, CARDB
            jp z, obj_setprg
            call rs_n50
            ld hl, te_text
            jr nc, .te
            ld hl, te_n5
.te:        ld a, MOVB
            jp obj_setprg

; TCard_Text: (the font, the lines: in the pictures) the numbers' palette; SlideIn at once
rs_text:    call rs_textp
            ld hl, rs_slide
            ld a, CARDB
            call obj_setprg
            jr rs_slide
rs_textp:   ld hl, RS_HDR + H_DPAL
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld a, [RS_PV]
            and a
            call nz, rs_rsave
            pop hl
            ld a, 4
            ldh [rSVBK], a
            ld a, h                         ; (after Knuckles, the ACT sprite's: Sonic's fourth, as that)
            and a
            jr nz, .o
            ld a, l
            cp $4D
            jr nz, .o
            push hl
            ld a, 1
            call rs_l7a
            pop hl
            ret z
.o:         push hl
            ld d, h
            ld e, l
            ld hl, pal_mkf
            ld a, OBJB
            call far_call
            pop hl
            ld a, 1
            jp o_pal
; TCard_SlideIn: the bands a step; the picture; ACT; each line's number printed while its band is at
; 176-188 (TCard_ChkBand)
rs_slide:   call rs_sl1
            jr nc, .na
            ld hl, rs_send
            ld a, CARDB
            call obj_setprg
.na:        ld a, 2                         ; the time bonus's band
            call rs_chk
            jr nc, .nt
            call rs_tbon
            call rs_ptime
.nt:        ld a, 3                         ; the rings' band
            call rs_chk
            jr nc, .ns
            ld hl, rings
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, F_RG
            call os16
            call rs_prings
.ns:        ld a, 4                         ; the score's band
            call rs_chk
            call c, rs_pscore
            jp rs_nums

; (tend.s too: carry: the bands at their places)
rs_sl1:     call rs_hd
            call rs_bands
            push af
            call rs_pic
            ld a, F_J
            call og8
            inc [hl]
            ld a, 1                         ; TCard_ShowSpr: X = $80 - band 1's X, animated at $50-$9F
            call rs_bx
            cpl
            add a, $81
            ld e, a
            ld d, 0
            ld a, $12
            call os16
            ld a, e
            cp $50
            jr c, .n1
            cp $A0
            jr nc, .n1
            call cd_danim
            call rs_ap3
.n1:        pop af
            ret
; a step at rest (tend.s)
rs_hp:      call rs_hd
            call rs_pic
            jp cd_danim
; TCard_SlideEnd: a second's wait (StopScrlBands: nothing here)
rs_send:    call rs_hd
            ld e, 60
            ld a, F_TMR
            call os8
            ld hl, rs_wait
            ld a, CARDB
            call obj_setprg
            ; (fall through)
; TCard_Wait: then the counting sound and the tally
rs_wait:    call rs_hd
            call rs_pic
            call cd_danim
            ld a, F_TMR
            call og8
            dec [hl]
            jp nz, rs_nums
            ld e, 0                         ; Signal 0, TallySnd (+38 = 2)
            ld a, F_SIG
            call os8
            ld e, 2
            ld a, F_SND
            call os8
            ld hl, rs_tally
            ld a, CARDB
            call obj_setprg
            jr rs_tal

; TCard_Tally: the time bonus by its step and the rings by one a step into the score (GetCountStep's step
; is where its callers do not read it); A or B held: all at once the next step
rs_tally:   call rs_hd
rs_tal:     call rs_pic
            ld a, [jhold]
            and $30
            jr z, .t
            call cd_danim
            ld hl, rs_all
            ld a, CARDB
            call obj_setprg
            jp rs_end
.t:         ld e, 2
            ld a, F_CNT
            call os8
            ld a, F_TB                      ; the time bonus: by its step, the last step what is left
            call og16
            ld a, h
            or l
            jr z, .nt
            push hl
            ld a, F_TS
            call og16
            ld d, h
            ld e, l
            pop hl
            ld a, l                         ; left = bonus - step; below the step: the step = bonus
            sub e
            ld c, a
            ld a, h
            sbc d
            ld b, a
            jr nc, .ok
            ld d, h
            ld e, l
            push bc
            ld a, F_TS
            call os16
            pop bc
            ld bc, 0
.ok:        push de
            ld d, b
            ld e, c
            ld a, F_TB
            call os16
            pop hl
            call add_score
            ld a, F_CNT
            call og8
            dec [hl]
.nt:        ld a, F_RG                      ; the rings: one (100 points)
            call og16
            ld a, h
            or l
            jr z, .nr
            dec hl
            ld d, h
            ld e, l
            ld a, F_RG
            call os16
            ld hl, 100
            call add_score
            ld a, F_CNT
            call og8
            dec [hl]
.nr:        call rs_shown
            call cd_danim
            ld a, F_CNT
            call og8
            cp 2
            jp nz, rs_end
            ld hl, rs_tend
            ld a, CARDB
            call obj_setprg
            jp rs_end

; TCard_TallyAll: what is left at once
rs_all:     call rs_hd
            call rs_pic
            ld a, F_RG                      ; rings x 100 (AddScoreLong)
            call og16
            ld b, h
            ld c, l
            ld de, 0
            ld a, 100
.m:         push af
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            jr nc, .mc
            push hl
            ld hl, score + 2
            inc [hl]
            jr nz, .mn
            inc hl
            inc [hl]
.mn:        pop hl
.mc:        pop af
            dec a
            jr nz, .m
            ld h, d
            ld l, e
            call add_score
            ld a, F_TB
            call og16
            call add_score
            ld de, 0
            ld a, F_RG
            call os16
            ld a, F_TB
            call os16
            call rs_shown
            ; (fall through)
; TCard_TallyEnd: the signal (the counting sound's last), half a second
rs_tend0:   ld e, 1
            ld a, F_SIG
            call os8
            ld e, 30
            ld a, F_TMR
            call os8
            ld hl, rs_fin
            ld a, CARDB
            call obj_setprg
            jr rs_fn
rs_tend:    call rs_hd
            call rs_pic
            jr rs_tend0

; TCard_Finish: then EndActClear (sub_39EA85: the act's end), TCard_Idle
rs_fin:     call rs_hd
            call rs_pic
rs_fn:      call cd_danim
            ld a, F_TMR
            call og8
            dec [hl]
            jr nz, rs_end
            ld a, $0D                       ; (Param bit 0: the act not ended, the creator told: Knuckles)
            call og8
            bit 0, a
            jr nz, .p
            ld a, 4
            ld [lvl_state], a
            jr .i
.p:         ld a, $08
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], 1
.i:         ld hl, rs_idle
            ld a, CARDB
            call obj_setprg
            jr rs_end
; TCard_Idle (Param bit 1, Silver Sonic's act: the card slides out again, TCardOut_Load; the creator told a step ago
; makes it in the original, here the same object goes on)
rs_idle:    call rs_hd
            call cd_danim
            ld a, $0D
            call og8
            bit 1, a
            jr z, rs_end
            ld a, 2
            ldh [rSVBK], a
            ld hl, RS_BAND + $18            ; TCard_BandsOut (place, speed, X, lines), the way out's pictures
            ld de, RS_BAND + 1
            ld b, 20
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            ld hl, RS_HDR + H_N
            ld a, [hl]
            sub 2 + RS_SKIP
            ld e, a
            ld a, [RS_HDR + H_NO]
            ld [hl], a
            ld a, 4
            ldh [rSVBK], a
            ld a, F_J
            call os8
            ld hl, rs_oslid
            ld a, CARDB
            call obj_setprg
            ; (fall through)
; the step's end: the numbers, the counting sound (TallySnd_Main: the card's object list runs before it)
rs_end:     call rs_nums
            ld a, F_SND
            call og8
            inc a
            ret z
            ld a, F_SIG
            call og8
            dec a
            jr nz, .c
            ld e, $FF
            ld a, F_SND
            call os8
            ld hl, $A6                      ; (Score Results Finished)
            jp snd_play
.c:         ld a, F_SND
            call og8
            inc a
            ld [hl], a
            cp 3
            ret c
            ld [hl], 0
            ld hl, $A8                      ; (Score Results Counting)
            jp snd_play

; TCardOut_Slide: the bands to their places, a picture a step; each line's number off as its band passes 176-188
rs_oslid:   call rs_hd
            call rs_bando
            jr nc, .m
            ld hl, rs_oend
            ld a, CARDB
            call obj_setprg
.m:         call rs_pic
            ld a, F_J
            call og8
            inc [hl]
            ld a, 1
            call rs_bx
            cpl
            add a, $81
            ld e, a
            ld d, 0
            ld a, $12
            call os16
            ld a, e
            cp $50
            jr c, .na
            cp $A0
            call c, cd_danim
.na:        ld bc, $02FE                    ; (B the band, C its line's bit off)
.n:         ld a, b
            push bc
            call rs_chk
            pop bc
            jr nc, .k
            ld a, F_SHOW
            call og8
            and c
            ld [hl], a
.k:         sla c
            inc c
            inc b
            ld a, b
            cp 5
            jr nz, .n
            jp rs_nums
; TCardOut_End: the card gone, the creator told
rs_oend:    ld a, F_SHOW                    ; (the digits' entries off)
            call ozf
            ld [hl], 0
            call rs_nums
            call rs_gone
            call rs_pq
            ld a, $08
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], 1
            jp obj_kill
; P's and Q's own colours into the palettes themselves too: the level goes on (rs_gone: only into the fade's)
rs_pq:      ld a, 2
            ldh [rSVBK], a
            ld a, [RS_PV]
            and a
            jr z, .x
            ld a, [RS_BP]
            add a, 3
            ld h, a
            ld l, $90
            ld de, RS_CEL
            ld bc, 16
            ld a, [RS_RB]
            call rs_rcopy
            ld hl, RS_CEL
            ld a, [RS_HDR + H_P]
            call .p
            ld a, [RS_HDR + H_Q]
            call .p
.x:         ld a, 4
            ldh [rSVBK], a
            ret
.p:         add a, a
            add a, a
            add a, a
            or $80
            ld b, a
            ld c, 4
.c:         ld a, [hl+]
            ld d, a
            ld e, [hl]
            inc hl
            di
            ld a, b
            ldh [rBCPS], a
.w1:        ldh a, [rSTAT]                  ; (from an H-Blank's start, or in the V-Blank)
            and 3
            jr z, .w1
.w0:        ldh a, [rSTAT]
            bit 1, a
            jr nz, .w0
            ld a, d
            ldh [rBCPD], a
            ld a, e
            ldh [rBCPD], a
            ei
            inc b
            inc b
            dec c
            jr nz, .c
            ret

; SlideBands_Out: each band's X by its speed to its place; carry when none moved
rs_bando:   ld a, 2
            ldh [rSVBK], a
            ld hl, RS_BAND + 1
            ld c, 0                         ; (moved)
.b:         ld a, [hl+]                     ; the place
            ld d, a
            ld a, [hl+]                     ; the speed
            ld b, a
            ld a, [hl]                      ; X
            cp d
            jr z, .n
            inc c
            add a, b
            bit 7, b
            jr z, .pos
            cp d
            jr nc, .w
            ld a, d
            jr .w
.pos:       cp d
            jr c, .w
            ld a, d
.w:         ld [hl], a
.n:         inc hl
            ld a, [hl+]
            inc a
            jr nz, .b
            ld a, 4
            ldh [rSVBK], a
            ld a, c
            and a
            ret nz
            scf
            ret

; the object's half move none (the pictures change a step at a time: the numbers and ACT with them)
rs_hd:      ld de, $5050
            jp o_hd

; TCard_ShowNums
rs_shown:   call rs_pscore
            call rs_prings
            ; (fall through)
rs_ptime:   ld a, F_TB
            call og16
            ld d, h
            ld e, l
            ld a, F_DT
            call os16
            ld a, F_SHOW
            call og8
            or 1
            ld [hl], a
            ret
rs_prings:  ld a, F_RG                      ; rings x 100
            call og16
            ld b, h
            ld c, l
            ld hl, 0
            ld e, 0
            ld a, 100
.m:         push af
            add hl, bc
            jr nc, .n
            inc e
.n:         pop af
            dec a
            jr nz, .m
            ld a, l
            push de
            push hl
            ld a, F_DR
            call ozf
            pop de
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            pop de
            ld [hl], e
            inc hl
            ld [hl], 0
            ld a, F_SHOW
            call og8
            or 2
            ld [hl], a
            ret
rs_pscore:  ld a, F_DS
            call ozf
            ld de, score
            ld b, 4
.c:         ld a, [de]
            inc de
            ld [hl+], a
            dec b
            jr nz, .c
            ld a, F_SHOW
            call og8
            or 4
            ld [hl], a
            ret

; TCard_GetTimeBn: the act's time against the limits (to $FFFF) -> the bonus and its step (the entry of the
; first limit above the time; past them all, the last)
rs_tbon:    ld a, [lvl_time]
            ld e, a
            ld a, [lvl_time + 1]
            ld d, a
            ld a, 2
            ldh [rSVBK], a
            ld hl, RS_TT
            ld bc, RS_TT + 32
.l:         ld a, [hl+]
            ld [rs_t0], a
            ld a, [hl+]
            push hl
            ld h, a
            ld a, [rs_t0]
            ld l, a                         ; HL = the limit
            and h
            inc a
            jr z, .d1                       ; ($FFFF)
            ld a, [bc]                      ; the entry
            ld [rs_t1], a
            inc bc
            ld a, [bc]
            ld [rs_t1 + 1], a
            inc bc
            ld a, [bc]
            ld [rs_t1 + 2], a
            inc bc
            ld a, [bc]
            ld [rs_t1 + 3], a
            inc bc
            ld a, e                         ; again while the limit <= the time
            sub l
            ld a, d
            sbc h
            pop hl
            jr nc, .l
            jr .d
.d1:        pop hl
.d:         ld a, 4
            ldh [rSVBK], a
            ld a, [rs_t1]
            ld e, a
            ld a, [rs_t1 + 1]
            ld d, a
            ld a, F_TB
            call os16
            ld a, [rs_t1 + 2]
            ld e, a
            ld a, [rs_t1 + 3]
            ld d, a
            ld a, F_TS
            jp os16

; carry: band A's X at 176-188 (TCard_ChkBand)
; digit A's OAM entry (y C, x B) into the list being made (palette rs_t2; WRAM 4 back)
rs_dput:    push hl
            ld e, a
            ld a, 2
            ldh [rSVBK], a
            ld a, [RS_DGW]
            ld l, a
            ld h, high(RS_DGA)
            ld a, [hl]
            cp RS_DN
            jr nc, .x
            inc [hl]
            add a, a
            add a, a
            inc a
            add a, l
            ld l, a
            ld [hl], c
            inc l
            ld [hl], b
            inc l
            ld d, high(RS_DT)
            ld a, e
            add a, low(RS_DT)
            ld e, a
            ld a, [de]
            ld [hl+], a
            ld a, e
            add a, RS_DA - RS_DT
            ld e, a
            ld a, [de]
            ld d, a
            ld a, [rs_t2]
            and 7
            or d
            ld [hl], a
.x:         ld a, 4
            ldh [rSVBK], a
            pop hl
            ret
rs_chk:     call rs_bx
            cp $B0
            ccf
            ret nc
            cp $BD
            ret
; band A's X
rs_bx:      add a, a
            add a, a
            add a, low(RS_BAND + 3)
            ld l, a
            ld h, high(RS_BAND)
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl]
            push af
            ld a, 4
            ldh [rSVBK], a
            pop af
            ret

; SlideBands_In: each band's delay down, then its X by its speed until 0 (past 0: 0); carry when none moved
rs_bands:   ld a, 2
            ldh [rSVBK], a
            ld hl, RS_BAND + 1
            ld c, 0                         ; (moved)
.b:         ld a, [hl]                      ; delay
            and a
            jr z, .x
            dec [hl]
            inc c
            jr .n
.x:         inc hl
            ld a, [hl+]                     ; speed
            ld b, a
            ld a, [hl]                      ; X
            and a
            jr z, .s
            inc c
            add a, b
            bit 7, b
            jr z, .pos
            cp b                            ; (negative: 0 when the sum is not below the speed)
            jr c, .w
            xor a
            jr .w
.pos:       cp b                            ; (positive: 0 past 255)
            jr nc, .w
            xor a
.w:         ld [hl], a
.s:         dec hl
            dec hl
.n:         inc hl
            inc hl
            inc hl
            ld a, [hl+]                     ; lines ($FF: the last band)
            inc a
            jr nz, .b
            ld a, 4
            ldh [rSVBK], a
            ld a, c
            and a
            ret nz
            scf
            ret

; ---- the numbers: each line printed so far, 8 digits from plane-1 column 10 with its band (PrintBCDNum:
; leading zeros blank, a lone 0)
; the numbers shown this step: a new list of digits (rsvbl shows it from the next V-Blank)
rs_nums:    ld a, 2
            ldh [rSVBK], a
            xor a                           ; (the list made last step, if not shown yet: not now)
            ld [RS_DGP], a
            ld a, [RS_DGW]
            ld l, a
            ld h, high(RS_DGA)
            ld [hl], 0
            ld a, 4
            ldh [rSVBK], a
            call rs_nums0
            ld a, 2
            ldh [rSVBK], a
            ld a, 1
            ld [RS_DGP], a
            ld a, 4
            ldh [rSVBK], a
            ret
rs_nums0:   ld a, F_SHOW                    ; the score first: its digits get the first entries (the HUD's, before all
            call og8                        ;   others: rsplan), the line it is on being the crowded one (Sonic; Knuckles
            ld [rs_t0], a                   ;   down, the emerald: AR 2 showed none of them)
            bit 2, a
            jr z, .t
            ld a, F_DS
            ld bc, (120 << 8) | 4
            call rs_numf
.t:         ld a, [rs_t0]
            rra
            jr nc, .r
            ld a, F_DT                      ; (the time bonus: 2 bytes)
            call og16
            ld d, h
            ld e, l
            ld a, F_TMP
            call os16
            ld de, 0
            ld a, F_TMP + 2
            call os16
            ld bc, (80 << 8) | 2
            call rs_num
.r:         ld a, [rs_t0]
            bit 1, a
            ret z
            ld a, F_DR
            ld bc, (96 << 8) | 3
            ; (fall through)
rs_numf:    push bc
            push af
            ld a, F_TMP
            call ozf
            ld d, h
            ld e, l
            pop af
            call ozf
            ld b, 4
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            pop bc
            ; (fall through)
; F_TMP's value at line B, band C
rs_num:     ld a, b
            ld [o_sy], a
            xor a
            ld [o_sy + 1], a
            ld a, c
            call rs_bx
            ld [rs_t1], a
            ld a, c                         ; the line's cache F_NC + 8 (band - 2): the value, its digits (BCD)
            sub 2
            add a, a
            add a, a
            add a, a
            add a, F_NC
            ld [rs_t3], a
            ld a, F_TMP
            call ozf
            ld e, [hl]
            inc hl
            ld d, [hl]
            inc hl
            ld b, [hl]
            inc hl
            ld c, [hl]
            ld a, [rs_t3]
            call ozf
            ld a, [hl+]
            cp e
            jr nz, .cv
            ld a, [hl+]
            cp d
            jr nz, .cv
            ld a, [hl+]
            cp b
            jr nz, .cv
            ld a, [hl+]
            cp c
            jr z, .un
.cv:        ld a, [rs_t3]                   ; (a new value: 8 digits, value / 10000 and the rest, rs_dec)
            call ozf
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], b
            inc hl
            ld [hl], c
            call rs_dec
            push hl
            push de
            ld a, F_DIG
            call ozf
            ld d, h
            ld e, l
            pop hl
            call rs_d4
            pop hl
            call rs_d4
            ld a, F_DIG
            call ozf
            ld d, h
            ld e, l
            ld a, [rs_t3]
            add a, 4
            call ozf
            ld b, 4
.pk:        ld a, [de]
            inc de
            swap a
            ld c, a
            ld a, [de]
            inc de
            or c
            ld [hl+], a
            dec b
            jr nz, .pk
            jr .cd
.un:        ld d, h                         ; (as before: its digits)
            ld e, l
            ld a, F_DIG
            call ozf
            ld b, 4
.uk:        ld a, [de]
            inc de
            ld c, a
            swap a
            and 15
            ld [hl+], a
            ld a, c
            and 15
            ld [hl+], a
            dec b
            jr nz, .uk
.cd:
            ld a, F_DIG                     ; the first digit shown
            call ozf
            ld c, 0
.z:         ld a, [hl]
            and a
            jr nz, .f
            inc hl
            inc c
            ld a, c
            cp 7
            jr c, .z
.f:         ld a, $28                       ; the numbers' palette (slot 1)
            call og8
            ld [rs_t2], a
.p:         ld a, c                         ; x = (80 + 8 j - X) & 255; above 248: x - 256
            add a, a
            add a, a
            add a, a
            add a, 80
            ld b, a
            ld a, [rs_t1]
            ld e, a
            ld a, b
            sub e
            ld [o_sx], a
            ld b, 0
            cp 249
            jr c, .v
            dec b
            jr .o
.v:         cp 160
            jr nc, .nx
.o:         push bc
            ld a, F_DIG
            add a, c
            call og8                        ; (BC, DE kept)
            push af
            ld a, [o_sx]                    ; the OAM entry: y + 16, x + 8
            add a, 8
            ld b, a
            ld a, [o_sy]
            add a, 16
            ld c, a
            pop af
            call rs_dput
            pop bc
.nx:        inc c
            ld a, c
            cp 8
            jr c, .p
            ret
; CBDE (below 10^8) / 10000 -> DE, the rest HL (27 steps: the top 5 bits are 0)
rs_dec:     ld a, 5
.p:         sla e
            rl d
            rl b
            rl c
            dec a
            jr nz, .p
            ld hl, 0
            ld a, 27
            ld [o_sx], a
.l:         sla e
            rl d
            rl b
            rl c
            rl l
            rl h
            ld a, h                         ; HL >= 10000: - 10000, the quotient's bit
            cp high(10000)
            jr c, .n
            jr nz, .s
            ld a, l
            cp low(10000)
            jr c, .n
.s:         ld a, l
            sub low(10000)
            ld l, a
            ld a, h
            sbc high(10000)
            ld h, a
            inc e
.n:         ld a, [o_sx]
            dec a
            ld [o_sx], a
            jr nz, .l
            ret
; HL (below 10000) -> 4 digits at DE (DE past them)
rs_d4:      ld bc, -1000
            call .dg
            ld bc, -100
            call .dg
            ld bc, -10
            call .dg
            ld a, l
            ld [de], a
            inc de
            ret
.dg:        ld a, -1
.l:         inc a
            add hl, bc
            jr c, .l
            ld [de], a
            inc de
            ld a, l                         ; (back: - BC)
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            ret

; ---- Sonic's cells (his OAM entries: palettes 0-3, after the HUD's) -> RS_SB: the first column, the columns,
; the first row, the rows, counted from the camera's cell (none: column $80)
rs_sbox:    ld a, $80
            ld [RS_SB], a
            xor a
            ld [RS_SB + 1], a
            ld bc, $FF00                    ; B: the least x, C: the most (OAM x)
            ld de, $FF00                    ; D, E: y
            ld a, [sp_end]
            ld [rs_t6], a
            ld a, [hud_on]
            ld l, a
            ld h, high(OAMBUF)
.e:         ld a, [rs_t6]
            cp l
            jr z, .d
            jr c, .d
            ld a, [hl+]                     ; y
            push af
            inc l
            inc l
            ld a, [hl]                      ; attribute
            dec l
            dec l
            and 7
            cp 4
            jr nc, .s
            pop af
            and a
            jr z, .n0
            cp d
            jr nc, .y1
            ld d, a
.y1:        cp e
            jr c, .y2
            ld e, a
.y2:        ld a, [hl]                      ; x
            and a
            jr z, .n0
            cp b
            jr nc, .x1
            ld b, a
.x1:        cp c
            jr c, .n0
            ld c, a
            jr .n0
.s:         pop af
.n0:        inc l
            inc l
            inc l
            jr .e
.d:         ld a, c
            and a
            ret z                           ; (none)
            ld a, [cam_x]                   ; columns: (x - 8 + fx) / 8 .. (x - 1 + fx) / 8
            and 7
            ld [rs_t6], a
            ld l, a
            ld a, b
            add a, l
            sub 8
            jr nc, .c0
            xor a
.c0:        srl a
            srl a
            srl a
            ld b, a
            ld a, c
            add a, l
            dec a
            srl a
            srl a
            srl a
            sub b
            inc a
            ld [RS_SB + 1], a
            ld a, b
            ld [RS_SB], a
            ld a, [cam_y]                   ; rows: (y - 16 + fy) / 8 .. (y - 1 + fy) / 8
            and 7
            ld l, a
            ld a, d
            add a, l
            sub 16
            jr nc, .r0
            xor a
.r0:        srl a
            srl a
            srl a
            ld d, a
            ld a, e
            add a, l
            dec a
            srl a
            srl a
            srl a
            ld e, a                         ; E: the last row
            ld a, [P_FL]                    ; (falling: the next one too)
            bit 1, a
            jr z, .fa
            inc e
.fa:
            ld a, [RS_HDR + H_ROW]          ; (the saved rows only: the pictures')
            cp d
            jr c, .r1
            ld d, a
.r1:        ld a, [RS_HDR + H_ROWS]
            ld b, a
            ld a, [RS_HDR + H_ROW]
            add a, b
            dec a
            cp e
            jr nc, .r2
            ld e, a
.r2:        ld a, e
            sub d
            jr c, .r3
            inc a
            ld [RS_SB + 3], a
            ld a, d
            ld [RS_SB + 2], a
            ret
.r3:        xor a
            ld [RS_SB + 3], a
            ret
; Sonic's cells that show a picture's letters (palette P or Q, bit 4 set by rspq) get the background's priority (the
; mirror's attributes): the letters in front of the sprites as plane 1 on the NGPC, the level's pixels behind them
rs_sbp:     ld a, [RS_SB + 1]
            and a
            ret z
            ld [rs_t3], a                   ; (columns left)
            ld a, [RS_SB]
            ld c, a                         ; C: the column
.c:         ld a, [RS_SB + 3]
            and a
            ret z
            ld b, a                         ; B: rows left
            ld a, [RS_SB + 2]
            ld e, a                         ; E: the row
.r:         ld a, [RS_CY8]                  ; the mirror's attribute: MAPT + $400 + 32 row + column (& 31)
            add a, e
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [RS_CX8]
            add a, c
            and 31
            or l
            ld l, a
            ld a, h
            add a, high(MAPT) + 4
            ld h, a
            ld a, [hl]
            bit 4, a
            jr z, .n
            and 7
            ld d, a
            ld a, [RS_HDR + H_P]
            cp d
            jr z, .s
            ld a, [RS_HDR + H_Q]
            cp d
            jr nz, .n
.s:         set 7, [hl]
.n:         inc e
            dec b
            jr nz, .r
            inc c
            ld hl, rs_t3
            dec [hl]
            jr nz, .c
            ret

; ---- the pictures: set up at the start (the camera at the record's: the pool, the rows kept, the line
; interrupt) -> A = 1, else 0
rs_setup:   ld a, 2
            ldh [rSVBK], a
            ld a, [P_3C]                    ; (Chaotic Space's: the words chaos.s's, the numbers csend.s's; no pictures, no
            cp K6P_CS                       ;   interrupts)
            jr c, .nc
            xor a
            ld [RS_PV], a
            ld [RS_DGA], a
            ld [RS_DGB], a
            ld [RS_DRW], a
            ld a, low(RS_DGA)
            ld [RS_DGL], a
            ld [RS_DGW], a
            ld hl, RS_DT                    ; (the tiles 128-147 of VRAM bank 1)
            ld a, 128
.cd:        ld [hl+], a
            add a, 2
            cp 148
            jr nz, .cd
            ld b, 10
            ld a, 8
.ce:        ld [hl+], a
            dec b
            jr nz, .ce
            ld a, 4
            ldh [rSVBK], a
            xor a
            ret
.nc:        xor a
            ld [RS_ON], a
            ld [RS_CNT], a
            ld [RS_PIC], a
            ld [RS_UQ], a
            ld [RS_QN], a
            ld [RS_PEND], a
            ld [RS_PV], a
            ld [RS_DRW], a
            ld [RS_SVD], a
            ld [RS_DGP], a
            ld [RS_OJ], a
            ld [RS_DGA], a
            ld [RS_DGB], a
            ld a, low(RS_DGA)
            ld [RS_DGL], a
            ld a, low(RS_DGB)
            ld [RS_DGW], a
            ld a, $FF
            ld [RS_K1], a                   ; ($FF: none in bank 1)
            ld a, 2                         ; (the map copies: two whole ones first, then the rows only)
            ld [RS_MF], a
            ld a, [RS_HDR + H_N]            ; the pictures: when the camera is the record's
            and a
            jr z, .np
            ld hl, cam_x
            ld de, RS_HDR + H_CX
            ld b, 4
.c:         ld a, [de]
            inc de
            cp [hl]
            jr nz, .np
            inc hl
            dec b
            jr nz, .c
            ld a, 1
            ld [RS_PV], a
.np:        ld a, [cam_x]                   ; the camera's cell (& 31)
            ld l, a
            ld a, [cam_x + 1]
            ld h, a
            call rs_div8
            ld [RS_CX8], a
            ld a, [cam_y]
            ld l, a
            ld a, [cam_y + 1]
            ld h, a
            call rs_div8
            ld [RS_CY8], a
            call rs_sbox
            call rs_digs                    ; the digits' tiles
            ld a, [RS_PV]
            and a
            jp z, .isr
            ld a, [RS_HDR + H_POOL]         ; the pool: slots no cell on the screen uses, out of the cache
            ld [rs_t0], a
            ld hl, SLOT_REF
            ld e, 0                         ; (the pool's number)
.f:         ld a, [hl]
            and a
            jr nz, .fn
            ld d, high(RS_SLL)
            ld a, l
            ld [de], a
            ld a, h                         ; (the first in VRAM bank 1)
            cp high(SLOT_REF) + 1
            jr nz, .k1
            ld a, [RS_K1]
            inc a
            jr nz, .k1
            ld a, e
            ld [RS_K1], a
.k1:        call rs_take
            inc e
            ld a, [rs_t0]
            cp e
            jr z, .fd
.fn:        inc hl
            ld a, h
            cp high(SLOT_REF) + 2
            jr c, .f
.fd:        ld a, e
            ld [RS_NP], a
            call rs_pre                     ; (the first picture's tiles: up in the next V-Blank)
.isr:       ldh a, [map_bk]                 ; the line interrupt: rsisr (stat_ent jumps to $D800), from the
            ld [RS_BK], a                   ;   first event below the line drawn now
            di
            ld hl, stat_ent
            ld de, stat_vec
            ld bc, stat_ent_end - stat_ent
            call memcpy
            ld de, RS_SG                    ; (a map copy under way: its attributes' DMA)
            call rs_sgw
            ld a, low(RS_SG) + 5
            ld [RS_SGP], a
            ld hl, RS_EV
            ld de, 24
.ev:        ldh a, [rLY]
            cp [hl]
            jr c, .fg
            add hl, de
            jr .ev
.fg:        ld a, l
            ld [RS_EVP], a
            ld a, h
            ld [RS_EVP + 1], a
            ldh a, [rLY]                    ; (above HUD_TOP, in the V-Blank: HUD_TOP's LYC first)
            cp HUD_TOP
            jr c, .fk
            cp 144
            jr nc, .fk
            ld a, [hl]
            ldh [rLYC], a
.fk:        push hl                         ; the tiles' uploads and the map copies in the V-Blank in the
            ld hl, rsvbk                    ;   middle of a step too (main.s vbl_isr); the pictures drawn at a
            ld de, rs_vbk                   ;   step's start (game.s game_loop: rs_glk)
            ld bc, 14
            call memcpy
            ld hl, rsglk
            ld de, rs_glk
            ld bc, 12
            call memcpy
            ldh a, [oz]                     ; (this object: rs_gl draws with it)
            ld [RS_OZ], a
            ldh a, [oz + 1]
            ld [RS_OZ + 1], a
            pop hl
            ld a, 1
            ldh [rs_mc], a
            ei
            ld a, [RS_PV]
            ld b, a
            ld a, 4
            ldh [rSVBK], a
            ld a, b
            ret
; slot HL (SLOT_REF: no cell uses it) taken out of the slots' cache: marked used, its cell's link to it dropped
; (WRAM 2 mapped; HL, DE kept)
; the rows under the pictures kept (WRAM 7 RS_SAVE), in the step after rs_setup (WRAM 2 in and out)
rs_rsave:   ld a, [RS_HDR + H_ROW]          ; the rows under the pictures kept (WRAM 7)
            ld [rs_t1], a
            ld a, [RS_HDR + H_ROWS]
            ld [rs_t2], a
            ld a, [RS_CX8]
            ld [rs_t3], a
            ld a, [RS_CY8]
            ld [rs_t4], a
            ld a, 7
            ldh [rSVBK], a
            ld de, RS_SAVE
.sr:        call rs_rowp
.sc:        ld a, [rs_t3]
            add a, c
            and 31
            or b
            ld l, a
            ld a, [hl]
            ld [de], a
            inc de
            set 2, h
            ld a, [hl]
            ld [de], a
            inc de
            res 2, h
            inc c
            ld a, c
            cp 21
            jr c, .sc
            ld hl, rs_t1
            inc [hl]
            ld hl, rs_t2
            dec [hl]
            jr nz, .sr
            ld a, 2
            ldh [rSVBK], a
            ld a, 1
            ld [RS_SVD], a
            ret

rs_take:    ld [hl], $FF
            push hl
            push de
            ld a, h                         ; its cell before (SLOT_CELL: cell + 1): no slot now
            sub high(SLOT_REF)
            ld h, a
            add hl, hl
            ld bc, SLOT_CELL
            add hl, bc
            ld a, [hl]
            ld c, a
            ld [hl], 0
            inc hl
            ld a, [hl]
            ld b, a
            ld [hl], 0
            or c
            jr z, .fe
            dec bc
            ld h, b
            ld l, c
            add hl, hl
            ld de, CELL_SLOT + 1
            add hl, de
            ld a, 1
            ldh [rSVBK], a
            res 6, [hl]
            bit 4, [hl]                     ; (a ring cell: off the animation list)
            jr z, .fr
            ld d, b
            ld e, c
            ld hl, ring_evict
            call b0_call
.fr:        ld a, 2
            ldh [rSVBK], a
.fe:        pop de
            pop hl
            ret
; the digits' tiles: 10 pairs of slots (even, 128 and up: sprite tiles too) no cell uses, the font's digits and a
; blank tile into them (results.py: at $4400, 32 bytes each), as tile runs (WRAM 2 mapped)
rs_digs:    ld hl, SLOT_REF + 128
            ld de, RS_DT
            ld bc, (low(RS_DT + 10) << 8) | 10
            ld a, [gmode]                   ; (a trial's: 24 letters, tend.s)
            and 3
            jr z, .g
            ld de, TE_DT
            ld bc, (low(TE_DT + TE_N) << 8) | TE_N
.g:         ld a, b                         ; (the list's end, its banks' place from it)
            ld [rs_t5], a
            ld a, c
            ld [rs_t6], a
.l:         ld a, [hl+]
            or [hl]
            jr nz, .n
            dec hl
            call rs_take
            inc hl
            call rs_take
            dec hl
            ld a, l
            ld [de], a
            push de
            ld a, [rs_t6]
            add a, e
            ld e, a
            ld a, h
            sub high(SLOT_REF)
            add a, a
            add a, a
            add a, a
            ld [de], a                      ; (8: VRAM bank 1)
            pop de
            inc hl
            inc e
            ld a, [rs_t5]
            cp e
            jr z, .q
.n:         inc hl
            ld a, l
            and a
            jr nz, .l
            ld l, 128                       ; (the next page: VRAM bank 1)
            ld a, h
            cp high(SLOT_REF) + 2
            jr c, .l
.f:         ld a, [rs_t6]                   ; (a trial's: none for the rest)
            cp TE_N
            jr nz, .f1
            add a, e
            ld e, a
.fn:        ld a, $FF
            ld [de], a
            inc e
            ld a, e
            cp low(TE_DA + TE_N)
            jr nz, .fn
            ret
.f1:        ld a, [RS_DT]                   ; (not 10 pairs free: the rest as the first)
            ld [de], a
            push de
            ld a, e
            add a, RS_DA - RS_DT
            ld e, a
            ld a, [RS_DA]
            ld [de], a
            pop de
            inc e
            ld a, e
            cp low(RS_DT + 10)
            jr nz, .f1
.q:         ld a, [rs_t6]
            cp TE_N
            ret z
            ld a, [RS_PV]                   ; (with pictures: with picture H_DGS's tiles, rs_ups)
            and a
            ret nz
            ld hl, RS_RUN                   ; the runs: one a digit (2 tiles)
            call rs_drun
            jr rs_dq
; the digits' 10 runs at HL on
rs_drun:    ld de, RS_DT
            ld b, 10
.r:         ld a, [de]
            ld [hl+], a
            ld a, e
            add a, RS_DA - RS_DT
            ld e, a
            ld a, [de]
            rrca                            ; (8 -> $80: VRAM bank 1)
            rrca
            rrca
            rrca
            and $80
            inc a                           ; (2 tiles)
            ld [hl+], a
            ld a, e
            sub RS_DA - RS_DT - 1
            ld e, a
            dec b
            jr nz, .r
            ret
rs_dq:       ld a, [RS_RB]
            ld [RS_QB], a
            ld a, low(RS_RUN)
            ld [RS_QP], a
            ld a, high(RS_RUN)
            ld [RS_QP + 1], a
            xor a
            ld [RS_QS], a
            ld a, $44
            ld [RS_QS + 1], a
            ld a, 10
            call rs_cnv
            ld [RS_QN], a
            ret
; the A runs (tile, VRAM bank 1 ($80) | tiles - 1) made into what the V-Blank writes: HDMA4 | tiles - 1, HDMA3 with
; the VRAM bank in bit 7 (A kept)
rs_cnv:     ld b, a
            push af
            ld hl, RS_RUN
.l:         ld a, [hl+]                     ; tile -> its address ($9000 + 16 t below 128, $8800 + 16 (t - 128))
            swap a
            ld c, a
            and $0F
            bit 3, a
            jr nz, .h
            or $10
.h:         ld d, a
            ld a, [hl]
            and $80
            or d
            ld d, a
            ld a, c
            xor [hl]
            and $F0
            xor [hl]
            and $7F
            bit 7, c
            jr z, .p
            or $80
.p:         ld [hl], d
            dec hl
            ld [hl], a
            inc hl
            inc hl
            dec b
            jr nz, .l
            pop af
            ret
; row rs_t1 (+ rs_t4, & 31): HL = its mirror row (H), B = its offset's low byte without the column, C = 0
rs_rowp:    ld a, [rs_t4]
            ld l, a
            ld a, [rs_t1]
            add a, l
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld b, l
            ld a, h
            add a, high(MAPT)
            ld h, a
            ld c, 0
            ret
rs_div8:    srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, l
            and 31
            ret

; the next picture (one a step, in order, from the first to the slide's step), once the one before is shown (its map
; copy over and flipped): its cells that change (results.py: from the state before; the level's own back from
; WRAM 7), and the tiles of the one after queued at once (their slots are free of this one's and the one before's): the
; map copy waits only for this one's (tq_keep: view.s map_copy), so it goes in the V-Blank in the middle of the step
; (main.s: rs_mc) and shows at the next step (WRAM 4 back)
; the object's call: only the next picture's tiles queued if they can be (drawn by rs_gl, the step's start)
rs_pic:     ld a, 2
            ldh [rSVBK], a
            ld a, [RS_DRW]
            and a
            call z, rs_pre
            ld a, 4
            ldh [rSVBK], a
            ret
rs_pwq:     ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            call rs_pre
            pop af
            ldh [rSVBK], a
            ret
; (WRAM 2) picture RS_PIC's tiles queued if not yet and the queue is free (none without the pictures: no pool then)
rs_pre:     ld a, [RS_PV]
            and a
            ret z
            ld a, [RS_PIC]
            ld b, a
            ld a, [RS_HDR + H_N]
            cp b
            ret z
            ld a, [RS_UQ]
            cp b
            ret nz
            ld a, [RS_PEND]
            ld hl, RS_QN
            or [hl]
            ret nz
            ld a, b
            jp rs_ups
; the picture due drawn (WRAM 4; the object's oz)
rs_picd:    ld a, F_BG
            call og8
            and a
            ret z
            ld a, F_J                       ; (J + 1: drawn before the object's own step, or in the step before)
            call og8
            add a, 1 + RS_SKIP
            ld c, a
            ld a, 2
            ldh [rSVBK], a
            ld a, [RS_SVD]                  ; (the rows under the pictures not kept yet: rs_rsave)
            and a
            jp z, .x0
            ld a, [RS_PIC]
            ld b, a
            ld a, [RS_HDR + H_N]
            cp b
            jr nz, .due                     ; (all shown: only Sonic's cells, while he still falls)
            call rs_sbm
            jp .x0
.due:
            ld a, c
            cp b
            jp c, .x0                       ; (not due yet)
            ld a, [map_dirty]               ; (the one before not shown yet: the next step)
            ld hl, hd_attr
            or [hl]
            ld l, a
            ldh a, [map_fl]
            or l
            jp nz, .x0
            ldh a, [rHDMA5]
            bit 7, a
            jp z, .x0
            ld a, [RS_PEND]
            and a
            jp nz, .x0
            ld a, [RS_UQ]                   ; (its tiles queued: rs_pic, the object's call)
            cp b
            jp z, .x0
            ld a, [RS_PIC]
            call rs_ldr
            ld a, [RS_ST + 6]               ; its new cells, P's then Q's (rspq, straight from the ROM)
            ld l, a
            ld a, [RS_ST + 7]
            ld h, a
            ld a, [RS_K1]
            ld c, a
            ld a, [RS_HDR + H_P]
            ld b, a
            ld a, [RS_RB]
            call RS_PQ
            ld a, [RS_HDR + H_Q]
            ld b, a
            ld a, [RS_RB]
            call RS_PQ
            ld a, l                         ; the level's cells back (48 at a time through RS_CEL)
            ld [rs_t7], a
            ld a, h
            ld [rs_t7 + 1], a
            ld a, [RS_ST + 8]
            and a
            jp z, .cd
            ld [rs_t5], a
            ld a, [RS_HDR + H_P]            ; the cells: tile = the slot's low byte, attribute = P / Q | bank
            ld [rs_t1], a
            ld a, [RS_HDR + H_Q]
            ld [rs_t2], a
.ch:        ld a, [rs_t5]                   ; 48 at a time (RS_CEL: 144 bytes; RS_RUN after)
            cp 48
            jr c, .c1
            ld a, 48
.c1:        ld [rs_t4], a
            ld c, a
            ld b, 0
            ld h, b
            ld l, c
            add hl, hl
            add hl, bc
            ld b, h
            ld c, l
            ld a, [rs_t7]
            ld l, a
            ld a, [rs_t7 + 1]
            ld h, a
            push hl
            add hl, bc
            ld a, l
            ld [rs_t7], a
            ld a, h
            ld [rs_t7 + 1], a
            pop hl
            ld de, RS_CEL
            ld a, [RS_RB]
            call rs_rcopy
            ld de, RS_CEL
.cl:        ld a, [de]                      ; the mirror cell (results.py: the record's camera; bit 15 Q, bit 14
            inc de                          ;   the level's cell back)
            ld l, a
            ld a, [de]
            inc de
            ld b, a
            and 3
            add a, high(MAPT)
            ld h, a
            ld a, [de]                      ; pool number / the level's cell's index (21 a row)
            inc de
            push de
            bit 6, b
            jr nz, .rs
            ld e, a
            ld d, high(RS_SLL)
            ld a, [de]                      ; tile = the slot's low byte, attribute = P / Q | bank
            ld [hl], a
            set 2, h
            ld a, [RS_K1]                   ; (the bank: 1 from the pool number K1 on)
            ld c, a
            ld a, e
            cp c
            ld a, [rs_t1]
            bit 7, b
            jr z, .p
            ld a, [rs_t2]
.p:         jr c, .b0
            or 8
.b0:        ld [hl], a
            jr .nx
.rs:        ld e, a                         ; the level's cell (WRAM 7 RS_SAVE: tile, attribute; its index's
            ld a, b                         ;   bit 8 in bit 5)
            and $20
            swap a
            rrca
            ld d, a
            sla e
            rl d
            ld a, d
            add a, high(RS_SAVE)
            ld d, a
            ld a, 7
            ldh [rSVBK], a
            ld a, [de]
            ld c, a
            inc de
            ld a, [de]
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld [hl], c
            set 2, h
            ld [hl], b
.nx:        pop de
            ld hl, rs_t5
            dec [hl]
            jr z, .cd
            ld hl, rs_t4
            dec [hl]
            jr nz, .cl
            jp .ch
.cd:        call rs_sbox                    ; (where he is now)
            call rs_sbp                     ; (over Sonic: in front of him, as plane 1 on the NGPC)
            di                              ; its map copy now if its tiles are up, else once they are (rsvbl)
            ld a, [RS_QN]
            and a
            jr nz, .pd
            ld a, 2
            ld [map_dirty], a
            jr .pe
.pd:        ld a, 1
            ld [RS_PEND], a
.pe:        ld a, [rs_t0]                   ; (the step's start: RS_DRW)
            and a
            jr nz, .pf
            inc a
            ld [RS_DRW], a
.pf:        ld hl, RS_PIC
            ld a, [hl]
            inc [hl]
            and a
            jr nz, .nf
            ldh a, [map_fl]                 ; the first: the colour lines from the map copy that shows it
            inc a
            ld [RS_CNT], a
.nf:        ei
.x0:        ld a, 4
            ldh [rSVBK], a
            ret
; the pictures all shown: Sonic somewhere else than when the last was drawn (the act cleared in a jump): his cells again,
; their letters in front of him, with a map copy (WRAM 2 mapped)
rs_sbm:     ld a, [map_dirty]
            ld hl, hd_attr
            or [hl]
            ld l, a
            ldh a, [map_fl]
            or l
            ret nz
            ldh a, [rHDMA5]
            bit 7, a
            ret z
            ld a, [RS_SB]
            ld b, a
            ld a, [RS_SB + 1]
            ld c, a
            ld a, [RS_SB + 2]
            ld d, a
            ld a, [RS_SB + 3]
            ld e, a
            push bc
            push de
            call rs_sbox
            pop de
            pop bc
            ld hl, RS_SB
            ld a, [hl+]
            cp b
            jr nz, .n
            ld a, [hl+]
            cp c
            jr nz, .n
            ld a, [hl+]
            cp d
            jr nz, .n
            ld a, [hl]
            cp e
            ret z
.n:         call rs_sbp
            ld a, 2
            ld [map_dirty], a
            ret
; picture A's record into RS_ST (WRAM 2 mapped)
rs_ldr:     ld l, a
            ld h, 0
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld a, [RS_BP]
            add a, 2
            add a, h
            ld h, a
            ld de, RS_ST
            ld bc, 10
            ld a, [RS_RB]
            jp rs_rcopy
; picture A's new tiles (bank 256 + the record's, from its address, 16 bytes each, in pool order) as runs of
; consecutive VRAM slots (up to 16 tiles) for rsvbl, which uploads them in the V-Blanks (WRAM 2 mapped; the runs
; before all up)
rs_ups:     push af
            call rs_ldr
            pop af
            inc a
            ld [RS_UQ], a
            ld a, [RS_ST + 3]
            and a
            ret z
            ld [rs_t5], a
            ld c, a
            ld b, 0
            ld a, [RS_ST + 4]
            ld l, a
            ld a, [RS_ST + 5]
            ld h, a
            ld de, RS_UPS
            ld a, [RS_RB]
            call rs_rcopy
            ld a, [RS_RB]
            ld hl, RS_ST
            add a, [hl]
            ld [RS_QB], a
            ld a, [RS_ST + 1]               ; (the source)
            ld [RS_QS], a
            ld a, [RS_ST + 2]
            ld [RS_QS + 1], a
            xor a
            ld [rs_t6], a                   ; (the runs)
            ld hl, RS_RUN - 2               ; (the run being made)
            ld de, RS_UPS
            ld a, [rs_t5]
            ld b, a                         ; (left)
            ld c, $FF                       ; (the tile it would take next: none)
.u:         ld a, [de]                      ; the tile's pool number -> VRAM bank ($80: 1), tile
            inc de
            push de
            ld e, a
            ld a, [RS_K1]
            ld d, a
            ld a, e
            cp d                            ; (carry: under K1, bank 0)
            ld d, high(RS_SLL)
            ld a, [de]
            ld e, a
            ld a, 0
            jr c, .v0
            ld a, $80
.v0:        ld d, a
            ld a, e                         ; the run's next one, same bank, under 16, not $97F0 -> $8800: in it
            cp c
            jr nz, .nw
            cp 128
            jr z, .nw
            ld a, [rs_t2]
            cp d
            jr nz, .nw
            inc hl
            ld a, [hl]
            and $7F
            cp 15
            jr nc, .nw1
            inc [hl]
            dec hl
            jr .nx
.nw1:       dec hl
.nw:        inc hl                          ; a new run
            inc hl
            ld [hl], e
            inc hl
            ld [hl], d
            dec hl
            ld a, d
            ld [rs_t2], a
            ld a, [rs_t6]
            inc a
            ld [rs_t6], a
.nx:        ld c, e
            inc c
            pop de
            dec b
            jr nz, .u
            ld a, low(RS_RUN)
            ld [RS_QP], a
            ld a, high(RS_RUN)
            ld [RS_QP + 1], a
            ld a, [RS_UQ]                   ; the digits' tiles after picture H_DGS's (results.py)
            dec a
            ld b, a
            ld a, [RS_HDR + H_DGS]
            cp b
            jr nz, .nd
            inc hl
            inc hl
            call rs_drun
            ld a, [rs_t6]
            add a, 10
            ld [rs_t6], a
.nd:        ld a, [rs_t6]                   ; (counted last: rsvbl takes them from here)
            call rs_cnv
            ld [RS_QN], a
            ret
; main.s vbl_isr's call (copied to rs_vbk, WRAM 0): rsvbl with WRAM 2 mapped
rsvbk:      ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            call rs_vbl
            pop af
            ldh [rSVBK], a
            ret
; rs_late's work (through main.s bv_go: the banks kept there)
rslate:     ld a, 2
            ldh [rSVBK], a
            ld a, [RS_WT]
            ld hl, RS_OJ
            dec a
            and [hl]
            jr z, .x                        ; (the step over: its copy comes; or no digits yet)
            ld de, RS_OW
.l:         ld a, [RS_OP]
            cp e
            jr z, .x
            ld a, [de]
            inc e
            ld l, a
            ld b, 4
.b:         ld h, high(OAMBUF)
            ld a, [hl]
            ld h, $FE
            ld [hl+], a
            dec b
            jr nz, .b
            jr .l
.x:         ret
rsglk:      scf                             ; (copied to rs_glk: main.s wait_vbl's entry; game.s game_loop's is
            push bc                         ;   rs_glk + 1, carry clear; BC kept: wait_vbl's count)
            ld hl, rs_gl
            ld a, CARDB
            call far_call
            pop bc
            ret

; the picture due drawn in the spare time after a step, once the step's map copy shows (main.s wait_vbl), or at
; the step's start before its map copy (game.s game_loop): its map copy is then the next step's first thing (the
; object's own calls only queue the next one's tiles: rs_pic)
rs_gl:      jr nc, .st                      ; (carry: the spare time's call)
            ldh a, [rSVBK]
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld a, 1                         ; (the step over: rs_late)
            ld [RS_WT], a
            ld a, b
            ldh [rSVBK], a
            ld hl, vbl_last                 ; (only with time left before the step's V-Blank: a picture takes up to
            ldh a, [vbl_cnt]                ;   100 lines, its next one's tile runs 60: in the step's first frame,
            sub [hl]                        ;   else the step's start does it)
            ret nz
            scf
.st:        sbc a, a
            push af
            and 1                           ; (the spare time's: the next step's picture, J + 1: J goes up a
            ld [rs_t0], a                   ;   step at a time while pictures come)
            ldh a, [rSVBK]
            push af
            ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            push de
            ld a, 2
            ldh [rSVBK], a
            ld a, [rs_t0]                   ; (the step's start: RS_DRW from 0)
            and a
            jr nz, .s1
            ld [RS_DRW], a
            ld [RS_WT], a
.s1:        ld a, [RS_OZ]
            ldh [oz], a
            ld a, [RS_OZ + 1]
            ldh [oz + 1], a
            ld a, 4
            ldh [rSVBK], a
            call rs_picd
            pop de
            ld a, e
            ldh [oz], a
            ld a, d
            ldh [oz + 1], a
            pop af
            ld c, a
            pop af
            and a                           ; in the spare time: the next one's tiles queued now (two V-Blanks
            jr z, .nw                       ;   for them before its cells)
            ld a, 2
            ldh [rSVBK], a
            push bc
            call rs_pre
            pop bc
.nw:        ld a, c
            ldh [rSVBK], a
            ret

; ---- copied to RAM (WRAM 2 RS_RAM): only relative jumps inside --------------------------------------------
rsram:
; the line interrupt (stat_vec: AF and the WRAM bank pushed, WRAM 2 mapped): HUD_TOP as view.s stat_isr (and the
; map flips counted), then the events: P / Q's colours for the line after (in its H-Blank), the attributes' copy
; (line 72), the HUD's bottom
rsisr:      ldh a, [rLYC]
            cp HUD_TOP
            jp z, rs_top
            push hl
            push bc
            push de
            ld hl, RS_EVP
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl]                      ; (the end of the list: an interrupt from before the results' start, left
            inc a                           ;   waiting while rs_setup put this in; it waited for line 255: a freeze)
            jr z, rsxit
rsrec:      push hl                         ; (the next record's place first)
            ld bc, 24
            add hl, bc
            ld a, l
            ld [RS_EVP], a
            ld a, h
            ld [RS_EVP + 1], a
            pop hl
            ld a, [hl+]                     ; line
            ld d, a
            ld a, $FF                       ; (the line begun: by the interrupt, its drawing likely over; the
            ld [RS_LW], a                   ;   colours in its H-Blank, at once if it has come: waiting for the
            ldh a, [rLY]                    ;   drawing first would miss it when the line has few sprites)
            cp d
            jr nc, .in
            ld a, d                         ; (waited for: at its start, its drawing first: a line begins
            ld [RS_LW], a                   ;   with a moment of mode 0)
.wl:        ldh a, [rLY]
            cp d
            jr c, .wl
.in:
            ld a, [hl+]                     ; kind
            ld e, a
            cp 2
            jp z, rs_bot
            cp 1                            ; (nothing: the map copy, rsnx)
            jr z, .cx
            cp 3
            jp z, rs_oam
            ld a, [RS_ON]
            and a
            jr z, .cx
            ld a, [hl+]                     ; which palettes
            ld b, a
            ld c, low(rBCPD)
            ld a, [hl+]                     ; P's index
            bit 0, b
            jr z, .oq
            ldh [rBCPS], a
            ld a, [RS_LW]                   ; (the line's H-Blank: late, the next one)
            cp d
            jr nz, .w0
.w3:        ldh a, [rSTAT]
            and 3
            cp 3
            jr nz, .w3
.w0:        ldh a, [rSTAT]
            and 3
            jr nz, .w0
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            bit 1, b
            jr z, .cx
            ld a, [hl+]
            ldh [rBCPS], a
            jr .q8
.oq:        ld a, l                         ; Q only
            add a, 8
            ld l, a
            jr nc, .oq1
            inc h
.oq1:       ld a, [hl+]
            ldh [rBCPS], a
            ld a, [RS_LW]
            cp d
            jr nz, .v0
.v3:        ldh a, [rSTAT]
            and 3
            cp 3
            jr nz, .v3
.v0:        ldh a, [rSTAT]
            and 3
            jr nz, .v0
.q8:        ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
.cx:
rsnx:       ld a, [hd_attr]                 ; (the map copy's next DMA, if the one before is over)
            and a
            call nz, RS_SEGC
            ld hl, RS_EVP                   ; the next: now when its line has come, else by LYC
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl]
            ld b, a
            ldh a, [rLY]
            inc a
            cp b
            jp nc, rs_rec
            ld a, b
            ldh [rLYC], a
rsxit:      pop de
            pop bc
            pop hl
            jp cd_xs
rsbot:      ldh a, [rLCDC]
            res 0, a
            ldh [rLCDC], a
            jr rsnx
rstop:      ldh a, [rLCDC]
            set 0, a
            ldh [rLCDC], a
            push hl
            ldh a, [map_bk]                 ; a map flip: the first picture's copy shown?
            ld hl, RS_BK
            cp [hl]
            jr z, .nf
            ld [hl], a
            ld hl, RS_CNT
            ld a, [hl]
            and a
            jr z, .nf
            dec [hl]
            jr nz, .nf
            ld a, 1
            ld [RS_ON], a
.nf:        xor a                           ; (the OAM plan: made again this frame)
            ld [RS_OJ], a
            ld a, low(RS_EV)
            ld [RS_EVP], a
            ld a, high(RS_EV)
            ld [RS_EVP + 1], a
            ld a, [RS_EV]
            ldh [rLYC], a
            pop hl
            xor a                           ; (the sound's banks: 0-255; cur_rbh)
            ld [MBC5_BANKH], a
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            jp cd_xs
; BC bytes from ROM bank 256 + A at HL to DE; the caller's bank (hbank) back
; the V-Blanks (main.s vbl_isr, game.s game_loop through rs_vbk; WRAM 2 mapped): a new list of digits shown; the tile
; runs (one general DMA each, while the V-Blank lasts), then the picture's map copy once they are up (rs_pic)
rsvbl:      ld a, [RS_DGP]
            and a
            jr z, .np
            xor a
            ld [RS_DGP], a
            ld a, [RS_DGL]
            ld b, a
            ld a, [RS_DGW]
            ld [RS_DGL], a
            ld a, b
            ld [RS_DGW], a
.np:        ld a, [RS_QN]
            and a
            jp z, rs_vbd                    ; (RAM code: an absolute jump to its RAM address)
            ldh a, [rHDMA5]                 ; (an H-Blank copy running: later)
            bit 7, a
            ret z
            ldh a, [rVBK]                   ; (the VRAM bank put back after: the code it interrupted)
            push af
            ld a, [RS_QB]
            ld [MBC5_BANKL], a
            ld a, [RS_HB]
            ld [MBC5_BANKH], a
            ld a, [RS_QP]
            ld l, a
            ld a, [RS_QP + 1]
            ld h, a
            ld a, [RS_QS]                   ; (DE the source, C the runs left)
            ld e, a
            ld a, [RS_QS + 1]
            ld d, a
            ld a, [RS_QN]
            ld c, a
.r:         ldh a, [rLY]                    ; (a run: up to 16 tiles, 1.2 lines, and a quarter)
            cp 144
            jr c, .x
            cp 152
            jr nc, .x
            ld a, [hl+]                     ; (rs_cnv's: the registers ignore the other bits)
            ldh [rHDMA4], a
            and $0F
            ld b, a
            ld a, [hl+]
            ldh [rHDMA3], a
            rlca
            ldh [rVBK], a
            ld a, d
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ld a, b
            ldh [rHDMA5], a                 ; (general DMA: the CPU waits for it)
            inc a                           ; the source, on by the run's tiles
            swap a
            ld b, a
            and $F0
            add a, e
            ld e, a
            ld a, b
            jr nc, .nc
            inc d
.nc:        and $0F
            add a, d
            ld d, a
            dec c
            jr nz, .r
.x:         ld a, c
            ld [RS_QN], a
            ld a, e
            ld [RS_QS], a
            ld a, d
            ld [RS_QS + 1], a
            ld a, l
            ld [RS_QP], a
            ld a, h
            ld [RS_QP + 1], a
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            ldh a, [cur_rb]
            ld [MBC5_BANKL], a
            pop af
            and 1
            ldh [rVBK], a
.d:         ld a, [RS_QN]
            and a
            ret nz
            ld a, [RS_PEND]
            and a
            jr z, .mc
            xor a
            ld [RS_PEND], a
            ld a, 2                         ; (2: rs_mcp; game.s game_loop's map_copy starts it: never from the
            ld hl, map_dirty                ;   interrupt)
            or [hl]
            ld [hl], a
.mc:        ret
; the digits into OAM entries the screen no longer needs below the line (the HUD's top rows, hidden ones; from line 64
; also those above it: the ACT sprite's): the record (line, 3, entries at most (one a line), phase: 0 the HUD rows'
; entries only, 1 any). The frame's first makes the plan from the OAM shadow (its entries' order is the picture
; between's too, spr.s mid_seg); the V-Blank's OAM DMA puts them back for the next frame
rsoam:      ld a, [hl+]
            ld b, a
            ld a, [hl]
            ld [RS_PH], a
            ld a, [RS_OJ]
            and a
            call z, rs_plan
            ld hl, RS_EVP                   ; (no later than the line before the next record's: an entry
            ld a, [hl+]                     ;   at most a line, the rest in the next job; the plan's time
            ld h, [hl]                      ;   would otherwise make that record a line or two late)
            ld l, a
            ld a, [hl]
            dec a
            ld [RS_LW], a
.l:         ldh a, [rLY]
            ld c, a
            ld a, [RS_LW]
            cp c
            jr c, .dn
            jr z, .dn
            ld a, [RS_PH]
            and a
            ld a, [RS_OWE]
            jr nz, .lm
            ld a, [RS_OWA]
.lm:        ld c, a
            ld a, [RS_OP]
            cp c
            jr z, .dn
            ld l, a
            inc a
            ld [RS_OP], a
            ld h, high(RS_OW)
            ld e, [hl]
            ld d, $FE                       ; (OAM)
            ld a, [RS_DP]
            ld l, a
            ld h, high(RS_DGA)
.w3:        ldh a, [rSTAT]                  ; (drawing, then the H-Blank's start)
            and 3
            cp 3
            jr nz, .w3
.w0:        ldh a, [rSTAT]
            and 3
            jr nz, .w0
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
            ld a, l
            ld [RS_DP], a
            dec b
            jr nz, .l
.dn:        ld hl, RS_EVP                   ; (tend.s te_opal: then an object palette's colours: its index, 6 bytes)
            ld a, [hl+]
            ld h, [hl]
            sub 20
            ld l, a
            jr nc, .nb
            dec h
.nb:        ld a, [hl+]
            and a
            jr z, .x
            ldh [rOCPS], a
            ld bc, 6 << 8 | low(rOCPD)
.o3:        ldh a, [rSTAT]
            and 3
            cp 3
            jr nz, .o3
.o0:        ldh a, [rSTAT]
            and 3
            jr nz, .o0
.o:         ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .o
.x:         jp rs_nx
; the frame's plan: the digits shown, each with an OAM entry free from line 34 (y 33 or less, or hidden), then those
; free from line 65 (y 64 or less)
rsplan:     ld a, 1
            ld [RS_OJ], a
            ld a, low(RS_OW)
            ld [RS_OP], a
            ld [RS_OWA], a
            ld [RS_OWE], a
            ld a, [RS_DGL]
            ld l, a
            inc a
            ld [RS_DP], a
            ld h, high(RS_DGA)
            ld a, [hl]
            and a
            ret z
            push bc
            ld b, a
            ld de, RS_OW
            ld h, high(OAMBUF)              ; (every other frame from the entries after the HUD's: the first digits,
            ldh a, [vbl_cnt]                ;   the score's, before the others' sprites one frame, after them the next:
            and 1                           ;   on a line of more than 10 both show)
            jr z, .a0
            ld a, [hud_on]
.a0:        ld l, a
            ld c, 40
.a:         ld a, [hl]
            cp 34
            jr c, .ta
            cp 160
            jr c, .na
.ta:        ld a, l
            ld [de], a
            inc e
            dec b
            jr z, .fa
.na:        ld a, l
            add a, 4
            cp 160
            jr c, .nw
            xor a
.nw:        ld l, a
            dec c
            jr nz, .a
            ld a, e
            ld [RS_OWA], a
            ld l, low(OAMBUF)
            ld c, 40
.b:         ld a, [hl]
            cp 34
            jr c, .nb
            cp 65
            jr nc, .nb
            ld a, l
            ld [de], a
            inc e
            dec b
            jr z, .fb
.nb:        ld a, l
            add a, 4
            ld l, a
            dec c
            jr nz, .b
            jr .fb
.fa:        ld a, e
            ld [RS_OWA], a
.fb:        ld a, e
            ld [RS_OWE], a
            pop bc
            ret
rsrc:       ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [RS_HB]
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .c
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
rsram_end:

; ---- copied to WRAM 2 RS_PQ (rs_cp): only relative jumps inside -----------------------------------------
; a picture's new cells of one palette: HL = their list in ROM bank 256 + A (results.py: offset low, the mirror
; page + 1, pool number; up to a page 0), B = the palette (P / Q), C = RS_K1 (pool numbers from it on: VRAM
; bank 1); HL after the list's end, B, C kept
rspq:       ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [RS_HB]
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
.g:         ld a, [hl+]
            ld e, a
            ld a, [hl+]                     ; (page + 1 | $80: letters in the cell)
            and a
            jr z, .e
            push af
            and $7F
            add a, high(MAPT) - 1
            ld d, a
            ld a, [hl+]
            push hl
            ld l, a
            ld h, high(RS_SLL)
            ld a, [hl]                      ; tile = the slot's low byte, attribute = P / Q | its VRAM bank
            ld [de], a                      ;   (| $10 with letters: rs_sbp; the hardware ignores the bit)
            set 2, d
            ld a, l
            cp c
            ld a, b
            jr c, .b
            or 8
.b:         ld [de], a
            pop hl
            pop af
            bit 7, a
            jr z, .g
            ld a, [de]
            or $10
            ld [de], a
            jr .g
.e:         xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
rspq_end:

; the results taken down at once, the screen black (Boss3_StartCut: KillChildObjs takes Knuckles' card with him,
; ClearScrollMap(0) clears its plane): the line interrupt and its colour lines off, the level's cells under the
; pictures back (WRAM 7 RS_SAVE), the pool's and the digits' slots free again; the object itself: the caller's
; (knux.s k3_tree). Every register; the WRAM bank kept
rs_gone:    ldh a, [rs_mc]
            and a
            ret z
            call rs_off
            ldh a, [rSVBK]
            push af
            ld a, 6                         ; (Sonic's fourth palette his again, rs_l7: in the fade's, screen black)
            ldh [rSVBK], a
            ld hl, rs_sp3
            ld de, FD_ORG + 64 + 26
            ld b, 6
.p3:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .p3
            ld a, 2
            ldh [rSVBK], a
            ld a, [RS_SVD]
            and a
            jr z, .ns
            ld a, [RS_PIC]
            and a
            jr z, .ns
            ld a, [RS_HDR + H_ROW]          ; (rs_rsave the other way)
            ld [rs_t1], a
            ld a, [RS_HDR + H_ROWS]
            ld [rs_t2], a
            ld a, [RS_CX8]
            ld [rs_t3], a
            ld a, [RS_CY8]
            ld [rs_t4], a
            ld a, 7
            ldh [rSVBK], a
            ld de, RS_SAVE
.sr:        call rs_rowp
.sc:        ld a, [rs_t3]
            add a, c
            and 31
            or b
            ld l, a
            ld a, [de]
            inc de
            ld [hl], a
            set 2, h
            ld a, [de]
            inc de
            ld [hl], a
            res 2, h
            inc c
            ld a, c
            cp 21
            jr c, .sc
            ld hl, rs_t1
            inc [hl]
            ld hl, rs_t2
            dec [hl]
            jr nz, .sr
            ld a, 2
            ldh [rSVBK], a
            ld a, 1
            ld [map_dirty], a
.ns:        ld a, [RS_PV]                   ; the pool (taken with pictures only)
            and a
            jr z, .nd
            ld a, [RS_K1]
            ld e, a
            ld a, [RS_NP]
            ld b, a
            ld c, 0
.pl:        ld a, c
            cp b
            jr z, .nd
            ld h, high(RS_SLL)
            ld l, c
            ld l, [hl]
            ld h, high(SLOT_REF)
            cp e
            jr c, .p0
            inc h
.p0:        ld [hl], 0
            inc c
            jr .pl
.nd:        ld de, RS_DT                    ; the digits' pairs
.dl:        ld a, [de]
            ld l, a
            ld a, e
            add a, RS_DA - RS_DT
            ld c, a
            ld b, d
            ld a, [bc]
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld h, a
            xor a
            ld [hl+], a
            ld [hl], a
            inc e
            ld a, e
            cp low(RS_DT + 10)
            jr nz, .dl
            ld a, [RS_PV]                   ; P's and Q's own colours into the fade's (bgc.s FD_ORG, WRAM 6: the
            and a                           ;   colour lines can leave the card's there, results.py wrap)
            jr z, .nw
            ld a, [RS_BP]
            add a, 3
            ld h, a
            ld l, $90
            ld de, RS_CEL
            ld bc, 16
            ld a, [RS_RB]
            call rs_rcopy
            ld hl, RS_CEL
            ld a, [RS_HDR + H_P]
            call .op
            ld a, [RS_HDR + H_Q]
            call .op
.nw:        pop af
            ldh [rSVBK], a
            ret
.op:        add a, a
            add a, a
            add a, a
            add a, low(FD_ORG)
            ld e, a
            ld d, high(FD_ORG)
            ld b, 8
.ob:        ld a, [hl+]
            ld c, a
            ld a, 6
            ldh [rSVBK], a
            ld a, c
            ld [de], a
            inc de
            ld a, 2
            ldh [rSVBK], a
            dec b
            jr nz, .ob
            ret

; ---- the map copies while the results show (view.s map_copy, hd_resume; the game's own takes two whole passes of 64
; lines, and waited for in the line interrupt it made the colour lines late): only the pictures' rows once both maps
; hold the same outside them, as H-Blank DMAs one after another (RS_SG), each begun at the first colour line after the
; one before is over (rssegc; no waiting); the last one begun: the map shows from the next V-Blank after it (map_fl)
rs_mcp:     ldh a, [rSVBK]                  ; (map_dirty bit 0: cells changed anywhere)
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, map_dirty
            ld b, [hl]
            xor a
            ld [hl], a
            ldh [map_fl], a
            ld a, low(RS_SG)
            ld [RS_SGP], a
            ld de, RS_SG
            ld hl, RS_MF
            bit 0, b
            jr z, .r
            ld [hl], 2
.r:         ld a, [hl]
            and a
            jr z, .rw
            dec [hl]
            call rs_sgw
            jr .go
.rw:        ld a, [RS_CY8]                  ; the rows: B the first, C how many (past the map's end: a second part)
            ld hl, RS_HDR + H_ROW
            add a, [hl]
            and 31
            ld b, a
            inc hl
            ld c, [hl]
            xor a
            call .part
            ld a, 1
            call .part
.go:        ld a, e                         ; (the DMAs: hd_attr counts those still to begin)
            sub low(RS_SG)
            ld b, 0
.n:         inc b
            sub 5
            jr nz, .n
            ld a, b
            ld [hd_attr], a
            di
            call RS_SEGC
            ei
            pop af
            ldh [rSVBK], a
            ret
.part:      push bc
            ld h, a                         ; (H the VRAM bank)
            ld a, b
            add a, c
            sub 32
            jr c, .one
            jr z, .one
            ld l, a
            push hl
            ld a, 32
            sub b
            ld c, a
            ld a, h
            call .seg
            pop hl
            ld b, 0
            ld c, l
            ld a, h
            call .seg
            pop bc
            ret
.one:       ld a, h
            call .seg
            pop bc
            ret
.seg:       ld [de], a                      ; rows B, C of them, VRAM bank A -> DE's record
            inc e
            add a, a
            add a, a
            add a, high(MAPT)
            ld l, a
            ld a, b
            rrca
            rrca
            rrca
            ld h, a
            and 3
            add a, l
            ld [de], a
            inc e
            ld a, h
            and $E0
            ld [de], a
            inc e
            ld a, h
            and 3
            ld [de], a
            inc e
            ld a, c
            add a, a
            dec a
            or $80
            ld [de], a
            inc e
            ret
; the whole maps: two records
rs_sgw:     xor a
            ld bc, $0020
            call rs_mcp.seg
            ld a, 1
            jp rs_mcp.seg
; a DMA stopped for the V-Blank's general ones goes on (view.s hd_resume): B its blocks left
rs_rsm:     ld c, b
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld a, [RS_SGP]
            sub 5
            ld l, a
            ld h, high(RS_SG)
            di
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld b, a
            ld a, [hl]
            and $7F
            inc a
            sub c                           ; the blocks done: on by 16 each
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, c
            dec a
            or $80
            ld c, a
            push bc
            ld c, e
            push hl
            add hl, bc
            ldh a, [map_bk]
            add a, h
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            pop hl
            add hl, de
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            pop bc
            ld a, c
            ldh [rHDMA5], a
            ei
            pop af
            ldh [rSVBK], a
            ret
; (copied to RS_SEGC; WRAM 2 mapped, interrupts off) the next DMA, if none runs
rssegc:     ldh a, [rHDMA5]
            bit 7, a
            ret z
            ld a, [RS_SGP]
            ld l, a
            ld h, high(RS_SG)
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl+]
            ldh [rHDMA1], a
            ld a, [hl+]
            ldh [rHDMA2], a
            ldh [rHDMA4], a
            ldh a, [map_bk]
            add a, [hl]
            inc hl
            ldh [rHDMA3], a
            ld a, [hl+]
            ldh [rHDMA5], a
            ld a, l
            ld [RS_SGP], a
            ld hl, hd_attr
            dec [hl]
            ret nz
            ld a, 1
            ldh [map_fl], a
            ret
rssegc_end:

; the results over (the next level's load): the game's line interrupt again (the card's own later)
rs_off:     di
            xor a
            ldh [rs_mc], a
            ld a, $C3
            ld [stat_vec], a
            ld a, low(stat_isr)
            ld [stat_vec + 1], a
            ld a, high(stat_isr)
            ld [stat_vec + 2], a
            ei
            ret
res_end:

section bank 0, bo_end0
; ---- (bow.s) BW_AP + 3 P <- D_GC + 3 (8 P + class): the arena cells' places in boss palette P (C's bits 4-6) with colour 0
; the class A; A kept, BW_APK + P (HL) = A. B, C, DE kept
bw_ap:      ld [hl], a
            push bc
            push de
            push af
            ld b, a
            ld a, c
            swap a
            and 7
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, b
            ld b, a
            add a, a
            add a, b
            ld l, a
            ld a, [D_GC]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [D_GC + 1]
            add a, l
            ld l, a
            ld a, [D_GC + 2]
            adc 0
            ld h, a
            ld a, c
            add a, a
            add a, c
            add a, low(BW_AP)
            ld e, a
            ld d, high(BW_AP)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            pop af
            pop de
            pop bc
            ret
; ---- (bow.s bw_build, an arena of several colours) a boss palette has one colour 0 a cell row, so an arena cell of
; another colour under a few pixels of the boss came out as a box of the wrong colour. Such a cell stays the level's.
; A: bits 6-7 the boss's pixels in it (0: up to 8, 1: 16, 2: 24, 3: more: never), B the arena's cell (the grid's byte),
; C the palette (P << 4 | 3 P), H the class of the palette's colour 0, DE the tile's place. Carry: left out, noted in
; BW_SK (up to 16). B, C, DE, H kept
bw_skc:     cp $C0
            ret nc
            push hl
            ld l, a
            ld a, b
            cp $F0
            jr c, .n
            and $0F                         ; (a plain cell: of the row's class, nothing wrong; else the plain cell
            cp h                            ;   D_NUM + its class, as bow.s .gc)
            jr nz, .pc
.no:        pop hl
            and a
            ret
.pc:        push hl
            ld hl, D_NUM
            add a, [hl]
            pop hl
.n:         push bc                         ; its error with this palette and class: D_AE P + 8 n + class
            ld b, a
            push hl
            push de
            ld a, c
            and $0F
            add a, low(D_AE)
            ld e, a
            ld d, high(D_AE)
            ld a, [de]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            inc e
            ld a, h
            and 7
            ld c, a
            ld l, b
            ld h, 0
            ld b, h
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, bc
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            add hl, bc
            ld a, [hl]
            pop de
            pop hl
            pop bc
            ld h, a                         ; (scaled: about 25 for 64 pixels)
            ld a, l
            rlca
            rlca
            ld l, a
            add a, a
            add a, a
            add a, l
            add a, 3                        ; 3, 8, 13: more wrong than the boss's pixels lost
            cp h
            jr nc, .no
.y:         ld a, [BW_SKP]                  ; the record's number: (DE - BW_BUF) / 16
            cp low(BW_SK) + 24
            jr nc, .no
            ld l, a
            inc a
            ld [BW_SKP], a
            ld a, d
            sub high(BW_BUF)
            ld h, a
            ld a, e
            sub low(BW_BUF)
            jr nc, .b
            dec h
.b:         swap a
            and $0F
            swap h
            or h
            ld h, high(BW_SK)
            ld [hl], a
            pop hl
            scf
            ret
; (one arena colour) the record at DE noted: its cell takes palette 1 instead of 0 (carry; none: the list is full)
bw_alt:     push hl
            jr bw_skc.y
; (view.s rw_ev) the next row of the row colours
bw_rnx:     ldh a, [rw_p + 1]               ; (Chaotic Space's bands: chaos.s cs_rnx0)
            cp high(CS_EV)
            jp z, CS_RNX
            ldh a, [rw_p]
            add a, 10
            ldh [rw_p], a
            ld l, a
            ldh a, [rw_p + 1]
            ld h, a
            ld a, [hl]
            inc a
            jr z, .e
            ldh a, [rw_ln]
            add a, 8
            ldh [rw_ln], a
            cp 143
            ret c
.e:         xor a
            ldh [rw_ln], a
            ret
; 16 bytes HL -> DE (16-aligned; DE kept)
bw_c16:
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
            ld a, e
            and $F0
            ld e, a
            ret
; the list's end, its first tile (C: the slots' first) -> BW_SKN. BC, DE kept
bw_sk0:     ld a, [BW_SKP]
            ld l, a
            ld h, high(BW_SK)
            ld [hl], $FF
            ld a, low(BW_SK)
            ld [BW_SKP], a
            ld a, c
            ld [BW_SKB], a
; the next one (none: a tile already passed)
bw_sk1:     push hl
            push bc
            ld a, [BW_SKP]
            ld l, a
            inc a
            ld [BW_SKP], a
            ld h, high(BW_SK)
            ld a, [BW_SKB]
            ld b, a
            ld a, [hl]
            inc a
            jr nz, .n
            dec b                           ; (before the first)
            ld a, 1
.n:         dec a
            add a, b
            ld [BW_SKN], a
            pop bc
            pop hl
            ret

; Sonic's new tiles due at a step's V-Blank begun late (Sky Chase: the plane's tiles before it): up to 2.2 lines of DMA
; after the OAM's, so from line 151 on both wait. -> Z: show the new OAM; NZ: held (spr_pend 2)
spr_held:   ld a, [spr_pend]
            and a
            ret z
            ldh a, [rLY]
            sub 144
            cp 7
            ld a, 1
            jr c, .s
            inc a
.s:         ld [spr_pend], a
            dec a
            ret
; the V-Blank in the middle of a step (main.s vbl_isr): tiles held back go up first. -> Z: the OAM may be shown
spr_lat:    ld a, [spr_pend]
            and a
            ret z
            call spr_held
            ret nz
            ldh a, [rVBK]
            push af
            ldh a, [cur_rb]
            push af
            call spr_upload
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ldh [rVBK], a
            ld a, [spr_pend]                ; (1 left: an H-Blank copy runs)
            and a
            ret z
            ld a, 2
            ld [spr_pend], a
            and a
            ret

rs_pw:      ld hl, rs_pwq                   ; (game.s: the step's wait for the V-Blank in its middle)
            ld a, CARDB
            jp far_call
; the act's results, a late step's V-Blank (main.s vbl_isr; the step's OAM copy only comes when it is over): the OAM
; entries the digits took below the HUD (res.s rsoam) their own again, or the HUD would miss them for a picture
rs_late:    push bc
            push de
            push hl
            ld b, CARDB
            ld hl, rslate
            jp bv_go
; (bgc.s hud_dry_b) A: 0 the V-Blank, 1 HUD_TOP, 2 HUD_BOT; nothing while Sonic has his own palettes and the HUD its own
hud_dry:    push bc
            ld b, a
            ld a, [hud_kp]                  ; (bit 7: lent)
            and $80
            ld c, a
            ld a, [SUP_PS]
            and $0F
            or c
            ld a, b
            pop bc
            ret z
            push bc
            push hl
            ld c, a
            xor a
            ld [MBC5_BANKH], a
            ld a, 2
            ld [MBC5_BANKL], a
            call hud_dry_b
            ldh a, [cur_rb]
            ld [MBC5_BANKL], a
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop hl
            pop bc
            ret


section wram, $C372                 ; (after obj.s's po_t; CK8 from $C380)
rs_t0:      ds 2
rs_t1:      ds 4
rs_t2:      ds 1
rs_t3:      ds 1
rs_t4:      ds 1
rs_t5:      ds 1
rs_t6:      ds 1
rs_t7:      ds 2

section wram, $C292
rs_vbk:     ds 14                           ; (main.s vbl_isr: rsvbk's copy)

section wram, $C2F3
rs_glk:     ds 12                           ; (main.s wait_vbl, game.s game_loop: rsglk's copy)
