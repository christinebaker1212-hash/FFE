; FF2 native engine: people's scripts (bank 9, TALK_BANK). Our own interpreter for the scripts in
; talk.py (what FF2's people routines 0E/9923 do). talk_npc: A = the person's id -> A = the message,
; t_resp filled (answers to keywords / key items), t_ev (an event to run), t_btl (a battle).

TK_NOPS    = 24

section wram, $D6F8
t_npc:      ds 1            ; FF2's $A0
t_ev:       ds 1            ; FF2's $6C after the script
t_btl:      ds 1            ; a battle asked for (FF2's $6A, $44 = $20)
t_tab:      ds 1            ; the message's table (1: text 1, 2: text 2)
t_res:      ds 1            ; the message

section bank 9, $7000
talk_go:    ld a, [t_npc]
talk_npc:   ld [t_npc], a
            ld c, a
            xor a
            ld [t_ev], a
            ld [t_btl], a
            ld a, c
            cp $60
            ld a, 1
            jr c, .t1
            inc a
.t1:        ld [t_tab], a
            ld l, c                         ; the script data (24 bytes) -> t_buf
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de                      ; 24 id
            ld de, TK_DATA
            add hl, de
            ld de, t_buf
            ld b, 24
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            ld hl, t_resp
            ld b, 32
            xor a
.cl:        ld [hl+], a
            dec b
            jr nz, .cl
            ld l, c                         ; the script
            ld h, 0
            add hl, hl
            ld de, TK_TAB
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ; fall through
; run the script at HL
tk_run:     ld a, [hl+]
            cp $FF
            jr z, .sp
            cp TK_NOPS
            jr nc, .bad
            push hl
            add a, a
            ld l, a
            ld h, 0
            ld de, tk_ops
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld d, h
            ld e, l
            pop hl
            push de
            ret                             ; (the op, with HL at its operands)
.sp:        inc hl                          ; (specials: none yet)
            jr tk_run
.bad:       ld a, [t_buf]
            ld [t_res], a
            ret

tk_ops:     dw tk_ret, tk_ifs, tk_ifc, tk_map, tk_ev, tk_set, tk_show, tk_hide, tk_btl, tk_ifnomain
            dw tk_poke, tk_ifbit, tk_ifnbit, tk_goto, tk_additem, tk_guest, tk_song, tk_or, tk_and, tk_eor
            dw tk_set44, tk_iffull, tk_clr, tk_evv

; A = t_buf[k at HL] (HL past)
tk_slot:    ld a, [hl+]
            push hl
            ld e, a
            ld d, 0
            ld hl, t_buf
            add hl, de
            ld a, [hl]
            pop hl
            ret
tk_ret:     call tk_slot
            ld [t_res], a
            ret
tk_goto:    ld a, [hl+]
            ld h, [hl]
            ld l, a
            jr tk_run
tk_skip2:   inc hl
            inc hl
            jr tk_run
tk_ifs:     ld a, [hl+]
            call ev_sw
            jr nz, tk_goto
            jr tk_skip2
tk_ifc:     ld a, [hl+]
            call ev_sw
            jr z, tk_goto
            jr tk_skip2
tk_map:     call tk_slot
            ld b, a
            ld a, [hl+]
            push hl
            ld e, a
            ld d, 0
            ld hl, t_resp
            add hl, de
            ld [hl], b
            pop hl
            jr tk_run
tk_ev:      call tk_slot
            ld [t_ev], a
            jr tk_run
tk_evv:     ld a, [hl+]
            ld [t_ev], a
            jr tk_run
tk_set:     ld a, [hl+]
            call ev_set
            jr tk_run
tk_clr:     ld a, [hl+]
            call ev_clr
            jr tk_run
tk_show:    ld a, [hl+]                     ; set the switch and show the person with that id
            push hl
            ld c, a
            call ev_set
            ld hl, npc + $0A
            ld b, NPC_N
.l:         ld a, [hl]
            cp c
            jr nz, .n
            ld a, l
            and $F0
            ld l, a
            ld [hl], c
            or $0A
            ld l, a
.n:         ld a, l
            add a, 16
            ld l, a
            dec b
            jr nz, .l
            pop hl
            jp tk_run
tk_hide:    ld a, [hl+]                     ; clear the switch and hide the person shown with it
            cp $FF
            jr nz, .h
            ld a, [t_npc]
.h:         push hl
            ld c, a
            call ev_clr
            ld hl, npc
            ld b, NPC_N
.l:         ld a, [hl]
            cp c
            jr nz, .n
            ld [hl], 0
.n:         ld a, l
            add a, 16
            ld l, a
            dec b
            jr nz, .l
            pop hl
            jp tk_run
tk_btl:     call tk_slot
            ld [t_btl], a
            jp tk_run
tk_ifnomain: push hl                        ; no main character fit (0F/F308: Firion, Maria, Guy all
            ld hl, save_page + $101         ;   dead, stone or toad)
            ld b, 3
.l:         ld a, [hl]
            and $E0
            jr z, .fit
            ld a, l
            add a, $40
            ld l, a
            dec b
            jr nz, .l
            pop hl
            jp tk_goto
.fit:       pop hl
            jp tk_skip2
tk_poke:    ld a, [hl+]                     ; save[offset] = value
            ld e, a
            ld a, [hl+]
            add a, high(save_page)
            ld d, a
            ld a, [hl+]
            ld [de], a
            jp tk_run
tk_byte:    ld a, [hl+]                     ; DE = save + offset (A at HL), B = mask
            ld e, a
            ld d, high(save_page)
            ld a, [hl+]
            ld b, a
            ret
tk_ifbit:   call tk_byte
            ld a, [de]
            and b
            jp nz, tk_goto
            jp tk_skip2
tk_ifnbit:  call tk_byte
            ld a, [de]
            and b
            jp z, tk_goto
            jp tk_skip2
tk_or:      call tk_byte
            ld a, [de]
            or b
            ld [de], a
            jp tk_run
tk_and:     call tk_byte
            ld a, [de]
            and b
            ld [de], a
            jp tk_run
tk_eor:     call tk_byte
            ld a, [de]
            xor b
            ld [de], a
            jp tk_run
tk_song:    ld a, [hl+]
            ld [MZ + $E0], a
            jp tk_run
tk_set44:   ld a, [hl+]
            ld [f_p44], a
            jp tk_run
tk_iffull:  push hl                         ; no free inventory slot
            ld hl, save_page + $60
            ld b, 32
.l:         ld a, [hl+]
            and a
            jr z, .free
            dec b
            jr nz, .l
            pop hl
            jp tk_goto
.free:      pop hl
            jp tk_skip2
tk_additem: ld a, [hl+]                     ; item; when the bag is full, to the label
            push hl
            call item_add
            pop hl
            jp c, tk_goto
            jp tk_skip2
tk_guest:   ld a, [hl+]                     ; (guests join: with the party code)
            jp tk_run
