; ---- ui.s (bank CODE11): the menus' UI library (owner, 2026-11-28: one small font in every menu,
; Nintendo-level polish). The window layer covers the screen (menu_on); its canvas is MC_MAP /
; MC_ATTR in WRAM bank 2 (32 x 18), copied by menu_vbl. Text is drawn in FF1's small font
; (ui.py U_GLY: condensed letters, 3-pixel digits) with a black shadow down-right, into a pool of
; VRAM bank 1 tiles rendered in WRAM bank 7 first. FF1's rules: the hand's left = the text - 16,
; its top = the text's top (the finger then lies on the line's middle, the tip just before it);
; fades between screens. VRAM bank 1 while a menu shows: see the constants below.
U_PIC      = $00                ; the members' pictures: 6 tiles each ($00-$17)
U_ICON     = $18                ; FF3's icons ($18-$37)
U_FR       = $38                ; frames: TL T TR L R BL B BR
U_HAND     = $40                ; the hand ($40-$43)
U_FILL     = $44                ; the windows' fill
U_ZERO     = $45                ; black
U_DIV      = $46                ; a divider across a window ($46), its end at the frame ($47; the right
                                ;   end x-flipped): the file screen's files (ui.py, FF3's frame tiles)
U_T0       = $48                ; the text pool ($48-$FF)
U_NPOOL    = 184
U_BUF      = $D000              ; WRAM 7: the pool's tiles
GR_WIN     = $D940              ; (WRAM 2: the windows' top row, height; 8 at most)
GR_NW      = $D950
GR_WR      = $D958              ;   each window's ramp x 16 (u_gramp when drawn: 0 the windows' colour,
                                ;   16 / 32 / 48 the file screen's files' own)
u_gc       = $D960              ;   (u_gbase: the colour r, g, b; flat: the gradient off)
u_gflat    = $D963
u_gramp    = $D964
u_grk      = $D965
u_gnr      = $D96B
U_GLB      = $D971              ;   (u_grbuild .win: the row's window's first line with a level, its
U_GLK      = $D973              ;   ramp; the line's t, level, remainder, divisor before: the level
                                ;   made a line at a time, not by a window search and a division)
U_GLT      = $D974
U_GLE      = $D975
U_GLM      = $D976
U_GLV      = $D977
GR_TOP     = $D978              ; (WRAM 2: a window on top of the others, u_boxtop: its record + 1; 0 none)
u_mjb      = $D96C              ;   (u_mpal: the pictures' tiles gathered in WRAM 7 U_MJS, one copy)
U_MJS      = $DB80              ; (WRAM 7: 4 x 96, free while u_mpal runs: u_cut's and ul.s's later)              ;   (u_grramp: the ramps in use x 16: 16, or 64 on the file screen)
u_fbk      = $D96A              ;   (u_fstrb: the strings' bank)
UL_JOB     = $DEB0              ; (WRAM 7: each picture slot's job, for its outline: ul.s)
GR_BASE    = $D380              ;   the ramps (4 x 16 x RGB555; 0 the windows' colour)
GR_TMP     = $DC00              ;   the records being built (then copied under DI)
U_FBUF     = $D9A0              ; (WRAM 2: u_fstr's string, 96 bytes)
U_LINE     = $DE00              ; WRAM 2: a line's 1-bit rows (8 a tile, 20 tiles)
UT_L       = $DEA0              ; WRAM 2: a line's glyphs waiting for uts.s: glyph (code - $80), pen
UT_LMAX    = 32
u_palt     = $DF00              ; WRAM 2: the fades' target palettes (BG 0-7, OBJ 0-7)
u_nbuf     = $DF80              ; WRAM 2: an item's name (24)
UP_WHITE   = 1
UP_LABEL   = 2
UP_YELLOW  = 3
UP_GREEN   = 4
UP_GREY    = 5
UP_RED     = 6

; ---- open: the field faded out, the UI's tiles and palettes in, the canvas cleared and shown
u_open:     call u_fadeout
            call oam_hide
            ld a, 1
            ld [menu_on], a
            ld a, 2
            ldh [rSVBK], a
            ld a, 7
            ldh [rWX], a
            xor a
            ldh [rWY], a
            call u_tiles
            call u_cls
            ld hl, U_PALS                   ; the target palettes
            ld de, u_palt
            ld bc, 128
            call memcpy
            call u_wcol                     ; (Config's window colour, the gradient)
            call u_gron
            jp u_mpal

; u_openb: as u_open, the field's fade-out in the background (uflush.s fd_prep) while the view is
; drawn; the menus' layer, tiles and gradient switched on once black (u_flush0, u_opend): the field's
; sprites and tiles stay as they are till then
u_openb:    ld a, CODE10
            ld hl, fd_open
            call far_call
            call oam_hide                   ; (the field's sprites held as shown: fd_prep)
            ld a, 2
            ldh [rSVBK], a
            call u_cls
            ld hl, U_PALS                   ; the target palettes
            ld de, u_palt
            ld bc, 128
            call memcpy
            call u_wcol                     ; (Config's window colour, the gradient)
            ld a, 1
            ld [u_opend], a
            jp u_mpal
; (u_flush0, black: the rest of u_openb)
u_opdo:     xor a
            ld [u_opend], a
            ld a, 1
            ld [menu_on], a
            ld a, 2
            ldh [rSVBK], a
            ld a, 7
            ldh [rWX], a
            xor a
            ldh [rWY], a
            ld hl, ut_due                   ; (left to this when no V-Blank took them: main.s ut_vbl)
            ld a, [hl]
            ld [hl], 0
            and a
            call nz, u_tiles
            jp u_gron

; the field back: faded out, its tiles and palettes restored, faded in (u_closeb: left black, for
; a map change that follows: Exit / Warp)
u_close:    call u_closeb
            call u_fadein0                  ; (no V-Blank waited for first: a black frame lost)
            ld a, 1
            ldh [rSVBK], a
            ret
u_closeb:   ld a, CODE10                    ; (the fade-out in the background, the field's pool tiles
            ld hl, fd_close                 ;   copied in meanwhile, when the menu shows from bank 1:
            call far_call                   ;   uflush.s; else here)
            ld a, [uf_dark]
            and a
            call z, u_fadeout
            call u_groff
            ld a, CODE10                    ; (the menu's sprites out, the field's in: uflush.s fld_spr)
            ld hl, fld_spr
            call far_call
            xor a                           ; (black: no V-Blank waited for here - a frame lost)
            ld [menu_on], a
            ld a, 1
            ldh [rSVBK], a
            ld a, [uf_b0]                   ; (VRAM bank 0's pool used: the field's tiles $48-$FF
            and a                           ;   there again, as load_map; the water redrawn whole)
            jr z, .nb
            ld b, a
            xor a
            ld [uf_b0], a
            dec b                           ; (2: copied by fd_close already)
            jr nz, .nf
            ldh [wa_ok], a
            ldh [wa_hi], a
            ld a, [M_ENT + 2]
            ld [vc_src], a
            ld a, [M_ENT + 3]
            add a, high(16 * U_T0)
            ld h, a
            ld l, low(16 * U_T0)
            ld de, $8000 + 16 * U_T0
            ld b, U_NPOOL
            xor a
            call vcopyx
            jr .nf                          ; (font_back's tiles are among them: the same bytes)
.nb:        ld a, [uf_dark]                 ; (black: by H-Blank DMA too - main.s vc_hb; by the
            ld [vc_blk], a                  ;   V-Blanks alone it took three black frames)
            call font_back
            xor a
            ld [vc_blk], a
.nf:        ld a, CODE10                    ; (with a guest the main menu's picture was in VRAM bank 0's
            ld hl, ug_back                  ;   field tiles: uflush.s)
            call far_call
            ld a, CODE10                    ; (the field's sprite tiles: uflush.s fld_gfx)
            ld hl, fld_gfx
            call far_call
            call map_pals                   ; (the field's palettes: the fade's target)
            di                              ; (not shown: menu_pals marks them due, and a V-Blank
            call menu_pals                  ;   before the clear below showed them for a frame - the
            xor a                           ;   party's sprite lit on the black screen)
            ldh [pal_dirty], a
            ei                              ; (BG / OBJ 4-7: the dialogue window's)
            ld a, CODE9                     ; (OBJ 6 / 7 the reflection's again, in the fade's target:
            ld hl, rf_pal                   ;   refl.s)
            call far_call
            call u_sv2
            ld hl, pal_sh
            ld de, u_palt
            ld bc, 128
            call memcpy
            call u_svr
            ld hl, pal_sh
            ld de, 128
            call memclr
            ld a, 1
            ldh [pal_dirty], a
            ld a, 1
            ldh [rSVBK], a
            ld a, CODE13                    ; (a town's moving water at its step: wsel.s wt_now)
            ld hl, wt_now
            call far_call
            ld a, CODE9                     ; (the party's reflection on it: refl.s)
            ld hl, rf_now
            jp far_call

; the UI's tiles -> VRAM bank 1: frames, fill, black, the hand, the icons
u_tiles:    ld a, MENU_BANK                 ; (menu.py: icons, frames, hand, fill, black, dividers,
            ld [vc_src], a                  ;   48 tiles in order at MENU_BANK $7000: one copy)
            ld hl, $7000
            ld de, $8000 + 16 * U_ICON
            ld b, 48
            ld a, 1
            jp vcopyx

; the members' pictures (FF1's method: each one's battle picture, one palette a member): the
; job's standing pose (CHGFX_BANK $4000 + $2A0 job: its first 6 tiles, 2 x 3) -> VRAM bank 1
; U_PIC + 6 m; its battle palette (job 0: 2E/9E4A by member, else 2E/9E4E by job; colours
; 2E/8C00 + 3 ($FC + id)) -> OBJ palette m colours 1-3
u_mpal:     xor a                           ; (each picture's tiles sent with the next canvas:
            ld [u_mjb], a                   ;   u_mjob, uflush.s uf_pics)
            ld [u_k], a
.m:         ld a, [u_k]
            rrca
            rrca
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl]
            and $3F
            ld [u_t], a
            ld a, [u_k]
            ld [u_pm], a
            call u_mjob
            ld hl, u_k
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .m
            ret
; the pictures' outlines (ul.s, bank CODE14) for the canvas about to be sent (not for a tiles-only
; flush: the canvas stays as shown)
u_ul:       ld a, [u_tonly]
            and a
            ret nz
            ld a, [u_ulskip]                ; (mm.s: a kept main menu put back, outlines and all)
            and a
            jr z, .go
            xor a
            ld [u_ulskip], a
            ld [m_dirty], a
            ret
.go:
            ld [m_dirty], a                 ; (A = 0: no copy of the canvas while ul_run takes the old
                                            ;   outline off and puts the new one on - a V-Blank in
                                            ;   between showed the pictures without it for frames,
                                            ;   owner: on every letter in name entry; u_flush / u_cut /
                                            ;   u_flushr send the finished canvas)
            ld a, CODE14
            ld hl, ul_run
            jp far_call
; member u_k's picture as job u_t: its tiles -> U_PIC + 6 m, its colours -> u_palt OBJ m (the job
; kept for its outline: ul.s UL_JOB, WRAM 7)
u_mjob:     ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld a, [u_k]
            add a, low(UL_JOB)
            ld l, a
            ld h, high(UL_JOB)
            ld a, [u_t]
            ld [hl], a
            pop af
            ldh [rSVBK], a
            ld a, [u_t]
            ld l, a                         ; the tiles: $4000 + $2A0 job = $20 x 21 x job
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld b, 20
.x:         add hl, de
            dec b
            jr nz, .x
            ld de, $4000
            add hl, de
            ld a, [u_k]                     ; -> $8000 + 16 (U_PIC + 6 m)
            ld e, a
            add a, a
            add a, e
            add a, a
            add a, U_PIC
            swap a
            ld e, a
            and $0F
            add a, $80
            ld d, a
            ld a, e
            and $F0
            ld e, a
            ld a, [u_mjb]                   ; (u_mpal: into U_MJS + 96 m)
            and a
            jr nz, .st
            ld a, [u_k]                     ; (else sent with the canvas, uflush.s uf_pics: its
            add a, a                        ;   source kept, bit m pending)
            add a, low(uj_src)
            ld e, a
            ld a, high(uj_src)
            adc a, 0
            ld d, a
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            ld a, [u_k]
            inc a
            ld b, a
            ld a, $80
.pb:        rlca
            dec b
            jr nz, .pb
            ld b, a
            ld a, [uj_pend]
            or b
            ld [uj_pend], a
            jr .pal
.st:        ld a, [u_k]
            ld e, a
            add a, a
            add a, e                        ; 3 m
            swap a                          ; 48 m
            ld e, a
            ld d, 0
            sla e
            rl d                            ; 96 m
            push hl
            ld hl, U_MJS
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, 7
            ldh [rSVBK], a
            ld bc, 96
            ld a, CHGFX_BANK
            call rd_copy
            ld a, 2
            ldh [rSVBK], a
.pal:       ld a, [u_t]                     ; the palette id (job 0: by member u_pm)
            and a
            ld hl, U_PFREE
            ld a, [u_pm]
            jr z, .f
            ld hl, U_PJOB
            ld a, [u_t]
.f:         ld e, a
            ld d, 0
            add hl, de
            ld a, [hl]
            add a, $FC                      ; 3 ($FC + id)
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, BD_PAL
            add hl, de
            ld de, u_nc + 1
            ld bc, 3
            ld a, BDATA_BANK
            call rd_copy
            ld a, [u_k]                     ; OBJ palette m colours 1-3
            add a, a
            add a, a
            add a, a
            add a, low(u_palt + 64 + 2)
            ld e, a
            ld a, high(u_palt + 64 + 2)
            adc a, 0
            ld d, a
            ld hl, u_nc + 1
            call .one
            call .one
.one:       push de
            call nes_col                    ; ([HL++] -> A, D)
            ld b, d
            pop de
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            ret
; member u_k's picture as 6 sprites at pixel (B, C) (OAM entries 6 m ..)
u_pic:      ld a, [u_k]
            ld e, a
            add a, a
            add a, e
            add a, a                        ; 6 m
            ld e, a
            add a, a
            add a, a                        ; 24 m
            ld l, a
            ld h, high(oam_buf)
            ld a, e
            add a, U_PIC
            ld e, a                         ; the tiles
            ld a, [u_k]
            or 8
            ld d, a                         ; palette m, bank 1
            ld a, c
            add a, 16
            ld c, a
            ld a, b
            add a, 8
            ld b, a
            ld a, 3
.r:         push af
            call .s
            ld a, b
            add a, 8
            ld b, a
            call .s
            ld a, b
            sub 8
            ld b, a
            ld a, c
            add a, 8
            ld c, a
            pop af
            dec a
            jr nz, .r
            ret
.s:         ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, e
            ld [hl+], a
            inc e
            ld a, d
            ld [hl+], a
            ret

; ---- fades: pal_sh = u_palt x k / 4 (k 4 -> 0 out, 0 -> 4 in), two frames a step
; u_fadeoutb: a menu's change to another view - the fade-out run by the V-Blank while that view is drawn
; (uflush.s fd_prep / fd_tick; u_flush waits for black, then flips to it). Only where what follows
; until u_flush draws the canvas, the pool and the sprites, nothing else on the screen (VRAM, palettes,
; the display); a menu not showing: u_fadeout.
u_fadeoutb: ld a, [menu_on]
            and a
            jr z, u_fadeout
            ld a, [uf_shok]
            and a
            jr z, u_fadeout
            ld a, [uf_dark]
            and a
            ret nz
            call u_fdw
            ld a, CODE10
            ld hl, fd_prep
            jp far_call
; until a background fade is done
u_fdw:      ld a, [fd_n]
            and a
            ret z
            call wait_vbl
            jr u_fdw
u_fadeout:  call u_fdw
            call u_sv2
            ld hl, pal_sh                   ; (from what shows now)
            ld de, u_palt
            ld bc, 128
            call memcpy
            call u_svr
            ld a, 3
.o:         push af
            call u_pstep
            pop af
            dec a
            cp $FF
            jr nz, .o
            ld a, 1                         ; (black: the next view sent plainly, uflush.s)
            ld [uf_dark], a
            ld a, [wp_on]                   ; (black now: the gradient's line interrupts paused
            cp 2                            ;   while the next view is drawn, back at the fade-in)
            ret nz
            xor a
            ld [wp_on], a
            ld a, WIN_LINE - 1
            ldh [rLYC], a
            ld a, 1
            ldh [gr_held], a
            ret
u_fadein:   call u_fdw                      ; (a background fade not done yet: its end first)
            ld a, [u_cutp]                  ; (after u_sout: the cut, no fade)
            and a
            jp nz, u_cut
            ld a, [fi_m]                    ; (its first step shown with the send: uflush.s fi_vup)
            cp 2
            jr z, u_fadein0
            ld hl, pal_sh                   ; (from black)
            ld de, 128
            call memclr
u_fadein0:  call u_fdw
            ld a, CODE10                    ; (the gradient back, k = 1-4 two frames each: uflush.s
            ld hl, fi_in9                   ;   fi_in9)
            jp far_call
u_pstep:    ld [u_k], a
u_pstep0:   call u_sv2                      ; (u_pstep0: u_k set by the caller - btlgfx.s btl_end)
            ld hl, u_palt
            ld de, pal_sh
            ld b, 64
.c:         push bc
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a                         ; BC = colour
            push hl
            push de
            call u_scale
            pop de
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            pop hl
            pop bc
            dec b
            jr nz, .c
            call u_grramp                   ; (the gradient's colours at this step)
            call u_svr
            ld a, 1
            ldh [pal_dirty], a
            call wait_vbl
            jp wait_vbl
; WRAM bank 2 while the fades' target is read / written (the bank before kept)
u_sv2:      ldh a, [rSVBK]
            ld [u_svb], a
            ld a, 2
            ldh [rSVBK], a
            ret
u_svr:      ld a, [u_svb]
            ldh [rSVBK], a
            ret
; BC = RGB555 -> HL = its channels x u_k / 4
u_scale:    ld a, [u_k]
            cp 4
            jr nz, .s
            ld h, b
            ld l, c
            ret
.s:         and a
            jr nz, .t
            ld hl, 0
            ret
.t:         dec a                           ; E = 32 (k - 1): the step's row of u_stab (a table, not
            swap a                          ;   the shifts: most of a frame per fade step before)
            add a, a
            ld e, a
            ld a, c                         ; red: bits 0-4
            and 31
            call .lk
            ld l, a
            ld a, b                         ; green: bits 5-9
            and 3
            add a, a
            add a, a
            add a, a
            ld d, a
            ld a, c
            swap a
            rrca
            and 7
            or d
            call .lk
            ld d, a                         ; (l |= g << 5, h = g >> 3)
            swap a
            add a, a
            and $E0
            or l
            ld l, a
            ld a, d
            srl a
            srl a
            srl a
            ld h, a
            ld a, b                         ; blue: bits 10-14
            srl a
            srl a
            and 31
            call .lk
            add a, a
            add a, a
            or h
            ld h, a
            ret
.lk:        add a, e                        ; A = u_stab[E + A]
            push hl
            add a, low(u_stab)
            ld l, a
            ld a, 0
            adc a, high(u_stab)
            ld h, a
            ld a, [hl]
            pop hl
            ret
u_stab:                                     ; (c x k / 4, k = 1, 2, 3: as the shifts made it)
            db 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7
            db 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15
            db 0, 1, 2, 3, 3, 4, 5, 6, 6, 7, 8, 9, 9, 10, 11, 12, 12, 13, 14, 15, 15, 16, 17, 18, 18, 19, 20, 21, 21, 22, 23, 24

; ---- the canvas: all black (tile U_ZERO); the text pool emptied; the hand off
u_cls:      xor a                           ; (a new view: the pool's tiles from U_BUF - uflush.s uf_cm)
            ld [uf_cm], a
            ld [mc_rp], a
            ld a, 2
            ldh [rSVBK], a
            ld hl, MC_MAP                   ; (8 cells a pass: the slow loop cost half a frame)
            ld a, U_ZERO
            call .f
            ld hl, MC_ATTR
            ld a, UP_WHITE | 8
            call .f
            jr .z
.f:         ld b, 32 * 18 / 8
.l:         ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            dec b
            jr nz, .l
            ret
.z:         xor a
            ld [u_pool], a
            ld [u_dlo], a
            ld [u_dhi], a
            ld [GR_NW], a                   ; (the gradient's windows: none yet)
            ld [GR_TOP], a
            ld [u_gramp], a
            inc a                           ; (the records to make again: u_grbuild)
            ld [GR_DIRTY], a
            ld a, 16
            ld [u_gnr], a
            ret

; a window over the others, closed again by u_boxend (owner, 2026-12-03: the sell window's How many? box
; took the window under it's gradient, so it never got dark at its bottom): as u_box, and while it shows
; its rows take its own ramp. -> A = the windows recorded before it, for u_boxend
u_boxtop:   ld a, [GR_NW]
            push af
            call u_box
            ld a, [GR_NW]
            ld b, a
            pop af
            cp b
            ret z                           ; (not recorded: 8 already)
            ld a, b
            ld [GR_TOP], a
            dec a
            ret
; A = u_boxtop's count: the windows back to those before it, none on top (the records made again)
u_boxend:   ld [GR_NW], a
            xor a
            ld [GR_TOP], a
            inc a
            ld [GR_DIRTY], a
            ret

; a window: B, C = left, top cell; D, E = width, height (its rows kept for the gradient)
u_box:      ld a, [GR_NW]
            cp 8
            jr nc, .ng
            push hl
            add a, a
            add a, low(GR_WIN)
            ld l, a
            ld h, high(GR_WIN)
            ld [hl], c
            inc l
            ld [hl], e
            ld a, [GR_NW]                   ; (its ramp)
            add a, low(GR_WR)
            ld l, a
            ld a, [u_gramp]
            ld [hl], a
            ld hl, GR_NW
            inc [hl]
            ld a, 1                         ; (the records to make again)
            ld [GR_DIRTY], a
            pop hl
.ng:        push hl                         ; (rows filled straight: u_rowf, not a cell at a time)
            push bc
            push de
            ld a, UP_WHITE | 8
            ld [u_at], a
            dec d                           ; D = the inner width
            dec d
            ld h, U_FR                      ; top row
            ld l, U_FR + 1
            ld a, U_FR + 2
            call .row
            dec e
            dec e
            jr z, .bt
.r:         inc c                           ; middle rows
            ld h, U_FR + 3
            ld l, U_FILL
            ld a, U_FR + 4
            call .row
            dec e
            jr nz, .r
.bt:        inc c                           ; bottom row
            ld h, U_FR + 5
            ld l, U_FR + 6
            ld a, U_FR + 7
            call .row
            pop de
            pop bc
            pop hl
            ret
; row C from cell B: tile H, D tiles L, tile A (B kept)
.row:       push bc
            push af
            push hl
            ld a, h
            ld l, 1
            call u_rowf
            pop hl
            ld a, l
            ld l, d
            call u_rowf
            pop af
            ld l, 1
            call u_rowf
            pop bc
            ret
; L cells of tile A from cell (B, C) rightwards, attribute u_at; B += L (C, DE kept; L = 0: none)
u_rowf:     inc l
            dec l
            ret z
            push de
            ld d, a                         ; D = the tile, E = the count
            ld e, l
            ld a, c                         ; HL = MC_MAP + 32 C + B (as u_cellt)
            rrca
            rrca
            rrca
            ld h, a
            and $E0
            or b
            ld l, a
            ld a, h
            and 3
            add a, high(MC_MAP)
            ld h, a
            ld a, b
            add a, e
            ld b, a
            push hl
            push de
.t:         ld a, d
            ld [hl+], a
            dec e
            jr nz, .t
            pop de
            pop hl
            set 2, h                        ; (MC_ATTR = MC_MAP + $400)
            ld a, [u_at]
.a:         ld [hl+], a
            dec e
            jr nz, .a
            pop de
            ret
; tile A at cell (B, C), palette UP_WHITE, bank 1
u_cell:     push af
            ld a, UP_WHITE | 8
u_cella:    ld [u_at], a
            pop af
u_cellt:    push hl                         ; (attribute u_at)
            push af
            ld a, c                         ; HL = MC_MAP + 32 C + B: C rotated right 3 = its
            rrca                            ;   low 3 bits x 32 and its high 2
            rrca
            rrca
            ld h, a
            and $E0
            or b
            ld l, a
            ld a, h
            and 3
            add a, high(MC_MAP)
            ld h, a
            pop af
            ld [hl], a
            set 2, h                        ; (MC_ATTR = MC_MAP + $400)
            ld a, [u_at]
            ld [hl], a
            pop hl
            ret

; ---- text: HL = string (FF3 codes, 0 ends; in this bank or WRAM), at cell (B, C), palette u_pal.
; u_text: from the cell's left; u_textr: ending at cell B's right edge (B = the cell after);
; u_textc: centred in D cells from B. Returns B = the cell after the text.
u_textc:    push bc
            push hl
            call u_meas                     ; A = width
            pop hl
            pop bc
            ld e, a
            ld a, d
            add a, a
            add a, a
            add a, a
            sub e                           ; (8 D - w) / 2 pixels in
            jr nc, .p
            xor a
.p:         srl a
            ld e, a                         ; -> cells B + off / 8, pen off & 7
            srl a
            srl a
            srl a
            add a, b
            ld b, a
            ld a, e
            and 7
            jr u_text0
u_textr:    push bc
            push hl
            call u_meas
            pop hl
            pop bc
            ld e, a                         ; start = 8 B - w: cell (8B - w) / 8, pen (8B - w) & 7
            ld a, b
            add a, a
            add a, a
            add a, a
            sub e
            ld e, a
            and 7
            ld d, a
            ld a, e
            srl a
            srl a
            srl a
            ld b, a
            ld a, d
            jr u_text0
u_text:     xor a
u_text0:    ld [u_pen], a                   ; A = the pen's start in the first cell
            ld a, b
            ld [u_bx], a
            ld a, c
            ld [u_by], a
            xor a                           ; (U_LINE is clear: uts.s ut_emit leaves it so)
            ld [u_nic], a
            ld [ut_n], a
            dec a
            ld [u_nc + 1], a                  ; (no pre-drawn cells yet; no look-up failed yet)
            ld [u_nc + 2], a
.ch:        ld a, [u_pen]                   ; on a cell boundary, nothing pending: the rest of the
            and 7                           ;   line pre-drawn? (prerender.py: then copied, done)
            jr nz, .ch1
            ld a, [ut_n]
            and a
            jr nz, .ch1
            call u_prtry
            jp c, .out
.ch1:       ld a, [hl+]
            and a
            jr z, .out
            cp 1                            ; ({01}: a second line follows: ends this one)
            jr z, .out
            cp $FF
            jr z, .sp
            cp $80
            jr nc, .gl
            cp $50
            jr c, .ch                       ; (control codes: skipped)
            ld e, a                         ; an icon: its own cell
            ld a, [u_pen]
            add a, 7
            and $F8
            ld d, a
            add a, 8
            ld [u_pen], a
            push hl
            ld a, [u_nic]                   ; (its cell and tile kept: drawn at the end)
            cp 4
            jr nc, .icx
            add a, a
            ld l, a
            ld h, high(u_ics)
            ld a, l
            add a, low(u_ics)
            ld l, a
            jr nc, .ic0
            inc h
.ic0:       ld a, d
            srl a
            srl a
            srl a
            ld [hl+], a                     ; the cell (relative)
            ld a, e
            sub $50                         ; (FF3's icons: codes $56-$6F at their own slots,
            cp $20                          ;   $70-$75 in the slots of $50-$55: menu.py)
            jr c, .ic1
            sub $20
.ic1:       add a, U_ICON
            ld [hl], a
            ld hl, u_nic
            inc [hl]
.icx:       pop hl
            jr .ch
.sp:        ld a, [u_pen]
            add a, 3
            ld [u_pen], a
            jr .ch
.gl:        cp $D8                         ; (the menus' glyphs: ui.py MENU_LAST)
            jr nc, .ch
            push hl
            call u_glist
            pop hl
            ld a, [u_pen]
            cp 160 - 8
            jr c, .ch
.out:       ld a, [u_pen]                   ; the cells: (pen - 1 + 7) / 8 (pen - 1: the last
            and a                           ;   glyph's gap dropped)
            jr z, .none
            add a, 6
            srl a
            srl a
            srl a
            ld [u_nc], a
            push hl                         ; (HL: after the line's end, for a second line)
            ld a, [u_nc + 1]                  ; (pre-drawn from cell u_prc0 on: only those before
            cp $FF                          ;   it drawn here - its icons)
            jr z, .em
            and a
            jr z, .emd
            ld b, a
            ld a, [u_nc]
            push af
            ld a, b
            ld [u_nc], a
            ld a, CODE14
            ld hl, ut_emit
            call far_call
            pop af
            ld [u_nc], a
            jr .emd
.em:        ld a, CODE14                    ; (uts.s: the glyphs drawn, the cells sent to the pool)
            ld hl, ut_emit
            call far_call
.emd:       pop hl
.none:      ld a, [u_nc]
            ld b, a
            ld a, [u_bx]
            add a, b
            ld b, a
            ld a, [u_by]
            ld c, a
            ret

; the width in pixels of string HL (as u_text draws it) -> A
u_meas:     ld e, 0
.c:         ld a, [hl+]
            and a
            jr z, .x
            cp $FF
            jr z, .sp
            cp $80
            jr nc, .g
            cp $50
            jr c, .c
            ld a, e
            add a, 7
            and $F8
            add a, 8
            ld e, a
            jr .c
.sp:        ld a, e
            add a, 3
            ld e, a
            jr .c
.g:         cp $D8
            jr nc, .c
            push hl
            call u_gptr
            ld a, [hl]
            pop hl
            inc a
            add a, e
            ld e, a
            jr .c
.x:         ld a, e
            and a
            ret z
            dec a                           ; (no gap after the last)
            ret
; HL = the glyph of code A (U_GLY + 9 (A - $80))
u_gptr:     sub $80
            ld l, a
            ld h, 0
            ld b, h
            ld c, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, bc
            ld bc, U_GLY
            add hl, bc
            ret
; the rest of the line from HL (to 0 / 1) pre-drawn (prerender.py, prx.s)? Carry: its cells are in
; the pool and the canvas from cell u_pen / 8 (u_prc0), u_pen past it, HL past the line's end; else
; HL kept (and not asked again at this pen: u_prp)
u_prtry:    ld a, [u_pen]
            ld b, a
            ld a, [u_nc + 2]
            cp b
            jr z, .no
            ld a, b
            ld [u_nc + 2], a
            push hl
            ld de, UT_L                     ; the key -> UT_L (WRAM 2), its hash -> u_w / u_s
            xor a
            ld [u_w], a
            ld [u_s], a
            ld b, 0
.k:         ld a, [hl+]
            and a
            jr z, .kd
            cp 1
            jr z, .kd
            ld [de], a
            inc e
            ld c, a
            ld a, [u_w]                     ; h = rotl16(h) ^ c
            add a, a
            ld [u_w], a
            ld a, [u_s]
            rla
            ld [u_s], a
            ld a, [u_w]
            adc a, 0
            xor c
            ld [u_w], a
            inc b
            ld a, b
            cp 64
            jr c, .k
            jr .nf
.kd:        ld a, b
            and a
            jr z, .nf
            ld a, [u_w]
            ld e, a
            ld a, [u_s]
            ld d, a
            ld a, b
            ld [u_nc + 3], a                ; (the key's length: pre.s pr_try)
            ld a, PRX_BANK
            ld hl, prx_find
            call far_call                   ; -> B bank (0: none), DE its entry, HL the next
.cand:      ld a, b
            and a
            jr z, .nf
            push hl
            ld a, [u_pen]
            srl a
            srl a
            srl a
            ld c, a
            ld [u_nc + 1], a
            ld a, b
            ld hl, $4000                    ; (pre.s pr_try, at $4000 in every data bank)
            call far_call                   ; -> B = the pen after it (0: not this one)
            ld a, b
            and a
            jr nz, .hit
            ld a, $FF
            ld [u_nc + 1], a
            pop de
            ld a, PRX_BANK
            ld hl, prx_next
            call far_call
            jr .cand
.hit:       pop hl
            ld b, a
            ld a, [u_pen]
            add a, b
            ld [u_pen], a
            pop hl
.sk:        ld a, [hl+]                     ; past the line's end
            and a
            jr z, .y
            cp 1
            jr nz, .sk
.y:         scf
            ret
.nf:        pop hl
.no:        and a
            ret
; glyph A at u_pen: listed for uts.s (UT_L, WRAM 2; drawn there when the list is full or the line
; ends), the pen on
u_glist:    ld e, a
            call u_gptr                     ; (BC, HL changed; E kept)
            ld a, [hl]
            and a
            ret z
            inc a
            ld b, a                         ; B = width + 1, C = the code
            ld c, e
            ld a, [ut_n]
            cp UT_LMAX
            jr c, .add
            push bc
            ld a, CODE14
            ld hl, ut_blit
            call far_call
            pop bc
            xor a
.add:       ld e, a
            inc a
            ld [ut_n], a
            ld a, e
            add a, a
            add a, low(UT_L)
            ld l, a
            ld h, high(UT_L)
            ld a, c
            sub $80
            ld [hl+], a
            ld a, [u_pen]
            ld [hl], a
            add a, b
            ld [u_pen], a
            ret
; pool tile A changed: its bit in UF_DBM (WRAM 2; uflush.s counts and sends only these); all registers kept
dbm_set:    push af
            push hl
            push bc
            ld c, a
            ldh a, [rSVBK]
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            rrca
            rrca
            rrca
            and $1F
            add a, low(UF_DBM)
            ld l, a
            ld h, high(UF_DBM)
            push hl                         ; A = the tile's bit (u_bits)
            ld a, c
            and 7
            add a, low(u_bits)
            ld l, a
            ld a, high(u_bits)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            ld c, a                         ; (both banks' bitmaps: uflush.s UF_DB1, UF_DB0)
            push hl                         ; (hufl bit 0: the V-Blank's fill has work, main.s uf_vbl)
            ld hl, hufl
            set 0, [hl]
            pop hl
            ld a, c
            or [hl]
            ld [hl], a
            ld a, l
            add a, $20
            ld l, a
            ld a, c
            or [hl]
            ld [hl], a
            ld a, b
            ldh [rSVBK], a
            pop bc
            pop hl
            pop af
            ret
u_bits:     db 1, 2, 4, 8, 16, 32, 64, 128
; pool tile u_t into the dirty range (and its bit: dbm_set)
u_dirty:    ld a, [u_t]
            call dbm_set
            ld a, [u_dlo]
            ld b, a
            ld a, [u_dhi]
            cp b
            jr nz, .x
            ld a, [u_t]                     ; (empty: starts here)
            ld [u_dlo], a
            inc a
            ld [u_dhi], a
            ret
.x:         ld a, [u_t]
            cp b
            jr nc, .h
            ld [u_dlo], a
.h:         ld a, [u_t]
            inc a
            ld b, a
            ld a, [u_dhi]
            cp b
            ret nc
            ld a, b
            ld [u_dhi], a
            ret

; a number DE (0-65535) as a string in u_num (no leading zeros), HL = u_num
u_ntoa:     ld hl, u_num
            ld bc, 10000
            call .d
            ld bc, 1000
            call .d
            ld bc, 100
            call .d
            ld bc, 10
            call .d
            ld a, e
            add a, $80
            ld [hl+], a
            ld [hl], 0
            ld hl, u_num
.sk:        ld a, [hl]                      ; leading zeros off (not the last digit)
            cp $80
            ret nz
            inc hl
            ld a, [hl]
            and a
            jr nz, .sk
            dec hl
            ret
.d:         ld a, $80
.dl:        push af
            ld a, e
            sub c
            ld e, a
            ld a, d
            sbc b
            ld d, a
            jr c, .dd
            pop af
            inc a
            jr .dl
.dd:        ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            pop af
            ld [hl+], a
            ret

; item A's name (NAME_BANK $4000 + 32 id: icon + letters in full, a leading blank dropped) -> u_nbuf,
; HL = it
u_iname:    ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $4000
            add hl, de
            ld de, u_nbuf
            ld bc, 23                       ; (22 at most and the 0: build.py item_names)
            ld a, NAME_BANK
            call rd_copy
            xor a
            ld [u_nbuf + 23], a
            ld hl, u_nbuf
.sk:        ld a, [hl]
            cp $FF
            ret nz
            inc hl
            jr .sk

; ---- the canvas and the pool to VRAM in one step (owner, 2026-11-29: instant, no artifacts): uflush.s
; (CODE10) uf_prep / uf_final, for every screen; u_flusht / u_flushr / u_cut are u_flush now.
; u_sout keeps the hand off and the sprites as shown and holds every u_flush until u_fadein (a cut:
; the whole new view drawn unseen, then shown in one step).
U_FL       = $DC00              ; WRAM 7: per pool tile: 1 shown, 2 in the new view, 4 taken
U_RM       = $DD00              ; WRAM 7: a shown tile's new slot ($FF: stays)
U_SBUF     = $D000              ; WRAM 6: the shown pool tiles
U_SNEW     = $D000              ;   (then: the new canvas, attributes at + $240, while the old shows)
U_SMAP     = $DB80              ; WRAM 6: the shown canvas
U_SATR     = $DDC0              ;   its attributes
u_sout:     ld a, 1
            ld [u_cutp], a
            call u_hoff
            ld a, [uf_shok]                 ; (WRAM 6 not holding the shown picture: taken now, as
            and a                           ;   the pool and canvas are)
            jr nz, .h
            ldh a, [rSVBK]
            push af
            ld hl, hufl                     ; (the canvas's rows' checks taken as what shows:
            set 1, [hl]                     ;   uflush.s uf_ckmc)
            ld a, CODE10
            ld hl, uf_ckmc
            call far_call
            ld hl, hufl
            res 1, [hl]
            pop af
            ldh [rSVBK], a
            ld a, 1
            ld [uf_shok], a
.h:         ld hl, oam_buf                  ; the sprites (the pictures) held as shown: the
            ld de, qbuf                     ;   V-Blank's DMA from a copy (the field's queue page,
            ld bc, 160                      ;   idle in the menus) until the new canvas goes
            call memcpy
            ld a, high(qbuf)
            ldh [hram_dma + 1], a
            ret
u_sin:      ret
; the sprites held as shown (the V-Blank's OAM DMA from a copy) until the next u_flush's final
; V-Blank: a hand moved now shows with the words it points at (uflush.s uf_final)
u_handf:    push bc                         ; the hand at cell B, row C with the next u_flush (u_hand,
            call u_ofreeze                  ;   the sprites held until then)
            pop bc
            jp u_hand
u_ofreeze:  ld hl, oam_buf
            ld de, qbuf
            ld bc, 160
            call memcpy
            ld a, high(qbuf)
            ldh [hram_dma + 1], a
            ret
; BC bytes (a multiple of 64) from WRAM bank A >> 4, HL to WRAM bank A & 15, DE (64 at a time
; through the field queue's page's last quarter: idle in the menus; its start holds u_sout's sprites)
U_XB       = qbuf + $C0
u_xcp:      ld [u_xb], a
.c:         push bc
            ld a, [u_xb]
            swap a
            and 7
            ldh [rSVBK], a
            push de
            ld de, U_XB
            ld b, 16
.a:         ld a, [hl+]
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
            jr nz, .a
            pop de
            ld a, [u_xb]
            and 7
            ldh [rSVBK], a
            push hl
            ld hl, U_XB
            ld b, 16
.b:         ld a, [hl+]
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
            dec b
            jr nz, .b
            pop hl
            pop bc
            ld a, c
            sub 64
            ld c, a
            jr nc, .n
            dec b
.n:         or b
            jr nz, .c
            ret
u_cut:      xor a
            ld [u_cutp], a
            jr u_flush
u_flusht:
u_flushr:
u_flush:    ld a, [u_cutp]                  ; (a cut pending: u_sout; everything waits for the
            and a                           ;   view to be whole: u_fadein sends it)
            ret nz
            call u_ul
u_flush0:   ld hl, hufl                     ; (a send running: main.s uf_vbl waits)
            set 1, [hl]
            call u_grcalc                   ; (the gradient for these windows: made now, while a
            ld a, CODE10                    ;   background fade runs; in after it)
            ld hl, uf_prep                  ; the new tiles (unseen)
            call far_call
            ld a, [u_opend]                 ; (u_openb: the menus' layer once black - uf_prep's
            and a                           ;   plain send waited for it)
            call nz, u_opdo
            ld a, CODE10                    ; (the fade-in's first step worked out during the
            ld hl, fi_pre9                  ;   fade-out's last frame: uflush.s)
            call far_call
            call u_grswap
            call u_fdw                      ; (a background fade: black first)
            ld a, CODE10                    ; the canvas, pictures, sprites: one V-Blank (black: the
                                            ;   fade-in's first step with them, uflush.s fi_mprep)
            ld hl, uf_final
            call far_call
            ld hl, hufl
            res 1, [hl]
            ret

; ---- the windows' colour and gradient (Config; FF1's): u_palt BG 1-6 colour 2 = the colour,
; colour 0 (the letters' shadow, the frame's outer line) = a quarter of it; the ramp GR_BASE: 16
; levels from the colour down to a third. u_gron: the gradient on (wp_on = 2) if Config has it.
u_wcol:     call u_sv2
            ld a, [win_r]                   ; DE = the colour
            ld e, a
            ld a, [win_g]
            call u_gbase.g
            ld a, [win_b]
            add a, a
            add a, a
            or d
            ld d, a
            push de
            ld a, [win_r]                   ; BC = a quarter of it
            srl a
            srl a
            ld e, a
            ld a, [win_g]
            srl a
            srl a
            call u_gbase.g
            ld a, [win_b]
            srl a
            srl a
            add a, a
            add a, a
            or d
            ld b, a
            ld c, e
            pop de
            ld hl, u_palt + 8               ; BG 1-6
            ld a, 6
.p:         push af
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            inc hl
            inc hl
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            inc hl
            inc hl
            pop af
            dec a
            jr nz, .p
            ld a, [win_r]                   ; the ramp 0: the windows' colour
            ld [u_gc], a
            ld a, [win_g]
            ld [u_gc + 1], a
            ld a, [win_b]
            ld [u_gc + 2], a
            xor a
            ld [u_gflat], a
            ld hl, GR_BASE
            call u_gbase
            jp u_svr
; the ramp at HL (WRAM 2 selected): level l = the colour u_gc x (45 - 2 l) / 45 (u_gflat: level 0's
; colour on all 16)
u_gbase:    ld c, 0
.r:         push bc
            push hl
            ld a, [u_gflat]
            and a
            ld a, c
            jr z, .lv
            xor a
.lv:        ld b, a
            ld a, [u_gc]
            call .f
            ld e, a
            ld a, [u_gc + 1]
            call .f
            call .g
            ld a, [u_gc + 2]
            call .f
            add a, a
            add a, a
            or d
            ld d, a
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            pop bc
            inc c
            ld a, c
            cp 16
            jr nz, .r
            ret
.g:         ld d, a                         ; E |= g << 5, D = g >> 3
            swap a
            add a, a
            and $E0
            or e
            ld e, a
            ld a, d
            srl a
            srl a
            srl a
            ld d, a
            ret
.f:         push hl                         ; A x (45 - 2 B) / 45 (A 0-31, B 0-15): u_gtab
            ld l, b                         ;   (the multiply / divide loops cost half a frame)
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add a, l
            ld l, a
            ld a, h
            adc a, high(u_gtab)
            ld h, a
            ld a, l
            add a, low(u_gtab)
            ld l, a
            jr nc, .fn
            inc h
.fn:        ld a, [hl]
            pop hl
            ret
u_gtab:
            db 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31
            db 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 21, 22, 23, 24, 25, 26, 27, 28, 29
            db 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 20, 21, 22, 23, 24, 25, 26, 27, 28
            db 0, 0, 1, 2, 3, 4, 5, 6, 6, 7, 8, 9, 10, 11, 12, 13, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 23, 24, 25, 26, 26
            db 0, 0, 1, 2, 3, 4, 4, 5, 6, 7, 8, 9, 9, 10, 11, 12, 13, 13, 14, 15, 16, 17, 18, 18, 19, 20, 21, 22, 23, 23, 24, 25
            db 0, 0, 1, 2, 3, 3, 4, 5, 6, 7, 7, 8, 9, 10, 10, 11, 12, 13, 14, 14, 15, 16, 17, 17, 18, 19, 20, 21, 21, 22, 23, 24
            db 0, 0, 1, 2, 2, 3, 4, 5, 5, 6, 7, 8, 8, 9, 10, 11, 11, 12, 13, 13, 14, 15, 16, 16, 17, 18, 19, 19, 20, 21, 22, 22
            db 0, 0, 1, 2, 2, 3, 4, 4, 5, 6, 6, 7, 8, 8, 9, 10, 11, 11, 12, 13, 13, 14, 15, 15, 16, 17, 17, 18, 19, 19, 20, 21
            db 0, 0, 1, 1, 2, 3, 3, 4, 5, 5, 6, 7, 7, 8, 9, 9, 10, 10, 11, 12, 12, 13, 14, 14, 15, 16, 16, 17, 18, 18, 19, 19
            db 0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 6, 6, 7, 7, 8, 9, 9, 10, 10, 11, 12, 12, 13, 13, 14, 15, 15, 16, 16, 17, 18, 18
            db 0, 0, 1, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 15, 15, 16, 16, 17
            db 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15
            db 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14
            db 0, 0, 0, 1, 1, 2, 2, 2, 3, 3, 4, 4, 5, 5, 5, 6, 6, 7, 7, 8, 8, 8, 9, 9, 10, 10, 10, 11, 11, 12, 12, 13
            db 0, 0, 0, 1, 1, 1, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 6, 6, 6, 7, 7, 7, 8, 8, 9, 9, 9, 10, 10, 10, 11, 11
            db 0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6, 7, 7, 7, 8, 8, 8, 9, 9, 9, 10, 10
; the ramp at the fade's step u_k -> GR_RMP (WRAM 2 selected)
; (into GR_RMPN, a staging copy: the V-Blank's gr_vbl puts it in GR_RMP before the frame. Written
; straight into GR_RMP it changed under the line handler mid-frame: part of a window at the new
; step, the rest at the old - the gradient flickered on every menu change's fade)
u_grramp:   ld hl, GR_BASE                  ; (the ramps in use: u_gnr; 0 before any u_cls: 16)
            ld de, GR_RMPN
            ld a, [u_gnr]
            and a
            jr nz, .l1
            ld a, 16
.l1:        cp 65                           ; (64 colours at most: GR_RMP's size)
            jr c, .l0
            ld a, 64
.l0:        push af
            xor a                           ; (no copy while it is written)
            ld [GR_RNEW], a
            pop af
            push af
            call .l
            pop af
            ld [GR_RNEW], a                 ; (its colours: copied at the next V-Blank)
            ret
.l:         push af
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            push hl
            push de
            call u_scale
            pop de
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            pop hl
            pop af
            dec a
            jr nz, .l
            ret
; the battle's windows (btlvwf.s): C = their top row on the screen, B = their height
u_grbt:     call u_sv2
            ld hl, GR_WIN
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, 1
            ld [GR_NW], a
            ld [GR_DIRTY], a
            xor a
            ld [GR_TOP], a
            xor a                           ; (its ramp: the windows' colour. Left unset, it kept
            ld [GR_WR], a                   ;   whatever WRAM 2 held - the title's prophecy text
            ld [u_gramp], a                 ;   (then PR_BUF): levels $F0-$FF, $FF = a second sound frame
                                            ;   at line 136, the frame wait past the V-Blank and
                                            ;   vcopy waiting forever: the first battle hung)
            call u_svr
            call u_wcol
            ld a, 4
            ld [u_k], a
            call u_sv2
            call u_grramp
            call u_svr
            call u_grbuild
            xor a                           ; (the battle's screen shows already - btl.s: its windows
            ldh [gr_held], a                ;   come after the walk-in. Not u_gron: map loads leave
            ld a, [opt_grad]                ;   uf_dark 1 on the field, and u_gron then held the
            and a                           ;   gradient for a fade-in the battle never makes: no
            jr nz, u_groff                  ;   gradient in a battle after a new game or a map load)
            ld a, 2
            ld [wp_on], a
            ret
; the gradient on when Config has it (the UI showing), else off
u_gron:     ld a, [opt_grad]
            and a
            jr nz, u_groff
            ld a, [uf_dark]                 ; (black: its line interrupts from the fade-in on -
            and a                           ;   while the view is drawn they took a third of each
            jr z, .on                       ;   frame for nothing)
            ld a, [wp_on]
            and a
            ret nz
            ld a, 1
            ldh [gr_held], a
            ret
.on:        ld a, 2
            ld [wp_on], a
            ret
u_groff:    xor a                           ; (not back at the fade-in either)
            ldh [gr_held], a
            ld a, [wp_on]                   ; (off: the frame's sound at its own line again)
            cp 2
            ret nz
            xor a
            ld [wp_on], a
            ld a, WIN_LINE - 1
            ldh [rLYC], a
            ret
; the records for the windows drawn (GR_WIN): each line takes the outermost window over it (the
; smallest top row); its level from 3 lines into that window's top to 3 lines before its bottom
u_grbuild:  call u_sv2
            ld a, [GR_DIRTY]                ; (only when the windows changed: made on every u_flush
            and a                           ;   it cost a fifth of each Config move - owner: slow)
            jp z, u_svr
            xor a
            ld [GR_DIRTY], a
            ld hl, GR_TMP                   ; HL = the record written, C = the line, B = the level
            ld c, 0                         ;   before (per row: its window looked up once, the
            ld b, $FF                       ;   lines' levels stepped inline - a window search and
.row:       push hl                         ;   a division per line took a frame per screen)
            push bc
            call u_grwin
            pop bc
            pop hl
.ln:        ld a, c                         ; (line 48: the frame's sound, mid-screen as
            cp 48                           ;   without the gradient)
            jr nz, .ns
            ld [hl+], a
            ld [hl], $FF
            inc hl
.ns:        ld a, [U_GLB]                   ; t = line - (8 top + 3) (no window: $FF, never reached)
            ld e, a
            ld a, c
            sub e
            jr c, .lk                       ; (before it: the ramp's level 0)
            ld e, a
            ld a, [U_GLT]                   ; (t before + 1: the level stepped)
            inc a
            cp e
            jr nz, .full
            ld a, e
            ld [U_GLT], a
            ld a, [U_GLE]
            cp 15
            jr z, .lv
            ld e, a
            ld a, [U_GLV]
            ld d, a
            ld a, [U_GLM]                   ; remainder + 16
            add a, 16
.st:        cp d
            jr c, .sd
            sub d
            inc e
            bit 4, e                        ; (15 at most: e reaching 16 is taken back)
            jr z, .st
            dec e
.sd:        ld [U_GLM], a
            ld a, e
            ld [U_GLE], a
            jr .lv
.full:      push hl                         ; t * 16 / (8 h - 6), at most 15
            ld a, e
            ld [U_GLT], a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [U_GLV]
            ld d, a
            ld e, 0
.dv:        ld a, l
            sub d
            ld l, a
            ld a, h
            sbc 0
            ld h, a
            jr c, .dd
            inc e
            ld a, e
            cp 15
            jr c, .dv
.dd:        ld a, l                         ; (the remainder: what was taken too much back)
            add a, d
            ld [U_GLM], a
            ld a, e
            ld [U_GLE], a
            pop hl
.lv:        ld e, a                         ; + the window's ramp
            ld a, [U_GLK]
            add a, e
            jr .cmp
.lk:        ld a, [U_GLK]
.cmp:       cp b
            jr z, .n
            ld b, a
            ld a, c
            and a
            jr z, .n                        ; (line 0: the V-Blank's level 0)
            ld [hl+], a
            ld [hl], b
            inc hl
            ld a, l
            cp 250
            jr nc, .e
.n:         inc c
            ld a, c
            cp 141
            jr z, .e
            and 7
            jr nz, .ln
            jr .row
.e:         ld a, $FF                       ; (the end)
            ld [hl+], a
            ld [hl], a
            ld hl, GR_TMP                   ; (the same records as shown: nothing to do; a copy
            ld de, GR_REC                   ;   in mid-frame made the line handler late or read
            ld b, 0                         ;   half-new records: the gradient flickered)
.c:         ld a, [de]
            cp [hl]
            jr nz, .d
            inc hl
            inc de
            dec b
            jr nz, .c
            jp u_svr
.d:         ld a, [u_grsw]                  ; (u_grcalc: made, swapped later by u_grswap)
            and a
            jr z, u_grsw0
            ld a, 2
            ld [u_grsw], a
            jp u_svr
; u_grcalc: as u_grbuild, the new records only made (u_grsw = 2 when they differ from those shown);
; u_grswap: then swapped in (ui.s u_flush0: made while a background fade runs, swapped once black)
u_grcalc:   ld a, 1
            ld [u_grsw], a
            call u_grbuild
            ld a, [u_grsw]
            cp 2
            ld a, 0
            ld [u_grsw], a
            ret nz
            inc a
            ld [u_grpend], a
            ret
u_grswap:   ld a, [u_grpend]
            and a
            ret z
            xor a
            ld [u_grpend], a
            call u_sv2
u_grsw0:    call u_fdw                      ; (a background fade: the old view's records till black)
            ld a, CODE10                    ; (uflush.s gr_swap9)
            ld hl, gr_swap9
            call far_call
            jp u_svr
; (u_grbuild) row C / 8's window (the outermost: smallest top) -> U_GLB = its first line with a level (8 top +
; 3; none: $FF), U_GLV = 8 h - 6, U_GLK = its ramp (none: 0); U_GLT = $FE: the level made afresh
u_grwin:    ld a, $FE
            ld [U_GLT], a
            ld a, c
            srl a
            srl a
            srl a
            ld c, a                         ; C = the row
            xor a
            ld [U_GLK], a
            ld b, $FF                       ; (the best top)
            ld d, 0                         ; (the best height)
            ld hl, GR_WIN
            ld a, [GR_NW]
            and a
            jr z, .wd
            ld e, a
.w:         ld a, [hl+]                     ; top
            push hl
            ld l, [hl]                      ; height
            ld h, a
            ld a, c
            cp h
            jr c, .wn                       ; row < top
            ld a, h
            add a, l
            dec a
            cp c
            jr c, .wn                       ; row > top + h - 1
            ld a, h
            cp b
            jr nc, .wn
            ld b, h
            ld d, l
            ld a, [GR_NW]                   ; (its ramp: GR_WR + its index)
            sub e
            add a, low(GR_WR)
            ld l, a
            ld h, high(GR_WR)
            ld a, [hl]
            ld [U_GLK], a
.wn:        pop hl
            inc hl
            dec e
            jr nz, .w
.wd:        ld a, [GR_TOP]                  ; (a window on top of the others, u_boxtop: its own ramp
            and a                           ;   where it covers them)
            jr z, .wd2
            dec a
            ld e, a
            add a, a
            add a, low(GR_WIN)
            ld l, a
            ld h, high(GR_WIN)
            ld a, c
            cp [hl]
            jr c, .wd2                      ; (row < its top)
            ld a, [hl+]
            push af
            add a, [hl]
            dec a
            cp c
            jr c, .wp                       ; (row > its top + h - 1)
            pop af
            ld b, a
            ld d, [hl]
            ld a, e
            add a, low(GR_WR)
            ld l, a
            ld h, high(GR_WR)
            ld a, [hl]
            ld [U_GLK], a
            jr .wd2
.wp:        pop af
.wd2:       ld a, b
            cp $FF
            jr z, .wx
            add a, a                        ; 8 top + 3
            add a, a
            add a, a
            add a, 3
.wx:        ld [U_GLB], a
            ld a, d
            add a, a
            add a, a
            add a, a
            sub 6
            ld [U_GLV], a
            ret

; string A of table HL in bank CODE12 (ui.py: place names, FF3's messages) -> U_FBUF (WRAM 2),
; HL = U_FBUF
u_fstr:     push af                         ; (CODE12's tables)
            ld a, CODE12
            ld [u_fbk], a
            pop af
; the same from bank u_fbk (Config's help: CODE10)
u_fstrb:    ld e, a
            ld d, 0
            add hl, de
            add hl, de
            ld a, [u_fbk]
            call rd_byte
            push af
            ld a, [u_fbk]
            call rd_byte
            ld h, a
            pop af
            ld l, a
            ld de, U_FBUF
.c:         ld a, [u_fbk]
            call rd_byte
            ld [de], a
            inc de
            and a
            jr nz, .c
            ld hl, U_FBUF
            ret

; ---- the hand (sprite, OBJ palette 7, OAM 36-39): FF1's rule, its left 16 pixels before the
; text at cell B, its top at row C's top (the finger on the line's middle). u_handp: pixel B, C
; (the text's left and top); B = $FF: off
u_hand:     ld a, b
            cp $FF
            jr z, u_hoff
            add a, a
            add a, a
            add a, a
            ld b, a
            ld a, c
            add a, a
            add a, a
            add a, a
            ld c, a
u_handp:    ld hl, oam_buf + 4 * 36
u_handh:    ld a, b                         ; OAM x = text - 16 + 8 (HL: the 4 OAM entries)
            sub 8
            ld b, a
            ld a, c
            add a, 16
            ld c, a
            ld e, U_HAND
            call .s
            ld a, b
            add a, 8
            ld b, a
            call .s
            ld a, b
            sub 8
            ld b, a
            ld a, c
            add a, 8
            ld c, a
            call .s
            ld a, b
            add a, 8
            ld b, a
.s:         ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, e
            ld [hl+], a
            inc e
            ld a, 7 | 8
            ld [hl+], a
            ret
u_hoff:     ld hl, oam_buf + 4 * 36
            ld b, 4
            xor a
.o:         ld [hl+], a
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .o
            ret
; HL = MC_MAP + 32 C + B
u_cadr:     ld a, c
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            add a, b
            ld l, a
            ld a, h
            add a, high(MC_MAP)
            ld h, a
            ret

; ---- keys: new presses in m_new with FF3's repeat (3C/9175: after 16 frames, then every 4)
u_keys:     call read_pad
            ldh a, [pad]
            ld b, a
            ld a, [m_old]
            cpl
            and b
            ld c, a
            ld a, b
            ld [m_old], a
            and $F0
            jr z, .nr
            ld hl, m_rep
            inc [hl]
            ld a, [hl]
            cp 16
            jr c, .out
            ld [hl], 12
            ld a, b
            and $F0
            or c
            ld c, a
            jr .out
.nr:        xor a
            ld [m_rep], a
.out:       ld a, c
            ld [m_new], a
            ret

; ---- the dialogue box in the windows' colour, with their gradient (owner, 2026-11-28: message boxes
; should have the gradient too): the box (the window layer, lines 0-47) is the map's BG
; palette 3 (normal maps) or 7 (world maps); its fill, colour 2, becomes Config's window colour on
; lines 0-47, its levels down the box as the menus' (from 3 lines in to 3 before the bottom: DG_LN,
; for the box's 6 rows); the map's colour back at line 48, where the window ends. wp_on = 3 while the
; box shows (the V-Blank / STAT handlers: extras.s dg_x, dg_vbl, dg_stat, through main.s dg_tr). Tables in WRAM bank 1.
; from tw_page9 at the box's first page: the ramp, the palette, wp_on = 3
dg_init:    ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld a, [win_r]
            ld [u_gc], a
            ld a, [win_g]
            ld [u_gc + 1], a
            ld a, [win_b]
            ld [u_gc + 2], a
            ld a, [opt_grad]
            ld [u_gflat], a
            ld hl, GR_TMP
            call u_gbase
            ld hl, GR_TMP                   ; (WRAM 2 -> WRAM 1)
            ld de, DG_COL
            ld b, 32
.c:         ld a, 2
            ldh [rSVBK], a
            ld c, [hl]
            inc hl
            ld a, 1
            ldh [rSVBK], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld a, [opt_grad]
            ld [dg_flat], a
            ld a, [win_r]                   ; the shadow: a quarter of the colour
            srl a
            srl a
            ld e, a
            ld a, [win_g]
            srl a
            srl a
            call u_gbase.g
            ld a, [win_b]
            srl a
            srl a
            add a, a
            add a, a
            or d
            ld [dg_sh + 1], a
            ld a, e
            ld [dg_sh], a
            ldh a, [is_world]
            and a
            ld a, $80 | (3 * 8 + 4)
            jr z, .p
            ld a, $80 | (7 * 8 + 4)
.p:         ld [dg_bcps], a
            xor a
            ld [wp_split], a
            ld a, 3
            ld [wp_on], a
            pop af
            ldh [rSVBK], a
            ret
section wram, $C740                         ; (the stack runs from $C800 down: keep below $C780)
u_k:        ds 1
u_t:        ds 1
u_pen:      ds 1
u_bx:       ds 1
u_by:       ds 1
u_w:        ds 1
u_s:        ds 1
u_nc:       ds 4
u_pool:     ds 1
u_dlo:      ds 1
u_dhi:      ds 1
u_pal:      ds 1
u_at:       ds 1
u_tb:       ds 16
u_ce:       ds 1
u_nic:      ds 1
u_ics:      ds 8
u_num:      ds 6
u_svb:      ds 1
u_cutp:     ds 1
u_xb:       ds 1                            ; (u_xcp: source bank << 4 | destination bank)
u_tonly:    ds 1
u_eatk:     ds 2                            ; (the Equip screen: equip.s eqx_*)
u_edef:     ds 2
u_patk:     ds 2
u_pdef:     ds 2
u_eres:     ds 1
eqx_lo:     ds 1
eqx_hi:     ds 1
u_pm:       ds 1                            ; (u_mjob: the member whose job-0 colours)
section wram, $CC2E                         ; (free: after snd.s's o_lastv, before SD0 $CC30)
u_grsw:     ds 1                            ; (u_grcalc: 1 making, 2 made and new)
u_grpend:   ds 1                            ; (u_grswap: records waiting in GR_TMP)
section wram, $CC29                         ; (free: after snd.s's o_lastv; uflush.s's uf_go at $CC2C)
u_opend:    ds 1                            ; (u_openb: the menus' layer still to switch on)
