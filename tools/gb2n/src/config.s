; FF2 native engine: Config's colours, volume and cursor memory (bank 1). Our own code. The pages
; themselves (FF1's Config: Battle Speed, Text Speed, Volume, Controls, Window, Game) are in src/cfg.s,
; bank CFG_BANK. Kept in the save's native part (ext_page: zero = the default).

CF_DEF_R   = 1              ; FF2's window blue (8, 16, 144)
CF_DEF_G   = 2
CF_DEF_B   = 18

section wram, $D6D0
cf_k:       ds 1            ; row under the hand
cf_n:       ds 1            ; rows shown
cf_pg:      ds 1            ; the page: 0 Config, 1 Controls, 2 Window, 3 Game
cf_o:       ds 1            ; option being drawn
section wram, $D5B0          ; (menu time: shared with the battle's RAM)
cf_lst:     ds 8            ; the page's options

; ext_page layout (shared with the other modules)
CF_FLAGS   = ext_page + 0   ; bit 0 cursor memory off, bit 1 gradient off, bit 2 Auto Retarget on,
                            ;   bit 3 B Dash off, bit 7 window colour set
CF_WR      = ext_page + 1
CF_WG      = ext_page + 2
CF_WB      = ext_page + 3
CF_VOL     = ext_page + 15  ; the volume's steps below full (0-7: Volume 7 - this)

section bank 1, $7A00
; the master volume (NR50) from Config's Volume
cf_vol:     ld a, [CF_VOL]
            and 7
            ld b, a
            ld a, 7
            sub b
            ld b, a
            swap a
            or b
            ldh [$FF24], a
            ret

; the window colour made explicit (bit 7 of CF_FLAGS) before it is changed
cf_rgb_set: ld hl, CF_FLAGS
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
cf_rgb:     ld a, [CF_FLAGS]                ; (the Gold windows change the frame, not this: gw_frames)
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
cf_apply:   call cf_vol
            call gw_frames                  ; (the frame: FF2's or the Gold windows')
            call cf_rgb                     ; RGB555: r | g << 5 | b << 10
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

