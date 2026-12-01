; FF2 native engine: people's scripts (bank 9, TALK_BANK). Our own interpreter for the scripts in
; talk.py (what FF2's people routines 0E/9923 do). talk_npc: A = the person's id -> A = the message,
; t_resp filled (answers to keywords / key items), t_ev (an event to run), t_btl (a battle).



section wram, $D4A0
t_npc:      ds 1            ; FF2's $A0
t_ev:       ds 1            ; FF2's $6C after the script
t_btl:      ds 1            ; a battle asked for (FF2's $6A, $44 = $20)
t_tab:      ds 1            ; the message's table (1: text 1, 2: text 2)
t_res:      ds 1            ; the message
t_kw:       ds 1            ; after an answer: bit 7 item, else keyword; the index / item id
t_end:      ds 1            ; the talk ends (FF2 closes its windows)
t_treas:    ds 1            ; the chest opened (FF2's $45): its item for $02, gil for $03
t_item:     ds 1
t_gil:      ds 2
t_bid:      ds 1            ; the battle (t_btl: asked; battle 0 too, as FF2's $6A with $44 = $20)

section bank 9, $7000
; ---- after an answer (t_npc, t_kw): what follows it, if anything (talk.py KW / IT)
talk_post:  xor a
            ld [t_end], a
            ld hl, TK_TAB + 512
.f:         ld a, [hl+]
            cp $FF
            ret z
            ld b, a
            ld a, [hl+]
            ld c, a
            ld a, [t_npc]
            cp b
            jr nz, .n
            ld a, [t_kw]
            cp c
            jr nz, .n
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp tk_run
.n:         inc hl
            inc hl
            jr .f
talk_go:    ld a, [t_npc]
talk_npc:   ld [t_npc], a
            ld c, a
            xor a
            ld [t_ev], a
            ld [t_btl], a
            ld [t_end], a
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
.sp:        ld a, [hl+]                     ; specials: id, parameter
            ld c, a
            ld a, [hl+]
            push hl
            ld b, a
            ld a, c
            cp 1
            call z, guest_save
            ld a, c
            cp 2
            call z, guest_swap
            ld a, c
            cp 3
            call z, orb_boost
            ld a, c
            cp 4
            call z, choco_pos
            pop hl
            jr tk_run
.bad:       ld a, [t_buf]
            ld [t_res], a
            ret

tk_ops:     dw tk_ret, tk_ifs, tk_ifc, tk_map, tk_ev, tk_set, tk_show, tk_hide, tk_btl, tk_ifnomain
            dw tk_poke, tk_ifbit, tk_ifnbit, tk_goto, tk_additem, tk_guest, tk_song, tk_or, tk_and, tk_eor
            dw tk_set44, tk_iffull, tk_clr, tk_evv, tk_ifnpc, tk_addu, tk_remove, tk_end, tk_nop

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
tk_set:     ld a, [hl+]                     ; (ev_set / ev_clr take HL: the script pointer kept)
            push hl
            call ev_set
            pop hl
            jr tk_run
tk_clr:     ld a, [hl+]
            push hl
            call ev_clr
            pop hl
            jr tk_run
tk_show:    ld a, [hl+]                     ; set the switch and show the first person with that
            push hl                         ;   id (0E/98C7)
            push af
            call ev_set
            pop af
            ld c, a
            ld hl, npc + $0A
            ld b, NPC_N
.l:         ld a, [hl]
            cp c
            jr z, .f
            ld a, l
            add a, 16
            ld l, a
            dec b
            jr nz, .l
            jr .x
.f:         ld a, l
            and $F0
            ld l, a
            ld [hl], c
.x:         pop hl
            jp tk_run
tk_hide:    ld a, [hl+]                     ; clear the switch and hide the first person shown
            cp $FF                          ;   with that id (0E/9907: FF2 hides several people
            jr nz, .h                       ;   of one id by calling it again)
            ld a, [t_npc]
.h:         push hl
            push af
            call ev_clr
            pop af
            ld c, a
            ld hl, npc
            ld b, NPC_N
.l:         ld a, [hl]
            cp c
            jr z, .f
            ld a, l
            add a, 16
            ld l, a
            dec b
            jr nz, .l
            jr .x
.f:         ld [hl], 0
.x:         pop hl
            jp tk_run
tk_btl:     call tk_slot
            ld [t_bid], a
            ld a, 1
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
tk_guest:   ld a, [hl+]                     ; a guest joins (00/9C0C)
            push hl
            call guest_load
            pop hl
            jp tk_run
tk_addu:    ld a, [hl+]                     ; an item unless it is in the bag already (0E/9573)
            push hl
            ld c, a
            ld hl, save_page + $60
            ld b, 32
.f:         ld a, [hl+]
            cp c
            jr z, .have
            dec b
            jr nz, .f
            ld a, c
            call item_add
.have:      pop hl
            jp tk_run
tk_remove:  ld a, [hl+]                     ; an item out of the bag (0E/958C)
            push hl
            ld c, a
            ld hl, save_page + $60
            ld b, 32
.f:         ld a, [hl]
            cp c
            jr z, .rm
            inc hl
            dec b
            jr nz, .f
            jr .e
.rm:        ld [hl], 0
.e:         pop hl
            jp tk_run
tk_end:     ld a, 1
            ld [t_end], a
tk_nop:     jp tk_run
tk_ifnpc:   ld a, [hl+]
            ld b, a
            ld a, [t_npc]
            cp b
            jp z, tk_goto
            jp tk_skip2

guest_ld2:  ld a, [ev_par]                  ; (from the events: the guest in ev_par)
; A = guest (4-9): their records from 00/9100 + $80 (A - 4) -> slot 3 ($61C0: 64 bytes, $62C0:
; template bytes $40-$75); Leon (9) takes the name kept at $6276
guest_load: push af
            sub 4
            rrca
            and $80
            ld l, a
            pop af
            push af
            sub 4
            srl a
            add a, high(FD_GUEST)
            ld h, a
            push hl
            ld a, FD_BANK
            ld de, save_page + $1C0
            ld bc, $40
            call far_copy
            pop hl
            ld a, l
            add a, $40
            ld l, a
            ld a, FD_BANK
            ld de, save_page + $2C0
            ld bc, $36
            call far_copy
            pop af
            cp 9
            ret nz
            ld hl, save_page + $276
            ld de, save_page + $1C2
            ld bc, 6
            jp memcpy
; 0E/97FF: the guest's records kept ($61C0 -> $6090, $62C0 -> $60D0, $62F0 -> $62F6)
guest_save: ld hl, save_page + $1C0
            ld de, save_page + $090
            ld bc, $40
            call memcpy
            ld hl, save_page + $2C0
            ld de, save_page + $0D0
            ld bc, $30
            call memcpy
            ld hl, save_page + $2F0
            ld de, save_page + $2F6
            ld bc, 6
            jp memcpy
; 0E/9821: the guest's records and the kept ones swapped; $62F5, $61C1 cleared
guest_swap: ld hl, save_page + $1C0
            ld de, save_page + $090
            ld b, $40
            call .sw
            ld hl, save_page + $2C0
            ld de, save_page + $0D0
            ld b, $30
            call .sw
            ld hl, save_page + $2F0
            ld de, save_page + $2F6
            ld b, 6
            call .sw
            xor a
            ld [save_page + $2F5], a
            ld [save_page + $1C1], a
            ret
.sw:        ld a, [de]
            ld c, [hl]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .sw
            ret
; the Mysidian orbs (0E/A1BD): B = stat offset; the member (frame counter & $C0) gets +10 at
; $6100 + offset and + offset + $10, at most 99
orb_boost:  ld a, [frames]
            and $C0
            or b
            ld l, a
            ld h, high(save_page) + 1
            call .add
            ld a, l
            add a, $10
            ld l, a
.add:       ld a, [hl]
            add a, 10
            cp 100
            jr c, .s
            ld a, 99
.s:         ld [hl], a
            ret
; the chocobo caught (0E/A225): its position from $623E / $623F
choco_pos:  ld a, [save_page + $23E]
            ld [save_page + $009], a
            ld a, [save_page + $23F]
            ld [save_page + $00A], a
            ret
