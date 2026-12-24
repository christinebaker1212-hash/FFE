; ---- Sonic Pocket Adventure for Game Boy Color: the panel screens over the moving checkerboard: the data's initializing
; (DataRst_*, YesNo_*). Pictures and moving tiles: trial.py, build.py puzzle_data; the frame's work: scr.s.

section bank SAVEB, pzl_end
tr_p       = PZV + 0               ; the checkerboard: its step (0-95), the fraction
tr_f       = PZV + 1
tr_up      = PZV + 2               ; its tiles to upload
tr_hx      = PZV + 3               ; the hand: 0 YES, 1 NO, $FF: none
tr_sp      = PZV + 4               ; Sonic: his steps' next (2), left, the pose
tr_sn      = PZV + 6
tr_so      = PZV + 7
tr_t0      = PZV + 8               ; the step's first frame
tr_rb      = PZV + 16              ; (the reds: 18 bytes)

; ---- "RESET DATA ?": left / right the answer, A takes it, B is NO; YES: the puzzle's parts gone, saved, the answer
; until A. -> A: the Puzzle Room's item
tr_rst:     ld hl, 0
            ld a, 1
            call tr_load
            ld hl, tr_ask
            call tr_seq
            call tr_in
.l:         call tr_step
            ld b, a
            and 3
            jr z, .nm
            ld a, [tr_hx]
            xor 1
            ld [tr_hx], a
            push bc
            ld hl, $82
            call snd_play
            pop bc
.nm:        bit 4, b
            jr nz, .a
            bit 5, b
            jr z, .l
            ld a, 1                         ; (YesNo_PickNo: the hand on NO, four steps)
            ld [tr_hx], a
            ld b, 4
            call tr_wait
.a:         ld a, [tr_hx]
            and a
            ld hl, $80
            jr z, .s
            inc l
.s:         call snd_play
            call tr_step
            ld a, [tr_hx]                   ; the button pressed
            inc a
            ld bc, $0C03
            call tr_rows
            call tr_step
            ld a, [tr_hx]
            and a
            jr nz, .out
            ldh a, [rSVBK]                  ; (InitPuzzleMem; the finished ones' marks too)
            push af
            ld a, 7
            ldh [rSVBK], a
            ld hl, PUZMEM
            ld b, 98
            ld a, $FF
.c:         ld [hl+], a
            dec b
            jr nz, .c
            pop af
            ldh [rSVBK], a
            call sav_cfg
            ld b, 20
            call tr_wait
            ld a, $FF                       ; the answer
            ld [tr_hx], a
            ld hl, tr_done
            call tr_seq
            ld a, 3
            ld bc, $0012
            call tr_rows
.w:         call tr_step
            bit 4, a
            jr z, .w
            ld hl, $80
            call snd_play
.out:       call tr_outf
            ld a, 2
            ret

; ---- frames
; the screen behind black, the checkerboard at its start, the hand at A
tr_load:    ld [tr_hx], a
            ld a, $FF
            ld [tr_so], a
            xor a
            ld [pzl_sx], a
            ld [sv_scy], a
            ld [tr_p], a
            ld [tr_f], a
            ld [tr_up], a
            call pzl_black
            ld de, SCRT_TRR
            ld hl, scr_ldde
            call scrc
            ldh a, [vbl_cnt]
            ld [tr_t0], a
            jp tr_reds
; Sonic's steps from HL
tr_seq:     ld a, l
            ld [tr_sp], a
            ld a, h
            ld [tr_sp + 1], a
            ld a, 1
            ld [tr_sn], a
            ret
tr_in:      ld a, 1
            jr tr_fade
tr_outf:    ld a, -1
tr_fade:    ld b, 15
.l:         push bc
            push af
            ld hl, sv_lvl
            add a, [hl]
            ld [hl], a
            call tr_lit
            call tr_step
            pop af
            pop bc
            dec b
            jr nz, .l
            ret
tr_lit:     ld hl, fade_set
            jp scrc
tr_wait:    push bc
            call tr_step
            pop bc
            dec b
            jr nz, tr_wait
            ret
; a step: two frames from the last one's end (the sprites laid out for each: more than ten on a line take turns), then
; the checkerboard, Sonic, the keys pressed -> A
tr_step:    call tr_oam
            call tr_fr
            ld a, [tr_t0]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            cp 2
            jr c, tr_step
            ldh a, [vbl_cnt]
            ld [tr_t0], a
            ld hl, scr_tick
            call scrc
            call tr_move
            call tr_son
            ld hl, scr_key1
            jp scrc
tr_fr:      ldh a, [vbl_cnt]
            ld b, a
.w:         halt
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
            ld hl, scr_vbl
            call scrc
            ld a, [tr_up]                   ; the moving tiles, if the V-Blank has the time
            and a
            jr z, .x
            ldh a, [rLY]
            cp 144
            jr c, .x
            cp 151
            jr nc, .x
            xor a
            ld [tr_up], a
            inc a
            ldh [rVBK], a
            ld a, TRR_AB
            ld [sv_bk], a
            ld a, [tr_p]                    ; (its step in the square: 16 NA bytes each)
            and 15
            ld hl, trr_a
            ld de, 16 * TRR_NA
            jr z, .g
.a:         add hl, de
            dec a
            jr nz, .a
.g:         ld de, $8800
            call pzl_up.set
            ld e, TRR_NA - 1
            ld bc, 0
            call dcopy
            xor a
            ldh [rVBK], a
.x:         jp read_pad
; the checkerboard a step on ($A0 / $100 pixels; back after 96): its tiles, its reds
tr_move:    ld hl, tr_f
            ld a, [hl]
            add a, $A0
            ld [hl], a
            ret nc
            ld hl, tr_p
            ld a, [hl]
            inc a
            cp 96
            jr c, .k
            xor a
.k:         ld [hl], a
            ld a, 1
            ld [tr_up], a
            call tr_reds
            jr tr_lit
; the reds of the step into the target palettes
tr_reds:    ld a, TRR_DB
            ld [sv_bk], a
            ld a, [tr_p]                    ; x 18
            ld l, a
            ld h, 0
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, trr_d
            add hl, de
            ld de, tr_rb
            ld bc, 18
            call dcopy
            ld hl, tr_rb
            ld de, tr_rat
            ld b, 9
.l:         ld a, [de]
            inc de
            push de
            ld e, a
            ld d, high(pal_tgt)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            pop de
            dec b
            jr nz, .l
            ret
tr_rat:     db low(pal_tgt) + 30, low(pal_tgt) + 38, low(pal_tgt) + 46
            db low(pal_tgt) + 50, low(pal_tgt) + 52, low(pal_tgt) + 54
            db low(pal_tgt) + 58, low(pal_tgt) + 60, low(pal_tgt) + 62
; Sonic's step
tr_son:     ld hl, tr_sn
            dec [hl]
            ret nz
            ld hl, tr_sp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]
            cp $FF
            jr nz, .s
            ld a, l                         ; (the end: the question's from its start, the answer's last stays)
            cp low(tr_done)
            jr nz, .st
            ld hl, tr_ask
            ld a, [hl+]
.s:         ld [tr_so], a
            ld a, [hl+]
            ld [tr_sn], a
            ld a, l
            ld [tr_sp], a
            ld a, h
            ld [tr_sp + 1], a
            ret
.st:        ld a, 1
            ld [tr_sn], a
            ret
; the picture A's rows from B on, C of them
tr_rows:    push bc
            ld hl, trr_r
            ld de, 720
            and a
            jr z, .g
.v:         add hl, de
            dec a
            jr nz, .v
.g:         ld de, 40
            ld a, b
            and a
            jr z, .h
.r:         add hl, de
            dec a
            jr nz, .r
.h:         pop bc
            ld a, TRR_RB
            ld [sv_bk], a
.l:         push bc
            push hl
            ld d, h
            ld e, l
            ld hl, scr_qrde
            call scrc
            pop hl
            ld bc, 40
            add hl, bc
            pop bc
            inc b
            dec c
            jr nz, .l
            ret
; the sprites: the hand and Sonic, their order changing with the frames
tr_oam:     ld de, OAMBUF
            ldh a, [vbl_cnt]
            rrca
            jr c, .o
            call .hand
            call .son
            jr .e
.o:         call .son
            call .hand
.e:         ld a, e
            cp low(OAMBUF) + 160
            ret nc
            xor a
            ld [de], a
            inc e
            inc e
            inc e
            inc e
            jr .e
.hand:      ld a, [tr_hx]
            inc a
            ret z
            dec a
            ld b, $5E
            jr z, .h
            ld b, $82
.h:         ld c, $74 - 8
            xor a
            jr .p
.son:       ld a, [tr_so]
            inc a
            ret z
            dec a
            ld bc, 0
.p:         ld hl, tr_rect                  ; record A at (B, C)
            add a, a
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]
.l:         push af
            ld a, [hl+]
            add a, c
            ld [de], a
            inc e
            ld a, [hl+]
            add a, b
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            pop af
            dec a
            jr nz, .l
            ret
tr_ask:     incbin_bytes TRT_ASK
tr_done:    incbin_bytes TRT_DONE
tr_recs:    incbin_bytes TRT_RECS
tr_end:
