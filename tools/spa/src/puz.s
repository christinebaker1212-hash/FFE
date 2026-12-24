; ---- Sonic Pocket Adventure for Game Boy Color: the Puzzle Room's BUILD and VIEW (Puzzle_*, PuzHeld_*, PuzzView_*).
; The data: tools/spa/puzzle.py (17 pages with their per-line palette programs, the parts, the finished pictures as
; screens); the per-line palettes: scr.s hc_*. Two maps ($9800, $9C00) and two copies of the program ($D000, $D800 in
; WRAM HC_WB): a change is composed behind the picture and shown whole in a V-Blank (pzl_flip).

section bank SAVEB, sav_end
PZMAP      = SCRQ                  ; the page being composed: 32 x 19 cells, then their attributes
PZATT      = SCRQ + 608
PZ_NC      = 608
pzl_ssit    = SCRQ                  ; (fades: the program's colours' addresses; 224 at most)
pzl_p0      = SCRQ + $200           ;   the pictures' own colours: line 0's, the program's
pzl_p1      = SCRQ + $240
PZV        = $CEC0
pzl_len     = PZV + 0               ; the page's data (puzzle.py INFO): its program's bytes, colours, rows' palettes
pzl_ns      = PZV + 2
pzl_nr      = PZV + 3
pzl_ix      = PZV + 4
pzl_xc      = PZV + 10              ;   the pressed EXIT's cells, the arrow's
pzl_ac      = PZV + 58
pzl_st      = PZV + 82              ; the next picture's start (HC_ST's)
pzl_sl      = PZV + 149             ; the parts on the page ($FF: none)
pzl_rp      = PZV + 165             ; the rows' loads: the palette, its hue (3 each)
pzl_rh      = PZV + 168
pzl_ph      = PZV + 171             ; palettes 3-7's hues at the top
pzl_x       = PZV + 176             ; the hand
pzl_y       = PZV + 177
pzl_vis     = PZV + 178             ;   shown
pzl_v       = PZV + 179             ; the view: 0 the stock, 1 the boards, 2 a board finished (Puzzle's +40h)
pzl_c       = PZV + 180             ; the place, a view's (+39h, +3Bh)
pzl_p       = PZV + 182             ; the page, a view's (+3Ah, +3Ch)
pzl_h       = PZV + 184             ; the part held ($FF none)
pzl_dl      = PZV + 185             ; the repeat delay
pzl_c0      = PZV + 186
pzl_sx      = PZV + 187             ; SCX
pzl_bk      = PZV + 188             ; the copy to compose: 0 / 1
pzl_fl      = PZV + 189             ; bit 0 the arrow as on the board, bit 1 EXIT pressed, bit 2 parts still to come
pzl_ha      = PZV + 190             ; the held part's tiles: + 0 / 32
pzl_t0      = PZV + 191             ; the step's first frame
PZX        = SCRW + 48             ; (the staged rows' entries: none here)
pzl_pool    = PZX                   ; the parts in VRAM: 24 places ($FF free)
pzl_use     = PZX + 24              ;   on the picture shown (bit 0), on the next (bit 1)
pzl_vb      = PZX + 48
pzl_src     = PZX + 49              ; the page's data
pzl_f0      = PZX + 51              ; (the page's first place; its places)
pzl_fn      = PZX + 52
pzl_pic     = PZX + 53              ; the viewer's picture
pzl_kh      = PZX + 54              ; (kept for the way back: the board, the part held)
pzl_kb      = PZX + 55
pzl_tp      = sv_tg                 ; (a part)
pzl_lv      = sv_cur                ; (a fade's level)
PZ5        = $DD00                 ; (WRAM HC_WB, after the programs)
pzl_hue     = PZ5                   ; the hues' colours (6 x 4)
pzl_hc      = PZ5 + $40             ; the held part's cells
pzl_now     = PZ5 + $98             ; (the hues in palettes 3-7, a row's; the parts' palettes)
pzl_pal     = PZ5 + $A0
pzl_map     = PZ5 + $E0             ; a fade's 32 levels
pzl_sit     = PZ5 + $100            ; the page's program: its colours' addresses
PZB_PG     = 11                    ; (the boards' first page)

; ---- the room's choices: A of the menu in B ($04 BUILD, $1E VIEW, $25 INITIALIZE); the menu's item for after -> A
puz_far:    ld a, b
            cp $1E
            jp z, pzv_gal
            cp $04
            jr z, pzl_new
            ld a, 2                         ; (INITIALIZE: with the trials' screens)
            ret
pzl_new:     ld a, $FF
            ld [pzl_h], a
            ld hl, pzl_c
            ld a, 1
            ld [hl+], a
            ld [hl+], a
            xor a
            ld [hl+], a
            ld [hl], a
            ld [pzl_v], a
            ld [pzl_dl], a
            jr pzl_load
; back from the viewer (room $20): the boards, the hand on the tab of the picture's number, as the original
pzl_back:    ld a, [pzl_kh]
            ld [pzl_h], a
            ld a, 1
            ld [pzl_c], a
            xor a
            ld [pzl_p], a
            ld [pzl_dl], a
            ld a, [pzl_kb]
            ld [pzl_p + 1], a
            add a, $11
            ld [pzl_c + 1], a
            ld a, 1
            ld [pzl_v], a
; the view pzl_v from black (Puzzle_StockIni, _BoardIni)
pzl_load:    call pzl_black
            ld hl, hc_stl
            call scrc
            ld a, 6
            ld [sv_scy], a
            xor a
            ld [pzl_vis], a
            ld [pzl_bk], a
            ld [pzl_ha], a
            ld [pzl_fl], a
            ld [pzl_sx], a
            ld hl, pzl_pool
            ld b, 24
            ld a, $FF
.p:         ld [hl+], a
            dec b
            jr nz, .p
            ld b, 24
            xor a
.u:         ld [hl+], a
            dec b
            jr nz, .u
            ld a, HC_WB                     ; the hues
            ldh [rSVBK], a
            ld hl, pzl_hues
            ld de, pzl_hue
            ld bc, 48
            call memcpy
            ld a, 1
            ldh [rSVBK], a
            ld hl, pzl_objt                  ; the hand's tiles, the view's
            ld de, $8000
            call .set
            ld a, [pzl_v]
            and a
            ld hl, pzl_set0
            jr z, .s0
            call pzl_bcur                    ; (a finished board: its tab)
            ld hl, pzl_set1
.s0:        ld de, $8800
            call .set
            ld hl, pzl_cpal                  ; the hand's palette, the held part's
            ld de, pal_tgt + 64
            ld bc, 8
            call memcpy
            call pzl_hset
            call pzl_hpal
            call pzl_pos
            call pzl_show
            ld b, 4
            call pzl_wait
            ld a, 1
            ld [pzl_vis], a
            jr pzl_main
.set:       ld a, [hl+]                     ; tiles: bank, address, blocks
            ld [sv_bk], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl]
            ld h, b
            ld l, c
            ld c, a
            xor a
            jp pzl_up
; the boards entered: the hand on a finished one's tab; the camera on the board or the tabs
pzl_bcur:    ld a, [pzl_c + 1]
            cp $11
            jr nc, .c
            call pzl_bdone
            jr z, .c
            ld a, [pzl_p + 1]
            add a, $11
            ld [pzl_c + 1], a
.c:         ld a, [pzl_c + 1]
            cp $11
            ld a, 0
            jr nc, .s
            ld a, 1
            ld [pzl_fl], a
            ld a, 80
.s:         ld [pzl_sx], a
            ret

; ---- the main state (Puzzle_Main), a pass a step
pzl_main:    call pzl_cur
            ld [pzl_c0], a
            ld hl, pzl_dl
            ld a, [hl]
            and a
            jr z, .mv
            dec [hl]
            jp .btn
.mv:        ldh a, [pad]                    ; (KeyMask2Dir: up, right, down, left)
            ld b, 1
            bit 2, a
            jr nz, .d
            inc b
            bit 0, a
            jr nz, .d
            inc b
            bit 3, a
            jr nz, .d
            inc b
            bit 1, a
            jp z, .btn
.d:         inc b
            call pzl_ent
            ld c, b
            ld b, 0
            add hl, bc
            ld a, [pzl_c0]
            ld c, a
            ld a, [hl]
            cp c
            jp z, .btn
            cp $FE
            jr z, .fe
            jr nc, .ff
            and a                           ; (EXIT: not with a part in hand)
            jr nz, .go
            ld a, [pzl_h]
            inc a
            ld a, 0
            jr nz, .btn
.go:        call pzl_scur
            cp $11
            jr nc, .tab
            ld hl, $CA
            call snd_play
            call pzl_dly
            jr .btn
.tab:       sub $11                         ; a tab: its page
            call pzl_spg
            ld hl, $82
            call snd_play
            call pzl_pos
            call pzl_show
            call pzl_dly
            jr .btn
.fe:        ld a, 1                         ; from the tabs in
            call pzl_scur
            call pzl_dly
            ld a, [pzl_v]
            and a
            jr z, .btn
            call pzl_bdone
            ld b, -1
            jp z, pzl_slide
            ld a, [pzl_p + 1]                ; (finished: its picture)
            call pzl_bpic
            call pzl_keep
            call sav_cfg
            ld b, 2
            jp pzv_one
.ff:        call pzl_pg                      ; to the tabs
            add a, $11
            call pzl_scur
            ld a, [pzl_v]
            and a
            jr z, .nx
            ld b, 1
            jp pzl_slide
.nx:        call pzl_step
            jp pzl_main

.btn:       call pzl_pos                     ; (Puzzle_Buttons)
            ld a, [sv_sp]
            bit 4, a
            jr z, .na
            call pzl_cur
            and a
            jp z, pzl_exb
            cp $11
            jr nc, .na
            call pzl_a
.na:        ld a, [sv_sp]
            bit 7, a                        ; Option (Start): out, the part in hand to the stock
            jr z, .nb
            ld a, [pzl_h]
            inc a
            call nz, pzl_stock
            jp pzl_exit
.nb:        bit 5, a
            jr z, .nx
            ld hl, $82                      ; B: the other view
            call snd_play
            call pzl_black
            ld b, 4
            call pzl_wait
            ld a, [pzl_v]
            xor 1
            ld [pzl_v], a
            jp pzl_load
pzl_dly:     ld a, 5
            ld [pzl_dl], a
            ret
; the camera slides between a board and its tabs, 9 steps (B: 1 to the tabs, -1 to the board; the hand with it): a
; picture every frame
pzl_slide:   ld a, [pzl_sx]
            ld h, a
            ld l, 0
            ld a, [pzl_x]
            ld d, a
            ld e, l
            ld c, 18
.l:         push bc
            ld a, b
            ld bc, $8E3 / 2                 ; (the camera - or +, the hand + or -)
            rla
            jr nc, .t
            add hl, bc
            ld a, e
            sub c
            ld e, a
            ld a, d
            sbc a, b
            ld d, a
            jr .p
.t:         ld a, l
            sub c
            ld l, a
            ld a, h
            sbc a, b
            ld h, a
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
.p:         ld a, h
            ld [pzl_sx], a
            ld a, d
            ld [pzl_x], a
            push hl
            push de
            call pzl_oam
            call pzl_fr
            pop de
            pop hl
            pop bc
            dec c
            jr nz, .l
            ld hl, scr_tick
            call scrc
            ld a, [pzl_c + 1]                ; the end: the places' own, the arrow the other way
            cp $11
            ld bc, 0
            jr nc, .e
            ld bc, $5001
.e:         ld a, b
            ld [pzl_sx], a
            ld a, c
            ld [pzl_fl], a
            call pzl_pos
            call pzl_show
            ld a, [vbl_cnt]
            ld [pzl_t0], a
            ld hl, scr_key1
            call scrc
            jp pzl_main.btn

; A on a place: the part there and the one in hand change places; a board's last part: finished
pzl_a:       call pzl_place
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld hl, PUZMEM                   ; C: the part there (GetPuzSlotPart)
            ld c, 96
.f:         ld a, [hl+]
            cp b
            jr z, .g
            dec c
            jr nz, .f
            ld c, $FF
            jr .h
.g:         dec l
            ld c, l
            ld [hl], $FF
.h:         ld a, [pzl_h]
            ld l, a
            ld a, c
            ld [pzl_h], a
            ld a, l
            inc a
            jr z, .n
            ld h, high(PUZMEM)
            ld [hl], b
.n:         ld a, 1
            ldh [rSVBK], a
            ld a, l                         ; (put: $C7; taken: $C8; neither: none)
            inc a
            jr z, .t
            push bc
            ld a, c
            inc a
            ld hl, $C7
            jr z, .s
            ld hl, $C8
.s:         call snd_play
            pop bc
            jr .c
.t:         ld a, c
            inc a
            ret z
            push bc
            ld hl, $C8
            call snd_play
            pop bc
.c:         ld a, c
            inc a
            call nz, pzl_hset
            call pzl_show
            ld a, [pzl_v]
            and a
            ret z
            ld hl, pzl_sl                    ; the board: 16 parts of a picture in order
            ld a, [hl]
            and 15
            ret nz
            ld a, [hl+]
            ld b, 15
.k:         inc a
            cp [hl]
            ret nz
            inc hl
            dec b
            jr nz, .k
            pop hl
            ld a, 7                         ; finished: the board's mark, the picture's (in the parts' page: a bit
            ldh [rSVBK], a                  ;   clear, byte_6B4B and DonePuzzleMask's set)
            ld a, [pzl_p + 1]
            ld l, 96
            call pzl_mark
            ld a, [pzl_sl]
            swap a
            and 15
            ld l, 97
            call pzl_mark
            ld a, 1
            ldh [rSVBK], a
            ld a, [pzl_sl]
            swap a
            and 15
            call pzl_keep
            ld a, 2
            ld [pzl_v], a
            ld hl, $C9
            call snd_play
            xor a
            ld [pzl_vis], a
            ld a, 1                         ; the parts to white (Puzzle_FadePals): 20 steps, on through the fade
.b:         ld [sv_ct], a
            call pzl_bstep
            call pzl_step
            ld a, [sv_ct]
            inc a
            cp 21
            jr nz, .b
            call pzl_fprep
            ld a, 16
.w:         ld [pzl_lv], a                  ; (FadeOutToWhite: 15 steps)
            call pzl_fset
            ld a, [sv_ct]
            cp 25
            jr nc, .w1
            call pzl_bmap
            ld hl, sv_ct
            inc [hl]
.w1:        call pzl_step
            ld a, [pzl_lv]
            inc a
            cp 31
            jr nz, .w
            ld b, 6
            call pzl_wait
            call sav_cfg
            ld b, 1
            jp pzv_one
; a mark at PUZMEM + L: bit A clear
pzl_mark:    ld h, high(PUZMEM)
            ld b, $FE
            and a
            jr z, .s
.l:         rlc b
            dec a
            jr nz, .l
.s:         ld a, [hl]
            and b
            ld [hl], a
            ret
; the marks at PUZMEM + E: bit A -> Z not finished
pzl_done:    ld d, high(PUZMEM)
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld a, [de]
            cpl
            ld c, a
            ld a, 1
            ldh [rSVBK], a
            inc b
.l:         dec b
            jr z, .t
            srl c
            jr .l
.t:         bit 0, c
            ret
pzl_bdone:   ld a, [pzl_p + 1]                ; the board: Z not finished (ChkPuzBoardDone)
            ld e, 96
            jr pzl_done
; board A's picture, from the part in its first place (GetBoardPic) -> A
pzl_bpic:    swap a
            add a, 99
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld hl, PUZMEM
            ld c, 96
.f:         ld a, [hl+]
            cp b
            jr z, .g
            dec c
            jr nz, .f
            ld l, 1
.g:         dec l
            ld a, 1
            ldh [rSVBK], a
            ld a, l
            swap a
            and 15
            ret
pzl_keep:    ld [pzl_kb], a                   ; (Puzzle_KeepCur)
            ld a, [pzl_h]
            ld [pzl_kh], a
            ret
; the part in hand into the stock's first free place (StockPuzPart)
pzl_stock:   ld a, 7
            ldh [rSVBK], a
            ld b, 0
.f:         ld hl, PUZMEM
.g:         ld a, [hl+]
            cp b
            jr z, .t
            ld a, l
            cp 96
            jr c, .g
            jr .h
.t:         inc b
            ld a, b
            cp 96
            jr c, .f
            ld b, $FF
.h:         ld a, [pzl_h]
            ld l, a
            ld h, high(PUZMEM)
            ld [hl], b
            ld a, 1
            ldh [rSVBK], a
            ret
; EXIT: the hand down a pixel, the button pressed the step after
pzl_exb:     ld hl, pzl_y
            inc [hl]
            call pzl_step
            ld hl, pzl_fl
            set 1, [hl]
            call pzl_show
; out: 10 steps, the fade to black, the menu with BUILD (Puzzle_Exit)
pzl_exit:    ld hl, $81
            call snd_play
            ld b, 10
            call pzl_wait
            call pzl_fprep
            ld a, 14
.l:         ld [pzl_lv], a
            call pzl_fset
            call pzl_step
            ld a, [pzl_lv]
            dec a
            cp $FF
            jr nz, .l
            call pzl_black
            call sav_cfg
            xor a
            ret

; ---- the places (Puzzle_GetCur ..)
pzl_vi:      ld a, [pzl_v]                    ; (the view's: HL + 0 / 1)
            and a
            ret z
            inc hl
            ret
pzl_cur:     ld hl, pzl_c
            call pzl_vi
            ld a, [hl]
            ret
pzl_scur:    push af
            ld hl, pzl_c
            call pzl_vi
            pop af
            ld [hl], a
            ret
pzl_pg:      ld hl, pzl_p
            call pzl_vi
            ld a, [hl]
            ret
pzl_spg:     push af
            ld hl, pzl_p
            call pzl_vi
            pop af
            ld [hl], a
            ret
pzl_ent:     call pzl_cur                     ; HL = the place's entry (6 bytes: x, y, up, right, down, left); BC kept
            ld l, a
            ld h, 0
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, pzl_cur0
            ld a, [pzl_v]
            and a
            jr z, .s
            ld de, pzl_cur1
.s:         add hl, de
            ret
pzl_pos:     call pzl_ent                     ; the hand at its place; 2 further in over a place with nothing held
            ld a, [hl+]
            ld b, a
            ld c, [hl]
            ld a, [pzl_h]
            inc a
            jr nz, .n
            call pzl_cur
            cp $11
            jr nc, .n
            inc b
            inc b
            inc c
            inc c
.n:         ld a, b
            ld [pzl_x], a
            ld a, c
            ld [pzl_y], a
            ret
pzl_first:   ld a, [pzl_v]                    ; the page's first place -> A, its places -> C
            and a
            jr nz, .b
            ld a, [pzl_p]
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, c
            ld c, 9
            ret
.b:         ld a, [pzl_p + 1]
            swap a
            add a, 99
            ld c, 16
            ret
pzl_place:   call pzl_first
            ld c, a
            call pzl_cur
            dec a
            add a, c
            ret

; ---- frames
scrc:       ld a, SCR_BANK
            jp far_call
; a frame: the V-Blank's work, the map shown and the camera, the pad
pzl_fr:      ldh a, [vbl_cnt]
            ld b, a
.w:         halt
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
            ld a, [pzl_sx]
            ldh [rSCX], a
            ld hl, scr_vbl
            call scrc
            jp read_pad
; a step: two frames from the last one's end, then the keys pressed; the music's delay
pzl_step:    call pzl_oam
            call pzl_fr
            ld a, [pzl_t0]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            cp 2
            jr c, pzl_step
            ldh a, [vbl_cnt]
            ld [pzl_t0], a
            ld hl, scr_key1
            call scrc
            ld hl, scr_tick
            jr scrc
pzl_wait:    push bc
            call pzl_step
            pop bc
            dec b
            jr nz, pzl_wait
            ret
; the screen black at once (SetEmptyWindow)
pzl_black:   xor a
            ld [sv_lvl], a
            ld [sv_hc], a
            ld [sv_hc + 1], a
            ld [sv_nq], a
            ld [pzl_vis], a
            ld hl, fade_set
            call scrc
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            call pzl_fr
            ldh a, [vbl_cnt]
            ld [pzl_t0], a
            ret
; C blocks of 16 bytes at HL (bank 256 + sv_bk, or fixed RAM) -> DE, VRAM bank A: in the V-Blank (16 at a time) and,
; with the per-line program on, in the H-Blanks once the frame's sound is done (it maps banks of its own)
pzl_up:     ldh [rVBK], a
.l:         ld a, c
            and a
            jr z, .x
            ldh a, [rLY]
            cp 152
            jr nc, .l
            cp 144
            jr nc, .v
            ld b, a
            cp 40
            jr c, .l
            ld a, [sv_hcon]
            and a
            jr z, .l
            ldh a, [hc_sf]
            and a
            jr nz, .l
            ld a, 141                       ; (the lines left)
            sub b
            jr c, .l
            jr z, .l
            cp c
            jr c, .h
            ld a, c
.h:         ld b, a
            call .set
            ld a, b
            dec a
            or $80
            jr .dm
.v:         ld b, 16
            ld a, c
            cp b
            jr nc, .g
            ld b, c
.g:         call .set
            ld a, b
            dec a
.dm:        push bc
            push de
            ld e, a
            ld bc, 0
            call dcopy
            pop de
            pop bc
.n:         ld a, c
            sub b
            push af
            ld a, b                         ; HL, DE += 16 B
            swap a
            ld c, a
            and $0F
            ld b, a
            ld a, c
            and $F0
            ld c, a
            add hl, bc
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            pop af
            ld c, a
            jr .l
.x:         xor a
            ldh [rVBK], a
            ret
.set:       ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ret

; ---- a page composed behind the picture and shown; again while parts had no free tiles (the old picture's)
pzl_show:    call pzl_comp
            call pzl_flip
            ld a, [pzl_fl]
            bit 2, a
            jr nz, pzl_show
            ret
; the next picture shown: its start, its map, the sprites with it
pzl_flip:    ldh a, [rLY]                    ; (not into the V-Blank)
            cp 125
            jr nc, pzl_flip
            ld hl, pzl_st
            ld de, HC_ST
            ld b, 67
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            call pzl_oam
            call pzl_hpal
            ld a, 15
            ld [sv_lvl], a
            ld a, 1
            ld [sv_hcw], a
            ld a, [pzl_bk]
            ld b, a
            xor 1
            ld [pzl_bk], a
            ld a, b
            and a
            ld a, %10000111
            jr z, .m
            ld a, %10001111
.m:         ld [pzl_vb], a
            call pzl_fr
            ld a, [pzl_vb]
            ldh [rLCDC], a
            ld hl, pzl_use                   ; (the parts it shows)
            ld b, 24
.u:         srl [hl]
            inc hl
            dec b
            jr nz, .u
            ret
; the page into the copy pzl_bk
pzl_comp:    call pzl_pg
            ld b, a
            ld a, [pzl_v]
            and a
            ld a, b
            jr z, .p0
            add a, PZB_PG
.p0:        ld c, a                         ; its data: bank, address
            add a, a
            add a, c
            ld hl, pzl_pgt
            add a, l
            ld l, a
            jr nc, .p1
            inc h
.p1:        ld a, [hl+]
            ld [sv_bk], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, l
            ld [pzl_src], a
            ld a, h
            ld [pzl_src + 1], a
            ld de, PZMAP                    ; the map, the start, the page's numbers
            ld bc, 2 * PZ_NC
            call dcopy
            ld a, [pzl_bk]
            and a
            ld bc, 67
            jr z, .a
            add hl, bc
.a:         ld de, pzl_st
            call dcopy
            ld a, [pzl_bk]
            and a
            jr nz, .a1
            ld bc, 67
            add hl, bc
.a1:        ld de, PZV
            ld bc, 82
            call dcopy
            ld bc, PZD_SITES - PZD_INFO - 82
            add hl, bc
            ld a, HC_WB                     ; its colours' addresses, the program
            ldh [rSVBK], a
            ld de, pzl_sit
            ld bc, 112
            call dcopy
            ld hl, pzl_len
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld hl, pzl_src
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, PZD_PROG
            add hl, de
            ld de, HC_ORG
            ld a, [pzl_bk]
            and a
            jr z, .b0
            add hl, bc
            ld d, high(HC_ORG) + 8
.b0:        call dcopy
            ld hl, pzl_sl                    ; the parts on it
            ld b, 16
            ld a, $FF
.f:         ld [hl+], a
            dec b
            jr nz, .f
            ld a, 7
            ldh [rSVBK], a
            call pzl_first
            ld [pzl_f0], a
            ld b, a
            ld a, c
            ld [pzl_fn], a
            ld hl, PUZMEM
.s:         ld a, [hl]
            sub b
            cp c
            jr nc, .sn
            add a, low(pzl_sl)
            ld e, a
            ld d, high(pzl_sl)
            ld a, l
            ld [de], a
.sn:        inc l
            ld a, l
            cp 96
            jr c, .s
            ld a, HC_WB
            ldh [rSVBK], a
            call pzl_hues_a
            ld de, pzl_st
            ld a, [pzl_bk]
            call pzl_hpat
            ld a, 1
            ldh [rSVBK], a
            call pzl_tiles
            ld a, [pzl_fl]                   ; the arrow on the board, EXIT pressed
            ld hl, pzl_ac
            ld b, 6
            bit 0, a
            call nz, .cl
            ld a, [pzl_fl]
            ld hl, pzl_xc
            ld b, 12
            bit 1, a
            call nz, .cl
            ld a, [pzl_bk]                   ; the map up
            and a
            ld de, $9800
            jr z, .u
            ld de, $9C00
.u:         push de
            ld hl, PZMAP
            ld c, PZ_NC / 16
            xor a
            call pzl_up
            pop de
            ld hl, PZATT
            ld c, PZ_NC / 16
            ld a, 1
            jp pzl_up
.cl:        push bc                         ; B cells (place, tile, attribute)
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            push hl
            ld hl, PZMAP
            add hl, de
            ld [hl], c
            ld de, PZ_NC
            add hl, de
            ld [hl], a
            pop hl
            pop bc
            dec b
            jr nz, .cl
            ret
; the hues: palettes 3-7 hold five, the sixth comes in before the first row that shows it, over one that row does not.
; Each part's palette for now in pzl_sl's cells' attributes (pzl_pal)
pzl_hues_a:  ld hl, pzl_ph                    ; first the missing one: the hue the rows show last (never: the last such)
            ld d, 0                         ; (the best so far: its row, the hue in E)
            ld e, 5
            ld c, 0
.h:         push hl
            push de
            call .fu                        ; A = hue C's first row (15: none)
            pop de
            pop hl
            cp d
            jr c, .h1
            ld d, a
            ld e, c
.h1:        inc c
            ld a, c
            cp 6
            jr nz, .h
            ld b, 5
            ld a, -1
.o:         inc a
            cp e
            jr nz, .o1
            inc a
.o1:        ld [hl+], a
            dec b
            jr nz, .o
            ld a, e
            ld [sv_t], a                    ; (missing)
            ld hl, pzl_ph                    ; (the hues as the rows go: PZ5 + $98)
            ld de, pzl_now
            ld b, 5
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            ld c, 0                         ; C: the row
.r:         ld a, c
            and a
            jr z, .set
            ld a, [sv_t]                    ; shown in this row?
            call .in
            jr nz, .no
            ld hl, pzl_now                   ; a palette whose hue is not
            ld b, 3
.v:         ld a, [hl+]
            push hl
            push bc
            call .in
            pop bc
            pop hl
            jr nz, .rep
            inc b
            jr .v
.rep:       dec hl
            ld e, [hl]
            ld a, [sv_t]
            ld [hl], a
            ld d, a
            ld a, e
            ld [sv_t], a
            jr .w
.no:        ld b, 3                         ; none: palette 3 as it is
            ld a, [pzl_now]
            ld d, a
.w:         ld hl, pzl_rp - 1
            ld a, l
            add a, c
            ld l, a
            ld [hl], b
            inc l
            inc l
            inc l
            ld [hl], d
.set:       call .row                       ; the row's parts' palettes
.sp:        ld a, [hl]
            push hl
            push bc
            cp $FF
            jr z, .sn
            swap a
            and 15
            ld d, a
            ld hl, pzl_now
            ld b, 2
.sf:        inc b
            ld a, [hl+]
            cp d
            jr nz, .sf
            pop de
            pop hl
            push hl
            push de
            ld a, l
            sub low(pzl_sl)
            add a, low(pzl_pal)
            ld l, a
            ld h, high(pzl_pal)
            ld [hl], b
.sn:        pop bc
            pop hl
            inc hl
            dec b
            jr nz, .sp
            inc c
            ld a, [pzl_nr]
            cp c
            jr nc, .r
            ret
.row:       ld a, [pzl_v]                    ; HL = row C's parts, B of them
            and a
            ld a, c
            jr nz, .r4
            add a, c
            add a, c
            ld b, 3
            jr .rl
.r4:        add a, a
            add a, a
            ld b, 4
.rl:        add a, low(pzl_sl)
            ld l, a
            ld h, high(pzl_sl)
            ret
.in:        ld d, a                         ; hue A in row C -> Z yes (HL, B, D used)
            call .row
.i:         ld a, [hl+]
            swap a
            and 15
            cp d
            ret z
            dec b
            jr nz, .i
            inc b                           ; (NZ)
            ret
.fu:        ld e, c                         ; hue C's first row -> A (C kept)
            ld c, 0
.fl:        ld a, e
            call .in
            jr z, .fx
            inc c
            ld a, [pzl_nr]
            cp c
            jr nc, .fl
            ld c, 15
.fx:        ld a, c
            ld c, e
            ret
; the hues' colours (pzl_hue) into the start at DE and program copy A (WRAM HC_WB mapped)
pzl_hpat:    push af
            ld a, e
            add a, 24
            ld e, a
            jr nc, .a
            inc d
.a:         ld hl, pzl_ph
            ld b, 5
.p:         ld a, [hl+]
            push hl
            call .hu
            ld c, 8
.q:         ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .q
            pop hl
            dec b
            jr nz, .p
            pop af
            ld c, high(HC_ORG)              ; the rows' loads
            and a
            jr z, .b
            ld c, high(HC_ORG) + 8
.b:         ld a, [pzl_nr]
            ld b, a
            ld hl, pzl_ix
.r:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            add a, c
            ld d, a
            push hl
            push bc
            ld a, l                         ; (the row: pzl_ix + 2, 4, 6 -> 0-2)
            sub low(pzl_ix) + 2
            srl a
            add a, low(pzl_rp)
            ld l, a
            ld h, high(pzl_rp)
            ld a, [hl]
            add a, a                        ; its palette's index
            add a, a
            add a, a
            or $80
            ld [de], a
            inc l
            inc l
            inc l
            ld a, [hl]
            call .hu
            ld a, e
            add a, 4
            ld e, a
            jr nc, .c
            inc d
.c:         ld b, 8
.d:         ld a, [hl+]
            ld [de], a
            inc de
            inc de
            dec b
            jr nz, .d
            pop bc
            pop hl
            dec b
            jr nz, .r
            ret
.hu:        add a, a                        ; HL = hue A's colours
            add a, a
            add a, a
            ld l, a
            ld h, high(pzl_hue)
            ret
; the parts' tiles (up when not in VRAM; no free place: bit 2 of pzl_fl, the place empty for now) and cells
pzl_tiles:   ld hl, pzl_fl
            res 2, [hl]
            ld hl, pzl_use                   ; (the places the next picture has: none yet)
            ld b, 24
.z:         res 1, [hl]
            inc hl
            dec b
            jr nz, .z
            ld c, 0                         ; the ones there stay
.k:         call .find
            jr nz, .k1
            ld a, l
            add a, 24
            ld l, a
            set 1, [hl]
.k1:        inc c
            ld a, [pzl_fn]
            cp c
            jr nz, .k
            ld c, 0
.s:         call .find
            jr z, .have
            ld a, d
            inc a
            jp z, .nx                       ; (no part)
            ld a, [pzl_v]                    ; a free place: 18 for the stock's, 24 the boards'
            and a
            ld b, 18
            jr z, .n
            ld b, 24
.n:         ld hl, pzl_use
.fr:        ld a, [hl+]
            and a
            jr z, .got
            dec b
            jr nz, .fr
            ld hl, pzl_fl
            set 2, [hl]
            jp .nx
.got:       dec hl
            set 1, [hl]
            ld a, l
            sub 24
            ld l, a
            ld [hl], d
            push hl
            push bc
            call .vad                       ; DE = its tiles in VRAM, A the bank
            push af
            ld a, [pzl_tp]                   ; (its own: a bank of 64)
            ld h, a
            ld l, 0
            ld a, PZ_PB
            bit 6, h
            jr z, .pb
            inc a
.pb:        ld [sv_bk], a
            ld a, h
            and $3F
            or $40
            ld h, a
            pop af
            ld c, 16
            call pzl_up
            pop bc
            pop hl
.have:      push bc                         ; the cells: 4 x 4 from the place's
            call .vad
            ld b, a
            ld a, e
            swap a
            ld e, a
            ld a, d
            swap a
            and $F0
            or e
            ld e, a                         ; (tile bytes: VRAM address / 16)
            ld a, c
            add a, low(pzl_pal)
            ld l, a
            ld h, high(pzl_pal)
            ld a, HC_WB
            ldh [rSVBK], a
            ld d, [hl]
            ld a, 1
            ldh [rSVBK], a
            ld a, b
            add a, a
            add a, a
            add a, a
            or d
            ld d, a
            ld a, [pzl_v]
            and a
            ld a, c
            jr z, .o
            add a, 9
.o:         add a, a
            ld hl, pzl_slt
            add a, l
            ld l, a
            jr nc, .o1
            inc h
.o1:        ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld bc, PZMAP
            add hl, bc
            ld c, 4
.y:         ld b, 4
.x:         ld [hl], e
            inc e
            push hl
            push bc
            ld bc, PZ_NC
            add hl, bc
            ld [hl], d
            pop bc
            pop hl
            inc hl
            dec b
            jr nz, .x
            ld a, l
            add a, 28
            ld l, a
            jr nc, .y1
            inc h
.y1:        dec c
            jr nz, .y
            pop bc
.nx:        inc c
            ld a, [pzl_fn]
            cp c
            jp nz, .s
            ret
; place C's part in D; its place in the pool: Z, HL
.find:      ld a, c
            add a, low(pzl_sl)
            ld l, a
            ld h, high(pzl_sl)
            ld d, [hl]
            ld a, d
            ld [pzl_tp], a
            inc a
            jr z, .f0
            ld hl, pzl_pool
            ld b, 24
.fl:        ld a, [hl+]
            cp d
            jr z, .f1
            dec b
            jr nz, .fl
.f0:        or 1
            ret
.f1:        dec hl
            xor a
            ret
; the pool's place at HL: its tiles' address DE, the VRAM bank A: tile 224 / 128 + 16 a place, from $8800
.vad:       ld a, l
            sub low(pzl_pool)
            ld d, a
            ld a, [pzl_v]
            and a
            ld a, 8
            jr nz, .v1
            ld a, 14
.v1:        add a, d
            cp 16
            jr c, .v0
            sub 16
            add a, $88
            ld d, a
            ld e, 0
            ld a, 1
            ret
.v0:        add a, $88
            ld d, a
            ld e, 0
            xor a
            ret

; ---- the part in hand
; its cells, its tiles (the place the shown one's are not in)
pzl_hset:    ld a, [pzl_h]
            cp $FF
            ret z
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, pzl_hlt
            add hl, de
            ld a, [hl+]
            ld [sv_bk], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, HC_WB
            ldh [rSVBK], a
            ld de, pzl_hc
            ld bc, PZD_HELDT
            call dcopy
            ld a, [pzl_hc + 1]
            ld c, a
            ld a, 1
            ldh [rSVBK], a
            ld a, [pzl_ha]
            xor 32
            ld [pzl_ha], a
            add a, 64
            swap a
            ld b, a
            and $0F
            or $80
            ld d, a
            ld a, b
            and $F0
            ld e, a
            xor a
            jp pzl_up
; its four palettes: the wanted ones and the ones shown
pzl_hpal:    ld a, [pzl_h]
            cp $FF
            jr z, .h
            swap a
            and 15
            swap a
            add a, a
            ld c, a
            ld b, 0
            jr nc, .c
            inc b
.c:         ld hl, pzl_hpl
            add hl, bc
            ld de, pal_tgt + 72
            ld bc, 32
            call memcpy
.h:         ld hl, pal_tgt + 64
            ld de, pal_cur + 64
            ld bc, 40
            call memcpy
            ld a, 1
            ld [sv_dirty], a
            ret
; the sprites: the hand, the held part, its frame (a line has room for 10: the two change places every frame, so what is
; over flickers)
pzl_oam:     ld de, OAMBUF
            ld a, [pzl_vis]
            and a
            jr z, .e
            ld a, [pzl_x]
            ld b, a
            ld a, [pzl_y]
            ld c, a
            ld hl, pzl_hand
            xor a
            call .put
            ld a, [pzl_h]
            inc a
            jr z, .e
            ld a, [pzl_v]                    ; on the boards' tabs: in the corner
            and a
            jr z, .at
            ld a, [pzl_c + 1]
            cp $11
            jr c, .at
            ld bc, $1820
.at:        ldh a, [vbl_cnt]
            rrca
            jr c, .fr
            call .held
            call .frm
            jr .e
.fr:        call .frm
            call .held
.e:         ld a, e
            cp 160
            ret nc
            xor a
            ld [de], a
            inc e
            inc e
            inc e
            inc e
            jr .e
.frm:       ld hl, pzl_frame
            xor a
            jr .put
.held:      ld a, HC_WB
            ldh [rSVBK], a
            ld hl, pzl_hc
            ld a, [hl+]
            inc hl
            ld [pzl_vb], a
            ld a, [pzl_ha]
            call .p1
            ld a, 1
            ldh [rSVBK], a
            ret
.put:       ld [sv_tr], a
            ld a, [hl+]
            ld [pzl_vb], a
            jr .pl
.p1:        ld [sv_tr], a
.pl:        ld a, [hl+]
            add a, c
            ld [de], a
            inc e
            ld a, [hl+]
            add a, b
            ld [de], a
            inc e
            ld a, [sv_tr]
            add a, [hl]
            inc hl
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [pzl_vb]
            dec a
            ld [pzl_vb], a
            jr nz, .pl
            ret

; ---- fades of a picture with its program, in place
; the shown page's own colours kept, and where they are (pzl_ssit)
pzl_fprep:   ld a, HC_WB
            ldh [rSVBK], a
            ld a, [pzl_ns]
            ld b, a
            ld hl, pzl_sit
            ld de, pzl_ssit
            ld a, [pzl_bk]                   ; (the copy shown: the other one)
            xor 1
            add a, a
            add a, a
            add a, a
            ld c, a
.s:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            add a, c
            ld [de], a
            inc de
            dec b
            jr nz, .s
pzl_fpr1:    ld hl, HC_ST                    ; (the viewer's: pzl_ns, pzl_ssit set)
            ld de, pzl_p0
            ld b, 64
.a:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .a
            ld a, [pzl_ns]
            and a
            jr z, .x
            ld b, a
            ld hl, pzl_ssit
            ld de, pzl_p1
.l:         push hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]
            ld [de], a
            inc de
            inc hl
            ld a, [hl]
            ld [de], a
            inc de
            pop hl
            inc hl
            inc hl
            dec b
            jr nz, .l
.x:         ld a, 1
            ldh [rSVBK], a
            ret
; the colours at level A: 0 black .. 15 their own, 16 .. 30 whiter by 1 .. 15
pzl_fset:    ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, pzl_ft
            add hl, de
            ld a, HC_WB
            ldh [rSVBK], a
            ld de, pzl_map
            ld b, 32
.m:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .m
            ld hl, pzl_p0                    ; line 0's, the sprites'
            ld de, HC_ST
            ld b, 32
            call pzl_ftr
            ld hl, pal_tgt + 64
            ld de, pal_cur + 64
            ld b, 32
            call pzl_ftr
            ld a, 1
            ld [sv_dirty], a
            ld a, [pzl_ns]
            and a
            jr z, .x
            ld b, a
            ld hl, pzl_p1
            ld de, pzl_ssit
.l:         push bc
            push de
            call pzl_f1
            pop de
            ld a, [de]
            inc de
            push hl
            ld l, a
            ld a, [de]
            inc de
            ld h, a
            di
            ld [hl], c
            inc hl
            inc hl
            ld [hl], b
            ei
            pop hl
            pop bc
            dec b
            jr nz, .l
.x:         ld a, 1
            ldh [rSVBK], a
            ret
pzl_ftr:     push bc                         ; B colours at HL -> DE
            push de
            call pzl_f1
            pop de
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            pop bc
            dec b
            jr nz, pzl_ftr
            ret
pzl_f1:      ld a, [hl+]                     ; the colour at HL through pzl_map -> BC
            ld c, a
            ld a, [hl+]
            ld b, a
            push hl
            ld h, high(pzl_map)
            ld a, c
            and $1F
            or low(pzl_map)
            ld l, a
            ld e, [hl]                      ; red
            ld a, c                         ; green
            rlca
            rlca
            rlca
            and 7
            ld l, a
            ld a, b
            and 3
            add a, a
            add a, a
            add a, a
            or l
            or low(pzl_map)
            ld l, a
            ld d, [hl]
            ld a, b                         ; blue
            rrca
            rrca
            and $1F
            or low(pzl_map)
            ld l, a
            ld b, [hl]
            sla b
            sla b
            ld a, d
            rrca
            rrca
            rrca
            ld d, a
            and 3
            or b
            ld b, a
            ld a, d
            and $E0
            or e
            ld c, a
            pop hl
            ret
; the finished board's parts at blend step sv_ct (1-24), in place
pzl_bstep:   ld a, HC_WB
            ldh [rSVBK], a
            call pzl_bsrc
            ld de, pzl_hue
            ld bc, 48
            call memcpy
pzl_bst1:    ld de, HC_ST
            ld a, [pzl_bk]
            xor 1
            call pzl_hpat
            ld a, 1
            ldh [rSVBK], a
            ret
pzl_bsrc:   ld a, [sv_ct]                   ; HL = the step's colours (48 a step)
            dec a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, pzl_bld
            add hl, de
            ret
; (the same through the fade's levels)
pzl_bmap:    ld a, HC_WB
            ldh [rSVBK], a
            call pzl_bsrc
            ld de, pzl_hue
            ld b, 24
            call pzl_ftr
            jr pzl_bst1

; ---- the viewer (PuzzView_*). VIEW: the six pictures from the first, up / down (finished ones; the others' frames)
pzv_gal:    ld a, 0
            ld [pzl_pic], a
            call pzv_load
            call pzv_on
.l:         call pzv_step
            ld a, [sv_sp]
            ld b, -1
            bit 2, a
            jr nz, .m
            ld b, 1
            and 9                           ; (KeyMask2Dir: up, then right, then down)
            cp 8
            jr z, .m
            ld a, [sv_sp]
            and $A0
            jr z, .l
            call pzv_out
            ld a, 1
            ret
.m:         ld a, [pzl_pic]
            add a, b
            cp 6
            jr c, .s
            ld a, 0
            jr z, .s
            ld a, 5
.s:         ld [pzl_pic], a
            ld hl, $82
            call snd_play
            call pzv_load
            call pzv_on
            ld b, 4
.w:         push bc
            call pzv_step
            pop bc
            dec b
            jr nz, .w
            jr .l
; the finished board's picture (pzl_kb): B = 1 out of white, 2 at once; B or left: the boards again
pzv_one:    ld a, b
            ld [sv_ct], a
            ld a, [pzl_kb]
            ld [pzl_pic], a
            call pzv_load
            ld a, [sv_ct]
            dec a
            jr z, .f
            call pzv_on
            jr .l
.f:         call pzv_prep                   ; (FadeInFromWhite: 15 steps)
            ld a, 30
.i:         ld [pzl_lv], a
            call pzl_fset
            ld a, [pzl_lv]
            cp 30
            call z, pzv_on
            call pzv_step
            ld a, [pzl_lv]
            dec a
            cp 14
            jr nz, .i
.l:         call pzv_step
            ld a, [sv_sp]
            bit 7, a
            jr nz, .o
            bit 5, a
            jr nz, .b
            and $0F                         ; (left alone)
            cp 2
            jr nz, .l
.b:         ld hl, scr_black
            call scrc
            ld b, 3
.w:         push bc
            call pzv_step
            pop bc
            dec b
            jr nz, .w
            jp pzl_back
.o:         call pzv_out
            ld a, 1
            ret
; out: the fade to black
pzv_out:    ld hl, $81
            call snd_play
            call pzv_prep
            ld a, 14
.l:         ld [pzl_lv], a
            call pzl_fset
            call pzv_step
            ld a, [pzl_lv]
            dec a
            cp $FF
            jr nz, .l
            ld hl, scr_black
            jp scrc
pzv_on:     ld hl, scr_show
            jp scrc
pzv_step:   ld hl, scr_tick
            call scrc
            ld hl, scr_step
            jp scrc
; the picture pzl_pic behind black, or its empty frame
pzv_load:   ld a, [pzl_pic]
            ld e, 97
            call pzl_done
            ld a, [pzl_pic]
            jr nz, .d
            add a, 6
.d:         ld [pzl_vb], a
            add a, a
            ld hl, pzv_tab
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld hl, scr_ldde
            jp scrc
; its colours' addresses, for a fade
pzv_prep:   ld a, [pzl_vb]
            ld c, a
            add a, a
            add a, a
            ld hl, pzv_sit
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         ld a, [hl+]                     ; (bank, count, address)
            ld [sv_bk], a
            ld a, [hl+]
            ld [pzl_ns], a
            ld c, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld b, 0
            sla c
            rl b
            ld a, b
            or c
            ld de, pzl_ssit
            call nz, dcopy
            ld a, HC_WB
            ldh [rSVBK], a
            jp pzl_fpr1

; ---- data (puzzle.py; build.py puzzle_data's tables after it)
pzl_hues:    incbin_bytes PZT_HUES
pzl_slt:     incbin_bytes PZT_SLOTS
pzl_cur0:    incbin_bytes PZT_CUR0
pzl_cur1:    incbin_bytes PZT_CUR1
pzl_hpl:     incbin_bytes PZT_HPAL
pzl_cpal:    incbin_bytes PZT_CPAL
pzl_hand:    incbin_bytes PZT_HAND
pzl_frame:   incbin_bytes PZT_FRAME
pzl_bld:     incbin_bytes PZT_BLEND
pzl_ft:      incbin_bytes PZT_FADE
pzl_end:
