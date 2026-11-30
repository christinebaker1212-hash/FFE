; FF2 native engine: Status (bank 1). Our own code, FF2's values as its own status screen shows them
; (system text 39: the values {10:20}-{10:37}, decoder 0E/8924): stats from the modified values
; ($6120-$6125), attack $6118, hit rate $6116-$6117 and evasion / magic defence $612A-$612D as
; 'multiplier-percent', skill levels $6200 + 2 k as 'level-exp' (level stored 0-based).
; Page 1: stats (a '+' beside the ones that rose in the last battle) and battle values; page 2:
; weapon skills (FF2's icons), evasion and magic defence with their level and exp toward 100.
; Left / right: page; up / down: member; B: back.

section wram, $D5A0
st_k:       ds 1            ; member shown
st_page:    ds 1            ; 0 / 1 (kept: cursor memory)
st_off:     ds 1            ; st_lvexp: the record-2 offset
stat_prev:  ds 4 * 6        ; base stats at the last battle's start (the battle sets them; 0: none)

section bank 1, $5800
; A = member: the Status screens until B
status_run: ld [st_k], a
.draw:      call st_draw
.loop:      call wait_frame
            ld a, [pad_new]
            bit 1, a                        ; B: back
            ret nz
            ld b, a
            and PAD_LEFT | PAD_RIGHT
            jr z, .nlr
            ld a, [st_page]
            xor 1
            ld [st_page], a
            jr .draw
.nlr:       bit 7, b
            jr z, .nd
            ld a, [st_k]
            call next_member
            ld [st_k], a
            jr .draw
.nd:        bit 6, b
            jr z, .loop
            ld a, [st_k]
            call prev_member
            ld [st_k], a
            jr .draw

st_draw:    call scr_new
            ld a, $FF
            ld [cur_x], a
            call hand_put
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 18
            call win
            ld a, [st_k]
            call mem_hdr                    ; portrait, name, HP, MP (rows 1-4)
            ld a, [st_page]
            and a
            jr nz, .p2
            call st_stats
            jp scr_show
.p2:        call st_skills
            jp scr_show

; page 1: the six stats, then the battle values
st_stats:   ld hl, st_lbl1
            ld c, 6
.l:         ld b, 1
            push bc
            call put_str
            pop bc
            inc c
            ld a, c
            cp 17
            jr nz, .l
            ld c, 0                         ; stats: modified values $6120-$6125
.s:         push bc
            call rec_ptr
            ld de, $20
            add hl, de
            ld a, c
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [hl]
            ld e, a
            ld a, c
            add a, 6
            ld c, a
            ld a, e
            ld b, 17
            call num8_at
            pop bc
            push bc
            call st_rose                    ; '+' when it rose in the last battle
            jr z, .nr
            ld a, c
            add a, 6
            ld c, a
            ld b, 18
            call cell
            ld a, $CE                       ; ('+')
            ld [hl], a
.nr:        pop bc
            inc c
            ld a, c
            cp 6
            jr nz, .s
            call rec_ptr0                   ; attack ($6118)
            ld de, $18
            add hl, de
            ld a, [hl]
            ld b, 19
            ld c, 12
            call num8_at
            call rec_ptr0                   ; hit rate: hits-% ($6116, $6117)
            ld de, $16
            add hl, de
            ld c, 13
            call st_pair
            call rec_ptr0                   ; defence ($6129)
            ld de, $29
            add hl, de
            ld a, [hl]
            ld b, 19
            ld c, 14
            call num8_at
            call rec_ptr0                   ; evasion, magic defence: the percent, as FF2's own
            ld de, $2B                      ;   status window ($612B, $612D; the counts are the
            add hl, de                      ;   levels on page 2)
            ld c, 15
            call st_pct
            call rec_ptr0
            ld de, $2D
            add hl, de
            ld c, 16
st_pct:     push bc
            call gl_clear
            ld l, [hl]
            ld h, 0
            call gl_num
            ld a, $C6                       ; ('%')
            call gl_add
            pop bc
            ld b, 19
            jp gl_draw
; [HL] = multiplier, [HL + 1] = percent: 'm-p%' right-aligned before column 19, row C
st_pair:    push bc
            call gl_clear
            ld a, [hl+]
            push hl
            ld l, a
            ld h, 0
            call gl_num
            ld a, $C2                       ; ('-')
            call gl_add
            pop hl
            ld l, [hl]
            ld h, 0
            call gl_num
            ld a, $C6                       ; ('%')
            call gl_add
            pop bc
            ld b, 19
            jp gl_draw

; Z unless stat C of member st_k rose since stat_prev (0 = no snapshot)
st_rose:    ld a, [st_k]
            ld l, a
            add a, a
            add a, l
            add a, a                        ; 6 k
            add a, c
            ld hl, stat_prev
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [hl]
            and a
            ret z
            ld e, a
            push de
            call rec_ptr0
            ld de, $10                      ; base stat now
            add hl, de
            ld a, c
            add a, l
            ld l, a
            jr nc, .m
            inc h
.m:         pop de
            ld a, [hl]
            cp e
            jr z, .z
            jr c, .z
            or 1                            ; NZ: rose
            ret
.z:         xor a
            ret

; page 2: weapon skills ($6200 + 2 k: level, exp), evasion ($6230), magic defence ($6232)
st_skills:  ld b, 1
            ld c, 6
            ld hl, st_lbl2
            call put_str
            ld c, 0
.k:         push bc
            ld a, c                         ; icon $6E + k
            add a, T_ICON0
            ld e, a
            ld a, c
            add a, 7
            ld c, a
            ld b, 2
            push bc
            call cell
            ld [hl], e
            pop bc
            pop de                          ; (E = k)
            push de
            ld a, e
            add a, a
            call st_lvexp                   ; row C: level and exp of rec2 + 2 k
            pop bc
            inc c
            ld a, c
            cp 8
            jr nz, .k
            ld hl, st_lbl3                  ; Evasion, Magic Defence
            ld b, 1
            ld c, 15
            push bc
            call put_str
            pop bc
            inc c
            call put_str
            ld a, $30
            ld c, 15
            call st_lvexp
            ld a, $32
            ld c, 16
            ; fall through
; A = offset in record 2 (level 0-based, exp): the level (ending column 10) and 'e/100' (ending
; column 18), row C
st_lvexp:   push bc
            ld [st_off], a
            call rec_ptr0
            inc h                           ; record 2
            ld a, [st_off]
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         pop bc
            push bc
            push hl
            ld a, [hl]
            inc a
            ld b, 11
            call num8_at
            pop hl
            inc hl
            pop bc
            push bc
            call gl_clear
            ld l, [hl]
            ld h, 0
            call gl_num
            ld a, T_SLASH
            call gl_add
            ld a, T_DIGIT0 + 1
            call gl_add
            ld a, T_DIGIT0
            call gl_add
            call gl_add
            pop bc
            ld b, 19
            jp gl_draw

st_lbl1:    db @"Strength", 0
            db @"Agility", 0
            db @"Stamina", 0
            db @"Intelligence", 0
            db @"Spirit", 0
            db @"Magic Power", 0
            db @"Attack", 0
            db @"Hit Rate", 0
            db @"Defense", 0
            db @"Evasion", 0
            db @"Magic Defense", 0
st_lbl2:    db @"Skill   Lv     Exp", 0
st_lbl3:    db @"Evade", 0
            db @"M.Evade", 0

; ---- the member header (rows 1-4, used by Status, Magic, Equip): portrait, name, status word or
; Right- / Left-handed, HP and MP current/max
mem_hdr:    ld [mem_k], a
            call mem_rec
            ld a, [hl]                      ; portrait id
            push hl
            inc hl
            ld a, [hl-]
            call portrait_id
            ld b, 1
            ld c, 1
            call portrait
            pop hl
            push hl
            inc hl
            inc hl
            ld b, 5
            ld c, 1
            call put_ff2
            pop hl
            push hl
            inc hl
            ld a, [hl]
            call status_word
            jr nz, .sw
            pop hl
            push hl
            ld d, $FE                       ; Right-handed / Left-handed (bit 7 of $6100)
            bit 7, [hl]
            jr z, .sw
            inc d
.sw:        ld a, d
            ld b, 5
            ld c, 4
            call put_sys
            ld b, 5
            ld c, 2
            ld hl, s_hp
            call put_str
            ld b, 5
            ld c, 3
            ld hl, s_mp
            call put_str
            pop hl
            push hl
            ld de, 8
            add hl, de
            ld c, 2
            call curmax_at
            pop hl
            ld de, 12
            add hl, de
            ld c, 3
            ; fall through
; [HL] = current, [HL + 2] = maximum (16 bits): 'cur/max' right-aligned before column 19, row C
curmax_at:  push bc
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            push bc
            call gl_clear
            ld h, d
            ld l, e
            call gl_num
            ld a, T_SLASH
            call gl_add
            pop hl
            call gl_num
            pop bc
            ld b, 19
            jp gl_draw

; A = value (8 bits): right-aligned before column B, row C
num8_at:    push bc
            ld l, a
            ld h, 0
            call gl_clear
            call gl_num
            pop bc
            jp gl_draw

; HL = record 1 of member mem_k / st_k
mem_rec:    ld a, [mem_k]
            jr rec_k
rec_ptr0:   ld a, [st_k]
rec_k:      push de
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, save_page + $100
            add hl, de
            pop de
            ret
rec_ptr:    jr rec_ptr0

; A = status byte -> portrait (b14:8852): dead 11, stone 10, toad 9, else the id ([HL] & $0F)
portrait_id: ld d, 11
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
            ret
.q:         ld a, d
            ret

; A = member -> Z when present (bit 7 of $6235 + 64 k clear)
mem_here:   call rec_k
            inc h
            ld de, $35
            add hl, de
            bit 7, [hl]
            ret
; A = member -> the next / previous present member (round)
next_member: ld b, 4
.l:         inc a
            and 3
            push af
            call mem_here
            pop de
            ld a, d
            ret z
            dec b
            jr nz, .l
            ret
prev_member: ld b, 4
.l:         dec a
            and 3
            push af
            call mem_here
            pop de
            ld a, d
            ret z
            dec b
            jr nz, .l
            ret

section wram, $D5C0
mem_k:      ds 1
