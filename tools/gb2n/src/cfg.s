; FF2 native engine: Config's pages (bank CFG_BANK; bank 1's routines by FAR). Our own code: FF1's
; Config on its latest branch (owner, 2026-12-05: "identical to its appearance in FF1"): a header window
; with the page's name in gold, the body with one setting a row from row 5, values at the right; Config
; holds Battle Speed, Text Speed, Volume and the pages Controls (B Dash, Cursor, Auto Retarget), Window
; (the Color: Window Red / Green / Blue, Gradient, LCD once the Konami Code is in, Return to Default) and
; Game (once the Sound Test code is in: Gil, Growth, No Encounters; FF1's Game page holds Modern MP and
; its codes, FF2 has no MP charges). A or Right opens a page, B goes back to Config with the hand on it,
; B on Config leaves. Up / down choose, left / right change (held: repeats), A on Return to Default.
; FF2's data: Battle Speed is FF2's message speed $601F (0-7, shown 1-8); the codes are CF_CODE's.

O_BSPD     = 0
O_TSPD     = 1
O_VOL      = 2
O_DASH     = 3
O_CUR      = 4
O_RET      = 5
O_WR       = 6              ; (red, green, blue: CF_WR + id - O_WR)
O_GRAD     = 9
O_LCD      = 10
O_GIL      = 11
O_GROW     = 12
O_ENC      = 13
O_PCTL     = 14             ; the pages (Controls, Window, Game: page id - O_PCTL + 1)
O_DEF      = 17             ; Return to Default

section bank CFG_BANK, $4000
config_go:  xor a
            ld [cf_pg], a
            ld [scr_quiet], a
            call cf_mk
            call cf_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            jr z, .nb
            ld a, [cf_pg]                   ; B: a page back to Config, Config leaves
            and a
            ret z
            call cf_back
            jr .l
.nb:        ld a, b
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
            cp O_DEF
            jr z, .def
            cp O_PCTL
            jr nc, .pg
            ld c, a
            ld a, b
            and PAD_LEFT | PAD_RIGHT
            jr z, .l
            ld a, c
            call cf_change                  ; B = buttons
            FAR UI_BANK, cf_apply
            call cf_redraw
            jr .l
.pg:        ld c, a
            ld a, b
            and PAD_A | PAD_RIGHT
            jr z, .l
            ld a, c                         ; a page opened: its first row
            sub O_PCTL - 1
            ld [cf_pg], a
            xor a
            ld [cf_k], a
            call cf_mk
            call cf_redraw
            jr .l
.def:       bit 0, b
            jr z, .l
            ld a, [CF_FLAGS]                ; FF1's Return to Default: the window colour, the
            and $0D                         ;   gradient on, LCD Default; the rest stays
            ld [CF_FLAGS], a
            xor a
            ld [CF_LCD], a
            ld [gr_rrgb + 3], a             ; (the gradient's ramp made again)
            FAR UI_BANK, cf_apply
            call cf_redraw
            jp .l

; back to Config, the hand on the page's row
cf_back:    ld a, [cf_pg]
            add a, O_PCTL - 1
            push af
            xor a
            ld [cf_pg], a
            call cf_mk                      ; (C: its count)
            pop af
            ld c, a
            ld hl, cf_lst
            ld b, 0
.f:         ld a, [hl+]
            cp c
            jr z, .h
            inc b
            ld a, b
            cp 8
            jr c, .f
            ld b, 0
.h:         ld a, b
            ld [cf_k], a
            ; fall through
; the page drawn again in place (the same screen: no fade, the hand kept)
cf_redraw:  ld a, 2
            ld [scr_quiet], a
            jp cf_draw

; the page's options into cf_lst, their count cf_n (the hand kept in range)
cf_mk:      ld hl, cf_lst
            ld c, 0
            ld a, [cf_pg]
            and a
            jr z, .p0
            dec a
            jr z, .p1
            dec a
            jr z, .p2
            ld a, O_GIL                     ; Game: the codes
            ld e, 3
            jr .run
.p1:        ld a, O_DASH                    ; Controls
            ld e, 3
            jr .run
.p0:        xor a                           ; Config: the speeds and the volume, then the pages
            ld e, 3                         ;   (Window: the Color's; Game: once the code is in)
            call .rn
            ld a, O_PCTL
            ld [hl+], a
            inc c
            ldh a, [is_cgb]
            and a
            jr z, .p0g
            ld a, O_PCTL + 1
            ld [hl+], a
            inc c
.p0g:       ld a, [CF_CODE]
            bit 7, a
            jr z, .x
            ld a, O_PCTL + 2
            ld [hl+], a
            inc c
            jr .x
.p2:        ld a, O_WR                      ; Window: the colour, the gradient, LCD (the Konami
            ld e, 4                         ;   Code), Return to Default
            call .rn
            ld a, [CF_CODE]
            bit 6, a
            jr z, .p2d
            ld a, O_LCD
            ld [hl+], a
            inc c
.p2d:       ld a, O_DEF
            ld [hl+], a
            inc c
            jr .x
.run:       call .rn
.x:         ld a, c
            ld [cf_n], a
            ld a, [cf_k]
            cp c
            ret c
            xor a
            ld [cf_k], a
            ret
.rn:        ld [hl+], a                     ; E options from A
            inc c
            inc a
            dec e
            jr nz, .rn
            ret

; A = the option under the hand
cf_id:      ld a, [cf_k]
            ld e, a
            ld d, 0
            ld hl, cf_lst
            add hl, de
            ld a, [hl]
            ret

; A = the n-th string from HL (0-terminated strings)
cf_nth:     and a
            ret z
            ld e, a
.z:         ld a, [hl+]
            and a
            jr nz, .z
            dec e
            jr nz, .z
            ret

; option A, left / right in B (bit 5 left, bit 4 right)
cf_change:  cp O_BSPD
            jr nz, .n0
            ld hl, save_page + $1F          ; Battle Speed 0-7
            ld c, 7
            jr .clamp
.n0:        cp O_TSPD
            jr nz, .n1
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
.n1:        cp O_VOL
            jr nz, .n2
            ld hl, CF_VOL                   ; Volume 0-7 (kept as the steps below full)
            ld a, [hl]
            bit 4, b
            jr z, .vl
            and a
            ret z
            dec [hl]
            ret
.vl:        cp 7
            ret nc
            inc [hl]
            ret
.n2:        ld hl, CF_FLAGS                 ; the switches: B Dash (bit 3), Cursor (bit 0), Auto
            ld c, $08                       ;   Retarget (bit 2), Gradient (bit 1), No Encounters
            cp O_DASH                       ;   (CF_CODE bit 4)
            jr z, .flip
            ld c, $01
            cp O_CUR
            jr z, .flip
            ld c, $04
            cp O_RET
            jr z, .flip
            ld c, $02
            cp O_GRAD
            jr z, .flip
            ld hl, CF_CODE
            ld c, $10
            cp O_ENC
            jr z, .flip
            cp O_LCD
            jr nz, .n3
            ld hl, CF_LCD                   ; LCD 0-2
            ld c, 2
            call .clamp
            xor a                           ; (the gradient's ramp made again)
            ld [gr_rrgb + 3], a
            ret
.n3:        cp O_GIL
            jr z, .code
            cp O_GROW
            jr z, .code
            push af                         ; Window Red / Green / Blue 0-31
            FAR UI_BANK, cf_rgb_set
            pop af
            sub O_WR
            ld e, a
            ld d, 0
            ld hl, CF_WR
            add hl, de
            ld c, 31
            ; fall through
; [HL] one down (left) or up (right), 0 to C
.clamp:     ld a, [hl]
            bit 5, b
            jr z, .up
            and a
            ret z
            dec [hl]
            ret
.up:        cp c
            ret nc
            inc [hl]
            ret
.flip:      ld a, [hl]
            xor c
            ld [hl], a
            ret
.code:      call cf_cget                    ; Gil x1-x8 (bits 0-1), Growth x1-x4 (bits 2-3)
            ld e, a
            bit 5, b
            jr z, .cu
            and a
            ret z
            dec e
            jr .cp
.cu:        cp d
            ret nc
            inc e
.cp:        ld a, [CF_CODE]
            and c
            ld b, e
            ld e, a
            ld a, [cf_o]
            cp O_GIL
            ld a, b
            jr z, .cg
            add a, a
            add a, a
.cg:        or e
            ld [CF_CODE], a
            ret

; A = O_GIL / O_GROW -> A = its multiplier step, D = its top step, C = the mask keeping the rest
; (cf_o = A)
cf_cget:    ld [cf_o], a
            cp O_GIL
            ld a, [CF_CODE]
            jr nz, .g
            ld d, 3
            ld c, $FC
            and 3
            ret
.g:         ld d, 2
            ld c, $F3
            rrca
            rrca
            and 3
            ret

cf_draw:    FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 3
            FAR UI_BANK, win
            ld bc, 0 * 256 + 3
            ld de, 20 * 256 + 15
            FAR UI_BANK, win
            ld a, [cf_pg]                   ; the header: Config or the page's name, in gold
            and a
            ld hl, cf_title
            jr z, .t
            add a, O_PCTL - 1
            ld hl, cf_lbls
            call cf_nth
.t:         ld bc, 8 * 256 + 1
            ld a, S_GOLD
            call cf_tx
            xor a
            ld [tmp + 3], a
.r:         ld a, [tmp + 3]                 ; row k at 5 + k
            ld hl, cf_n
            cp [hl]
            jr z, .done
            ld e, a
            ld d, 0
            ld hl, cf_lst
            add hl, de
            ld a, [hl]
            ld [cf_o], a
            ld hl, cf_lbls
            call cf_nth
            ld a, [tmp + 3]
            add a, 5
            ld c, a
            ld b, 20
            ld a, S_WHITE
            push bc
            call cf_tx
            pop bc
            ld a, [cf_o]
            call cf_val
            ld hl, tmp + 3
            inc [hl]
            jr .r
.done:      FAR UI_BANK, scr_show
            ; fall through
cf_hand:    ld a, [cf_k]
            add a, 5
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 2
            FAR UI_BANK, hand_at
            ret

; option A's value, right-aligned at pixel 150 on row C (white, as FF1's)
cf_val:     cp O_DEF
            ret z
            cp O_PCTL
            jr c, .v
            ld hl, cf_page                  ; a page: its arrow
            jr .w
.v:         and a
            jr nz, .n0
            ld a, [save_page + $1F]         ; Battle Speed 1-8
            inc a
            jr .num
.n0:        cp O_TSPD
            jr nz, .n1
            ld a, [CF_TSPD]                 ; Text Speed: the word for d = (v + 1) mod 5
            inc a
            cp 5
            jr c, .tw
            xor a
.tw:        ld hl, cf_spd
            jr .nw
.n1:        cp O_VOL
            jr nz, .n2
            ld a, [CF_VOL]                  ; Volume 0-7
            and 7
            ld e, a
            ld a, 7
            sub e
            jr .num
.n2:        cp O_DASH
            jr nz, .n3
            ld a, [CF_FLAGS]                ; B Dash: On unless bit 3
            bit 3, a
.onoff:     ld hl, cf_on
            jr z, .w
            ld hl, cf_off
            jr .w
.n3:        cp O_CUR
            jr nz, .n4
            ld a, [CF_FLAGS]                ; Cursor: Remember / Reset (bit 0)
            bit 0, a
            ld hl, cf_rem
            jr z, .w
            ld hl, cf_rst
            jr .w
.n4:        cp O_RET
            jr nz, .n5
            ld a, [CF_FLAGS]                ; Auto Retarget: On with bit 2
            bit 2, a
.offon:     ld hl, cf_off
            jr z, .w
            ld hl, cf_on
            jr .w
.n5:        cp O_GRAD
            jr nz, .n6
            ld a, [CF_FLAGS]                ; Gradient: On unless bit 1
            bit 1, a
            jr .onoff
.n6:        cp O_LCD
            jr nz, .n7
            ld a, [CF_LCD]
            ld hl, cf_lcd
            jr .nw
.n7:        cp O_ENC
            jr nz, .n8
            ld a, [CF_CODE]                 ; No Encounters: On with bit 4
            bit 4, a
            jr .offon
.n8:        cp O_GIL
            jr z, .mul
            cp O_GROW
            jr nz, .rgb
.mul:       push bc
            call cf_cget
            pop bc
            ld hl, cf_mul
.nw:        push bc
            call cf_nth
            pop bc
.w:         ld b, 150
            ld a, S_WHITE | S_RIGHT
            call cf_tx
            ret
.rgb:       push bc                         ; Window Red / Green / Blue
            sub O_WR
            ld l, a
            FAR UI_BANK, cf_rgb
            ld h, a
            ld a, l
            and a
            ld a, d
            jr z, .rv
            ld a, l
            dec a
            ld a, e
            jr z, .rv
            ld a, h
.rv:        pop bc
.num:       ld l, a
            ld h, 0
            ld b, 150
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_num
            ret

; HL = a text in this bank, B, C, A = style: copied to str_buf for bank 1's tx
cf_tx:      push af
            push bc
            ld de, str_buf
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            ld hl, str_buf
            pop bc
            pop af
            FAR UI_BANK, tx
            ret

cf_title:   db @"Config", 0
cf_lbls:    db @"Battle Speed", 0
            db @"Text Speed", 0
            db @"Volume", 0
            db @"B Dash", 0
            db @"Cursor", 0
            db @"Auto Retarget", 0
            db @"Window Red", 0
            db @"Window Green", 0
            db @"Window Blue", 0
            db @"Gradient", 0
            db @"LCD", 0
            db @"Gil", 0
            db @"Growth", 0
            db @"No Encounters", 0
            db @"Controls", 0
            db @"Window", 0
            db @"Game", 0
            db @"Return to Default", 0
cf_lcd:     db @"Default", 0, @"GBC Corrected", 0, @"GBA Corrected", 0
cf_spd:     db @"Slow", 0, @"Normal", 0, @"Fast", 0, @"Faster", 0, @"Instant", 0
cf_mul:     db @"Normal", 0, @"2X", 0, @"4X", 0, @"8X", 0
cf_on:      db @"On", 0
cf_off:     db @"Off", 0
cf_rem:     db @"Remember", 0
cf_rst:     db @"Reset", 0
cf_page:    db PAGE_ARROW, 0
