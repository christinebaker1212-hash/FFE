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

section bank TITLE_BANK, $4000
; ==== from the boot
t_boot:     call t_prologue
            FAR UI_BANK, sus_check          ; a suspend point: continue from it?
            jr nc, t_menu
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
            xor a                           ; (Yes / No as the save menu's)
            ld [sv_yes], a
            FAR UI_BANK, sv_ynq
            jr nc, t_menu
            FAR UI_BANK, fade_out           ; (the gradient off, dark: as the menus leave)
            FAR UI_BANK, sus_load           ; the game as it was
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
t_ldraw:    FAR UI_BANK, scr_new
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
            ld hl, t_ngw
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
            call t_names
            ld hl, save_page + $1C2         ; the fourth's name is the guest's too ($6276)
            ld de, save_page + $276
            ld bc, 6
            call memcpy
            ld a, 1                         ; the intro battle ($7F)
            ld [f_on], a
            ld a, $7F
            FAR BTL_BANK, battle_go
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

; ---- the prologue (0E/B890; the script's text): a page at a time, faded in; A the next page, B ends
t_prologue: ld hl, t_prol
.pg:        ld a, [hl]
            cp $FE
            ret z
            push hl
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 18
            FAR UI_BANK, win
            pop hl
            ld a, [hl+]                     ; the page's first row
            ld c, a
.ln:        ld a, [hl]
            cp $FF
            jr z, .end
            ld b, a
            inc hl
            push bc
            ld a, S_WHITE
            call t_tx
            pop bc
            inc c
            jr .ln
.end:       inc hl
            push hl
            call t_show
            ld b, 0                         ; A or a while: the next page; B: no more
.w:         push bc
            call wait_frame
            pop bc
            ld a, [pad_new]
            bit 1, a
            jr nz, .skip
            bit 0, a
            jr nz, .nx
            dec b
            jr nz, .w
.nx:        pop hl
            jr .pg
.skip:      pop hl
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
t_span:     db @"MMMMMMMMMM", 0
t_sel0:     db @"SELECT: a b c", 0
t_sel1:     db @"SELECT: A B C", 0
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
; a present member at 0 HP dead (FF2 marks the dead at 0 HP)
rec_mend:   xor a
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
