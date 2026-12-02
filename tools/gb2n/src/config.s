; FF2 native engine: Config (bank 1). Our own code, FF1's Config with FF2's data: Battle Speed (FF2's
; message speed $601F, 0-7, shown 1-8: FF2 waits (7 - speed) x 16 frames per battle message, 0C/90EC),
; Cursor Memory, and on the Color the window colour (red, green, blue 0-31, seen at once) and the
; Gradient; Return to Default. Kept in the save's native part (ext_page: zero = the default).
; Up / down choose, left / right change (held: repeats), A on Return to Default, B back.

CF_DEF_R   = 1              ; FF2's window blue (8, 16, 144)
CF_DEF_G   = 2
CF_DEF_B   = 18

section wram, $D6D0
cf_k:       ds 1            ; row under the hand
cf_n:       ds 1            ; rows shown
cf_tab:     ds 2            ; the rows' option list
cf_o:       ds 1            ; option being drawn

; ext_page layout (shared with the other modules)
CF_FLAGS   = ext_page + 0   ; bit 0 cursor memory off, bit 1 gradient off, bit 7 window colour set
CF_WR      = ext_page + 1
CF_WG      = ext_page + 2
CF_WB      = ext_page + 3

section bank 1, $7A00
config_run: ld hl, cf_rows_c
            ld a, 10
            ld e, a
            ldh a, [is_cgb]
            and a
            jr nz, .c
            ld hl, cf_rows_d
            ld e, 5
.c:         ld a, [CF_CODE]                 ; (LCD colours only once the Konami Code is in: FF1)
            bit 6, a
            jr nz, .c2
            ld a, e
            cp 10
            jr nz, .c2
            ld hl, cf_rows_c9
            ld e, 9
.c2:        ld a, l
            ld [cf_tab], a
            ld a, h
            ld [cf_tab + 1], a
            ld a, e
            ld [cf_n], a
            ld a, [cf_k]
            cp e
            jr c, .k
            xor a
            ld [cf_k], a
.k:         call cf_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            ld a, b
            and PAD_UP | PAD_DOWN
            jr z, .lr
            ld a, [cf_n]
            ld c, a
            ld a, [cf_k]
            bit 7, b
            jr z, .nd
            inc a
            cp c
            jr c, .nd
            xor a
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, c
            dec a
.nu:        ld [cf_k], a
            call cf_hand
            jr .l
.lr:        call cf_id
            ld c, a
            cp 6
            jr z, .def
            ld a, b
            and PAD_LEFT | PAD_RIGHT
            jr z, .l
            ld a, c
            call cf_change                  ; B = buttons
            call cf_apply
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            call cf_draw
            jr .l
.def:       bit 0, b
            jr z, .l
            ld a, [CF_FLAGS]                ; window colour and gradient back (FF1's Return to
            and $05                         ;   Default); speeds, cursor memory, retarget stay
            ld [CF_FLAGS], a
            call cf_apply
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            call cf_draw
            jr .l

; A = the option under the hand
cf_id:      ld a, [cf_tab]
            ld l, a
            ld a, [cf_tab + 1]
            ld h, a
            ld a, [cf_k]
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl]
            ret

cf_rows_c:  db 0, 7, 8, 9, 1, 2, 3, 4, 5, 6
cf_rows_d:  db 0, 7, 8, 1, 6
cf_rows_c9: db 0, 7, 8, 1, 2, 3, 4, 5, 6
cf_ys9:     db 4, 5, 6, 8, 10, 11, 12, 14, 15
cf_ys:      db 4, 5, 6, 7, 9, 11, 12, 13, 15, 16   ; (the Color's rows: speeds, retarget and LCD
                                                ;   together, the window colour together)

; A = row k -> A = its screen row
cf_y:       ld e, a
            ld d, 0
            ld a, [cf_n]
            ld hl, cf_ys
            cp 10
            jr z, .t
            ld hl, cf_ys9
            cp 9
            jr z, .t
            ld a, e
            add a, a
            add a, 4
            ret
.t:
            add hl, de
            ld a, [hl]
            ret

; option A, left / right in B
cf_change:  and a
            jr nz, .n0
            ld hl, save_page + $1F          ; Battle Speed 0-7
            ld a, [hl]
            bit 5, b
            jr z, .s1
            and a
            ret z
            dec [hl]
            ret
.s1:        cp 7
            ret nc
            inc [hl]
            ret
.n0:        cp 1
            jr nz, .n1
            ld a, [CF_FLAGS]                ; Cursor Memory
            xor $01
            ld [CF_FLAGS], a
            ret
.n1:        cp 7
            jr nz, .n7
            ld a, [CF_TSPD]                 ; Text Speed: shown d = (v + 1) mod 5
            inc a
            cp 5
            jr c, .d
            xor a
.d:         bit 5, b
            jr z, .tr
            and a
            ret z
            dec a
            jr .ts
.tr:        cp 4
            ret nc
            inc a
.ts:        add a, 4                        ; v = (d + 4) mod 5
            cp 5
            jr c, .tv
            sub 5
.tv:        ld [CF_TSPD], a
            ret
.n7:        cp 8
            jr nz, .n8
            ld a, [CF_FLAGS]                ; Auto Retarget (bit 2: on)
            xor $04
            ld [CF_FLAGS], a
            ret
.n8:        cp 9
            jr nz, .n9
            ld a, [CF_LCD]                  ; LCD colours 0-2 (left / right)
            bit 5, b
            jr z, .lr
            and a
            ret z
            dec a
            jr .ls
.lr:        cp 2
            ret nc
            inc a
.ls:        ld [CF_LCD], a
            xor a                           ; (the gradient's ramp made again)
            ld [gr_rrgb + 3], a
            ret
.n9:        cp 5
            jr nz, .col
            ld a, [CF_FLAGS]                ; Gradient
            xor $02
            ld [CF_FLAGS], a
            ret
.col:       push af                         ; window red / green / blue
            call cf_rgb_set
            pop af
            sub 2
            ld e, a
            ld d, 0
            ld hl, CF_WR
            add hl, de
            ld a, [hl]
            bit 5, b
            jr z, .up
            and a
            ret z
            dec [hl]
            ret
.up:        cp 31
            ret nc
            inc [hl]
            ret

; the window colour made explicit (bit 7 of CF_FLAGS) before it is changed
cf_rgb_set: ld hl, CF_RWD                   ; (a colour chosen: the gold windows end)
            res 1, [hl]
            ld hl, CF_FLAGS
            bit 7, [hl]
            ret nz
            set 7, [hl]
            ld a, CF_DEF_R
            ld [CF_WR], a
            ld a, CF_DEF_G
            ld [CF_WG], a
            ld a, CF_DEF_B
            ld [CF_WB], a
            ret

; -> D, E, A = the window colour's red, green, blue
cf_rgb:     ld a, [CF_RWD]                  ; the Bestiary's gold windows (best.s GOLD_R/G/B)
            bit 1, a
            jr z, .c
            ld d, 14
            ld e, 10
            ld a, 1
            ret
.c:         ld a, [CF_FLAGS]
            bit 7, a
            jr nz, .s
            ld d, CF_DEF_R
            ld e, CF_DEF_G
            ld a, CF_DEF_B
            ret
.s:         ld a, [CF_WR]
            ld d, a
            ld a, [CF_WG]
            ld e, a
            ld a, [CF_WB]
            ret

; the window colour into the palettes (colour 2 of BG 0, 2-7), sent at the next V-Blank
cf_apply:   call cf_rgb                     ; RGB555: r | g << 5 | b << 10
            ld b, a                         ; (b)
            ld a, e
            swap a
            rlca                            ; g << 5 (low byte part)
            and $E0
            or d
            ld c, a                         ; low byte
            ld a, e
            srl a
            srl a
            srl a                           ; g >> 3
            ld e, a
            ld a, b
            add a, a
            add a, a
            or e
            ld b, a                         ; high byte
            ld hl, pal_buf + 4              ; colour 2 of every BG palette (windows, portraits)
            ld e, 8
.p:         ld [hl], c
            inc hl
            ld [hl], b
            dec hl
            ld a, l
            add a, 8
            ld l, a
            jr nc, .nc
            inc h
.nc:        dec e
            jr nz, .p
            jp pal_upd

; cursor memory off: every kept hand back to the top (the main menu calls it when it opens)
cur_reset:  ld a, [CF_FLAGS]
            bit 0, a
            ret z
            xor a
            ld [mm_cur], a
            ld [mm_mem], a
            ld [st_page], a
            ld [or_k], a
            ld [wd_k], a
            ld [eq_cur], a
            ld [cf_k], a
            ld [it_cur], a
            ld [it_top], a
            ld [mg_cur], a
            ld [mg_top], a
            ret

cf_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 3
            call win
            ld b, 0
            ld c, 3
            ld d, 20
            ld e, 15
            call win
            ld hl, cf_title
            ld b, 8
            ld c, 1
            ld a, S_GOLD
            call tx
            xor a
            ld [tmp + 3], a
.r:         ld a, [tmp + 3]                 ; row k at 4 + 2 k
            ld hl, cf_n
            cp [hl]
            jr z, .done
            ld e, a
            ld d, 0
            ld a, [cf_tab]
            ld l, a
            ld a, [cf_tab + 1]
            ld h, a
            add hl, de
            ld a, [hl]
            ld [cf_o], a
            ld hl, cf_lbls                  ; label A
            and a
            jr z, .lf
            ld b, a
.ls:        ld a, [hl+]
            and a
            jr nz, .ls
            dec b
            jr nz, .ls
.lf:        push hl
            ld a, [tmp + 3]
            call cf_y
            pop hl
            ld c, a
            ld b, 20
            ld a, S_WHITE
            push bc
            call tx
            pop bc
            ld a, [cf_o]
            call cf_val
            ld hl, tmp + 3
            inc [hl]
            jr .r
.done:      call scr_show
            ; fall through
cf_hand:    ld a, [cf_k]
            call cf_y
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 2
            jp hand_at

; option A's value, right-aligned at pixel 150 on row C
cf_val:     cp 7
            jr nz, .nt
            ld a, [CF_TSPD]                 ; Text Speed: the word for d = (v + 1) mod 5
            inc a
            cp 5
            jr c, .tw
            xor a
.tw:        ld hl, cf_spd
            and a
            jr z, .w
            ld e, a
.ts:        ld a, [hl+]
            and a
            jr nz, .ts
            dec e
            jr nz, .ts
            jr .w
.nt:        cp 9
            jr nz, .nt9
            ld a, [CF_LCD]                  ; (LCD colours: the mode's word)
            ld hl, cf_lcd
            and a
            jr z, .w
            ld e, a
.lk:        ld a, [hl+]
            and a
            jr nz, .lk
            dec e
            jr nz, .lk
            jp .w
.nt9:       cp 8
            jr nz, .nt2
            ld a, [CF_FLAGS]                ; (Auto Retarget: on when bit 2 is set)
            bit 2, a
            ld hl, cf_off
            jr z, .w
            ld hl, cf_on
            jr .w
.nt2:       and a
            jr nz, .n0
            ld a, [save_page + $1F]
            inc a
            jr .num
.n0:        cp 1
            jr nz, .n1
            ld a, [CF_FLAGS]
            bit 0, a
            jr .onoff
.n1:        cp 5
            jr nz, .n5
            ld a, [CF_FLAGS]
            bit 1, a
.onoff:     ld hl, cf_on
            jr z, .w
            ld hl, cf_off
.w:         ld b, 150
            ld a, S_DIM | S_RIGHT
            jp tx
.n5:        cp 6
            ret z
            push bc
            ld l, a                         ; window red / green / blue
            call cf_rgb
            ld h, a
            ld a, l
            cp 2
            ld a, d
            jr z, .v
            ld a, l
            cp 3
            ld a, e
            jr z, .v
            ld a, h
.v:         pop bc
.num:       ld l, a
            ld h, 0
            ld b, 150
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_num

cf_title:   db @"Config", 0
cf_lbls:    db @"Battle speed", 0
            db @"Cursor memory", 0
            db @"Window red", 0
            db @"Window green", 0
            db @"Window blue", 0
            db @"Gradient", 0
            db @"Return to Default", 0
            db @"Text speed", 0
            db @"Auto retarget", 0
            db @"LCD colours", 0
cf_lcd:     db @"Default", 0, @"GBC", 0, @"GBA", 0
cf_spd:     db @"Slow", 0, @"Normal", 0, @"Fast", 0, @"Faster", 0, @"Instant", 0
cf_on:      db @"On", 0
cf_off:     db @"Off", 0
