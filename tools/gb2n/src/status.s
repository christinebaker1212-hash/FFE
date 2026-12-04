; FF2 native engine: Status (bank 1). Our own code, FF2's values as its own status screen shows them
; (system text 39: the values {10:20}-{10:37}, decoder 0E/8924): stats from the modified values
; ($6120-$6125), attack $6118, hit rate $6116-$6117 and evasion / magic defence $612A-$612D as
; 'multiplier-percent', skill levels $6200 + 2 k as 'level-exp' (level stored 0-based).
; Page 1: stats (a '+' beside the ones that rose in the last battle) and battle values; page 2:
; weapon skills (FF2's icons), evasion and magic defence with their level and exp toward 100.
; Left / right: page; up / down: member; B: back.

section wram, $D5A0
st_k:       ds 1            ; member shown
st_off:     ds 2            ; st_row: the record-2 offset, the row
section wram, $C5A0           ; (not under the battle's random table)
stat_prev:  ds 4 * 6        ; base stats at the last battle's start (battle_go sets them; 0: none)
st_h:       ds 2            ; the hands' weapon types (their skills shown even unused)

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
            ld a, [st_page]                 ; (the skills page: cyan bars)
            and a
            jr z, .a
            ld a, 2
            ld [acc_a], a
.a:         ld a, $FF
            ld [cur_x], a
            call hand_put
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 6
            call win
            ld a, [st_k]
            call mem_hdr                    ; portrait, name, HP, MP (rows 1-3)
            ld hl, st_ttl                   ; right column: page title, row, handedness, page
            ld a, [st_page]
            and a
            jr z, .t
            ld hl, st_ttl2
.t:         ld b, 150
            ld c, 1
            ld a, S_GOLD | S_RIGHT
            call tx
            ld a, [st_k]
            call or_rowp
            ld hl, st_front
            bit 0, [hl]
            jr nz, .fr
            ld hl, st_back
.fr:        ld b, 150
            ld c, 2
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            call rec_ptr0
            ld d, $FE                       ; Right- / Left-handed (FF2's words $FE / $FF)
            bit 7, [hl]
            jr z, .h
            inc d
.h:         ld a, d
            ld b, 150
            ld c, 3
            ld d, S_DIM | S_COND | S_RIGHT
            call tx_sys
            ld hl, st_pg1
            ld a, [st_page]
            and a
            jr z, .pg
            ld hl, st_pg2
.pg:        ld b, 150
            ld c, 4
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            ld a, [st_page]
            and a
            jr nz, .p2
            call st_stats
            jp scr_show
.p2:        call st_skills
            jp scr_show

; page 1: Growth (the six stats, '+1' in green for those that rose in the last battle) and Battle
st_stats:   ld b, 0
            ld c, 6
            ld d, 10
            ld e, 12
            call win
            ld b, 10
            ld c, 6
            ld d, 10
            ld e, 12
            call win
            ld hl, st_grow
            ld b, 8
            ld c, 7
            ld a, S_GOLD
            call tx
            ld hl, st_lbl1                  ; labels rows 8-13
            ld c, 8
.l:         ld b, 8
            ld a, S_WHITE | S_COND
            push bc
            call tx
            pop bc
            inc c
            ld a, c
            cp 14
            jr nz, .l
            ld c, 0                         ; values: modified stats $6120-$6125
.s:         push bc
            call rec_ptr0
            ld de, $20
            add hl, de
            ld a, c
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld l, [hl]
            ld h, 0
            pop bc
            push bc
            push hl
            call st_rose                    ; (risen: the value in green too, as its '+1')
            pop hl
            ld a, S_WHITE | S_COND | S_RIGHT
            jr z, .vc
            ld a, S_ACC | S_COND | S_RIGHT
.vc:        push af
            ld a, c
            add a, 8
            ld c, a
            pop af
            ld b, 58
            call tx_num
            pop bc
            push bc
            call st_rose
            jr z, .nr
            ld a, c
            add a, 8
            ld c, a
            ld b, 60
            ld hl, st_up
            ld a, S_ACC | S_COND
            call tx
.nr:        pop bc
            inc c
            ld a, c
            cp 6
            jr nz, .s
            ld c, 5                         ; the legend, when a stat rose
.lg:        push bc
            call st_rose
            pop bc
            jr nz, .lgy
            dec c
            bit 7, c
            jr z, .lg
            jr .lgn
.lgy:       ld hl, st_leg
            ld b, 8
            ld c, 15
            ld a, S_DIM | S_COND
            call tx
.lgn:
            ld hl, st_btl                   ; Battle
            ld b, 88
            ld c, 7
            ld a, S_GOLD
            call tx
            ld hl, st_lbl2
            ld c, 8
.l2:        ld b, 88
            ld a, S_WHITE | S_COND
            push bc
            call tx
            pop bc
            inc c
            ld a, c
            cp 13
            jr nz, .l2
            call rec_ptr0                   ; Attack: hits x attack ($6116, $6118)
            push hl
            call gl_clear
            ld de, $16
            add hl, de
            ld a, [hl]
            call gl_n8
            call gl_x
            pop hl
            push hl
            ld de, $18
            add hl, de
            ld a, [hl]
            call gl_n8
            ld c, 8
            call st_val
            pop hl                          ; Hit: percent ($6117)
            push hl
            ld de, $17
            add hl, de
            call gl_clear
            ld a, [hl]
            call gl_n8
            ld a, $C6
            call gl_add
            ld c, 9
            call st_val
            pop hl                          ; Defense ($6129)
            push hl
            ld de, $29
            add hl, de
            call gl_clear
            ld a, [hl]
            call gl_n8
            ld c, 10
            call st_val
            pop hl                          ; Evade: count x percent ($612A, $612B)
            push hl
            ld de, $2A
            add hl, de
            ld c, 11
            call st_pair
            pop hl                          ; M.Evade ($612C, $612D)
            ld de, $2C
            add hl, de
            ld c, 12
            ; fall through
; [HL] = count, [HL + 1] = percent: 'nx p%' right-aligned at 150, row C
st_pair:    push bc
            call gl_clear
            ld a, [hl+]
            push hl
            call gl_n8
            call gl_x
            pop hl
            ld a, [hl]
            call gl_n8
            ld a, $C6
            call gl_add
            pop bc
st_val:     ld b, 150
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_glv
; gl += 'x '
gl_x:       ld a, $BB
            call gl_add
            ld a, $FF
            jp gl_add
; gl += A (decimal)
gl_n8:      ld l, a
            ld h, 0
            jp gl_num

; A = a hand's item -> its weapon type (bare: 0, the fist; not a weapon: $FF); HL kept
st_htype:   and a
            ret z
            cp $30
            jr nc, .w
            ld a, $FF
            ret
.w:         push hl
            sub $30
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de                      ; 9 x index
            ld de, PR_WEAPON
            add hl, de
            ld a, PROP_BANK
            call far_byte
            pop hl
            ret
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

; page 2: the weapon skills in use (level 2 or up, or exp), evade and magic evade: level, a bar to
; the next level and its percent
st_skills:  ld b, 0
            ld c, 6
            ld d, 20
            ld e, 12
            call win
            ld hl, st_wpn
            ld b, 8
            ld c, 7
            ld a, S_GOLD
            call tx
            ld hl, st_next
            ld b, 150
            ld c, 7
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            ld a, 8
            ld [st_off + 1], a              ; (the next row)
            call rec_ptr0                   ; the hands' weapon types (record 1 + $1C, $1D)
            ld de, $1C
            add hl, de
            ld a, [hl+]
            call st_htype
            ld [st_h], a
            ld a, [hl]
            call st_htype
            ld [st_h + 1], a
            ld c, 0
.k:         push bc
            call rec_ptr0                   ; skill k: level 0-based $6200 + 2 k, exp
            inc h
            ld a, c
            add a, a
            add a, l
            ld l, a
            ld a, [hl+]
            or [hl]
            jr nz, .sh
            ld a, c                         ; (unused, but a weapon of that type in hand)
            ld hl, st_h
            cp [hl]
            jr z, .sh
            inc hl
            cp [hl]
            jr nz, .nk
.sh:
            ld a, [st_off + 1]
            cp 15
            jr nc, .nk                      ; (7 rows at most)
            pop bc
            push bc
            ld a, c                         ; its name
            ld hl, st_sk
            call st_nth
            ld a, c
            add a, a
            call st_row
.nk:        pop bc
            inc c
            ld a, c
            cp 8
            jr nz, .k
            ld hl, st_sk + 0                ; evade, magic evade ($6230, $6232)
            ld a, 8
            call st_nth
            ld a, $30
            call st_row
            ld hl, st_sk
            ld a, 9
            call st_nth
            ld a, $32
            ; fall through
; HL = the label, A = record-2 offset (level 0-based, exp): a row at st_off + 1
st_row:     ld [st_off], a
            ld a, [st_off + 1]
            ld c, a
            ld b, 8
            ld a, S_WHITE | S_COND
            call tx
            ld hl, st_lv
            ld a, [st_off + 1]
            ld c, a
            ld b, 52
            ld a, S_DIM | S_COND
            call tx
            call rec_ptr0
            inc h
            ld a, [st_off]
            add a, l
            ld l, a
            push hl
            ld a, [hl]                      ; level (0-based)
            inc a
            ld l, a
            ld h, 0
            ld a, [st_off + 1]
            ld c, a
            ld b, 74
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
            pop hl
            inc hl
            ld a, [hl]                      ; exp toward 100: bar and percent
            push af
            ld b, a                         ; fill = 52 exp / 100
            ld c, 52
            call mul8
            ld d, h
            ld e, l
            ld c, 100
            call div16_8
            ld a, [st_off + 1]
            ld c, a
            ld b, 80
            ld d, 52
            call bar
            call gl_clear
            pop af
            call gl_n8
            ld a, $C6
            call gl_add
            ld a, [st_off + 1]
            ld c, a
            inc a
            ld [st_off + 1], a
            ld b, 150
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_glv
; HL = a list of 0-ended strings, A = index -> HL = that string
st_nth:     and a
            ret z
            ld b, a
.l:         ld a, [hl+]
            and a
            jr nz, .l
            dec b
            jr nz, .l
            ret

st_ttl:     db @"Status", 0
st_ttl2:    db @"Skills", 0
st_front:   db @"Front row", 0
st_back:    db @"Back row", 0
st_pg1:     db @"1/2", 0
st_pg2:     db @"2/2", 0
st_grow:    db @"Growth", 0
st_btl:     db @"Battle", 0
st_up:      db @"+1", 0
st_leg:     db @"+ rose in the", 1, @"last battle", 0
st_lbl1:    db @"Strength", 0
            db @"Agility", 0
            db @"Stamina", 0
            db @"Intellect", 0
            db @"Spirit", 0
            db @"Magic", 0
st_lbl2:    db @"Attack", 0
            db @"Hit", 0
            db @"Defense", 0
            db @"Evade", 0
            db @"M.Evade", 0
st_wpn:     db @"Weapon / evade", 0
st_next:    db @"next level", 0
st_lv:      db @"Lv", 0
st_sk:      db @"Fist", 0, @"Shield", 0, @"Knife", 0, @"Staff", 0, @"Spear", 0, @"Sword", 0, @"Axe", 0
            db @"Bow", 0, @"Evade", 0, @"M.Evade", 0

; ---- the member header (rows 1-3, used by Status, Magic, Equip): portrait, name, HP, MP
mem_hdr:    ld [mem_k], a
            call mem_rec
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
            ld b, 36
            ld c, 1
            ld e, 6
            ld a, S_WHITE
            call tx_n
            ld hl, s_hp
            ld b, 36
            ld c, 2
            ld a, S_DIM | S_COND
            call tx
            ld hl, s_mp
            ld b, 36
            ld c, 3
            ld a, S_DIM | S_COND
            call tx
            pop hl
            push hl
            ld de, 8
            add hl, de
            call hp_low                     ; (low HP in the accent ink, as the main menu)
            ld b, 88
            ld c, 2
            ld a, S_COND | S_RIGHT
            or d
            call tx_cmn
            pop hl
            ld de, 12
            add hl, de
            ld b, 88
            ld c, 3
            ld a, S_WHITE | S_COND | S_RIGHT
            jp tx_cmn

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

; A = status byte -> portrait. FF2 (b14:8852) shows its pictures 11 / 10 / 9 for dead / stone / toad:
; a grave mound, a frog (on a stone member) and a sword. Here: dead = the member's own portrait
; darkened, in grey (bit 7: vwf.s vw_ptake), stone = its own in grey (bit 6), toad = the frog (10),
; else the id ([HL] & $0F)
portrait_id: ld d, $80
            add a, a
            jr c, .q
            ld d, $40
            add a, a
            jr c, .q
            add a, a
            jr c, .t
            ld a, [hl]
            and $0F
            ret
.t:         ld a, 10
            ret
.q:         ld a, [hl]
            and $0F
            or d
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
