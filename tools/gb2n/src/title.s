; FF2 native engine: the game's start (bank TITLE_BANK). Our own code, FF2's flow (0F/C025 program
; start, 0E/B890 prophecy, 0E/B642 game load menu, 00/9C51 new game's save page, 0E/B4F4 name entry):
; the prologue (the English script's text, laid out at build time: a paragraph a page, centred), the
; load menu (the four files, New Game), New Game (FF2's starting save page from the user's ROM, the
; four names in FF2's letter grid from the script), then the intro battle and Altair (entrance 0), or
; a file loaded onto the world map where it was saved. Every screen in the mock-up design (ui.s).

section wram, $D566         ; (shared) the start's state
t_k:        ds 1            ; the hand: file 0-3, 4 New Game; the grid's letter
t_m:        ds 1            ; the member being named
t_p:        ds 1            ; the letter being written (0-5)
t_pg:       ds 2            ; the prologue's page
t_pc:       ds 1            ; the name grid's page (0 capitals, 1 small letters)

section wram, $D700         ; (shared) the intro's state (before any battle or menu)
ti_sp:      ds 2            ; the stack on entering (A / B end it from anywhere)
ti_sl:      ds 16           ; the rolling tile
ti_prev:    ds 16           ; the letter before
ti_cur:     ds 2            ; the letter (its tile in ROM)
ti_buf:     ds 16
ti_ln:      ds 4 * 16       ; the page's lines: first tile, cells, their bits
ti_n:       ds 1
ti_p:       ds 2            ; the map cell being written
ti_pal:     ds 8            ; the menus' palette 0, kept
ti_k:       ds 1
ti_t:       ds 1
tt_k:       ds 1            ; the title's hand: 0 New Game, 1 Continue
tt_ok:      ds 1            ; a file or a suspend point to continue

section bank TITLE_BANK, $4000
; ==== from the boot
t_boot:     call t_ramchk                   ; (Lot Check: the Game Pak's RAM banks separate)
            call t_logo                     ; SquareSoft (the FF I-II cartridge's logo)
            call t_prologue                 ; FF2's card and prophecy (A pages, START skips)
            call t_title                    ; the title: A = 0 New Game, 1 Continue, 2 Extras
.x:         cp 2
            jr nz, .nx
            FAR BEST_BANK, ex_open          ; Extras (its only door), then the title again
            call t_tback
            jr .x
.nx:        and a
            jp z, t_new
            FAR UI_BANK, sus_check          ; a suspend point: continue from it?
            jr nc, t_menu
            FAR UI_BANK, sram_on            ; (the question in the suspend point's own window colour:
            ld hl, SUS + $300               ;   its Config bytes and rewards, as loading it sets them)
            ld de, ext_page
            ld bc, 12
            call memcpy
            FAR UI_BANK, sram_off
            FAR UI_BANK, cf_apply
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 4
            ld de, 20 * 256 + 14
            FAR UI_BANK, win
            ld hl, t_susq
            ld bc, 16 * 256 + 7
            ld a, S_WHITE
            call t_tx
            ld bc, 16 * 256 + 8
            ld a, S_WHITE
            call t_tx
            call t_show                     ; (faded in from the title's fade-out: sv_ynq only adds
            xor a                           ;   Yes / No in place) (Yes / No as the save menu's)
            ld [sv_yes], a
            FAR UI_BANK, sv_ynq
            jr nc, t_menu
            FAR UI_BANK, fade_out           ; (the gradient off, dark: as the menus leave)
            FAR UI_BANK, sus_load           ; the game as it was
            FAR UI_BANK, cf_vol
            call rec_mend
            xor a
            ld [f_ev], a
            ld [f_p44], a
            ld [f_btl], a
            ld [f_bgo], a
            ld [f_spd], a
            ld a, 1
            ld [f_on], a
            jp map_main
t_menu:     FAR UI_BANK, sv_scan
            ld a, [sv_k]
            cp 5
            jr c, .k
            xor a
.k:         ld [t_k], a
.draw:      call t_ldraw
.in:        call t_lhand
            call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 0, b
            jr nz, .a
            ld a, [t_k]
            bit 7, b
            jr z, .u
            inc a
            cp 5
            jr c, .u
            xor a
.u:         bit 6, b
            jr z, .s
            dec a
            bit 7, a
            jr z, .s
            ld a, 4
.s:         ld [t_k], a
            jr .in
.a:         ld a, [t_k]
            cp 4
            jp z, t_new
            ld e, a                         ; a file in use: loaded
            ld d, 0
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, SV_SUMMARY
            add hl, de
            ld a, [hl]
            cp 1
            jr nz, .err
            ld a, [t_k]
            ld [sv_k], a
            call t_read
            jp t_world
.err:       call snd_err
            jr .in

; file t_k from the cartridge RAM -> the save page and the native part (RAM on only meanwhile)
t_read:     FAR UI_BANK, sram_on
            ld a, [t_k]
            add a, a
            add a, a
            add a, $A0
            ld h, a
            ld l, 0
            ld de, save_page
            ld bc, $400
            call memcpy
            FAR UI_BANK, sram_off
            jp rec_mend

; the load menu: four files (sharing their frames), New Game below
t_ldraw:    ld hl, t_ngw
t_ldrw:     push hl                         ; (HL: the bottom window's word)
            FAR UI_BANK, scr_new
            ld a, low(t_fcol)               ; (each file in its own window colour, FF1's rule)
            ld [scr_hk], a
            ld a, high(t_fcol)
            ld [scr_hk + 1], a
            ld a, TITLE_BANK
            ld [scr_hkb], a
            xor a
.f:         push af
            ld c, a                         ; window (0, 3 f, 20, 4)
            add a, a
            add a, c
            ld c, a
            ld b, 0
            ld de, 20 * 256 + 4
            FAR UI_BANK, win
            pop af
            push af
            call t_file
            pop af
            inc a
            cp 4
            jr nz, .f
            ld bc, 0 * 256 + 14             ; New Game
            ld de, 20 * 256 + 4
            FAR UI_BANK, win
            pop hl
            ld bc, 24 * 256 + 15
            ld a, S_GOLD
            call t_tx
            jp t_show
; file A's line: its number, the leader's name and HP, or Empty / Damaged
t_file:     ld [t_m], a
            ld c, a                         ; row 3 f + 1
            add a, a
            add a, c
            inc a
            ld [t_p], a
            ld a, [t_m]                     ; the number (a digit)
            add a, T_DIGIT0 + 1
            ld [t_pg], a
            xor a
            ld [t_pg + 1], a
            ld hl, t_pg
            ld b, 10
            ld a, [t_p]
            ld c, a
            ld a, S_GOLD
            FAR UI_BANK, tx
            ld a, [t_m]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, SV_SUMMARY
            add hl, de
            ld a, [hl]
            and a
            jr z, .empty
            cp 2
            jr z, .dmg
            push hl
            ld de, SVS_NAME                 ; the leader's name
            add hl, de
            ld a, [t_p]
            ld c, a
            ld b, 24
            ld e, 6
            ld a, S_WHITE
            FAR UI_BANK, tx_n
            pop hl
            push hl
            ld de, SVS_GIL                  ; gil
            add hl, de
            ld a, [t_p]
            ld c, a
            ld b, 151
            ld a, S_WHITE | S_RIGHT | S_COND
            FAR UI_BANK, tx_num24
            pop hl
            ld de, SVS_HP                   ; the leader's HP
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [t_p]
            inc a
            ld c, a
            ld b, 88
            ld a, S_WHITE | S_RIGHT | S_COND
            FAR UI_BANK, tx_num
            ld hl, s_hp
            ld a, [t_p]
            inc a
            ld c, a
            ld b, 24
            ld a, S_DIM | S_COND
            FAR UI_BANK, tx
            ret
.empty:     ld hl, sv_empty
            jr .w
.dmg:       ld hl, sv_dmg
.w:         ld a, [t_p]
            ld c, a
            ld b, 24
            ld a, S_DIM
            FAR UI_BANK, tx
            ret
; Extras' party (the Arena, the Boss Rush, the Ribbon): the four files, A on one in use loads it (nothing
; of it written back unless the Ribbon is taken); carry when B
t_pick:     FAR UI_BANK, sv_scan
            ld a, [sv_k]
            and 3
            ld [t_k], a
            ld hl, t_pkw
            call t_ldrw
.in:        call t_lhand
            call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            jr nz, .b
            bit 0, b
            jr nz, .a
            ld a, [t_k]
            bit 7, b
            jr z, .u
            inc a
.u:         bit 6, b
            jr z, .s
            dec a
.s:         and 3
            ld hl, t_k
            cp [hl]
            jr z, .in
            ld [hl], a
            ld a, SFX_MOVE
            call sfx_play
            jr .in
.a:         ld a, [t_k]
            rrca
            rrca
            ld l, a
            ld h, high(SV_SUMMARY)
            ld a, [hl]
            cp 1
            jr nz, .err
            ld a, SFX_OK
            call sfx_play
            call t_read
            and a
            ret
.err:       call snd_err
            jr .in
.b:         scf
            ret
t_lhand:    ld a, [t_k]
            cp 4
            ld c, 15 * 8 - 4
            jr z, .h
            ld c, a
            add a, a
            add a, c
            inc a
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
.h:         ld b, 0
            FAR UI_BANK, hand_at
            ret
t_show:     FAR UI_BANK, scr_show
            ret

; ---- New Game: FF2's starting save page (00/9C51) from the user's ROM, the names, the intro battle,
; Altair (entrance 0, 0F/C086)
t_new:      ld hl, save_page                ; (00/8AE0 -> $6000, 00/8AC0 -> $6040, keywords and items
            ld bc, $300                     ;   cleared, treasure switches set)
            xor a
            call memset
            ld hl, BX_NG + $20              ; $6000-$601F
            ld de, save_page
            ld bc, 32
            ld a, BX_BANK
            call far_copy
            ld hl, BX_NG                    ; event switches
            ld de, save_page + $40
            ld bc, 32
            ld a, BX_BANK
            call far_copy
            ld hl, save_page + $20
            ld bc, 32
            ld a, $FF
            call memset
            ld hl, BX_NG + $40              ; records 1 (00/8F80, 9000, 9080, 8F80)
            ld de, save_page + $100
            call .rec
            ld hl, BX_NG + $40 + $80
            ld de, save_page + $140
            call .rec
            ld hl, BX_NG + $40 + $100
            ld de, save_page + $180
            call .rec
            ld hl, BX_NG + $40
            ld de, save_page + $1C0
            call .rec
            ld hl, BX_NG + $80              ; records 2 (00/8FC0, 9040, 90C0, 8FC0)
            ld de, save_page + $200
            call .rec
            ld hl, BX_NG + $80 + $80
            ld de, save_page + $240
            call .rec
            ld hl, BX_NG + $80 + $100
            ld de, save_page + $280
            call .rec
            ld hl, BX_NG + $80
            ld de, save_page + $2C0
            call .rec
            ld a, 8                         ; ($61C0 = 8: 0E/B651)
            ld [save_page + $1C0], a
            ld hl, ext_page                 ; the native part: Config defaults, memory cleared
            ld bc, $100
            xor a
            call memset
            FAR BEST_BANK, gx_apply         ; (the cartridge's record: monsters met, codes, ...)
            call t_names
            ld hl, save_page + $1C2         ; the fourth's name is the guest's too ($6276)
            ld de, save_page + $276
            ld bc, 6
            call memcpy
            ld a, 1                         ; the intro battle ($7F)
            ld [f_on], a
            ld a, $7F
            FAR BTL_BANK, battle_go
            ld b, 45                        ; (black a moment: the wipe-out, then Altair fades in)
.hb:        push bc
            call wait_frame
            pop bc
            dec b
            jr nz, .hb
            ld a, $80                       ; the fourth away ($62F5)
            ld [save_page + $2F5], a
            ld a, [save_page + $10]         ; the world map's view from the save page (0F/C072)
            ld [f_wx], a
            ld a, [save_page + $11]
            ld [f_wy], a
            ld hl, FD_ENT + $80             ; entrance 0
            ld a, FD_BANK
            call far_byte
            push af
            ld hl, FD_ENT
            ld a, FD_BANK
            call far_byte
            ld b, a
            ld hl, FD_ENT + $40
            ld a, FD_BANK
            call far_byte
            ld c, a
            pop af
            jp field_start
.rec:       ld bc, 64
            ld a, BX_BANK
            jp far_copy

; a loaded file onto the world map where it was saved ($6010, $6011; vehicle $6018)
t_world:    FAR UI_BANK, fade_out           ; (the gradient off, dark: as the menus leave)
            FAR UI_BANK, cf_vol             ; (the file's Volume)
            ld a, [save_page + $10]
            ld [f_x], a
            ld a, [save_page + $11]
            ld [f_y], a
            ld a, [save_page + $18]
            and a
            jr nz, .v
            inc a
.v:         ld [f_veh], a
            jp field_world

; ---- the names (0E/B4F4): the four members in turn, six letters each from FF2's grid (the script's
; letters, 10 a row); A a letter, B one back (before the first: the member before), Start: this
; one done
t_names:    xor a
            ld [t_m], a
.m:         xor a
            ld [t_p], a
            ld [t_k], a
            ld [t_pc], a
.draw:      call t_ndraw
.in:        call t_nhand
            call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 0, b
            jr nz, .a
            bit 1, b
            jr nz, .b
            bit 3, b
            jr nz, .st
            bit 2, b                        ; Select: the other page
            jr z, .np
            ld a, [t_pc]
            xor 1
            ld [t_pc], a
            jp .draw                        ; (a page of other letters: with a fade)
.np:
            ld a, [t_k]
            bit 4, b
            jr z, .l
            inc a
.l:         bit 5, b
            jr z, .d
            dec a
.d:         bit 7, b
            jr z, .u
            add a, 10
.u:         bit 6, b
            jr z, .s
            sub 10
.s:         cp 40
            jr c, .ok
            bit 7, a
            jr nz, .neg
            sub 40
            jr .ok
.neg:       add a, 40
.ok:        ld [t_k], a
            jr .in
.a:         call t_rec                      ; the letter into the name
            ld a, [t_p]
            add a, 2
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         push hl
            call t_gidx
            ld hl, t_grid
            add hl, de
            ld a, [hl]
            pop hl
            ld [hl], a
            ld a, [t_p]
            inc a
            ld [t_p], a
            cp 6
            jr c, .redraw
.st:        ld a, [t_p]                     ; Start on an empty name: the member's own default name
            and a                           ;   (FF1's preset, FF2's four heroes); else done
            jr nz, .done
            call t_rec
            inc hl
            inc hl
            ld a, [t_m]
            add a, a
            ld e, a
            ld d, 0
            push hl
            ld hl, t_defs
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            pop de
            ld b, 6
            ld c, 0
.dn:        ld a, [hl]
            and a
            jr z, .ds
            inc hl
            inc c
            jr .dw
.ds:        ld a, $FF
.dw:        ld [de], a
            inc de
            dec b
            jr nz, .dn
            ld a, c
            ld [t_p], a
            jr .redraw
.done:      ld a, [t_m]
            inc a
            ld [t_m], a
            cp 4
            jr c, .m
            ret
.b:         ld a, [t_p]
            and a
            jr z, .bm
            dec a
            ld [t_p], a
            jr .redraw
.bm:        ld a, [t_m]
            and a
            jr z, .in
            dec a
            ld [t_m], a
            ld a, 5
            ld [t_p], a
.redraw:    call t_nbuild                   ; (the name's rows again, in place, the hand kept)
            ld bc, 1 * 256 + 5              ; (rows 1-4: the portrait's too, drawn from row 1)
            FAR UI_BANK, scr_rows
            jp .in
; HL = record 1 of member t_m
t_rec:      ld a, [t_m]
            rrca
            rrca
            and $C0
            ld l, a
            ld h, high(save_page) + 1
            ret
; the name window (the portrait, the name so far, the place marked) and the letter grid
t_ndraw:    call t_nbuild
            jp t_show
t_nbuild:   FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 6
            FAR UI_BANK, win
            call t_rec
            inc hl
            ld a, [hl]
            dec hl
            push hl
            FAR UI_BANK, portrait_id
            ld bc, 1 * 256 + 1
            FAR UI_BANK, portrait
            ld hl, t_span                   ; (the name's cells always inked: a letter more
            ld bc, 52 * 256 + 2             ;   leaves every other tile where it is, so the
            ld a, S_INK                     ;   redraw changes only the name)
            call t_tx
            pop hl
            inc hl                          ; the name: six places 8 pixels apart, a dash under
            inc hl                          ;   each (the place being written gold)
            ld c, 0
.nl:        push bc
            push hl
            ld a, [hl]
            ld [t_pg], a
            xor a
            ld [t_pg + 1], a
            ld a, c
            add a, a
            add a, a
            add a, a
            add a, 52
            ld b, a
            push bc
            ld c, 2
            ld hl, t_pg
            ld a, S_WHITE
            FAR UI_BANK, tx
            pop bc
            ld a, [t_p]
            cp c
            ld a, S_DIM
            jr nz, .du
            ld a, S_GOLD
.du:        ld c, 3
            ld hl, t_dash
            push af
            call t_tx
            pop af
            pop hl
            pop bc
            inc hl
            inc c
            ld a, c
            cp 6
            jr nz, .nl
            ld bc, 0 * 256 + 6              ; the grid: a page of 4 rows of 10 letters, 14 pixels
            ld de, 20 * 256 + 12            ;   apart, a row between; the other page by Select
            FAR UI_BANK, win
            ld hl, t_sel0
            ld a, [t_pc]
            and a
            jr z, .h
            ld hl, t_sel1
.h:         ld bc, 20 * 256 + 16
            ld a, S_DIM
            call t_tx
            xor a
            ld [t_pg + 1], a
            ld e, 0
.l:         push de
            ld a, [t_pc]                    ; (the page's letters: + 40)
            and a
            ld a, e
            jr z, .g
            add a, 40
.g:         ld e, a
            ld d, 0
            ld hl, t_grid
            add hl, de
            ld a, [hl]
            ld [t_pg], a
            pop de
            push de
            ld a, e                         ; column, row
            ld c, 0
.dv:        cp 10
            jr c, .dd
            sub 10
            inc c
            jr .dv
.dd:        ld b, a
            add a, a
            add a, a
            add a, a
            sub b
            add a, a
            add a, 20
            ld b, a
            ld a, c
            add a, a
            add a, 8
            ld c, a
            ld hl, t_pg
            ld a, S_WHITE
            FAR UI_BANK, tx
            pop de
            inc e
            ld a, e
            cp 40
            jr nz, .l
            ret
; DE = the letter under the hand in t_grid (page t_pc)
t_gidx:     ld a, [t_pc]
            and a
            ld a, [t_k]
            jr z, .x
            add a, 40
.x:         ld e, a
            ld d, 0
            ret
t_nhand:    ld a, [t_k]                     ; on the grid: left of the letter
            ld c, 0
.dv:        cp 10
            jr c, .dd
            sub 10
            inc c
            jr .dv
.dd:        ld b, a
            add a, a
            add a, a
            add a, a
            sub b
            add a, a                        ; x 14
            add a, 20 - 15
            ld b, a
            ld a, c
            add a, a
            add a, 8
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            FAR UI_BANK, hand_at
            ld b, $FF                       ; (the place: its gold dash)
            FAR UI_BANK, hand2_at
            ret

; ---- the start as FF2 shows it: the splash (0F/F476: its lines typed letter by letter on blue, each
; letter rolling down into its cell, the rest of the row rolling with it), then the prophecy (0E/B890:
; song 1, blue, the lines fading in two at a time: FF2's 16-pixel bands, 64 frames each). FF2 has the
; prophecy on one screen; at 160 x 144 it is a paragraph a page, each page held, then faded out. A or
; B ends it at any time (0E/B9B0); the last page waits for them. Data: build.py intro_source
t_prologue: ld [ti_sp], sp
            call ti_iscr
            call ti_credits
            jp ti_proph
; START: the stack as on entering, back to the caller (the title follows on the same blue screen)
ti_iend:    ld hl, ti_sp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld sp, hl
            ret


; ==== the title screen (docs/gb-title-screen.md): the Final Fantasy I-II cartridge's art laid out at build
; time (tools/gbtitle, build.py title_art: bank TT_BANK). Every system: the menus' shading (index 2 the
; blue / black background, 3 white, 0 dark grey, 1 red / light grey)

; ---- SquareSoft (the cartridge's first screen): faded in, held, faded out; A or START shortens it
t_logo:     ld hl, pal_buf                  ; (the menus' palette 0, put back after the title)
            ld de, ti_pal
            ld bc, 8
            call memcpy
            call ti_loff
            xor a
            ld [gr_cur], a
            ld [menu_snd], a
            ldh [rSCX], a
            ldh [rSCY], a
            ld [scx_v], a
            ld [scy_v], a
            ldh a, [is_cgb]                 ; (the Color: attributes all palette 0)
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $800
            xor a
            call memset
            xor a
            ldh [rVBK], a
.nc:        ld hl, $9800                    ; (both maps blue: the window's too)
            ld bc, $800
            xor a
            call memset
            call tt_load
            ld hl, TT_LOGO
            call tt_map
            call tt_pal
            ld a, 4
            ld [fade_lv], a
            ld a, %00110110
            ld [dmg_b0], a
            call sgb_menu
            call pal_upd
            call pal_send
            FAR OL_BANK, ol_off             ; (the menus' portrait outlines off)
            ld a, $81                       ; LCD on, tiles in $8800 mode, BG only
            ldh [rLCDC], a
            ld a, 3                         ; fade in
.fi:        call tt_lv
            dec a
            cp $FF
            jr nz, .fi
            ld b, 150                       ; held
.h:         push bc
            call wait_frame
            pop bc
            ld a, [pad_new]
            and PAD_A | PAD_START
            jr nz, .fo
            dec b
            jr nz, .h
.fo:        ld a, 1                         ; faded out (the card comes in at once, as FF2's)
.fl:        call tt_lv
            inc a
            cp 5
            jr nz, .fl
            ret
; fade level A for 4 frames (A kept)
tt_lv:      push af
            ld [fade_lv], a
            call pal_upd
            ld b, 4
.w:         push bc
            call wait_frame
            pop bc
            dec b
            jr nz, .w
            pop af
            ret
; the title's colours into the Color's BG palette 0
tt_pal:     ld hl, TT_PAL
            ld de, pal_buf
            ld bc, 8
            ld a, TT_BANK
            jp far_copy
; the title's tiles -> ids 0.. ($9000, then $8800); with the LCD on in drawing's gaps
tt_load:    ld hl, TT_TILES
            ld de, $9000
            ld bc, TT_NT1 * 16
            call tt_vcopy
            ld de, $8800
            ld bc, TT_NT2 * 16
; HL (bank TT_BANK) -> DE (VRAM), BC bytes (16 a time); HL, DE left past them
tt_vcopy:   ld a, b
            or c
            ret z
            push bc
            push de
            push hl
            ld de, ti_buf
            ld bc, 16
            ld a, TT_BANK
            call far_copy
            pop hl
            ld de, 16
            add hl, de
            pop de
            push hl
            ld hl, ti_buf
            ld bc, 16
            call vram_copy
            pop hl
            pop bc
            ld a, c
            sub 16
            ld c, a
            jr nc, tt_vcopy
            dec b
            jr tt_vcopy
; the 18 rows of the map at HL (bank TT_BANK, 20 bytes a row)
tt_map:     ld b, 0
.l:         push bc
            push hl
            call tt_row
            pop hl
            pop bc
            inc b
            ld a, b
            cp 18
            jr nz, .l
            ret
; row B of the map at HL -> the screen's row B (BC kept)
tt_row:     push bc
            push bc
            push hl
            ld h, 0
            ld l, b
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de                      ; 20 B
            pop de
            add hl, de
            ld de, ti_sl
            ld bc, 20
            ld a, TT_BANK
            call far_copy
            pop bc
            ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9800
            add hl, de
            ld d, h
            ld e, l
            ld hl, ti_sl
            ld bc, 20
            call vram_copy
            pop bc
            ret

; ---- the title (the cartridge's): FINAL slides in from the right (sprites), FANTASY II from the left
; (the screen scrolled; the window hides its wrap round the 256-pixel map), FINAL drawn in, the
; underline drawn left to right, the (c) line and New Game / Continue (greyed with nothing to
; continue); A or START chooses. -> A = 0 New Game, 1 Continue; the LCD off, the menus' state back
t_title:    call tt_song                    ; (the prologue's song under the title, also when START
            call ti_cls                     ;   skipped the intro before it began)
            xor a
            ld [menu_snd], a
            call tt_load
            ld hl, TT_SPR                   ; FINAL as 8 x 16 sprites (tiles 4 on)
            ld de, $8040
            ld bc, 24 * 32
            call tt_vcopy
            call tt_pal
            xor a
            ld [fade_lv], a
            call pal_upd
            ld a, TT_WY
            ldh [rWY], a
            ld a, 167
            ldh [rWX], a
            xor a
            call tt_frame
            FAR OL_BANK, ol_off             ; (the menus' portrait outlines off)
            ld a, $E7                       ; LCD on, window ($9C00), 8 x 16 sprites, BG ($8800 mode)
            ld [vb_lcdc], a
            call wait_frame
            ld a, [ti_t]
            ldh [rWX], a
            ld b, TT_FN0                    ; FANTASY II on the map (scrolled out of sight)
.fn:        ld hl, TT_MAP
            call tt_row
            inc b
            ld a, b
            cp TT_FN1
            jr nz, .fn
            xor a                           ; the slide
.sl:        ld [ti_k], a
            call tt_frame
            call wait_frame
            ld a, [ti_t]
            ldh [rWX], a
            ld a, [ti_k]
            inc a
            cp TT_N
            jr c, .sl
            ld b, TT_FR0                    ; FINAL onto the map, then the sprites off
.fr:        ld hl, TT_MAP
            call tt_row
            inc b
            ld a, b
            cp TT_FR1
            jr nz, .fr
            ld hl, oam_buf + 32
            ld b, 24
.hs:        ld [hl], 0
            inc hl
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .hs
            ld a, 167
            ldh [rWX], a
            ld a, $83                       ; (the menus' LCDC: 8 x 8 sprites for the hand)
            ld [vb_lcdc], a
            call wait_frame
            ld b, TT_UL                     ; the underline, a cell a frame
            ld hl, TT_MAP
            push bc
            call tt_row0
            pop bc
            ld hl, $9800 + 32 * TT_UL
            ld de, ti_sl
            ld c, 20
.ul:        ld a, [de]
            ld b, a
            call ti_put1
            inc hl
            inc de
            push bc
            push de
            push hl
            call wait_frame
            pop hl
            pop de
            pop bc
            dec c
            jr nz, .ul
            call tt_scan
            ld b, TT_CP
            ld hl, TT_MAP
            call tt_row
            call tt_mrows
            ld a, [tt_ok]                   ; the hand: Continue when there is something
            and a
            jr z, .k
            ld a, 1
.k:         ld [tt_k], a
; the menu: New Game, Continue (greyed with nothing to continue), and one further down a page with
; Extras alone (docs/gb-title-screen.md "Extras"); A / START picks -> A = tt_k
tt_menu:
.mh:        call tt_hand
.ml:        call wait_frame
            ld a, [pad_new]
            ld b, a
            and PAD_A | PAD_START
            jr nz, .go
            ld a, [tt_ok]                   ; C = the last choice on the first page
            and a
            jr z, .c
            ld a, 1
.c:         ld c, a
            ld a, [tt_k]
            bit 7, b
            jr nz, .dn
            bit 6, b
            jr z, .ml
            cp 2                            ; up: from Extras back to the first page's last
            jr z, .up2
            and a
            jr z, .ml
            dec a
            jr .mv
.up2:       ld a, c
            ld [tt_k], a
            call tt_mrows
            jr .snd
.dn:        cp 2                            ; down: past the last choice, the Extras page
            jr z, .ml
            cp c
            jr z, .dn2
            inc a
            jr .mv
.dn2:       ld a, 2
            ld [tt_k], a
            call tt_xrows
            jr .snd
.mv:        ld [tt_k], a
.snd:       ld a, SFX_MOVE
            call sfx_play
            jr .mh
.go:        ld a, SFX_OK
            call sfx_play
            FAR UI_BANK, fade_out
            ld b, $FF
            FAR UI_BANK, hand_at
            call wait_frame
            call ti_loffd                   ; (the Color: the LCD stays on, black: no white frames)
            ld hl, ti_pal
            ld de, pal_buf
            ld bc, 8
            call memcpy
            ld hl, tsum                     ; (the menus' screen tiles hold the title's now)
            ld bc, 2 * T_PRIV
            xor a
            call memset
            xor a
            ld [scr_quiet], a               ; (the next screen fades in)
            ld a, [tt_k]
            ret
; something to continue (a file or a suspend point) -> tt_ok; the cartridge's Extras record brought up
; to date (best.s gx_sync)
tt_scan:    FAR UI_BANK, sv_scan
            ld c, 0
            ld hl, SV_SUMMARY
            ld b, 4
.f:         ld a, [hl]
            cp 1
            jr nz, .f1
            inc c
.f1:        ld de, 64
            add hl, de
            dec b
            jr nz, .f
            push bc
            FAR UI_BANK, sus_check
            pop bc
            jr nc, .ns
            inc c
.ns:        ld a, c
            ld [tt_ok], a
            FAR BEST_BANK, gx_sync
            ret
; the menu's rows: New Game / Continue (Continue greyed with nothing to continue)
tt_mrows:   ld b, TT_MN0
.mn:        ld hl, TT_MAP
            ld a, b
            cp TT_CROW
            jr nz, .mr
            ld a, [tt_ok]
            and a
            jr nz, .mr
            ld hl, TT_CGREY - 20 * TT_CROW  ; (greyed: nothing to continue)
.mr:        call tt_row
            inc b
            ld a, b
            cp TT_MN1
            jr nz, .mn
            ret
; the prologue's song (FF2's song 1, 0E/B906) unless it is playing (asked again it would stop)
tt_song:    ld a, [MW + $25]
            cp 1
            ret z
            ld a, $41
            ld [MZ + $E0], a
            ret
; the menu's rows with Extras alone
tt_xrows:   ld b, TT_MN0
.l:         ld hl, TT_XM - 20 * TT_MN0
            call tt_row
            inc b
            ld a, b
            cp TT_MN1
            jr nz, .l
            ret
; back from Extras: the finished title drawn at once (no slide) and faded in, the Extras page, the
; title's song again if the Sound Test changed it
t_tback:    FAR UI_BANK, fade_out
            ld b, $FF
            FAR UI_BANK, hand_at
            call wait_frame
            ld hl, pal_buf                  ; (the menus' palette 0, put back after the title)
            ld de, ti_pal
            ld bc, 8
            call memcpy
            call ti_loffd                   ; (the Color: the LCD stays on, black)
            xor a
            ld [gr_cur], a
            ld [gr_next], a                 ; (the LCD switched on takes it: none here)
            ld [menu_snd], a
            ldh [rSCX], a
            ldh [rSCY], a
            ld [scx_v], a
            ld [scy_v], a
            ld hl, oam_buf                  ; (no sprites but the hand)
            ld bc, 160
            xor a
            call memset
            ldh a, [is_cgb]                 ; (the Color: attributes all palette 0)
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $400
            xor a
            call vram_set
            xor a
            ldh [rVBK], a
.nc:        call tt_load
            ld hl, TT_MAP
            call tt_map
            call tt_scan
            call tt_xrows
            call tt_pal
            ld a, 4
            ld [fade_lv], a
            ld a, %00110101                 ; (index 0 light grey on the title: the greyed Continue and
            ld [dmg_b0], a                  ;   the (c) line, dark grey on black, unreadable unlit)
            call sgb_menu
            call pal_upd
            call pal_send
            ld a, 167
            ldh [rWX], a
            ld a, $83                       ; LCD on (the menus' LCDC: the hand's 8 x 8 sprites)
            ldh [rLCDC], a
            call tt_song
            ld a, 2
            ld [tt_k], a
            call tt_hand
            ld a, 3                         ; fade in
.fi:        call tt_lv
            dec a
            cp $FF
            jr nz, .fi
            jp tt_menu
; row B of the map at HL (bank TT_BANK) -> ti_sl (20 bytes)
tt_row0:    ld h, 0
            ld l, b
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, TT_MAP
            add hl, de
            ld de, ti_sl
            ld bc, 20
            ld a, TT_BANK
            jp far_copy
; the slide's frame ti_k: FINAL's sprites at its x, the scroll, WX for the window (-> ti_t)
tt_frame:   ld a, [ti_k]
            ld e, a
            ld d, 0
            ld hl, TT_SLX
            add hl, de
            ld a, TT_BANK
            call far_byte
            ld c, a                         ; FINAL's x
            ld hl, oam_buf + 32
            ld b, 0
.s:         ld a, b
            and $F8
            add a, a
            add a, TT_SPY + 16
            ld [hl+], a
            ld a, b
            and 7
            add a, a
            add a, a
            add a, a
            add a, c
            add a, 8
            jr nc, .x
            xor a
.x:         ld [hl+], a
            ld a, b
            add a, a
            add a, 4
            ld [hl+], a
            xor a
            ld [hl+], a
            inc b
            ld a, b
            cp 24
            jr nz, .s
            ld a, [ti_k]
            ld e, a
            ld d, 0
            ld hl, TT_SLD
            add hl, de
            ld a, TT_BANK
            call far_byte
            ld [scx_v], a
            ld b, a                         ; the wrapped copy shows from x = FANX + 256 - d
            ld a, TT_FANX + 96
            cp b
            ld a, 167
            jr nc, .w
            ld a, low(TT_FANX + 263)
            sub b
.w:         ld [ti_t], a
            ret
; the hand beside New Game / Continue / Extras
tt_hand:    ld a, [tt_k]
            and a
            ld bc, (TT_NX - 18) * 256 + TT_NY - 4
            jr z, .h
            dec a
            ld bc, (TT_CX - 18) * 256 + TT_CY - 4
            jr z, .h
            ld bc, (TT_XX - 18) * 256 + TT_XY - 4
.h:         FAR UI_BANK, hand_at
            ret

; the LCD off in V-Blank (Lot Check); ti_loffd: not on the Color (an LCD that is off is white there:
; the loads after it run with the LCD on, behind black palettes)
ti_loffd:    ldh a, [is_cgb]
            and a
            ret nz
ti_loff:     ldh a, [rLCDC]
            bit 7, a
            ret z
            di
.w:         ldh a, [rLY]
            cp 145
            jr c, .w
            xor a
            ldh [rLCDC], a
            ei
            ret

; the intro's screen: blue everywhere (tile 0: colour 2), BG only, FF2's colours (0 grey $00, 1 light
; grey $10, 2 blue $02, 3 white $30; the plain Game Boy black, the Super Game Boy the menus' blue)
ti_iscr:     ldh a, [rLCDC]                  ; (on: after the SquareSoft screen, faded out)
            bit 7, a
            jr z, .off
            call ti_cls
            ld hl, t_pal
            ld de, pal_buf
            ld bc, 8
            call memcpy
            xor a
            ld [fade_lv], a
            call pal_upd
            jp wait_vbl
.off:       xor a
            ld [gr_cur], a
            ld hl, t_pal
            ld de, pal_buf
            ld bc, 8
            call memcpy
            ld hl, $9000
            ld b, 8
.t:         xor a
            ld [hl+], a
            dec a
            ld [hl+], a
            dec b
            jr nz, .t
            ld hl, $9800
            ld bc, $400
            xor a
            call memset
            ldh a, [is_cgb]
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $400
            xor a
            call memset
            xor a
            ldh [rVBK], a
.nc:        xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ld [fade_lv], a
            ld a, %00110110
            ld [dmg_b0], a
            call sgb_menu
            call pal_upd
            call pal_send                   ; (the LCD off: now)
            ld a, $81                       ; LCD on, tiles in $8800 mode, map $9800, BG only
            ldh [rLCDC], a
            ret

; A = tile id -> HL = its address ($8800 mode)
ti_tadr:     ld l, a
            ld h, 0
            bit 7, a
            jr z, .p
            dec h
.p:         add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $90
            ld h, a
            ret
; tile A <- the 16 bytes at HL
ti_tput:     push hl
            call ti_tadr
            ld d, h
            ld e, l
            pop hl
            ld bc, 16
            jp vram_copy
; B into the map at HL (in drawing's gaps)
ti_put1:     di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld [hl], b
            ei
            ret
; tile A from ti_p to the row's column 20
ti_rest:     ld b, a
            ld a, [ti_p]
            ld l, a
            ld a, [ti_p + 1]
            ld h, a
.l:         ld a, l
            and 31
            cp 20
            ret nc
            call ti_put1
            inc hl
            jr .l
; the whole screen blue again
ti_cls:      ld hl, $9800
            ld c, 18
.r:         ld a, l
            ld [ti_p], a
            ld a, h
            ld [ti_p + 1], a
            push bc
            push hl
            xor a
            call ti_rest
            pop hl
            ld bc, 32
            add hl, bc
            pop bc
            dec c
            jr nz, .r
            ret
; C = row, B = column -> ti_p
ti_at:       ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, b
            add a, l
            ld [ti_p], a
            ld a, h
            adc a, $98
            ld [ti_p + 1], a
            ret
ti_blk16:    db 0, $FF, 0, $FF, 0, $FF, 0, $FF, 0, $FF, 0, $FF, 0, $FF, 0, $FF

; ---- the splash (0F/F476): its letters (tiles 2 on), its lines; held 540 frames or until a button
ti_credits:  ld hl, t_crt
            ld a, [hl+]
            ld b, a
            ld a, 2
.lt:        push af
            push bc
            call ti_tput                     ; (HL past the tile)
            pop bc
            pop af
            inc a
            dec b
            jr nz, .lt
            ld hl, t_crx
.line:      ld a, [hl+]
            cp $FF
            jr z, .hold
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld [ti_k], a
            push hl
            call ti_at
            ld hl, ti_blk16                  ; (a line starts from the blue: 0F/F587)
            ld de, ti_prev
            ld bc, 16
            call memcpy
            pop hl
.ch:        ld a, [hl+]
            push hl
            call ti_type
            pop hl
            ld a, [ti_k]
            dec a
            ld [ti_k], a
            jr nz, .ch
            push hl
            call ti_wf                 ; (0F/F562: the rest of the row blue)
            xor a
            call ti_rest
            pop hl
            jr .line
.hold:      ld bc, 540                      ; (0F/F534: until a button or a while)
.hw:        push bc
            call ti_wf
            pop bc
            ld a, [pad_new]
            and a
            ret nz
            dec bc
            ld a, b
            or c
            jr nz, .hw
            ret

; A = a letter's tile (0: a space): it rolls into its cell over 4 frames (0F/F59F)
ti_type:     push af
            and a
            ld hl, ti_blk16
            jr z, .g
            sub 2
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, t_crt + 1
            add hl, de
.g:         ld a, l
            ld [ti_cur], a
            ld a, h
            ld [ti_cur + 1], a
            call ti_wf
            ld a, 1                         ; the rest of the row: the rolling tile (0F/F5E3)
            call ti_rest
            ld c, 2                         ; four steps of two rows (0F/F5F5)
.s:         push bc
            call ti_roll
            call ti_wf
            ld hl, ti_sl
            ld a, 1
            call ti_tput
            pop bc
            inc c
            inc c
            ld a, c
            cp 10
            jr nz, .s
            call ti_wf                 ; the letter's own tile in its cell (0F/F651)
            pop af
            ld b, a
            ld a, [ti_p]
            ld l, a
            ld a, [ti_p + 1]
            ld h, a
            call ti_put1
            inc hl
            ld a, l
            ld [ti_p], a
            ld a, h
            ld [ti_p + 1], a
            ld a, [ti_cur]                  ; (the next letter pushes this one down)
            ld l, a
            ld a, [ti_cur + 1]
            ld h, a
            ld de, ti_prev
            ld bc, 16
            jp memcpy
; ti_sl: the letter's last C rows over the previous tile's first 8 - C (C = 2, 4, 6, 8)
ti_roll:     push bc
            ld a, [ti_cur]
            ld l, a
            ld a, [ti_cur + 1]
            ld h, a
            ld a, 8
            sub c
            add a, a
            add a, l
            ld l, a
            jr nc, .a
            inc h
.a:         ld de, ti_sl
            ld a, c
            add a, a
            ld b, a
.c1:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c1
            pop bc
            ld a, 8
            sub c
            ret z
            add a, a
            ld b, a
            ld hl, ti_prev
.c2:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c2
            ret

; ---- the prophecy (0E/B890): a page's lines fade in two at a time; A shows the rest of the page at
; once, A on a whole page fades it out and turns to the next (the last: the title); START ends it
ti_proph:   ld a, $41                       ; (0E/B906: song 1)
            ld [MZ + $E0], a
            call ti_cls
            ld hl, t_prl
.pg:        call ti_ipage
            push hl
            xor a
.pair:      ld [ti_k], a
            ld c, 0                         ; grey, light grey, white (0E/B965: FF2's $00, $10,
            call ti_pfade                   ;   $20 / $30, 16 frames a level)
            jr c, .all
            ld c, 1
            call ti_pfade
            jr c, .all
            ld c, 3
            call ti_pfade
            jr c, .all
            ld a, [ti_k]
            add a, 2
            ld hl, ti_n
            cp [hl]
            jr c, .pair
            jr .hold
.all:       ld c, 3                         ; (A: the whole page at once)
            call ti_pset
.hold:      call ti_wf                      ; the page until A
            ld a, [pad_new]
            bit 0, a
            jr z, .hold
            ld a, SFX_MOVE
            call sfx_play
            ld c, 1
            call ti_pall
            ld c, 0
            call ti_pall
            ld c, 2
            call ti_pall
            call ti_cls
            pop hl
            ld a, [hl]
            and a
            jr nz, .pg
            ret

; lines ti_k, ti_k + 1 to level C, then 21 frames; carry: A was pressed
ti_pfade:   ld a, [ti_k]
            push bc
            call ti_lcode
            pop bc
            ld a, [ti_k]
            inc a
            ld hl, ti_n
            cp [hl]
            jr nc, .w
            call ti_lcode
.w:         ld b, 21
            jp ti_wait
; every line of the page to level C, then 6 frames (presses ignored)
ti_pall:    call ti_pset
            ld b, 6
            call ti_wait
            and a
            ret
; every line of the page to level C at once
ti_pset:    xor a
.l:         push af
            push bc
            call ti_lcode
            pop bc
            pop af
            inc a
            ld hl, ti_n
            cp [hl]
            jr c, .l
            ret
; B frames (0: 256); carry when A is pressed (START: the end, ti_wf)
ti_wait:    push bc
            call ti_wf
            pop bc
            ld a, [pad_new]
            bit 0, a
            jr nz, .a
            dec b
            jr nz, ti_wait
            and a
            ret
.a:         scf
            ret
; a frame; START ends the start's story at once (the title next)
ti_wf:      call wait_frame
            ld a, [pad_new]
            bit 3, a
            ret z
            jp ti_iend
; line A (C = 0 grey, 1 light grey, 2 hidden, 3 white): its cells drawn in that colour on the blue
ti_lcode:    add a, a
            add a, a
            add a, low(ti_ln)
            ld l, a
            ld a, 0
            adc a, high(ti_ln)
            ld h, a
            ld a, [hl+]
            ld [ti_t], a                    ; first tile
            ld a, [hl+]
            ld b, a                         ; cells
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; their bits
.cell:      push bc
            ld de, ti_buf
            ld b, 8
.r:         ld a, [hl+]
            push hl
            ld h, a                         ; H = the row's bits
            xor a
            bit 0, c
            jr z, .p0
            ld a, h
.p0:        ld [de], a
            inc de
            ld a, $FF
            bit 1, c
            jr nz, .p1
            ld a, h
            cpl
.p1:        ld [de], a
            inc de
            pop hl
            dec b
            jr nz, .r
            push hl
            ld hl, ti_buf
            ld a, [ti_t]
            push af
            call ti_tput
            pop af
            inc a
            ld [ti_t], a
            pop hl
            pop bc
            dec b
            jr nz, .cell
            ret
; the page at HL: its lines' tiles hidden, the map, ti_ln / ti_n; HL past it
ti_ipage:     ld a, [hl+]
            ld [ti_n], a
            ld b, a
            ld de, ti_ln
            ld a, 1
            ld [ti_t], a                    ; (tiles from 1)
.l:         push bc
            ld a, [hl+]                     ; row, column, cells
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            push af
            push hl
            push de
            call ti_at
            pop de
            pop hl
            pop af
            ld b, a
            ld a, [ti_t]                    ; ti_ln: first tile, cells, bits
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            push de
.c:         push bc                         ; each cell: hidden, then mapped
            push hl
            ld hl, ti_blk16
            ld a, [ti_t]
            call ti_tput
            ld a, [ti_t]
            ld b, a
            inc a
            ld [ti_t], a
            ld a, [ti_p]
            ld l, a
            ld a, [ti_p + 1]
            ld h, a
            call ti_put1
            inc hl
            ld a, l
            ld [ti_p], a
            ld a, h
            ld [ti_p + 1], a
            pop hl
            ld bc, 8
            add hl, bc
            pop bc
            dec b
            jr nz, .c
            pop de
            pop bc
            dec b
            jr nz, .l
            ret

; HL = a text in this bank, B, C, A as tx: copied to RAM, then shown; HL past its 0
t_tx:       push af
            ld de, bs_line
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            pop af
            push hl
            ld hl, bs_line
            FAR UI_BANK, tx
            pop hl
            ret

; ---- the ending (event $E7, 0F/F34D): the epilogue (0E/BAAF: the script's text, two pages, each
; held half of FF2's time, 0F/F3B0), the staff credits (0E/B9DE: 18 pages from the user's ROM, each
; pair with the portrait FF2 shows then, 0E/BA6B), THE END (0E/BA30) to the end. Never returns
t_ending:   ld sp, $E000
            FAR UI_BANK, ui_restore
            ld hl, t_epi                    ; the epilogue
.pg:        ld a, [hl]
            cp $FE
            jr z, .cred
            push hl
            call t_page
            pop hl
            call t_lines
            push hl
            call t_show
            ld de, 464
            call t_wait
            pop hl
            jr .pg
.cred:      xor a                           ; the credits: page k, portrait k / 2
            ld [t_k], a
            ld hl, t_cred
.cl:        push hl
            call t_page
            ld a, [t_k]
            srl a
            ld b, 8
            ld c, 3
            FAR UI_BANK, portrait
            pop hl
            ld c, 9
            ld a, [hl+]                     ; (the heading: gold)
            ld b, a
            ld a, S_GOLD
            call t_tx
            ld c, 11
            ld a, [hl+]
            ld b, a
            ld a, S_WHITE
            call t_tx
            push hl
            call t_show
            ld de, 448
            call t_wait
            pop hl
            ld a, [t_k]
            inc a
            ld [t_k], a
            cp 18
            jr c, .cl
            call t_page                     ; THE END (the ROM's letters)
            ld hl, t_thend
            ld a, [hl+]
            ld b, a
            ld c, 8
            ld a, S_GOLD
            call t_tx
            call t_show
.end:       call wait_frame
            jr .end
t_dash:     db @"-", 0
t_pkw:      db @"Whose party?", 0
t_span:     db @"MMMMMMMMMM", 0
t_sel0:     db @"SELECT: a b c", 0
t_sel1:     db @"SELECT: A B C", 0
; ---- boot (Lot Check; owner, 2026-12-08: never a dead end): the saves, suspend point and the field's
; map stack are in cartridge RAM bank 0; banks 1-3 only hold caches that make screens faster (1 the
; field kept through the menus, 2 the main menu's snapshot and the battle windows, 3 the gradient
; lists). The header asks for 32 KB (MBC5, as FF1), but a Game Pak (a flash cart, a clone) may give
; fewer banks, and then the higher numbers reach the lower banks again: a cache written there would
; overwrite the saves. So the banks are counted: each one's byte at $BFFF kept (bs_line: free at
; boot), a marker written to banks 3, 2, 1, 0 in that order, read back from bank 0 up: ram_nb = the
; banks before the first that does not hold its own marker (a bank that comes back as a lower one
; shows that lower bank's marker); the bytes put back. A cache whose bank is missing is left out (the
; screens are drawn as they were before it). RAM on only during the count. No RAM at all (ram_nb 0):
; a message that the game cannot be saved, then the game (A Button)
t_ramchk:   ld a, $0A
            ld [$0000], a
            ld hl, bs_line
            ld c, 0
.sv:        ld a, c
            ld [$4000], a
            ld a, [$BFFF]
            ld [hl+], a
            inc c
            ld a, c
            cp 4
            jr nz, .sv
            ld c, 3
.wr:        ld a, c
            ld [$4000], a
            add a, $A5
            ld [$BFFF], a
            dec c
            bit 7, c
            jr z, .wr
            ld c, 0                         ; C = banks that hold their own marker
.vf:        ld a, c
            ld [$4000], a
            add a, $A5
            ld e, a
            ld a, [$BFFF]
            cp e
            jr nz, .nb
            inc c
            ld a, c
            cp 4
            jr nz, .vf
.nb:        ld a, c
            ld [ram_nb], a
            ld hl, bs_line                  ; (the bytes back: only the banks that are really there)
            ld b, c
            ld c, 0
            inc b
.rs:        dec b
            jr z, .rd
            ld a, c
            ld [$4000], a
            ld a, [hl+]
            ld [$BFFF], a
            inc c
            jr .rs
.rd:        xor a
            ld [$4000], a
            ld [$0000], a
            ld a, [ram_nb]
            and a
            ret nz
            FAR UI_BANK, scr_new            ; no RAM: say so, then play on (A Button)
            ld bc, 0 * 256 + 3
            ld de, 20 * 256 + 12
            FAR UI_BANK, win
            ld hl, t_rambad
            ld b, 16
            ld c, 5
.ln:        ld a, [hl]
            and a
            jr z, .sh
            push bc
            ld a, S_WHITE
            call t_tx
            pop bc
            inc c
            jr .ln
.sh:        call t_show
.wa:        call wait_frame
            ld a, [pad_new]
            and PAD_A | PAD_START
            jr z, .wa
            ret
t_rambad:   db @"This Game Pak has no", 0
            db @"save memory, so the", 0
            db @"game cannot be saved.", 0
            db @" ", 0
            db @"Press the A Button", 0
            db @"to play anyway.", 0
            db 0
t_susq:     db @"Continue from the", 0
            db @"suspend point?", 0
; a full-screen window
t_page:     FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 18
            FAR UI_BANK, win
            ret
; HL = a page (first row, lines x / letters / 0, $FF): drawn; HL past it
t_lines:    ld a, [hl+]
            ld c, a
.ln:        ld a, [hl]
            cp $FF
            jr z, .x
            ld b, a
            inc hl
            push bc
            ld a, S_WHITE
            call t_tx
            pop bc
            inc c
            jr .ln
.x:         inc hl
            ret
; DE frames
t_wait:     push de
            call wait_frame
            pop de
            dec de
            ld a, d
            or e
            jr nz, t_wait
            ret

; ---- a loaded file's impossible records mended, silently (FF1's rule, FF2's limits): max HP up to
; 9999 and max MP up to 999 (FF2's caps), HP / MP no more than their maximum, a dead member at 0 HP,
; a present member at 0 HP dead (FF2 marks the dead at 0 HP); without the Konami Code's mark the LCD
; colours Default (FF1's rule: the option is hidden then)
rec_mend:   FAR BEST_BANK, gx_apply         ; (the cartridge's record: monsters met, codes, ...)
            ld a, [CF_CODE]
            bit 6, a
            jr nz, .lc
            xor a
            ld [CF_LCD], a
.lc:        xor a
.m:         push af
            rrca
            rrca
            ld e, a                         ; E = 64 k
            ld l, a
            ld a, l
            add a, $35
            ld l, a
            ld h, high(save_page + $235)
            bit 7, [hl]                     ; (absent)
            jr nz, .n
            ld h, high(save_page + $100)
            ld a, e
            add a, 10
            ld l, a
            ld bc, 9999
            call .cap
            ld a, e
            add a, 14
            ld l, a
            ld bc, 999
            call .cap
            ld a, e
            add a, 8
            ld l, a
            call .cur                       ; HP
            ld a, e
            add a, 12
            ld l, a
            call .cur                       ; MP
            ld a, e
            inc a
            ld l, a
            bit 7, [hl]
            ld a, e
            jr z, .alive
            add a, 8                        ; dead: HP 0
            ld l, a
            xor a
            ld [hl+], a
            ld [hl], a
            jr .n
.alive:     add a, 8
            ld l, a
            ld a, [hl+]
            or [hl]
            jr nz, .n
            ld l, e                         ; 0 HP: dead
            inc l
            set 7, [hl]
.n:         pop af
            inc a
            cp 4
            jr nz, .m
            ret
; [HL] (16 bits) no more than BC
.cap:       ld a, [hl+]
            ld d, [hl]
            sub c
            ld a, d
            sbc a, b
            ret c                           ; (below)
            ld [hl], b
            dec hl
            ld [hl], c
            ret
; [HL] (current, 16 bits) no more than [HL + 2] (its maximum)
.cur:       push de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, c                         ; max - current < 0?
            sub e
            ld a, b
            sbc a, d
            jr nc, .ok
            dec hl
            dec hl
            ld [hl], b
            dec hl
            ld [hl], c
.ok:        pop de
            ret

t_defs:     dw t_d0, t_d1, t_d2, t_d3        ; (Start in the name entry: the heroes' names)
t_d0:       db @"Firion", 0
t_d1:       db @"Maria", 0
t_d2:       db @"Guy", 0
t_d3:       db @"Leon", 0

; ---- the file screen on the Color: each saved file's window (rows 3 k .. 3 k + 3) in its own palette
; (BG 1, 3, 4, 5: the portraits' slots, free here): the menus' colours with the file's window colour
; (Config, kept in the file; FF2's blue when never set). Empty or damaged files keep the screen's.
t_fcol:     ldh a, [is_cgb]
            and a
            ret z
            ld hl, str_buf + 12             ; (no file palettes yet)
            ld b, 4
            xor a
.cl:        ld [hl+], a
            dec b
            jr nz, .cl
.f:         ld [t_pg], a
            ld l, a                         ; the summary
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, SV_SUMMARY
            add hl, de
            ld a, [hl]
            cp 1
            jr nz, .n
            ld de, SVS_COL
            add hl, de
            ld a, [hl+]                     ; flags: bit 7 a colour set
            bit 7, a
            ld d, CF_DEF_R
            ld e, CF_DEF_G
            ld c, CF_DEF_B
            jr z, .dc
            ld d, [hl]
            inc hl
            ld e, [hl]
            inc hl
            ld c, [hl]
.dc:        push de                         ; (the file's channels kept for its gradient: str_buf
            push bc                         ;   + 3 x file, flag at str_buf + 12 + file; not the
            ld a, [t_pg]                    ;   dialogue's buffers: they share the screen's rows)
            ld l, a
            ld h, 0
            push hl
            ld de, str_buf + 12
            add hl, de
            ld [hl], 1
            pop hl
            ld b, h
            ld c, l
            add hl, hl
            add hl, bc
            ld bc, str_buf
            add hl, bc
            pop bc
            pop de
            ld [hl], d
            inc hl
            ld [hl], e
            inc hl
            ld [hl], c
            ld a, e                         ; RGB555: r | g << 5, g >> 3 | b << 2
            swap a
            rlca
            and $E0
            or d
            ld [t_pc], a                    ; (low)
            ld a, e
            srl a
            srl a
            srl a
            ld b, a
            ld a, c
            add a, a
            add a, a
            or b
            ld b, a                         ; (high)
            call .pal                       ; HL = the palette's colours
            ld a, [pal_buf]                 ; the menus' outside, grey, (window), white
            ld [hl+], a
            ld a, [pal_buf + 1]
            ld [hl+], a
            ld a, [pal_buf + 2]
            ld [hl+], a
            ld a, [pal_buf + 3]
            ld [hl+], a
            ld a, [t_pc]
            ld [hl+], a
            ld [hl], b
            inc hl
            ld a, [pal_buf + 6]
            ld [hl+], a
            ld a, [pal_buf + 7]
            ld [hl], a
            ld a, [gr_next]                 ; (the gradient on: the files' colours go into its
            and a                           ;   list instead, t_fgrad; the cells keep the
            jr nz, .n                       ;   windows' palettes)
            ld a, [t_pg]                    ; its cells: rows 3 k .. 3 k + 3
            ld c, a
            add a, a
            add a, c
            ld c, a
            ld b, 4
.r:         push bc
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, sattr
            add hl, de
            call .pidx
            ld e, a
            ld b, 20
.c:         ld a, [hl]
            and $F8
            or e
            ld [hl+], a
            dec b
            jr nz, .c
            pop bc
            inc c
            dec b
            jr nz, .r
.n:         ld a, [t_pg]
            inc a
            cp 4
            jp nz, .f
            call t_fgrad
            jp pal_upd
.pal:       call .pidx                      ; -> HL = pal_buf + 8 x its palette
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, 0
            ld de, pal_buf
            add hl, de
            ret
.pidx:      push hl
            ld a, [t_pg]
            ld e, a
            ld d, 0
            ld hl, .ix
            add hl, de
            ld a, [hl]
            pop hl
            ret
.ix:        db 1, 3, 4, 5

; the gradient's line list (the screen being shown: gr_next) rewritten for the files' colours: a write
; of a window palette's colour 2 (group A 0 / 2, B 6 / 7) on the lines of a file's window in that group
; (file k: lines 24 k .. 24 k + 31) gets the file's colour at the same step of the ramp (the window
; colour down to a third: v = c - (c - c / 3) x step / 31 per channel, as grad.s makes it). The files
; keep the windows' palettes: their lines tell them apart (adjacent windows are in different groups)
t_fgrad:    ld a, [gr_next]
            and a
            ret z
            ld h, a
            ld l, 0
            xor a
            ld [t_p], a                     ; (the line)
            ld b, [hl]                      ; line 0's writes
            inc hl
            call .ents
.ln:        ld a, [hl+]                     ; then entries: line - 1, count, writes; $FF the end
            cp $FF
            ret z
            inc a
            ld [t_p], a
            ld b, [hl]
            inc hl
            call .ents
            jr .ln
.ents:      ld a, b
            and a
            ret z
.e:         push bc
            ld a, [hl+]                     ; BCPS
            ld c, a
            and 6
            cp 4                            ; (colour 2 only)
            jr nz, .sk
            ld a, c
            rrca
            rrca
            rrca
            and 7
            ld e, a                         ; the palette and the line -> the file
            push hl
            call .fk
            ld [t_pc], a
            cp 4
            jr nc, .skp
            ld e, a
            ld hl, str_buf + 12
            add hl, de
            ld a, [hl]
            pop hl
            and a
            jr z, .sk
            jr .us
.skp:       pop hl
            jr .sk
.us:
            call .step                      ; A = the ramp step of the colour at HL, carry: none
            jr c, .sk
            call .mk                        ; DE = the file's colour at that step
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            jr .nx
.sk:        inc hl
            inc hl
.nx:        pop bc
            dec b
            jr nz, .e
            ret
; HL = a colour (low, high) -> A = its index in gr_ramp (HL kept); carry: not found
.step:      push hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld hl, gr_ramp
            ld c, 0
.s:         ld a, [hl+]
            cp e
            jr nz, .s1
            ld a, [hl]
            cp d
            jr z, .sf
.s1:        inc hl
            inc c
            ld a, c
            cp 32
            jr nz, .s
            pop hl
            scf
            ret
.sf:        ld a, c
            pop hl
            and a
            ret
; A = step -> DE = the file colour (palette t_pc) at that step (HL kept)
.mk:        push hl
            ld [t_pg + 1], a
            ld a, [t_pc]
            ld l, a
            ld h, 0
            ld b, h
            ld c, l
            add hl, hl
            add hl, bc
            ld bc, str_buf
            add hl, bc
            ld a, [hl+]
            call .ch
            ld e, a                         ; red
            ld a, [hl+]
            call .ch
            ld d, a                         ; green
            ld a, [hl]
            call .ch
            ld c, a                         ; blue
            ld a, d                         ; pack: r | g << 5, g >> 3 | b << 2
            swap a
            rlca
            and $E0
            or e
            ld e, a
            ld a, d
            srl a
            srl a
            srl a
            ld d, a
            ld a, c
            add a, a
            add a, a
            or d
            ld d, a
            pop hl
            ret
; E = a palette, t_p = the line -> A = the file whose window it colours there (4 none)
.fk:        ld a, e
            ld d, 0
            and a
            jr z, .g
            cp 2
            jr z, .g
            inc d
            cp 6
            jr z, .g
            cp 7
            jr z, .g
            ld a, 4
            ret
.g:         push hl
            ld hl, gr_grp                   ; (windows 0-3: the files, drawn first)
            ld a, [t_p]
            ld c, 0
.k:         ld b, a                         ; B = line - 24 k
            cp 32
            jr nc, .nk
            ld a, [hl]
            cp d
            jr z, .fd
.nk:        ld a, b
            sub 24
            jr c, .no
            inc hl
            inc c
            ld b, a
            ld a, c
            cp 4
            ld a, b
            jr nz, .k
.no:        ld a, 4
            pop hl
            ret
.fd:        ld a, c
            pop hl
            ret
; A = a channel c -> c - (c - c / 3) x step / 31
.ch:        push hl
            push de
            ld e, a                         ; c
            ld b, 0                         ; c / 3
            ld c, a
.d3:        ld a, c
            sub 3
            jr c, .d3x
            ld c, a
            inc b
            jr .d3
.d3x:       ld a, e
            sub b
            ld d, a                         ; dd = c - c / 3
            ld a, [t_pg + 1]
            ld c, a
            ld hl, 0                        ; dd x step
            ld b, 0
.m:         ld a, c
            and a
            jr z, .md
            push de
            ld e, d
            ld d, 0
            add hl, de
            pop de
            dec c
            jr .m
.md:        ld b, 0                         ; / 31
.dv:        ld a, l
            sub 31
            ld c, a
            ld a, h
            sbc a, 0
            jr c, .dx
            ld h, a
            ld l, c
            inc b
            jr .dv
.dx:        ld a, e
            sub b
            jr nc, .ok
            xor a
.ok:        pop de
            pop hl
            ret
