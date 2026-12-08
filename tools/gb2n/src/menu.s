; FF2 native engine: the field menu (bank 1). Our own code, laid out as the owner's mock-ups
; (tools/gb2n/mockup.py): the party with portraits, HP and MP; commands; place, time, gil.

PAD_A      = $01
PAD_B      = $02
PAD_SEL    = $04
PAD_START  = $08
PAD_RIGHT  = $10
PAD_LEFT   = $20
PAD_UP     = $40
PAD_DOWN   = $80
MM_CMDS    = 8              ; (Extras: from the title screen only)

section wram, $D580
mm_k:       ds 1            ; member being drawn
mm_row:     ds 1            ; its first row
mm_hs:      ds 1            ; S_HALF (three lines centred beside the portrait) or 0 (an ailment: four)

section bank 1, $5000
menu_main:  ld a, 1
            ld [menu_snd], a
            call cur_reset
            call mm_draw
.loop:      call wait_frame
            ld a, [pad_new]
            ld b, a
            and PAD_B | PAD_START           ; (from the field: B / Start back to it)
            jr z, .stay
            ld a, [f_on]
            and a
            jr z, .stay
            jp fade_out
.stay:      ld a, [mm_cur]
            bit 6, b                        ; up / down: round the list
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, MM_CMDS - 1
.nu:        bit 7, b
            jr z, .nd
            inc a
            cp MM_CMDS
            jr c, .nd
            xor a
.nd:        ld [mm_cur], a
            call mm_hand
            ld a, [pad_new]
            bit 0, a                        ; A: the command
            jr z, .loop
            ld a, [mm_cur]
            and a                           ; Items
            jr nz, .ni
            call items_run
            jr .re
.ni:        cp 4                            ; Words
            jr nz, .nw
            call words_run
            jr .re
.nw:        cp 5                            ; Order
            jr nz, .no
            call order_run
            jr .re
.no:        cp 6                            ; Config
            jr nz, .nc
            call fcall
            db CFG_BANK
            dw config_go
            jr .re
.nc:        cp 7                            ; Save
            jr nz, .ns
            call save_run
            jr .re
.ns:        cp 1                            ; Magic
            jr z, .who
            cp 2                            ; Equip
            jr z, .who
            cp 3                            ; Status
            jr nz, .loop
.who:       call pick_member
            cp $FF
            jr z, .back
            ld b, a
            ld a, [mm_cur]
            cp 2
            jr nz, .nq
            ld a, b
            call equip_run
            jr .re
.nq:        cp 1
            ld a, b
            jr nz, .st
            call magic_run
            jr .re
.st:        call status_run
.re:        ld a, [f_warp]                  ; (a field spell cast: back to the field)
            and a
            jp nz, fade_out
            call mm_draw
            jr .loop
.back:      call mm_hand
            jr .loop

; ---- from the field (bank_call, the screen faded out): the menus' palettes, hand and tile record
; back, then the field menu; back to the field faded out
menu_field: call ui_restore
            call menu_main
            call fcall             ; (back to the field: 8 x 8 sprites)
            db OL_BANK
            dw ol_off
            ret
order_field: call ui_restore
            call order_run
            call fade_out
            call fcall
            db OL_BANK
            dw ol_off
            ret
ui_restore: call shared_load                 ; (the world map's tiles reach ids $E0-$FE)
            ld a, UIGFX_BANK                ; FF2's hand -> sprite tiles 0-3 (the field's party
            ld hl, UG_HAND                  ;   graphics were there; LCD on: through WRAM)
            ld de, f_strip
            ld bc, 64
            call far_copy
            ld hl, f_strip
            ld de, $8000
            ld bc, 64
            call vram_copy
            ld a, UIGFX_BANK
            ld hl, UG_PALS
            ld de, pal_buf
            ld bc, 128
            call far_copy
            call cf_apply
            ld a, %00110110
            ld [dmg_b0], a
            ld a, %00011000
            ld [dmg_o0], a
            ld [dmg_o1], a
            ld hl, tsum                     ; (the field drew over the screen tiles)
            ld bc, 2 * T_PRIV
            xor a
            call memset
            ld a, $FF
            ld [cur_x], a
            xor a
            ld [scr_quiet], a
            ld a, 1
            ld [menu_snd], a
            ret

; ---- the shared tiles (ids $E0-$FF, $8E00) from UIGFX, LCD on or off; the plain Game Boy: the
; outside tile in index 2 (black), index 0 being dark grey there (portraits' darkest, bar tracks)
shared_load: ld hl, UG_SHARED
            ld de, $8E00
            ld b, 8
.c:         push bc
            push de
            push hl
            ld de, f_strip
            ld bc, 64
            ld a, UIGFX_BANK
            call far_copy
            pop hl
            pop de
            push hl
            ld hl, f_strip
            ld bc, 64
            call vram_copy
            pop hl
            ld bc, 64
            add hl, bc
            pop bc
            dec b
            jr nz, .c
            call gw_frames
            ldh a, [is_cgb]
            and a
            ret nz
            ld hl, f_strip
            ld b, 8
.o:         xor a
            ld [hl+], a
            dec a
            ld [hl+], a
            dec b
            jr nz, .o
            ld hl, f_strip
            ld de, $8000 + 16 * T_OUTS
            ld bc, 16
            jp vram_copy

; the windows' frame (ids T_FRAME..+7, VRAM $8F70): FF2's, or the Gold windows' (the Bestiary's reward,
; CF_RWD bit 1: FF1's ornate frame, gold on the Color), LCD on or off
gw_frames:  ld hl, UG_SHARED + 16 * (T_FRAME - $E0)
            call gw_on
            jr z, .s
            ld hl, UG_GOLDD
            ldh a, [is_cgb]
            and a
            jr z, .s
            ld hl, UG_GOLDC
.s:         ld de, $8F70
            ld b, 2
.h:         push bc
            push de
            push hl
            ld de, f_strip
            ld bc, 64
            ld a, UIGFX_BANK
            call far_copy
            pop hl
            pop de
            push hl
            ld hl, f_strip
            ld bc, 64
            call vram_copy
            pop hl
            ld bc, 64
            add hl, bc
            pop bc
            dec b
            jr nz, .h
            ret
; NZ: the Gold windows are on
gw_on:      ld a, [CF_RWD]                  ; (bit 2: the Certificate showing)
            and 6
            ret
; A = the frame cells' attribute (the Color with the Gold windows: the accent palette, its colour 3 gold)
gw_fa:      ldh a, [is_cgb]
            and a
            ret z
            call gw_on
            ret z
            ld a, A_ACC
            ret

; the hand on the party (main menu shown): up / down, A -> A = member, B -> $FF (cursor memory)
pick_member: ld a, [mm_mem]
            call mem_here
            jr z, .ok
            ld a, [mm_mem]
            call next_member
            ld [mm_mem], a
.ok:        call .hand
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            jr nz, .b
            bit 0, b
            jr nz, .a
            ld a, [mm_mem]
            bit 7, b
            jr z, .nd
            call next_member
.nd:        bit 6, b
            jr z, .nu
            call prev_member
.nu:        ld [mm_mem], a
            call .hand
            jr .l
.a:         ld a, [mm_mem]
            ret
.b:         ld a, $FF
            ret
.hand:      ld a, [mm_mem]                  ; at the portrait's left side, its middle (owner,
            add a, a                        ;   2026-12-03: not the name): the picture stands at
            add a, a                        ;   x 8, y 8 + 32 k, 32 high; the hand at the screen's
            add a, a                        ;   edge, 4 pixels of it cut off (as FF1's), the
            add a, a                        ;   finger just over the picture's edge, y 24 + 32 k
            add a, a
            add a, 16
            ld c, a
            ld b, $FC
            jp hand_at

; A = status byte ($6101) -> D = FF2's word for its first ailment (dead $FD, stone $FC, toad $FB,
; forgot $FA, curse $F9, venom $F8, blind $F7); Z when none
; status 2 (the battle's own: confuse, paralysis, tiny, mute, sleep, poison) -> D = $F5 .. $F0
status_word2: and $FC
            ret z
            ld d, $F5
            jr status_word.l
status_word: and $FE
            ret z
            ld d, $FD
.l:         add a, a
            jr c, .f
            dec d
            jr .l
.f:         or 1                            ; (NZ)
            ret

; the hand at the command mm_cur (before the word, centred on its row)
mm_hand:    ld a, [mm_cur]
            inc a
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 108 - 17
            jp hand_at

; the mock-up's main menu: the party (portrait, name, HP, MP, an HP bar or the ailment in pink),
; the commands, the play time, gil and words
mm_draw:    call scr_new
            ld a, 1                         ; (the party's window: ailments in pink)
            ld [acc_a], a
            ld b, 0
            ld c, 0
            ld d, 12
            ld e, 18
            call win
            ld b, 12                        ; commands (rows 1-8)
            ld c, 0
            ld d, 8
            ld e, 10
            call win
            ld b, 12                        ; play time, gil, words
            ld c, 10
            ld d, 8
            ld e, 8
            call win
            xor a
            ld [mm_k], a
.mem:       call mm_member
            ld hl, mm_k
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .mem
            ld hl, mm_words                 ; commands
            ld c, 1
.cmd:       ld b, 108
            ld a, S_WHITE
            push bc
            call tx                         ; (HL past the word)
            pop bc
            inc c
            ld a, c
            cp 1 + MM_CMDS
            jr nz, .cmd
            ld hl, s_time                   ; play time, gil, words (rows 12.5-15.5: centred)
            ld b, 104
            ld c, 12
            ld a, S_DIM | S_COND | S_HALF
            call tx
            call pt_text
            ld b, 150
            ld c, 12
            ld a, S_WHITE | S_RIGHT | S_COND | S_HALF
            call tx
            ld hl, s_gil
            ld b, 104
            ld c, 13
            ld a, S_DIM | S_COND | S_HALF
            call tx
            ld hl, save_page + $1C
            ld b, 150
            ld c, 13
            ld a, S_WHITE | S_RIGHT | S_COND | S_HALF
            call tx_num24
            ld hl, mm_wds
            ld b, 104
            ld c, 14
            ld a, S_DIM | S_COND | S_HALF
            call tx
            call wd_count
            ld l, a
            ld h, 0
            call gl_clear
            call gl_num
            ld a, T_SLASH
            call gl_add
            ld hl, 16
            call gl_num
            call gl_narrow                  ; (clear of the label)
            ld b, 150
            ld c, 14
            ld a, S_WHITE | S_RIGHT | S_COND | S_HALF
            call tx_glv
            ld a, [ram_nb]                  ; (the main menu's snapshot: ol.s; in bank 2, so only
            cp 3                            ;   with a Game Pak whose RAM has it)
            ld a, 0
            adc a, 0
            xor 1
            ldh [ms_on], a
            call scr_show
            xor a
            ldh [ms_on], a
            jp mm_hand
mm_wds:     db @"Words", 0

; member mm_k: portrait; name, HP, MP centred beside it (half a row down), or with the first ailment
; in pink as a fourth line (absent members: nothing)
mm_member:  ld a, [mm_k]
            call mem_here
            ret nz
            ld a, [mm_k]
            add a, a
            add a, a
            inc a
            ld [mm_row], a                  ; row 1 + 4 k
            ld a, [mm_k]
            call mm_half
            ld [mm_hs], a
            ld a, [mm_k]
            call rec_k
            push hl
            inc hl
            ld a, [hl-]
            call portrait_id
            ld b, 1
            ld hl, mm_row
            ld c, [hl]
            call portrait
            pop hl
            push hl
            inc hl
            inc hl                          ; name
            ld b, 36
            ld a, [mm_row]
            ld c, a
            ld e, 6
            ld a, [mm_hs]
            or S_WHITE
            call tx_n
            ld hl, s_hp                     ; HP, MP: label, current/max right-aligned at 88
            ld b, 36
            ld a, [mm_row]
            inc a
            ld c, a
            ld a, [mm_hs]
            or S_DIM | S_COND
            call tx
            ld hl, s_mp
            ld b, 36
            ld a, [mm_row]
            add a, 2
            ld c, a
            ld a, [mm_hs]
            or S_DIM | S_COND
            call tx
            pop hl
            push hl
            ld de, 8
            add hl, de
            call hp_low                     ; (under a quarter or down: the accent ink, FF1's rule)
            ld b, 87
            ld a, [mm_row]
            inc a
            ld c, a
            ld a, [mm_hs]
            or S_RIGHT | S_COND
            or d
            call tx_cmn
            pop hl
            push hl
            ld de, 12
            add hl, de
            ld b, 87
            ld a, [mm_row]
            add a, 2
            ld c, a
            ld a, [mm_hs]
            or S_WHITE | S_RIGHT | S_COND
            call tx_cmn
            pop hl
            ld a, [mm_hs]                   ; the first ailment in pink, the fourth line
            and a
            ret nz
            inc hl
            ld a, [hl]
            call status_word
            ld a, d
            ld b, 36
            ld hl, mm_row
            ld c, [hl]
            inc c
            inc c
            inc c
            ld d, S_GOLD | S_COND
            jp tx_sys

; A = member -> A = S_HALF when it has no ailment (three lines, centred), else 0
mm_half:    call rec_k
            inc hl
            ld a, [hl]
            call status_word
            ld a, S_HALF
            ret z
            xor a
            ret

; HL = current, maximum HP (16 bits) -> D = S_GOLD (Color) / S_DIM if current is 0 or under a
; quarter of the maximum, else S_WHITE (HL kept)
hp_low:     push hl
            push bc
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            srl d                           ; (maximum / 4)
            rr e
            srl d
            rr e
            ld a, c                         ; current < max / 4 (current 0 included)?
            sub e
            ld a, b
            sbc a, d
            jr c, .lo
            ld a, b
            or c
            ld d, S_WHITE
            jr nz, .x
.lo:        ldh a, [is_cgb]                 ; (the Color: the accent ink; the plain Game Boy and
            and a                           ;   the Super Game Boy: grey, their accent being white)
            ld d, S_GOLD
            jr nz, .x
            ld d, S_DIM
.x:         pop bc
            pop hl
            ret

; HL = current, maximum (16 bits) -> E = 52 x current / maximum (both scaled to 8 bits first)
hp_frac:    ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
.sc:        ld a, b                         ; (maximum to 8 bits, current with it)
            and a
            jr z, .s8
            srl b
            rr c
            srl d
            rr e
            jr .sc
.s8:        ld a, c
            and a
            jr nz, .nz
            ld e, 0
            ret
.nz:        push bc
            ld b, e                         ; 52 x current (8 bits)
            ld c, 52
            call mul8
            ld d, h
            ld e, l
            pop bc
            call div16_8
            ld a, e
            cp 53
            ret c
            ld e, 52
            ret

; play time (ext_page + 4: frames, seconds, minutes, hours) as 'h:mm' in nb; HL = nb
pt_text:    call gl_clear
            ld a, [PT_H]
            ld l, a
            ld h, 0
            call gl_num
            ld a, $CA                       ; (':')
            call gl_add
            ld a, [PT_M]
            ld b, 0
.t:         cp 10
            jr c, .u
            sub 10
            inc b
            jr .t
.u:         push af
            ld a, b
            add a, T_DIGIT0
            call gl_add
            pop af
            add a, T_DIGIT0
            call gl_add
            ld a, [gl_n]
            ld c, a
            ld b, 0
            ld hl, gl
            ld de, nb
            call memcpy
            xor a
            ld [de], a
            ld hl, nb
            ret

; A = the words learned
wd_count:   ld hl, save_page + $80
            ld b, 0
.c:         ld a, [hl+]
            and a
            jr z, .e
            inc b
            ld a, b
            cp 16
            jr c, .c
.e:         ld a, b
            ret
