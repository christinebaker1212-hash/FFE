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
MM_CMDS    = 9

section wram, $D580
mm_cur:     ds 1            ; the command under the hand (kept: cursor memory)
mm_k:       ds 1            ; member being drawn
mm_row:     ds 1            ; its first row
mm_mem:     ds 1            ; the member under the hand (kept)

section bank 1, $5000
menu_main:  ld a, 1
            ld [menu_snd], a
            call cur_reset
            call mm_draw
.loop:      call wait_frame
            ld a, [pad_new]
            ld b, a
            ld a, [mm_cur]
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
            call config_run
            jr .re
.nc:        cp 7                            ; Save
            jr nz, .ns
            call save_run
            jr .re
.ns:        cp 8                            ; Extras
            jr nz, .nx
            call extras_run
            jr .re
.nx:        cp 1                            ; Magic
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
.re:        call mm_draw
            jr .loop
.back:      call mm_hand
            jr .loop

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
.hand:      ld a, [mm_mem]                  ; beside the name: x 24, y 8 + 32 k - 3
            add a, a
            add a, a
            add a, a
            add a, a
            add a, a
            add a, 5
            ld c, a
            ld b, 24
            jp hand_at

; A = status byte ($6101) -> D = FF2's word for its first ailment (dead $FD, stone $FC, toad $FB,
; forgot $FA, curse $F9, venom $F8, blind $F7); Z when none
status_word: and $FE
            ret z
            ld d, $FD
.l:         add a, a
            jr c, .f
            dec d
            jr .l
.f:         or 1                            ; (NZ)
            ret

; the hand at the command mm_cur
mm_hand:    ld a, [mm_cur]
            inc a
            add a, a
            add a, a
            add a, a
            sub 3
            ld c, a
            ld b, 88                        ; (the hand ends where the words begin)
            jp hand_at

mm_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 12
            ld e, 18
            call win
            ld b, 12
            ld c, 0
            ld d, 8
            ld e, 11
            call win
            ld b, 12
            ld c, 11
            ld d, 8
            ld e, 7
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
.cmd:       ld b, 13
            push bc
            call put_str                    ; (HL advances past the word)
            pop bc
            inc c
            ld a, c
            cp 1 + MM_CMDS
            jr nz, .cmd
            ld hl, s_gil                    ; gil (7 digits: on its own row)
            ld b, 13
            ld c, 13
            call put_str
            call gl_clear
            ld hl, save_page + $1C
            call gl_num24
            ld b, 19
            ld c, 15
            call gl_draw
            call scr_show
            jp mm_hand

; member mm_k: portrait, name, HP, MP (absent members: nothing)
mm_member:  ld a, [mm_k]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl                      ; 64 k
            ld de, save_page + $235
            add hl, de
            bit 7, [hl]                     ; (not present)
            ret nz
            ld de, -$135
            add hl, de                      ; HL = record 1 (save_page + $100 + 64 k)
            ld a, [mm_k]
            add a, a
            add a, a
            inc a
            ld [mm_row], a                  ; row 1 + 4 k
            push hl
            inc hl                          ; portrait (b14:8852): dead 11, stone 10, toad 9,
            ld a, [hl-]                     ;   else the character id
            ld d, 11
            add a, a
            jr c, .q
            dec d
            add a, a
            jr c, .q
            dec d
            add a, a
            jr c, .q
            ld a, [hl]
            and $0F
            ld d, a
.q:         ld a, d
            ld b, 1
            ld hl, mm_row
            ld c, [hl]
            call portrait
            pop hl
            push hl
            inc hl
            inc hl                          ; name
            ld b, 5
            ld a, [mm_row]
            ld c, a
            call put_ff2
            ld a, [mm_row]                  ; HP
            inc a
            ld c, a
            ld b, 5
            ld hl, s_hp
            call put_str
            pop hl
            push hl
            ld de, 8
            ld a, [mm_row]
            inc a
            ld c, a
            call mm_cur16
            ld a, [mm_row]                  ; MP
            add a, 2
            ld c, a
            ld b, 5
            ld hl, s_mp
            call put_str
            pop hl
            push hl
            inc hl                          ; status word (the first ailment), 4th row
            ld a, [hl]
            call status_word
            jr z, .nost
            ld b, 5
            ld a, [mm_row]
            add a, 3
            ld c, a
            ld a, d
            call put_sys
.nost:      pop hl
            ld de, 12
            ld a, [mm_row]
            add a, 2
            ld c, a
            ; fall through
; record HL, field offset DE: the 16-bit value right-aligned before column 11, row C
mm_cur16:   add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push bc
            call gl_clear
            call gl_num
            pop bc
            ld b, 11
            jp gl_draw
