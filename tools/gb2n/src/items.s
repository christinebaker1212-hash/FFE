; FF2 native engine: Items (bank 1). Our own code, FF2's rules from its item menu (0E/AEC5, A86E,
; A9AA, AA4F): an item chosen, then a second slot: the same slot uses it, another swaps the two, the
; slot after the 32nd discards it (not key items, ids < $10). Usable: $10-$1B on one member (Potion
; 30 + (0..29), Antidote / Golden Needle / Cross / Maiden's Kiss / Mallet / Eye Drops / Phoenix Tail
; cure their ailment, Elixir HP and MP full, Ether MP 20 + (0..19), High Potion 100 + (0..99)),
; Cottage everyone's HP / MP full (not where $2D bit 0 is set); spell books $98-$BF teach their spell
; ($C0 + book - $98) to one member, with FF2's messages (system text $3D, $3E, $4D).

IT_ROWS    = 14
IT_SLOTS   = 33             ; 32 items and the bin

section wram, $D640
it_cur:     ds 1            ; slot under the hand (kept)
it_top:     ds 1
it_sel:     ds 1            ; first chosen slot ($FF: none)
it_item:    ds 1            ; the item being used
field_2d:   ds 1            ; FF2's $2D (bit 0: no Cottage / Teleport here; set by the field)
msg_row:    ds 1
msg_col:    ds 1

section bank 1, $6C00
items_run:  ld a, $FF
            ld [it_sel], a
.draw:      call it_draw
.loop:      call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            jr z, .nb
            ld a, [it_sel]
            cp $FF
            ret z
            ld a, $FF
            ld [it_sel], a
            call it_hands
            jr .loop
.nb:        bit 0, b
            jr nz, .a
            ld a, [it_cur]
            bit 7, b
            jr z, .nd
            inc a
            cp IT_SLOTS
            jr c, .nd
            xor a
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, IT_SLOTS - 1
.nu:        ld [it_cur], a
            call it_scroll
            jr nz, .draw
            call it_hands
            jr .loop
.a:         ld a, [it_sel]
            cp $FF
            jr nz, .second
            ld a, [it_cur]
            cp 32
            jr nc, .loop
            ld [it_sel], a
            call it_hands
            jr .loop
.second:    ld b, a
            ld a, [it_cur]
            cp b
            jr z, .use
            cp 32
            jr c, .swap
            ld a, b                         ; the bin: not key items
            call inv_ptr
            ld a, [hl]
            cp $10
            jr c, .done
            ld [hl], 0
            jr .done
.swap:      ld a, b
            call inv_ptr
            push hl
            ld a, [it_cur]
            call inv_ptr
            pop de
            ld a, [de]
            ld b, [hl]
            ld [hl], a
            ld a, b
            ld [de], a
.done:      ld a, $FF
            ld [it_sel], a
            jp .draw
.use:       ld a, $FF
            ld [it_sel], a
            call it_use
            jp .draw

; A = slot -> HL = save_page + $60 + slot
inv_ptr:    ld hl, save_page + $60
            add a, l
            ld l, a
            ret nc
            inc h
            ret

it_scroll:  ld a, [it_top]
            ld b, a
            ld a, [it_cur]
            cp b
            jr c, .up
            sub b
            cp IT_ROWS
            jr c, .same
            ld a, [it_cur]
            sub IT_ROWS - 1
            jr .set
.up:        ld a, [it_cur]
.set:       ld [it_top], a
            or 1
            ret
.same:      xor a
            ret

it_hands:   ld a, [it_top]
            ld b, a
            ld a, [it_cur]
            sub b
            add a, 3
            add a, a
            add a, a
            add a, a
            sub 3
            ld c, a
            ld b, -8 & $FF
            call hand_at
            ld a, [it_sel]
            cp $FF
            jr z, .h2
            ld b, a
            ld a, [it_top]
            ld c, a
            ld a, b
            sub c
            jr c, .h2
            cp IT_ROWS
            jr nc, .h2
            add a, 3
            add a, a
            add a, a
            add a, a
            sub 3
            ld c, a
            ld b, -4 & $FF
            jp hand2_at
.h2:        ld b, $FF
            jp hand2_at

it_draw:    call scr_new
            call it_scroll
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 18
            call win
            ld hl, it_ttl
            ld b, 1
            ld c, 1
            call put_str
            ld hl, s_gil                    ; gil, right
            ld b, 10
            ld c, 1
            call put_str
            call gl_clear
            ld hl, save_page + $1C
            call gl_num24
            ld b, 19
            ld c, 1
            call gl_draw
            ld a, [it_top]
            ld [tmp + 2], a
            ld c, 3
.r:         push bc
            ld a, [tmp + 2]
            call it_row
            pop bc
            ld hl, tmp + 2
            inc [hl]
            inc c
            ld a, c
            cp 3 + IT_ROWS
            jr nz, .r
            call scr_show
            jp it_hands

; slot A on row C: the item's name (the bin: Discard)
it_row:     cp 32
            jr c, .it
            ret nz
            ld hl, it_bin
            ld b, 1
            jp put_str
.it:        call inv_ptr
            ld a, [hl]
            and a
            ret z
            ld b, 1
            jp put_name

; use the item in slot it_cur
it_use:     ld a, [it_cur]
            call inv_ptr
            ld a, [hl]
            ld [it_item], a
            cp $10
            jp c, snd_err                   ; key items: nothing
            cp $98
            jr nc, .book
            cp $1C
            jp nc, snd_err                  ; equipment: nothing
            cp $1B                          ; Cottage: everyone, not where $2D bit 0 is set
            jr nz, .one
            ld a, [field_2d]
            bit 0, a
            jp nz, snd_err
            xor a
.ct:        push af
            call rec_k
            inc hl
            ld a, [hl-]
            and $C0
            call z, full_hpmp
            pop af
            inc a
            cp 4
            jr nz, .ct
            jr .gone
.one:       ld a, $FF
            ld [tg_noall], a
            call pick_target
            push af
            xor a
            ld [tg_noall], a
            pop af
            ret c
            call tgt_rec
            ld a, [it_item]
            call item_effect
            jr c, .one                      ; (refused: choose again)
.gone:      ld a, [it_cur]
            call inv_ptr
            ld [hl], 0
            ret
.book:      sub $98 - $C0                   ; the spell it teaches
            ld [it_item], a
.bk:        ld a, $FF
            ld [tg_noall], a
            call pick_target
            push af
            xor a
            ld [tg_noall], a
            pop af
            ret c
            call tgt_rec
            inc hl
            ld a, [hl-]
            and $F0                         ; dead, stone, toad, forgot: In your current
            ld a, $4D                       ;   condition you cannot learn magic.
            jr nz, .msg
            ld de, $30                      ; already known: You already know this spell.
            add hl, de
            ld b, 16
            ld a, [it_item]
            ld c, a
            push hl
.kn:        ld a, [hl+]
            cp c
            jr z, .known
            dec b
            jr nz, .kn
            pop hl
            ld b, 16                        ; a free slot, else You have too many spells ...
.fr:        ld a, [hl]
            and a
            jr z, .learn
            inc hl
            dec b
            jr nz, .fr
            ld a, $3E
            jr .msg
.known:     pop hl
            ld a, $3D
.msg:       call msg_wait
            jr .bk
.learn:     ld a, [it_item]
            ld [hl], a
            jr .gone

; HL = record 1, A = item ($10-$1A): FF2's effect (0E/A9AA); carry when it does nothing
item_effect: sub $10
            jr nz, .n1
            call alive                      ; Potion
            ret c
            ld a, 30
            jp it_heal
.n1:        cp 8
            jr nc, .n8
            ld e, a                         ; ailment items: the bit they cure
            ld d, 0
            push hl
            ld hl, it_cures - 1
            add hl, de
            ld a, [hl]
            pop hl
            ld [mg_mask], a
            jp cleanse_one
.n8:        jr nz, .n9
            call alive                      ; Elixir
            ret c
            jp full_hpmp
.n9:        cp 9
            jr nz, .n10
            call alive                      ; Ether: MP + 20 + (0..19)
            ret c
            push hl
            ld b, 20
            call rand_part
            pop hl
            push hl
            ld de, 12
            add hl, de
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            pop hl
            jp mp_cap
.n10:       call alive                      ; High Potion: 100 + (0..99)
            ret c
            ld a, 100
            ; fall through
; HL = record 1, A = base: HP += base + (0..base-1), up to max (0E/A91B)
it_heal:    push hl
            ld b, a
            call rand_part
            pop hl
            push hl
            ld de, 8
            add hl, de
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            pop hl
            call hp_cap
            and a
            ret
it_cures:   db $04, $40, $08, $20, $10, $02, $80   ; Antidote .. Phoenix Tail
; carry if HL's member is dead or stone
alive:      push hl
            inc hl
            ld a, [hl]
            pop hl
            and $C0
            ret z
            scf
            ret
; HP and MP to their maximum (HL = record 1)
full_hpmp:  push hl
            ld de, 10
            add hl, de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            dec hl
            dec hl
            dec hl
            ld [hl], d
            dec hl
            ld [hl], e
            pop hl
            push hl
            ld de, 14
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            dec hl
            dec hl
            ld [hl], d
            dec hl
            ld [hl], e
            pop hl
            and a
            ret
; MP capped at max MP (HL = record 1)
mp_cap:     push hl
            ld de, 12
            add hl, de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, b
            cp d
            jr c, .cap
            jr nz, .ok
            ld a, c
            cp e
            jr nc, .ok
.cap:       dec hl
            dec hl
            dec hl
            ld a, c
            ld [hl+], a
            ld [hl], b
.ok:        pop hl
            and a
            ret

; ---- FF2's system message A in a window (rows 11-17) until A or B (letters, $FF spaces, $01 new
; lines; other codes skipped with their operand)
msg_wait:   ld c, 11
            ld e, 7
            call msg_at
            jr msg_show
; FF2's system message A in a window from row C, E rows high (drawn, not shown)
msg_at:     push af
            ld a, c
            inc a
            ld [msg_row], a
            add a, e
            sub 3
            ld [msg_last], a
            ld b, 0
            ld d, 20
            call win
            pop af
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $6000
            add hl, de
            ld a, NAMES_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, NAMES_BANK
            call far_byte
            ld h, a
            ld l, e
            ld de, msg_buf
            ld bc, 160
            ld a, NAMES_BANK
            call far_copy
            ld a, 1
            ld [msg_col], a
            ld hl, msg_buf
.c:         ld a, [hl+]
            and a
            ret z
            cp $01
            jr z, .nl
            cp $80
            jr nc, .ch
            cp $FF
            jr z, .ch
            cp $10
            jr c, .c
            inc hl                          ; (codes $10-$1F: one operand)
            jr .c
.nl:        ld a, 1
            ld [msg_col], a
            ld a, [msg_row]
            inc a
            ld [msg_row], a
            ld b, a
            ld a, [msg_last]
            cp b
            ret c
            jr .c
.ch:        push hl
            push af
            ld a, [msg_col]
            ld b, a
            ld a, [msg_row]
            ld c, a
            call cell
            pop af
            ld [hl], a
            ld hl, msg_col
            inc [hl]
            pop hl
            ld a, [msg_col]
            cp 19
            jr c, .c
            jr .nl
.show:      ret
msg_show:   ld a, $FF
            ld [cur_x], a
            call hand_put
            call scr_show
.w:         call wait_frame
            ld a, [pad_new]
            and PAD_A | PAD_B
            jr z, .w
            ret

it_ttl:     db @"Items", 0
it_bin:     db @"Discard", 0

section wram, $D700
msg_buf:    ds 160
section wram, $D660
tg_noall:   ds 1            ; pick_target: no 'All' ($FF)
msg_last:   ds 1            ; msg_at: the window's last text row
