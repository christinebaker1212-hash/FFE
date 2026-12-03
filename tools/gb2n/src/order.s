; FF2 native engine: Order (bank 1). Our own code, FF2's rules from its row menu (fix:F0E2-F307):
; A puts the member under the hand in the other row (bit 0 of $6235 + 64 k: front); not while dead or
; stone ($6101 bits 7-6). Then FF2's check (fix:F2C8): when nobody is in the front row, the first of
; members 1-3 not dead or stone goes there, else member 4. The portraits stand left for the front row
; and three columns further right for the back row, as FF2 slides them. Up / down round the members
; present, B back.

section wram, $D6C0
or_d:       ds 1            ; member being drawn
or_r:       ds 1            ; its first row
or_kn:      ds 1            ; the Konami Code: presses matched so far

section bank 1, $7800
order_run:  ld a, [or_k]
            call mem_here
            jr z, .dr
            ld a, [or_k]
            call next_member
            ld [or_k], a
.dr:        call or_draw
.l:         call wait_frame
            ld a, [pad_new]
            and a
            jr z, .l
            ld b, a
            call or_kon                     ; (Z: the code took the press)
            jr z, .l
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, [or_k]
            bit 7, b
            jr z, .nd
            call next_member
.nd:        bit 6, b
            jr z, .nu
            call prev_member
.nu:        ld [or_k], a
            call or_hand
            jr .l
.a:         ld a, [or_k]                    ; (fix:F1DB)
            call rec_k
            inc hl
            ld a, [hl]
            and $C0
            jr nz, .er
            ld a, [or_k]
            call or_rowp
            ld a, [hl]
            xor 1
            ld [hl], a
            call or_check
            ld a, 2                         ; (the row change in place, the hand kept: never a fade;
            ld [scr_quiet], a               ;   owner, 2026-12-03)
            call or_draw
            jr .l
.er:        call snd_err                    ; (FF2's error sound, fix:DE67)
            jr .l

; ---- FF1's Konami Code on the Formation menu (here Order): Up Up Down Down Left Right Left Right B A
; (the B held back, the A used up) marks the file (CF_CODE bits 6-7): Config shows LCD colours (the
; Color) and Extras opens Codes (the gil and growth multipliers, No Encounters). B = the press; Z taken
or_kon:     ld a, [or_kn]
            ld e, a
            ld d, 0
            ld hl, or_kseq
            add hl, de
            ld a, [hl]
            cp b
            jr z, .ok
            xor a                           ; (wrong: from the start; this press may begin it)
            ld [or_kn], a
            ld a, [or_kseq]
            cp b
            jr nz, .no
            ld a, 1
            ld [or_kn], a
.no:        or 1
            ret
.ok:        ld a, e
            inc a
            ld [or_kn], a
            cp 9
            jr z, .tk
            cp 10
            jr nz, .no
            xor a
            ld [or_kn], a
            ld a, [CF_CODE]
            or $C0
            ld [CF_CODE], a
            call fcall                      ; (kept in the cartridge's record: every file, Extras)
            db BEST_BANK
            dw gx_save
            ld a, SFX_OK
            call sfx_play
.tk:        xor a
            ret
or_kseq:    db PAD_UP, PAD_UP, PAD_DOWN, PAD_DOWN, PAD_LEFT, PAD_RIGHT, PAD_LEFT, PAD_RIGHT, PAD_B, PAD_A

; A = member -> HL = its row byte ($6235 + 64 k)
or_rowp:    call rec_k
            inc h
            ld de, $35
            add hl, de
            ret

; FF2's 'validate character rows' (fix:F2C8)
or_check:   ld a, [save_page + $2F5]
            bit 7, a
            jr z, .g
            xor a
.g:         ld hl, save_page + $2B5
            or [hl]
            ld hl, save_page + $275
            or [hl]
            ld hl, save_page + $235
            or [hl]
            rra
            ret c
            ld hl, save_page + $101
            ld de, save_page + $235
            ld b, 3
.m:         ld a, [hl]
            and $C0
            jr z, .set
            push de
            ld de, 64
            add hl, de
            pop de
            ld a, e
            add a, 64
            ld e, a
            jr nc, .nc
            inc d
.nc:        dec b
            jr nz, .m
.set:       ld a, 1
            ld [de], a
            ret

or_draw:    call scr_new
            ld a, 1                         ; (ailments in pink)
            ld [acc_a], a
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 18
            call win
            xor a
            ld [or_d], a
.m:         ld a, [or_d]
            call mem_here
            call z, or_member
            ld hl, or_d
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .m
            call scr_show
            ; fall through
or_hand:    ld a, [or_k]                    ; beside the front-row portraits: y 8 + 32 k + 8
            add a, a
            add a, a
            add a, a
            add a, a
            add a, a
            add a, 16
            ld c, a
            ld b, 4
            jp hand_at

; member or_d: portrait (column 3 front, 6 back), name, row, first ailment
or_member:  ld a, [or_d]
            add a, a
            add a, a
            inc a
            ld [or_r], a                    ; row 1 + 4 k
            ld a, [or_d]
            call rec_k
            push hl
            inc hl
            ld a, [hl-]
            call portrait_id
            push af
            ld a, [or_d]
            call or_rowp
            ld b, 3
            bit 0, [hl]
            jr nz, .f
            ld b, 6
.f:         pop af
            ld hl, or_r
            ld c, [hl]
            call portrait
            pop hl
            push hl
            inc hl
            inc hl
            ld b, 84
            ld a, [or_r]
            ld c, a
            ld e, 6
            ld a, S_WHITE
            call tx_n
            ld a, [or_d]
            call or_rowp
            ld de, or_front
            bit 0, [hl]
            jr nz, .w
            ld de, or_back
.w:         ld h, d
            ld l, e
            ld b, 84
            ld a, [or_r]
            inc a
            ld c, a
            ld a, S_DIM | S_COND
            call tx
            pop hl
            inc hl
            ld a, [hl]
            call status_word
            ret z
            ld a, d
            ld b, 84
            ld hl, or_r
            ld c, [hl]
            inc c
            inc c
            ld d, S_GOLD | S_COND
            jp tx_sys

or_front:   db @"Front row", 0
or_back:    db @"Back row", 0
