; ---- Sonic Pocket Adventure for Game Boy Color: the panel screens over the moving checkerboard: the data's initializing
; (DataRst_*, YesNo_*), the menu after a trial's act (r12_Menu_*), an act's shortcut (TrlShct_*). Pictures and moving
; tiles: trial.py, build.py puzzle_data (trk_*: each screen's record); the frame's work: scr.s.

section bank SAVEB, pzl_end
tr_p       = PZV + 0               ; the checkerboard: its step (0-95), the fraction
tr_f       = PZV + 1
tr_up      = PZV + 2               ; its tiles to upload
tr_hx      = PZV + 3               ; the hand: 0 YES, 1 NO, $FF: none
tr_sp      = PZV + 4               ; Sonic: his steps' next (2), left, the pose
tr_sn      = PZV + 6
tr_so      = PZV + 7
tr_t0      = PZV + 8               ; the step's first frame
tr_lp      = PZV + 9               ;   his steps' start (2; high byte 0: the last one stays)
tr_who     = PZV + 11              ; the data to go: 0 the puzzle's, 1 the trials'
tr_rb      = PZV + 16              ; (the reds: 20 bytes)
tr_k       = PZV + 40              ; the screen's record (trk_*):
tk_scr     = tr_k + 0              ;   its table (scr_load)
tk_ab      = tr_k + 2              ;   the moving tiles: bank, how many, place
tk_na      = tr_k + 3
tk_a       = tr_k + 4
tk_rb      = tr_k + 6              ;   the rows: bank, place
tk_r       = tr_k + 7
tk_db      = tr_k + 9              ;   the reds: bank, place, how many, where to
tk_d       = tr_k + 10
tk_dn      = tr_k + 12
tk_dt      = tr_k + 13
tk_rec     = tr_k + 15             ;   the sprites' records
tk_hp      = tr_k + 17             ;   the hand's places (x, y)
tk_ox      = tr_k + 19             ;   Sonic's place (his records' x = 0)
TK_LEN     = 20
tr_rp      = tr_k + 20             ; Sonic running off: his steps' next (2; high byte 0: not), x
tr_rx      = tr_k + 22
tr_rc      = tr_k + 23             ;   the pose shown, the one in the other tiles, the one to load there ($FF none)
tr_ru      = tr_k + 24
tr_rq      = tr_k + 25
tr_rf      = tr_k + 26             ;   the tiles shown: 0 VRAM bank 0's, 1 bank 1's
tr_ofs     = tr_k + 27             ; (a record's tiles, attributes)
tr_atr     = tr_k + 28

; ---- "RESET DATA ?": left / right the answer, A takes it, B is NO; YES: the puzzle's parts gone, saved, the answer
; until A. -> A: the Puzzle Room's item
tr_rst:     xor a
tr_rsw:     ld [tr_who], a
            ld hl, trk_rst
            ld a, 1
            call tr_load
            ld hl, tr_ask
            call tr_seq
            call tr_in
            call tr_yn
            ld a, [tr_hx]                   ; the button pressed
            inc a
            ld bc, $0C03
            call tr_rows
            call tr_step
            ld a, [tr_hx]
            and a
            ld c, 0
            jr nz, .out
            ld a, [tr_who]
            and a
            jr z, .pz
            call sav_trz                    ; (ClearTrialData)
            jr .cl
.pz:                    ldh a, [rSVBK]                  ; (InitPuzzleMem; the finished ones' marks too)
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
.cl:        ld b, 20
            call tr_wait
            ld a, $FF                       ; the answer
            ld [tr_hx], a
            ld hl, tr_done
            call tr_seq
            xor a
            ld [tr_lp + 1], a
            ld a, 3
            ld bc, $0012
            call tr_rows
.w:         call tr_step
            bit 4, a
            jr z, .w
            ld hl, $80
            call snd_play
            ld c, 1
.out:       push bc
            call tr_outf
            pop bc
            ld a, 2
            ret
; left / right the answer, A takes it, B is NO (YesNo_*)
tr_yn:      call tr_step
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
            jr z, tr_yn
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
            jp tr_step

; ---- (troom.s) the trials' data gone, or not -> C: 1 gone
tr_trl:     ld a, 1
            jr tr_rsw
; ---- the act B's shortcut: "GO TO ZONE1-1 ?" -> C: 0 YES, 1 NO
tr_cut:     push bc
            ld hl, trk_cut
            xor a
            call tr_load
            ld hl, tr_none                  ; (no Sonic here)
            call tr_seq
            xor a
            ld [tr_lp + 1], a
            pop bc
            ld a, b                         ; (its line: the first 13 rows)
            ld b, TRC_ROW
            ld de, 40
            call .row
            call tr_in
            call tr_yn
            ld a, [tr_hx]                   ; the button pressed
            and a
            ld a, 13
            jr z, .p
            ld a, 16
.p:         ld b, 10
.pl:        push af
            push bc
            ld de, 40
            call .row
            pop bc
            pop af
            inc b
            inc a
            cp 16
            jr z, .d
            cp 19
            jr nz, .pl
.d:         call tr_outf
            ld a, [tr_hx]
            ld c, a
            ret
; the row A of the rows at line B
.row:       ld hl, tk_r
            push bc
            ld c, [hl]
            inc hl
            ld h, [hl]
            ld l, c
            pop bc
            ld c, 1
            and a
            jp z, tr_rows.go
.r:         add hl, de
            dec a
            jr nz, .r
            jp tr_rows.go

; ---- the menu after an act: TRY AGAIN, CHANGE ACT, QUIT -> C: 0-2
tr_men:     ld hl, trk_men
            xor a
            call tr_load
            ld hl, men_wait
            call tr_seq
            call tr_in
.l:         call tr_step
            ld b, a
            ld hl, tr_hx
            bit 4, b
            jr nz, .a
            bit 2, b
            jr z, .d
            ld a, [hl]
            and a
            jr z, .d
            dec [hl]
            jr .s
.d:         bit 3, b
            jr z, .l
            ld a, [hl]
            cp 2
            jr z, .l
            inc [hl]
.s:         ld hl, $82
            call snd_play
            jr .l
.a:         ld c, [hl]
            push bc
            ld hl, $80
            call snd_play
            pop bc
            ld a, c
            cp 2
            jr z, .q
.go:        call tr_rnst                    ; Sonic runs off, the cursor blinks
.r:         push bc
            call tr_bl
            call tr_step
            pop bc
            ld a, [tr_rp + 1]
            and a
            jr nz, .r
            push bc
            call pzl_black
            pop bc
            ret
.q:         ld b, 15                        ; QUIT: the fade, the cursor blinking
.ql:        push bc
            ld hl, sv_lvl
            dec [hl]
            call tr_bl
            call tr_lit
            call tr_step
            pop bc
            dec b
            jr nz, .ql
            ret
; the cursor of the choice C every other step
tr_bl:        ld hl, tr_hx
            ld a, [hl]
            inc a
            ld [hl], c
            ret z
            ld [hl], $FF
            ret

; ---- a duel's menu (r18_Menu_*): TRY AGAIN, CHANGE ACT, CHANGE GAME, QUIT, the choice shared (link.s) -> C: 0-3
tr_dme:     ld hl, trk_dme
            xor a
            call tr_load
            ld hl, men_wait
            call tr_seq
            ld hl, lkm_new
            ld a, LINKB
            call far_call
            call tr_in
            ld c, $FF                       ; ours chosen, $FF: not yet
.l:         push bc
            call tr_step
            pop bc
            ld b, a
            ld hl, tr_hx
            ld a, c
            inc a
            jr nz, .s
            bit 4, b
            jr z, .d
            ld c, [hl]
            jr .s
.d:         ld a, [hl]
            bit 2, b
            jr z, .dn
            and a
            jr z, .s
            dec [hl]
            jr .t
.dn:        bit 3, b
            jr z, .s
            cp 3
            jr z, .s
            inc [hl]
.t:         push bc
            ld hl, $82
            call snd_play
            pop bc
.s:         ld b, c
            push bc
            ld hl, lkm_step
            ld a, LINKB
            call far_call
            pop bc
            cp $FF
            jr z, .l
            ld [tr_hx], a
            ld c, a
            push bc
            ld hl, $80
            call snd_play
            pop bc
            ld a, c
            cp 3
            jp z, tr_men.q
            jp tr_men.go

; ---- a duel's outcome (r19_Res_*; duel.s: its screen's table and record at DU_RT): the squares moving, Sonic; A, then
; the other's A too
DU_RT      = SCRQ + $300
DU_RSL     = 29 + TK_LEN + 13      ; (scr_load's table, this screen's, the pieces')
TRC_SRC    = $D000                 ; (WRAM 6) the cells with squares, 25 bytes each (duel.py res_group); drawn: their tiles
TRC_DST    = $D900                 ;   from 16 on; the two kinds' eight rows
TRC_PAT    = $DFF0
tr_res:     ld hl, DU_RT + 29 + TK_LEN      ; (the pieces': bank, place, bytes: loading takes this place)
            ld b, 13
.k:         ld a, [hl+]
            push af
            dec b
            jr nz, .k
            ld hl, DU_RT + 29
            ld a, $FF
            call tr_load
            ld hl, tr_rb + 13
            ld b, 13
.k2:        pop af
            dec hl
            ld [hl], a
            dec b
            jr nz, .k2
            ld a, [hl+]                     ; Sonic's records
            ld [sv_bk], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, SCRQ
            ld bc, 768
            call dcopy
            ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld hl, tr_rb + 3                ; the word's cells, the text's
            ld de, TRC_SRC
            call .cp
            ld hl, tr_rb + 8
            call .cp
            pop af
            ldh [rSVBK], a
            call tr_cmp
            ld hl, SCRQ
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call tr_seq
            xor a                           ; (the last pose stays)
            ld [tr_lp + 1], a
            ld hl, lkm_new
            ld a, LINKB
            call far_call
            call tr_in
.w:         call tr_step
            bit 4, a
            jr z, .w
            ld hl, $80
            call snd_play
.m:         call tr_step
            ld hl, lkm_meet
            ld a, LINKB
            call far_call
            and a
            jr z, .m
            jp tr_outf
.cp:        ld a, [hl+]
            ld [sv_bk], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            push af
            ld a, [hl]
            ld h, b
            ld l, c
            ld b, a
            pop af
            ld c, a
            jp dcopy
; the cells with squares drawn for the step tr_p; to be sent up
tr_cmp:     ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld a, [tr_p]                    ; a square's row: $FF moved left; the second kind has it in the rows before
            and 7                           ;   the step's wrap, the first in the others
            ld c, a
            ld b, a
            ld a, $FF
            jr z, .p
.sh:        add a, a
            dec b
            jr nz, .sh
.p:         ld b, a
            ld a, 8
            sub c
            ld c, a                         ; (rows before it)
            ld hl, TRC_PAT
.r:         ld a, c
            and a
            ld a, b
            jr z, .w
            dec c
            cpl
.w:         ld [hl], a
            cpl
            set 3, l
            ld [hl], a
            res 3, l
            inc l
            bit 3, l
            jr z, .r
            ld hl, TRC_SRC
            ld de, TRC_DST
            ld a, [tk_na]
.t:         push af
            ld a, [hl+]
            add a, low(TRC_PAT)
            ld c, a
            ld b, high(TRC_PAT)
.l:         ld a, [bc]                      ; (a row: the squares where they show, or the word's planes)
            inc c
            and [hl]
            inc hl
            or [hl]
            inc hl
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, c
            and 7
            jr nz, .l
            pop af
            dec a
            jr nz, .t
            inc a
            ld [tr_up], a
            pop af
            ldh [rSVBK], a
            ret

; ---- frames
; the screen HL (trk_*) behind black, the checkerboard at its start, the hand at A
tr_load:    ld [tr_hx], a                   ; (its record: TK_LEN bytes)
            ld de, tr_k
            ld b, TK_LEN
.k:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .k
            ld a, $FF
            ld [tr_so], a
            xor a
            ld [pzl_sx], a
            ld [sv_scy], a
            ld [tr_p], a
            ld [tr_f], a
            ld [tr_up], a
            ld [tr_ofs], a
            ld [tr_atr], a
            ld [tr_rp + 1], a
            dec a
            ld [tr_rq], a
            call pzl_black
            ld hl, tk_scr
            ld a, [hl+]
            ld d, [hl]
            ld e, a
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
            ld a, l
            ld [tr_lp], a
            ld a, h
            ld [tr_lp + 1], a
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
            ld a, [tr_rp + 1]
            and a
            push af
            call nz, tr_run
            pop af
            call z, tr_son
            ld hl, scr_key1
            jp scrc
tr_fr:      ldh a, [vbl_cnt]
            ld b, a
            call wait_chg
            ld hl, scr_vbl
            call scrc
            ld a, [tr_rq]                   ; a pose of the run (5 lines), if the V-Blank has the time
            inc a
            jr z, .u
            ldh a, [rLY]
            sub 144
            cp 4
            jr nc, .u
            call tr_rup
.u:         ld a, [tr_up]                   ; the moving tiles, if the V-Blank has the time
            and a
            jr z, .x
            di                              ; (no interrupt between the look and the copy)
            ldh a, [rLY]
            cp 144
            jr c, .x
            ld b, a                         ; (14 tiles a line, and the set-up: most of a line)
            ld a, [tk_na]
            add a, 10
.ul:        inc b
            sub 14
            jr nc, .ul
            ld a, b
            cp 154
            jr nc, .x
            xor a
            ld [tr_up], a
            inc a
            ldh [rVBK], a
            ld a, [tk_na]                   ; (its step in the square, 8: 16 NA bytes each)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld a, [tk_ab]
            and a
            jr z, .cmp
            ld [sv_bk], a
            ld hl, tk_a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [tr_p]
            and 7
            jr z, .g
.a:         add hl, de
            dec a
            jr nz, .a
.g:         ld de, $8800
            call pzl_up.set
            ld a, [tk_na]
            dec a
            ld e, a
            ld bc, 0
            call dcopy
            xor a
            ldh [rVBK], a
.x:         ei
            jp read_pad
.cmp:       ldh a, [rSVBK]                  ; (tr_cmp's: its tiles from 16 on)
            push af
            ld a, 6
            ldh [rSVBK], a
            ld hl, TRC_DST
            ld de, $8900
            call pzl_up.set
            ld a, [tk_na]
            dec a
            ld e, a
            ld bc, 0
            call dcopy
            pop af
            ldh [rSVBK], a
            xor a
            ldh [rVBK], a
            jr .x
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
            ld a, [tk_ab]
            and a
            call z, tr_cmp
            call tr_reds
            jp tr_lit
; the reds of the step into the target palettes
tr_reds:    ld a, [tk_db]
            ld [sv_bk], a
            ld hl, tk_d
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, [tr_p]                    ; x 20
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld b, h
            ld c, l
            add hl, hl
            add hl, hl
            add hl, bc
            add hl, de
            ld de, tr_rb
            ld bc, 20
            call dcopy
            ld hl, tk_dt
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, [tk_dn]
            ld b, a
            ld hl, tr_rb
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
tr_rt8:     db low(pal_tgt) + 2, low(pal_tgt) + 10, low(pal_tgt) + 18, low(pal_tgt) + 26, low(pal_tgt) + 34
            db low(pal_tgt) + 42, low(pal_tgt) + 50, low(pal_tgt) + 58
tr_rat:     db low(pal_tgt) + 30, low(pal_tgt) + 38, low(pal_tgt) + 46
            db low(pal_tgt) + 50, low(pal_tgt) + 52, low(pal_tgt) + 54
            db low(pal_tgt) + 58, low(pal_tgt) + 60, low(pal_tgt) + 62, low(pal_tgt) + 22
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
            ld hl, tr_lp                    ; (the end: from the start, or the last one stays)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h
            and a
            jr z, .st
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
; ---- Sonic running off (ActMenuSpr*): his poses' tiles come one by one into the half not shown (VRAM bank 0's from
; tile 128 on, bank 1's first 64)
tr_rnst:    push bc
            ld a, low(men_run)
            ld [tr_rp], a
            ld a, high(men_run)
            ld [tr_rp + 1], a
            ld a, $FF
            ld [tr_rc], a
            ld [tr_ru], a
            ld a, 1                         ; (the first pose's half: bank 0's)
            ld [tr_rf], a
            ld a, [men_run]
            ld [tr_rq], a
            pop bc
            ret
; a step of it
tr_run:     ld hl, tr_rp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]
            cp $FF
            jr z, .end
            ld b, a
            ld a, [hl+]
            ld [tr_rx], a
            ld a, l
            ld [tr_rp], a
            ld a, h
            ld [tr_rp + 1], a
            ld a, [tr_rc]
            cp b
            jr z, .nx
            ld a, [tr_ru]                   ; the next pose, once there
            cp b
            jr nz, .nx
            ld [tr_rc], a
            ld [tr_so], a
            ld a, [tr_rf]
            xor 1
            ld [tr_rf], a
.nx:        ld a, [tr_rc]                   ; the one after it to load
            ld b, a
            inc a
            ret z
.f:         ld a, [hl+]
            inc hl
            cp $FF
            ret z
            cp b
            jr z, .f
            ld b, a
            ld a, [tr_ru]
            cp b
            ret z
            ld a, b
            ld [tr_rq], a
            ret
.end:       ld [tr_so], a
            xor a
            ld [tr_rp + 1], a
            ret
; (V-Blank) the pose tr_rq's tiles into the half not shown
tr_rup:     ld a, [tr_rq]
            ld b, a
            ld a, $FF
            ld [tr_rq], a
            ld a, b
            ld [tr_ru], a
            sub MEN_R0
            add a, a                        ; (3 bytes each: the place, 32-byte tiles)
            add a, b
            sub MEN_R0
            ld hl, men_rt
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         ld a, MEN_TB
            ld [sv_bk], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl]
            ld h, b
            ld l, c
            push af
            ld a, [tr_rf]
            xor 1
            ldh [rVBK], a
            ld de, $8800
            jr z, .d
            ld d, $80
.d:         call pzl_up.set
            pop af
            add a, a
            dec a
            ld e, a
            ld bc, 0
            call dcopy
            xor a
            ldh [rVBK], a
            ret
; the picture A's rows from B on, C of them
tr_rows:    push bc
            ld hl, tk_r
            ld e, [hl]
            inc hl
            ld h, [hl]
            ld l, e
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
.go:        ld a, [tk_rb]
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
            ld hl, tk_hp                    ; (its places)
            ld c, [hl]
            inc hl
            ld h, [hl]
            ld l, c
            add a, a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl+]
            ld b, a
            ld c, [hl]
            xor a
            jr .p
.son:       ld a, [tr_so]
            inc a
            ret z
            ld a, [tr_rp + 1]
            and a
            jr z, .s0
            ld a, [tr_rc]                   ; (running: in the half's tiles)
            inc a
            jr z, .s0
            ld a, [tr_rf]
            and a
            ld a, $80
            jr z, .s1
            xor a
            ld hl, tr_atr
            ld [hl], 8
.s1:        ld [tr_ofs], a
            ld a, [tr_rx]
            ld b, a
            ld c, 0
            ld a, [tr_so]
            call .p
            xor a
            ld [tr_ofs], a
            ld [tr_atr], a
            ret
.s0:        ld a, [tr_so]
            ld hl, tk_ox
            ld b, [hl]
            ld c, 0
.p:         push bc                         ; record A at (B, C)
            ld hl, tk_rec
            ld c, [hl]
            inc hl
            ld h, [hl]
            ld l, c
            pop bc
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
            ld a, [tr_ofs]
            add a, [hl]
            inc hl
            ld [de], a
            inc e
            ld a, [tr_atr]
            or [hl]
            inc hl
            ld [de], a
            inc e
            pop af
            dec a
            jr nz, .l
            ret
tr_ask:     incbin_bytes TRT_ASK
tr_done:    incbin_bytes TRT_DONE
tr_recs:    incbin_bytes TRT_RECS
men_wait:   incbin_bytes TRT_MWAIT
men_run:    incbin_bytes TRT_MRUN
men_recs:   incbin_bytes TRT_MRECS
cut_recs:   incbin_bytes TRT_CRECS
tr_none:    db $FF
tr_hrst:    db $5E, $6C, $82, $6C           ; (DataRst_CurX; TrlShct_YesNo; ActMenu_CurY)
tr_hcut:    db $3F, $5D, $6B, $5D
tr_hmen:    db $1C, $1F, $1C, $2D, $1C, $3B, $1C, $49
tr_end:
