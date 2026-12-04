; FF2 native engine: Magic (bank 1). Our own code, FF2's rules from its magic menu (0E/AF93,
; 0E/AADF): a spell chosen, then a second slot: the same slot casts it, another slot swaps the two
; (spell and level / exp), the slot after the 16th forgets the spell. Casting needs the caster not
; dead / stone / forgetful ($6101 & $D0), MP >= level; it costs level MP and gives 2 exp (level up at
; 100, up to 16; 0E/AC85). Field spells: Cure ($D4), Raise ($D5), Esuna ($D7) on one member or all
; (0E/A61B, A6A5, A6F4); Warp ($D0) and Teleport ($E6) close the menus and move the party (0E/AB75).
; Screen (the approved mock-up): the member header, the list (6 rows, scrolling: level, a bar to the
; next level, MP cost), the chosen spell's level, cost and progress below.

SP_CURE    = $D4
SP_RAISE   = $D5
SP_ESUNA   = $D7
SP_WARP    = $D0
SP_TELE    = $E6
MG_ROWS    = 6
MG_SLOTS   = 17             ; 16 spells and the 'forget' slot

section wram, $D600
mg_k:       ds 1            ; caster
mg_top:     ds 1            ; first slot shown
mg_sel:     ds 1            ; first chosen slot ($FF: none)
mg_lvl:     ds 1            ; casting: the spell's level (0-based)
mg_tgt:     ds 1            ; target (0-3, 4 = all)
mg_base:    ds 1            ; Cure's base (40 one, 10 all)
mg_mask:    ds 1            ; status bits cured (Raise $80, Esuna by level)
rng_i:      ds 1            ; FF2's random number: index ($F5) and direction ($F6)
rng_d:      ds 1

section bank 1, $6000
; A = member: the Magic screen until B
magic_run:  ld [mg_k], a
            ld a, $FF
            ld [mg_sel], a
.draw:      call mg_draw
.loop:      call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b                        ; B: drop the choice, else back
            jr z, .nb
            ld a, [mg_sel]
            cp $FF
            ret z
            ld a, $FF
            ld [mg_sel], a
            call mg_hands
            jr .loop
.nb:        bit 0, b
            jr nz, .a
            ld a, [mg_cur]
            bit 7, b
            jr z, .nd
            inc a
            cp MG_SLOTS
            jr c, .nd
            xor a
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, MG_SLOTS - 1
.nu:        ld [mg_cur], a
            call mg_scroll                  ; (NZ: the list moved)
            jr nz, .draw
            call mg_hands
            jr .loop
.a:         ld a, [mg_sel]
            cp $FF
            jr nz, .second
            ld a, [mg_cur]                  ; first choice (not the forget slot)
            cp 16
            jr nc, .loop
            ld [mg_sel], a
            call mg_hands
            jr .loop
.second:    ld b, a
            ld a, [mg_cur]
            cp b
            jr z, .cast
            cp 16                           ; the forget slot: forget the chosen spell
            jr c, .swap
            ld a, b
            call mg_forget
            jr .done
.swap:      call mg_swap
.done:      ld a, $FF
            ld [mg_sel], a
            jp .draw
.cast:      call mg_cast                    ; (the parked hand stays while the target is chosen)
            ld a, [f_warp]                  ; (Warp / Teleport: the menus close)
            and a
            ret nz
            ld a, $FF
            ld [mg_sel], a
            call tg_hoff
            jp .draw

; keep mg_cur inside the shown rows; NZ when mg_top changed
mg_scroll:  ld a, [mg_top]
            ld b, a
            ld a, [mg_cur]
            cp b
            jr c, .up
            sub b
            cp MG_ROWS
            jr c, .same
            ld a, [mg_cur]
            sub MG_ROWS - 1
            jr .set
.up:        ld a, [mg_cur]
.set:       ld [mg_top], a
            or 1
            ret
.same:      xor a
            ret

; the hand at mg_cur, a second hand at the chosen slot (if shown)
mg_hands:   ld a, [mg_top]
            ld b, a
            ld a, [mg_cur]
            sub b
            add a, 8
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 0
            call hand_at
            ld a, [mg_sel]                  ; the second hand: OAM 4-7
            cp $FF
            jr z, .h2
            ld b, a
            ld a, [mg_top]
            ld c, a
            ld a, b
            sub c
            jr c, .h2
            cp MG_ROWS
            jr nc, .h2
            add a, 8
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 3
            jp hand2_at
.h2:        ld b, $FF
            jp hand2_at

mg_draw:    call scr_new
            call mg_scroll
            ld a, 2                         ; (cyan bars)
            ld [acc_a], a
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 6
            call win
            ld b, 0
            ld c, 6
            ld d, 20
            ld e, 12
            call win
            ld a, [mg_k]
            ld [st_k], a
            call mem_hdr
            ld hl, mg_how
            ld b, 36
            ld c, 4
            ld a, S_DIM | S_COND
            call tx
            ld hl, mg_lbl                   ; column titles
            ld b, 16
            ld c, 7
            ld a, S_GOLD
            call tx
            ld b, 74
            ld c, 7
            ld a, S_GOLD
            call tx
            ld b, 150
            ld c, 7
            ld a, S_GOLD | S_RIGHT
            call tx
            ld a, [mg_top]
            ld [tmp + 2], a
            ld c, 8
.r:         push bc
            ld a, [tmp + 2]
            call mg_row
            pop bc
            ld hl, tmp + 2
            inc [hl]
            inc c
            ld a, c
            cp 8 + MG_ROWS
            jr nz, .r
            xor a                           ; no spell at all: a word in the empty list
            ld [mg_slot], a
            call mg_ptr
            ld b, 16
            xor a
.e:         or [hl]
            inc hl
            dec b
            jr nz, .e
            and a
            jr nz, .ne
            ld hl, mg_none
            ld b, 16
            ld c, 9
            ld a, S_DIM
            call tx
.ne:        call mg_info
            call scr_show
            jp mg_hands

; slot A on row C: name, level, a bar toward the next level, MP cost; slot 16: 'Forget'
mg_row:     cp 16
            jr c, .sp
            ret nz
            ld hl, mg_forg
            ld b, 16
            ld a, S_DIM
            jp tx
.sp:        ld [mg_slot], a
            call mg_ptr                     ; HL = spell id, DE = record 2 level / exp
            ld a, [hl]
            and a
            ret z
            push de
            push bc
            ld b, 16
            ld d, S_WHITE
            call tx_name
            pop bc
            pop hl
            push hl
            push bc
            ld a, [hl]                      ; level (0-based)
            inc a
            ld l, a
            ld h, 0
            ld b, 80
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
            pop bc
            pop hl
            push hl
            push bc
            ld a, [hl]                      ; MP = level + 1 (0-based level + 1)
            inc a
            ld l, a
            ld h, 0
            ld b, 150
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
            pop bc
            pop hl
            inc hl
            ld a, [hl]                      ; exp: a 40-pixel bar
            push bc
            ld b, a
            ld c, 40
            call mul8
            ld d, h
            ld e, l
            ld c, 100
            call div16_8
            pop bc
            ld b, 86
            ld d, 40
            jp bar

; the spell under the hand: its name and level, MP cost, progress (rows 14-16)
mg_info:    ld a, [mg_cur]
            cp 16
            ret nc
            ld [mg_slot], a
            call mg_ptr
            ld a, [hl]
            and a
            ret z
            push de
            ld b, 16
            ld c, 14
            ld d, S_GOLD
            call tx_name
            pop hl
            push hl
            call gl_clear                   ; 'Lv n'
            ld a, $95
            call gl_add
            ld a, $B9
            call gl_add
            ld a, $FF
            call gl_add
            ld a, [hl]
            inc a
            call gl_n8
            ld b, 150
            ld c, 14
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_glv
            ld hl, mg_cost
            ld b, 16
            ld c, 15
            ld a, S_DIM | S_COND
            call tx
            pop hl
            push hl
            ld a, [hl]
            inc a
            ld l, a
            ld h, 0
            ld b, 150
            ld c, 15
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
            ld hl, mg_nxt
            ld b, 16
            ld c, 16
            ld a, S_DIM | S_COND
            call tx
            pop hl
            inc hl
            call gl_clear
            ld a, [hl]
            call gl_n8
            ld a, $C6
            call gl_add
            ld b, 150
            ld c, 16
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_glv

; slot mg_slot of caster mg_k: HL = its spell ($6130 + s), DE = its level / exp ($6210 + 2 s)
mg_ptr:     ld a, [mg_k]
            call rec_k
            push hl
            ld de, $30
            add hl, de
            ld a, [mg_slot]
            add a, l
            ld l, a
            pop de                          ; (record 1)
            inc d                           ; record 2
            ld a, [mg_slot]
            add a, a
            add a, $10
            add a, e
            ld e, a
            ret

; swap slots mg_sel and mg_cur (spell, level, exp)
mg_swap:    ld a, [mg_sel]
            ld [mg_slot], a
            call mg_ptr
            push hl
            push de
            ld a, [mg_cur]
            ld [mg_slot], a
            call mg_ptr                     ; HL, DE = the second
            pop bc                          ; BC = the first's level / exp
            ld a, [bc]
            push af
            ld a, [de]
            ld [bc], a
            pop af
            ld [de], a
            inc bc
            inc de
            ld a, [bc]
            push af
            ld a, [de]
            ld [bc], a
            pop af
            ld [de], a
            pop bc                          ; the first's spell
            ld a, [bc]
            push af
            ld a, [hl]
            ld [bc], a
            pop af
            ld [hl], a
            ret

; forget slot A: spell, level and exp cleared
mg_forget:  ld [mg_slot], a
            call mg_ptr
            xor a
            ld [hl], a
            ld [de], a
            inc de
            ld [de], a
            ret

; cast slot mg_cur
mg_cast:    ld a, [mg_cur]
            ld [mg_slot], a
            ld a, [mg_k]
            call rec_k
            inc hl
            ld a, [hl]
            and $D0                         ; dead, stone, forgot: no magic
            jp nz, snd_err
            call mg_ptr
            ld a, [hl]
            and a
            ret z
            ld [tmp + 3], a                 ; the spell
            ld a, [de]
            ld [mg_lvl], a
            ld a, [mg_k]                    ; MP >= level + 1 (0E/AB5E)
            call rec_k
            ld de, 12
            add hl, de
            ld a, [mg_lvl]
            inc a
            ld b, a
            ld a, [hl+]
            cp b
            jr nc, .mp
            ld a, [hl]
            and a
            jp z, snd_err
.mp:        ld a, [tmp + 3]
            cp SP_CURE
            jr z, .cure
            cp SP_RAISE
            jr z, .raise
            cp SP_ESUNA
            jr z, .esuna
            cp SP_WARP
            jp z, mg_warp
            cp SP_TELE
            jp z, mg_warp
            jp snd_err
.cure:      ld hl, cure_cast                ; (cast again and again while the MP lasts; the
            jr .go                          ;   target window stays, FF1's rule; refused: an
.raise:     ld a, $80                       ;   error sound, choose again)
            ld [mg_mask], a
            ld hl, raise_cast
            jr .go
.esuna:     ld hl, mg_esuna
.go:        ld a, l
            ld [mg_fn], a
            ld a, h
            ld [mg_fn + 1], a
            ld a, 1
            ld [tg_what], a
            call pick_target
.t:         jr c, .q
            ld hl, mg_fn
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call .jp
            jr c, .no
            call mg_spent
            call mg_again
            jr c, .q
.no:        jr nc, .nr
            ld hl, mg_draw
            call tg_refuse
.nr:        call tg_loop
            jr .t
.q:         xor a
            ld [tg_what], a
            ret
.jp:        jp hl
; Esuna on mg_tgt (mask by level and target count); carry: refused
mg_esuna:   ld a, [mg_lvl]                  ; mask: table[level + 1] (all) / [level + 2] (one)
            inc a
            ld b, a
            ld a, [mg_tgt]
            cp 4
            ld a, b
            jr z, .ea
            inc a
.ea:        ld hl, esuna_tbl
            add a, l
            ld l, a
            jr nc, .en
            inc h
.en:        ld a, [hl]
            ld [mg_mask], a
            jp cleanse_cast

; after a cast: carry if the MP no longer covers another, else the screen rebuilt in place with
; the target window over it (the new HP and MP shown)
mg_again:   ld a, [mg_k]
            call rec_k
            ld de, 12
            add hl, de
            ld a, [mg_lvl]
            inc a
            ld b, a
            ld a, [hl+]
            sub b
            ld a, [hl]
            sbc a, 0
            ret c
            ld hl, mg_draw
; HL = the screen's builder: rebuilt under the target window, shown in place
tg_again:   ld a, 1
            ld [scr_hold], a
            call .jp
            xor a
            ld [scr_hold], a
            call tg_hand
            ld a, 2
            ld [scr_quiet], a
            call tg_draw
            and a
            ret
.jp:        jp hl
; the cast went through: MP - (level + 1), exp + 2, level up at 100 (0E/AC85)
mg_spent:   ld a, [mg_k]
            call rec_k
            ld de, 12
            add hl, de
            ld a, [mg_lvl]
            inc a
            ld b, a
            ld a, [hl]
            sub b
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            call mg_ptr
            inc de
            ld a, [de]
            add a, 2
            cp 100
            jr nc, .up
            ld [de], a
            ret
.up:        dec de
            ld a, [de]
            inc a
            cp 16
            ret nc
            ld [de], a
            inc de
            xor a
            ld [de], a
            ret

; ---- Warp / Teleport (A = the spell; 0E/AB75, ABB3): on a normal map only (the world map: refused);
; a map with 00/9400 bit 7: "invisible energy field", nothing spent; else MP and exp as every cast,
; FF2's words about the spell, the menus closed, and the field moves the party (fld.s .back): Warp
; level + 1 maps back the way it came, Teleport to the world map, costing the caster HP / (16 -
; level), the level after this cast's growth (0E/A83A; 1 HP at least)
mg_warp:    ld b, a
            ld a, [f_on]
            and a
            jp z, snd_err
            ld a, [f_wld]
            and a
            jp nz, snd_err
            push bc
            ld hl, FD_NOWARP
            ld a, [f_map]
            add a, l
            ld l, a
            ld a, FD_BANK
            call far_byte
            pop bc
            bit 7, a
            jr z, .ok
            ld a, $47
            jr mg_wmsg
.ok:        push bc
            call mg_spent
            pop bc
            ld a, b
            cp SP_WARP
            jr z, .w
            ld a, $3B
            call mg_wmsg
            call mg_ptr
            ld a, [de]
            xor $0F
            inc a
            ld c, a
            ld a, [mg_k]
            call rec_k
            ld de, 8
            add hl, de
            push hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            call div16_8
            ld a, d
            or e
            jr nz, .h
            inc e
.h:         pop hl
            ld a, e
            ld [hl+], a
            ld [hl], d
            ld a, $FF
            jr .go
.w:         ld a, $37
            call msg_wait
            ld a, [mg_lvl]
            inc a
.go:        ld [f_warp], a
            ret
; FF2's words about the spell: a window of six lines (rows 10-17) until A or B
mg_wmsg:    ld c, 10
            ld e, 8
            call msg_at
            jp msg_show

esuna_tbl:  db $00, $02, $06, $0E, $1E, $3E, $7E, $FE, $FE, $FE, $FE, $FE, $FE, $FE, $FE, $FE, $FE, $FE

; ---- Cure (0E/A61B): one target: not dead / stone, not at full HP; heal (40 + (0..39)) x level;
; all: each present living member (10 + (0..9)) x level. Carry: refused (choose again).
cure_cast:  ld a, [mg_tgt]
            cp 4
            jr z, .all
            call tgt_rec
            call can_cure
            ret c
            ld a, 40
            call heal_one
            and a
            ret
.all:       xor a                           ; anyone curable? (0E/A669)
.ck:        push af
            call mem_here
            jr nz, .cn
            pop af
            push af
            call rec_k
            call can_cure
            jr nc, .ok
.cn:        pop af
            inc a
            cp 4
            jr nz, .ck
            scf
            ret
.ok:        pop af
            xor a
.each:      push af
            call mem_here
            jr nz, .en
            pop af
            push af
            call rec_k
            inc hl
            ld a, [hl-]
            and $C0
            jr nz, .en
            ld a, 10
            call heal_one
.en:        pop af
            inc a
            cp 4
            jr nz, .each
            and a
            ret
; HL = record 1: carry unless it can be cured (not dead / stone, HP below max: 0E/A600)
can_cure:   push hl
            inc hl
            ld a, [hl]
            and $C0
            jr nz, .no
            ld de, 7
            add hl, de                      ; HP
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, d                         ; HP < max?
            cp b
            jr c, .yes
            jr nz, .no
            ld a, e
            cp c
            jr c, .yes
.no:        pop hl
            scf
            ret
.yes:       pop hl
            and a
            ret
; HL = record 1, A = base: HP += (base + (0..base-1)) x (level + 1), up to max (0E/A91F)
heal_one:   push hl
            ld b, a
            call rand_part                  ; A = base + (base x rnd >> 8)
            ld b, a
            ld a, [mg_lvl]
            inc a
            ld c, a
            call mul8                       ; HL = B x C
            ld d, h
            ld e, l
            pop hl
            push hl
            ld bc, 8
            add hl, bc
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl-], a
            pop hl
            jp hp_cap
; HL = record 1: HP capped at max HP
hp_cap:     push hl
            ld de, 8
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
            ret

; ---- Raise (0E/A6A5): one: must be dead; HP = max / (16 - level); all: every present dead member,
; HP = max / (16 - level) / 2. Carry: refused.
raise_cast: ld a, [mg_tgt]
            cp 4
            jr z, .all
            call tgt_rec
            call cleanse_one                ; (clears the dead bit, HP 1; carry when not dead)
            ret c
            call raise_hp
            and a
            ret
.all:       call any_has
            ret c
            xor a
.each:      push af
            call mem_here
            jr nz, .en
            pop af
            push af
            call rec_k
            inc hl
            ld a, [mg_mask]
            and [hl]
            dec hl
            jr z, .en
            push hl
            inc hl
            ld a, [mg_mask]
            cpl
            and [hl]
            ld [hl], a
            pop hl
            push hl
            call raise_hp
            pop hl
            ld de, 9                        ; HP / 2
            add hl, de
            srl [hl]
            dec hl
            rr [hl]
.en:        pop af
            inc a
            cp 4
            jr nz, .each
            and a
            ret
; HL = record 1: HP = max HP / (16 - level) (0E/A80E)
raise_hp:   push hl
            ld de, 10
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [mg_lvl]
            xor $0F
            inc a
            ld c, a
            call div16_8                    ; DE = DE / C
            pop hl
            push hl
            ld bc, 8
            add hl, bc
            ld a, e
            ld [hl+], a
            ld [hl], d
            pop hl
            ret

; ---- Esuna (0E/A6F4): one: must have one of the mask's ailments; all: someone must. Clears them
; (a dead member cured gets HP 1). Carry: refused.
cleanse_cast: ld a, [mg_tgt]
            cp 4
            jr z, .all
            call tgt_rec
            call cleanse_one
            ret
.all:       call any_has
            ret c
            xor a
.each:      push af
            call mem_here
            jr nz, .en
            pop af
            push af
            call rec_k
            inc hl
            ld a, [mg_mask]
            and [hl]
            dec hl
            call nz, cleanse_one
.en:        pop af
            inc a
            cp 4
            jr nz, .each
            and a
            ret
; HL = record 1: carry unless it has an ailment of mg_mask; then cleared (dead: HP 1) (0E/A734)
cleanse_one: push hl
            inc hl
            ld a, [mg_mask]
            and [hl]
            jr nz, .yes
            pop hl
            scf
            ret
.yes:       bit 7, a
            jr z, .nd
            push hl
            ld de, 7
            add hl, de
            ld [hl], 1
            pop hl
.nd:        ld a, [mg_mask]
            cpl
            and [hl]
            ld [hl], a
            pop hl
            and a
            ret
; carry unless a present member has an ailment of mg_mask (0E/A75B)
any_has:    xor a
.l:         push af
            call mem_here
            jr nz, .n
            pop af
            push af
            call rec_k
            inc hl
            ld a, [mg_mask]
            and [hl]
            jr nz, .y
.n:         pop af
            inc a
            cp 4
            jr nz, .l
            scf
            ret
.y:         pop af
            and a
            ret

; HL = record 1 of the target
tgt_rec:    ld a, [mg_tgt]
            jp rec_k

; ---- FF2's random number (fix:C5AD): a walk through the ROM's 256-byte table, turning back at
; the ends; A = the number
rand:       push hl
            push bc
            ld a, [rng_d]
            bit 7, a
            ld hl, rng_i
            jr nz, .neg
            inc [hl]
            jr nz, .get
            jr .flip
.neg:       dec [hl]
            jr nz, .get
.flip:      ld a, [rng_d]
            add a, $A0
            ld [rng_d], a
.get:       ld l, [hl]
            ld h, 0
            ld bc, UIG_RNG
            add hl, bc
            ld a, UIGFX_BANK
            call far_byte
            pop bc
            pop hl
            ret
; B = base: A = base + (base x rnd) >> 8 (0E/A7A3)
rand_part:  call rand
            ld c, a
            push bc
            call mul8
            pop bc
            ld a, h
            add a, b
            ret
; HL = B x C
mul8:       ld hl, 0
            ld d, 0
            ld e, c
            ld a, b
.l:         and a
            ret z
            srl a
            jr nc, .s
            add hl, de
.s:         sla e
            rl d
            jr .l
; DE = DE / C (16 by 8 bits, C > 0)
div16_8:    ld hl, 0
            ld b, 16
.l:         sla e
            rl d
            rl l
            rl h
            ld a, h
            and a
            jr nz, .sub
            ld a, l
            cp c
            jr c, .n
.sub:       ld a, l
            sub c
            ld l, a
            ld a, h
            sbc a, 0
            ld h, a
            inc e
.n:         dec b
            jr nz, .l
            ret

; ---- the target: a window over the list with each member's name and HP, and 'All' (0E/AE08);
; A -> mg_tgt (0-3, 4 all), B -> carry
pick_target: call tg_draw
tg_loop:
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            jr nz, .b
            bit 0, b
            jr nz, .a
            ld a, [tg_cur]
            bit 7, b
            jr z, .nd
            call tg_next
.nd:        bit 6, b
            jr z, .nu
            call tg_prev
.nu:        ld [tg_cur], a
            call tg_hand
            jr .l
.a:         ld a, [tg_cur]
            ld [mg_tgt], a
            and a
            ret
.b:         scf
            ret
; next / previous target position: present members and 4 (all)
tg_next:    ld c, 5
.l:         inc a
            cp 5
            jr c, .c
            xor a
.c:         cp 4
            jr nz, .m
            ld d, a
            ld a, [tg_noall]
            and a
            ld a, d
            ret z
            jr .l
.m:
            push af
            call mem_here
            pop de
            ld a, d
            ret z
            dec c
            jr nz, .l
            ret
tg_prev:    ld c, 5
.l:         dec a
            cp $FF
            jr nz, .c
            ld a, 4
.c:         cp 4
            jr nz, .m
            ld d, a
            ld a, [tg_noall]
            and a
            ld a, d
            ret z
            jr .l
.m:
            push af
            call mem_here
            pop de
            ld a, d
            ret z
            dec c
            jr nz, .l
            ret
tg_hand:    ld a, [tg_cur]                  ; rows 8 + 2 k; All: a hand on every member (FF1's rule)
            cp 4
            jr z, .all
            call tg_hoff
            ld a, [tg_cur]
            add a, a
            add a, 8
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 23
            jp hand_at
.all:       xor a
.m:         push af
            ld e, a
            add a, a
            add a, 8
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 23
            ld a, e
            push bc
            call mem_here
            pop bc
            jr z, .h
            ld b, $FF
.h:         pop af
            push af
            and a
            jr nz, .x
            call hand_at
            jr .n
.x:         inc a                           ; (members 1-3: OAM 8-19; OAM 4-7 the parked hand)
            swap a
            add a, low(oam_buf)
            ld l, a
            ld h, high(oam_buf)
            call handx_at
.n:         pop af
            inc a
            cp 4
            jr nz, .m
            ret
; the extra hands (OAM 8-19) hidden
tg_hoff:    ld b, $FF
            ld hl, oam_buf + 32
            call handx_at
            ld b, $FF
            ld hl, oam_buf + 48
            call handx_at
            ld b, $FF
            ld hl, oam_buf + 64
            jp handx_at
; the bottom row: the caster's MP (tg_what 1) or the item and how many the bag holds (2)
tg_info:    ld a, [tg_what]
            and a
            ret z
            dec a
            jr nz, .it
            ld hl, s_mp
            ld b, 100
            ld c, 16
            ld a, S_DIM | S_COND
            call tx
            ld a, [mg_k]
            call rec_k
            ld de, 12
            add hl, de
            ld b, 150
            ld c, 16
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_cm
.it:        ld a, [it_item]
            ld b, 40
            ld c, 16
            ld d, S_WHITE
            call tx_name
            call it_count
            ld l, a
            ld b, 150
            ld c, 16
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_xn
tg_draw:    ld b, 3                         ; over the list: rows 6-17
            ld c, 6
            ld d, 17
            ld e, 12
            call win
            ld hl, tg_ttl
            ld b, 40
            ld a, [tg_msg]                  ; (a refusal: FF1's words in its place)
            and a
            ld a, S_GOLD
            jr z, .tt
            ld hl, tg_noef
            ld b, 33                        ; (inside the frame: x 32-151)
            ld a, S_WHITE | S_COND
.tt:        ld c, 7
            call tx
            xor a
.m:         push af
            call mem_here
            jr nz, .n
            pop af
            push af
            call rec_k
            pop af
            push af
            add a, a
            add a, 8
            ld c, a
            push hl
            push bc
            inc hl
            inc hl
            ld b, 40
            ld e, 6
            ld a, S_WHITE
            call tx_n
            pop bc
            pop hl
            ld de, 8
            add hl, de
            ld b, 150
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_cm
.n:         pop af
            inc a
            cp 4
            jr nz, .m
            ld a, [tg_noall]
            and a
            jr nz, .na
            ld hl, tg_all
            ld b, 40
            ld c, 16
            ld a, S_WHITE
            call tx
.na:        call tg_info
            call scr_show
            ld a, [tg_cur]                  ; (a present member, or All)
            cp 4
            jr z, .all
            call mem_here
            jr z, .k
            ld a, [tg_cur]
            call tg_next
            ld [tg_cur], a
.k:         jp tg_hand
.all:       ld a, [tg_noall]
            and a
            jr z, .k
            ld a, 3
            call tg_next
            ld [tg_cur], a
            jr .k

mg_lbl:     db @"Spell", 0, @"Lv", 0, @"MP", 0
mg_how:     db @"Use  Swap  Forget", 0
mg_cost:    db @"MP cost", 0
mg_none:    db @"No spells learned", 0
mg_nxt:     db @"Next level", 0
mg_forg:    db @"Forget", 0
tg_ttl:     db @"On whom?", 0
tg_all:     db @"All", 0
tg_noef:    db @"It wouldn't have any effect.", 0

; ---- a refusal on the target window (FF1, owner 2026-11-22): the error sound and FF1's words (It wouldn't have
; any effect) in place of the title, until a press or about a second and a half; HL = the screen's
; builder (tg_again)
tg_refuse:  push hl
            call snd_err
            ld a, 1
            ld [tg_msg], a
            pop hl
            push hl
            call tg_again
            ld b, 90
.w:         push bc
            call wait_frame
            pop bc
            ld a, [pad_new]
            and PAD_A | PAD_B
            jr nz, .x
            dec b
            jr nz, .w
.x:         xor a
            ld [tg_msg], a
            pop hl
            jp tg_again

section wram, $D620
mg_slot:    ds 1
tg_msg:     ds 1            ; tg_draw: the refusal's words in place of the title
mg_fn:      ds 2            ; the spell's cast routine (cast again and again)
