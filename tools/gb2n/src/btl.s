; FF2 native engine: battle, the rules (bank BTL_BANK). Our own code, written from what FF2's battle
; routines do (everything8215/ff2): 0B/9639 init battle, 0B/97D5 random table, 0B/983D battle
; properties, 0B/9AAD monster places, 0C/9868 battle stats, 0C/9028 battle main, 0C/909F battle RAM,
; 0C/A35E monster actions, 0C/A68A turn order (0C/8F5E sort), 0C/A741 do actions, 0C/AD2F results to
; the save, 0C/ADEA rows, 0C/AE28 end of round, 0C/AF30 defeat. FF2's formulas, RNG and order of
; random numbers are kept; the battle records keep FF2's 48-byte layout (the members' are the menus'
; btl_recs, rules.s; the monsters' at BM), so FF2's offsets are used as they are. The screen is
; btl2.s (BTL2_BANK), fight and magic btl3.s (BTL3_BANK), victory btl4.s (BTL4_BANK).
; FF2's tables come from copies of its banks 11 and 12 (BD11 / BD12, NES $8000 -> $4000).

; ---- FF2's tables (bank 11 = 0B, bank 12 = 0C)
BD_PROPS   = $4620          ; 0B/8620 battle properties (8 bytes)
BD_SURP    = $4500          ; 0B/8500 surprise rate per battle (byte)
BD_SETS    = $4AA0          ; 0B/8AA0 monster sets (4 ids)
BD_COUNTS  = $4BA0          ; 0B/8BA0 monster counts (4 nibble pairs)
BD_WIDTH   = $4DBE          ; 0B/8DBE class widths / heights
BD_HEIGHT  = $4DCE
BD_SONGS   = $5306          ; 0B/9306 battle songs (normal, boss)
BD_CHPAL   = $525A          ; 0B/925A characters' sprite palette (bit per character)
BD_MPROPS  = $47C3          ; 0C/87C3 monster properties (10 bytes)
BD_HPMP    = $4CC3          ; 0C/8CC3 monster HP / MP values (2 bytes)
BD_TBASE   = $4D03          ; 0C/8D03.. monster stat tables (16 bytes each from here)
BD_SPEC    = $4D73          ; 0C/8D73 monster special attack sets (8 bytes)
BD_ATTACK  = $4336          ; 0C/8336 item / attack properties (5 bytes)
BD_MAGIC   = $45D9          ; 0C/85D9 magic properties (7 bytes)
BD_RECOV   = $4E4B          ; 0C/8E4B status 2 recovery chances (8)

section wram, $C000         ; (shared) the monsters' battle records (smap rows 0-11: the battle draws
BM:         ds 8 * 48       ;   only rows 12-17)

section wram, $C540         ; (shared) FF2's battle zero page (names as FF2's addresses)
z_9E:       ds 1            ; the member / entity being worked on
z_26:       ds 1            ; attacker, target (entities 0-11)
z_27:       ds 1
z_28:       ds 1            ; the action's flags (bit 6: hit, bit 5: a target died)
z_2B:       ds 1            ; the action was shown
z_9A:       ds 2            ; damage
z_9C:       ds 2            ; hits
z_24:       ds 1            ; critical
z_E1:       ds 1            ; the attacker / target shown (members 0-3, monster id | $80, $FF none)
z_E3:       ds 1
z_E4:       ds 1            ; hits shown (spells: id + $64)
z_A5:       ds 1
z_A6:       ds 1            ; targets left (all targets)
z_AB:       ds 1            ; message speed (frames)
z_AD:       ds 1            ; message queue length
z_AE:       ds 2            ; damage shown (bit 7 of the high byte: none)
z_42:       ds 1            ; the random table's index
z_4E:       ds 1
z_4F:       ds 1
z_76:       ds 1            ; the monster being worked on (AI)
p_7A:       ds 2            ; z_9E's record 1, record 2 (the save page), battle record
p_7E:       ds 2
p_80:       ds 2
p_9F:       ds 2            ; the attacker's / target's battle record
p_A1:       ds 2
p_A3:       ds 2            ; the attacker's record 1 (a member)
p_44:       ds 2            ; the monster's record (AI)
z_44:       ds 2            ; FF2's $44-$61: hit %, attempts, hits, attack, defence, damage ...
z_46:       ds 2
z_48:       ds 2
z_4A:       ds 2
z_4C:       ds 2
z_52:       ds 2
z_54:       ds 2
z_56:       ds 2
z_58:       ds 2
z_5E:       ds 2
z_60:       ds 1
z_00:       ds 10           ; scratch (FF2's $00-$09)
z_10:       ds 16           ; (0B/983D: classes, counts, palettes per type)
z_sv:       ds 8            ; (bt_props: widths, heights, counts; the sort)
b_end:      ds 1            ; 1 won, 2 ran, 3 lost

section wram, $D580         ; (shared) FF2's battle random table ($7A48)
b_rng:      ds 256

section wram, $D680         ; (shared) the message queue, ...
b_msgq:     ds 20           ; $7FBA battle message queue ($FF none)
b_cf1:      ds 8            ; $7FCE (per member: an item / no MP cost)
b_cf2:      ds 8            ; $7FD6
b_7fde:     ds 1
b_txt:      ds 18           ; $7D47 text buffer
b_vals:     ds 13           ; the turn order's values (FF2's $48-$53, 1-based)
b_stk:      ds 24           ; the sort's segments

section wram, $D700         ; (shared) FF2's $7CB0-$7D79 (cleared at the start)
b_vars:
b_mesc:     ds 1            ; $7CB6 a monster ran
b_ran:      ds 1            ; $7CB7 the party ran
b_turn:     ds 1            ; $7CBB the turn order's index
b_gil:      ds 2            ; $7CC0 gil obtained
b_used:     ds 8            ; $7CC2 weapon / item used
b_7cca:     ds 1
b_actm:     ds 1            ; $7CCD the acting monster
b_win:      ds 5            ; $7CCE windows open
b_mspl:     ds 8            ; $7CD3 monsters' spell ids
b_spl:      ds 16           ; $7CE3 the member's spells
b_patk:     ds 4            ; $7CF3 physical attacks (per member)
b_spuse:    ds 64           ; $7CF7 spells used (4 x 16)
b_phit:     ds 4            ; $7D37 physical hits taken
b_mhit:     ds 4            ; $7D3B magic hits taken (FF2 also counts at +8: b_wht)
b_blk:      ds 4            ; $7D3F black magic cast
b_wht:      ds 4            ; $7D43 white magic cast
b_vend:
b_order:    ds 12           ; $7D5E the turn order
b_hpl:      ds 8            ; $7D6A net HP lost (members)
b_mpl:      ds 8            ; $7D72 net MP lost

section wram, $C300         ; (shared) FF2's $7B48-$7BA1 (sattr rows 0-11)
b_id:       ds 1            ; the battle (bit 7: the B variant)
b_type:     ds 1            ; 0 normal, 1 the members surprised, 2 the members strike first
b_norun:    ds 1            ; no running
b_gset:     ds 1            ; monster graphics set
b_left:     ds 1            ; monsters remaining
b_mid:      ds 4            ; the four types' monster ids, counts
b_mcnt:     ds 4
b_pal:      ds 2            ; the two monster palettes
b_rowf:     ds 8            ; slot in a back row
b_slot:     ds 8            ; each slot's monster ($FF none)
b_slot2:    ds 8
b_cls:      ds 8            ; each slot's size class, palette, height, width, row, column
b_spal:     ds 8
b_h:        ds 8
b_w:        ds 8
b_y:        ds 8
b_x:        ds 8
b_song:     ds 1

z_bw        = z_00 + 0      ; (bt_props / bt_place: widths, heights, counts of the four types)
z_bh        = z_sv + 0
z_bn        = z_sv + 4

; ---- record access: HL = the 2-byte pointer \1 + \2; GET also A = [HL]; PUT [\1 + \2] = A
macro AT
            ld a, [\1]
            add a, \2
            ld l, a
            ld a, [\1 + 1]
            adc a, 0
            ld h, a
endm
macro GET
            ld a, [\1]
            add a, \2
            ld l, a
            ld a, [\1 + 1]
            adc a, 0
            ld h, a
            ld a, [hl]
endm
macro PUT
            ld b, a
            ld a, [\1]
            add a, \2
            ld l, a
            ld a, [\1 + 1]
            adc a, 0
            ld h, a
            ld [hl], b
            ld a, b
endm
macro FAR
            call fcall
            db \1
            dw \2
endm
macro SETP
            ld a, l
            ld [\1], a
            ld a, h
            ld [\1 + 1], a
endm

section bank BTL_BANK, $4000
; ==== A = the battle id (bit 7: the B variant). Back with A = b_end: 1 won, 2 ran, 3 lost
battle_go:  ld [b_id], a
            ld hl, b_vars                   ; (0C/909F and 0B/9639)
            ld bc, b_vend - b_vars
            xor a
            call memset
            ld hl, b_msgq
            ld bc, 20
            ld a, $FF
            call memset
            ld hl, b_cf1
            ld bc, 17
            xor a
            call memset
            xor a
            ld [b_end], a
            ld hl, save_page + $110         ; the base stats now (Status: what rose in this battle)
            ld de, stat_prev
            ld c, 4
.ps1:       ld b, 6
.ps2:       ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .ps2
            ld a, l
            add a, 64 - 6
            ld l, a
            jr nc, .ps3
            inc h
.ps3:       dec c
            jr nz, .ps1
            call bt_rng
            call bt_props
            ld hl, b_mid                    ; (the Bestiary: these monsters met)
            ld b, 4
.sn:        ld a, [hl+]
            cp $80
            jr nc, .sx
            push hl
            ld c, a
            srl a
            srl a
            srl a
            ld e, a
            ld d, 0
            ld hl, ext_page + $80           ; (best.s: BST_SEEN)
            add hl, de
            ld a, c
            and 7
            call bit_mask
            or [hl]
            ld [hl], a
            pop hl
.sx:        dec b
            jr nz, .sn
            FAR BEST_BANK, cm_new           ; (the Certificate's record when the Bestiary is whole)
            call bt_stats
            FAR BTL2_BANK, bs_open          ; the screen, the monsters, the party coming in
            call bt_main
            ld a, [b_end]                   ; lost (0B/AEF2): the intro battle goes on; else the
            cp 3                            ;   defeat song, a button, a fade, a reset
            jr nz, .lv
            ld a, [ar_on]                   ; (an Arena fight: no game over)
            and a
            jr nz, .lv
            ld a, [b_id]
            cp $7F
            jr z, .lv
            ld hl, $530A
            ld a, BD11
            call far_byte
            ld [MZ + $E0], a
.k:         call wait_frame
            ld a, [pad_new]
            and a
            jr z, .k
            FAR BTL2_BANK, bs_leave
            ld a, $40
            ld [MZ + $E0], a
            jp restart                      ; (A = $11 on a Color: start reads it)
.lv:        FAR BTL2_BANK, bs_leave
            ld a, [b_end]
            ret

; ---- 0C/9028 battle main
bt_main:    ld a, 1                         ; (A held repeats in battle; its count from 0)
            ld [pad_aon], a
            xor a
            ld [pad_arc], a
            ld [bs_hf], a                   ; (no healing number pending)
            dec a                           ; (no remembered targets in a new battle)
            ld [bs_mt], a
            ld [bs_mt + 1], a
            ld [bs_mt + 2], a
            ld [bs_mt + 3], a
            xor a                           ; FF2's battle equipment values (00/98A2, bit 7 set)
.eq:        push af
            FAR UI_BANK, eq_update
            pop af
            inc a
            cp 4
            jr nz, .eq
            ld a, 1                         ; 0C/909F
            ld [b_7cca], a
            ld hl, btl_recs + $2A
            ld de, 48
            ld b, 4
.c:         ld [hl], $FF                    ; no commands
            add hl, de
            dec b
            jr nz, .c
            ld hl, BM + $2A
            ld b, 8
.c2:        ld [hl], $FF
            add hl, de
            dec b
            jr nz, .c2
            ld a, [save_page + $1F]         ; message speed: (7 - speed) x 16 frames
            ld b, a
            ld a, 7
            sub b
            swap a
            ld [z_AB], a
            FAR BTL2_BANK, bs_windows       ; names, the party
            FAR BTL2_BANK, bs_walkin        ; (FF1: the party walks in from the right)
            ld b, 8
            call bt_wait
.loop:      call bt_mact                    ; the monsters choose
            xor a
            ld [z_9E], a
            ld a, [b_type]
            cp 1
            jr z, .round                    ; (surprised: no commands)
            ld a, 1                         ; (cursor sounds only while commands are chosen)
            ld [menu_snd], a
.cmd:       FAR BTL2_BANK, bs_command       ; z_9E's command (B: back to the one before)
            ld a, [z_9E]
            cp 4
            jr nz, .cmd
.round:     xor a                           ; (no sounds from presses while the round plays)
            ld [menu_snd], a
            FAR BTL2_BANK, bs_cmdoff
            call bt_round
            FAR BTL2_BANK, bs_sall
            ld a, [b_end]
            and a
            jr z, .loop
            ret

; the formation centred in the battlefield (owner: the monsters' backs were cut off at the left):
; its columns (b_x: everything placed from them follows) moved so its middle is at NES x 90, the
; middle of x 20-159 (SCX 20, the party's column right of it), kept within columns 3-19
bt_centre:  ld bc, $FF00                    ; B = the first column, C = the end
            ld e, 0
            ld d, 0
.l:         ld hl, b_slot
            add hl, de
            ld a, [hl]
            inc a
            jr z, .n
            ld hl, b_x
            add hl, de
            ld a, [hl]
            cp b
            jr nc, .a
            ld b, a
.a:         ld hl, b_w
            add hl, de
            add a, [hl]
            cp c
            jr c, .n
            ld c, a
.n:         inc e
            ld a, e
            cp 8
            jr nz, .l
            ld a, c
            and a
            ret z
            ld a, b                         ; shift = (22 - first - end) / 2 (+ 64: compared
            add a, c                        ;   unsigned)
            ld d, a
            ld a, 22
            sub d
            sra a
            add a, 64
            ld d, a
            ld a, 20 + 64                   ; at most 20 - end
            sub c
            cp d
            jr nc, .mx
            ld d, a
.mx:        ld a, 3 + 64                    ; at least 3 - first
            sub b
            cp d
            jr c, .mn
            ld d, a
.mn:        ld a, d
            sub 64
            ret z
            ld d, a
            ld e, 0
.s:         ld hl, b_slot
            ld c, e
            ld b, 0
            add hl, bc
            ld a, [hl]
            inc a
            jr z, .sn
            ld hl, b_x
            add hl, bc
            ld a, [hl]
            add a, d
            ld [hl], a
.sn:        inc e
            ld a, e
            cp 8
            jr nz, .s
            ret

; B frames
bt_wait:    push bc
            call wait_frame
            pop bc
            dec b
            jr nz, bt_wait
            ret

; ---- 0B/97D5: x(n+1) = x(n) * k mod 1024 (k 3 or 5 by the seed), folded above 512; the table x / 2
; (FF2 seeds with the sum of its zero page: here the frames since boot, the position, the gil)
bt_rng:     ld a, [frames]
            ld hl, f_x
            add a, [hl]
            ld hl, f_y
            add a, [hl]
            ld hl, save_page + $1C
            add a, [hl]
            ld [z_42], a
            and 2
            add a, 3
            ld c, a                         ; C = k
            ld de, 1                        ; DE = x
            ld hl, b_rng
            xor a
            ld [z_00], a                    ; (256 entries)
.l:         push hl
            ld h, d
            ld l, e
            ld b, c
            dec b
.m:         add hl, de
            dec b
            jr nz, .m
            ld a, h                         ; mod 1024
            and 3
            ld d, a
            ld e, l
            cp 2                            ; over 512: 1024 - x
            jr c, .s
            jr nz, .f
            ld a, e
            and a
            jr z, .s
.f:         xor a
            sub e
            ld e, a
            ld a, 4
            sbc a, d
            ld d, a
.s:         ld a, d                         ; table = x / 2
            rra
            ld a, e
            rra
            pop hl
            ld [hl+], a
            ld a, [z_00]
            dec a
            ld [z_00], a
            jr nz, .l
            ret

; ---- 0B/983D: the battle's properties (0B/8620): surprise, monsters and counts, the slots
bt_props:   ld b, 0                         ; a roll for the monsters, one for the members
            ld a, 99
            call brnd
            ld [z_00 + 2], a
            ld b, 0
            ld a, 99
            call brnd
            ld [z_00 + 3], a
            ld c, 0
            ld a, [b_id]
            and $7F
            ld e, a
            ld d, 0
            ld hl, BD_SURP
            add hl, de
            ld a, BD11
            call far_byte                   ; the battle's surprise rate >= the roll: a point
            ld b, a                         ;   for the monsters
            ld a, [z_00 + 2]
            cp b
            jr z, .m1
            jr nc, .m0
.m1:        inc c
.m0:        ld a, [save_page + $121]        ; the leader's agility > the roll: one for the members
            ld b, a
            ld a, [z_00 + 3]
            ld e, a
            ld a, b
            cp e
            ld a, 0
            jr z, .c0
            jr c, .c0
            inc a
.c0:        ld b, a                         ; B members, C monsters
            xor c
            jr z, .t
            ld a, b
            add a, a
            or c
.t:         ld [b_type], a
            ld a, [b_id]                    ; the properties -> z_00 + 0..7 ($00-$07)
            and $7F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, BD_PROPS
            add hl, de
            ld de, z_00
            ld bc, 8
            ld a, BD11
            call far_copy
            ld a, [b_id]                    ; counts: byte 6 (A) or 7 (B) -> 0B/8BA0 + 4 x
            rlca
            and 1
            add a, 6
            ld e, a
            ld d, 0
            ld hl, z_00
            add hl, de
            ld l, [hl]
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, BD_COUNTS
            add hl, de
            push hl
            ld a, [z_00 + 5]                ; monster set: 0B/8AA0 + 4 x
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, BD_SETS
            add hl, de
            ld de, b_mid
            ld bc, 4
            ld a, BD11
            call far_copy
            pop hl
            ld c, 0
.cn:        push bc
            push hl
            ld a, BD11
            call far_byte                   ; low nibble min, high max
            push af
            and $0F
            ld b, a
            pop af
            swap a
            and $0F
            call brnd
            pop hl
            pop bc
            push hl
            ld hl, b_mcnt
            ld e, c
            ld d, 0
            add hl, de
            ld [hl], a
            pop hl
            inc hl
            inc c
            ld a, c
            cp 4
            jr nz, .cn
            ld a, [z_00]                    ; graphics set; palette bits (7-4 by type); no running
            and 7
            ld [b_gset], a
            ld a, [z_00]
            ld b, a
            ld hl, z_10 + 12                ; ($0C-$0F: palette bit of types 0-3)
            ld c, 4
.pb:        sla b
            ld a, 0
            rla
            ld [hl+], a
            dec c
            jr nz, .pb
            sla b
            ld a, 0
            rla
            ld [b_norun], a
            ld a, [z_00 + 1]                ; classes ($10-$13)
            ld b, a
            swap a
            and $0F
            ld [z_10 + 0], a
            ld a, b
            and $0F
            ld [z_10 + 1], a
            ld a, [z_00 + 2]
            ld b, a
            swap a
            and $0F
            ld [z_10 + 2], a
            ld a, b
            and $0F
            ld [z_10 + 3], a
            ld a, [z_00 + 3]
            ld [b_pal], a
            ld a, [z_00 + 4]
            ld [b_pal + 1], a
            ld hl, b_slot                   ; slots empty ($7B62-$7BA1)
            ld bc, 64
            ld a, $FF
            call memset
            ld b, 3                         ; types with no monsters: id $FF, class 0
.z:         ld e, b
            ld d, 0
            ld hl, b_mcnt
            add hl, de
            ld a, [hl]
            and a
            jr nz, .zn
            ld hl, z_10
            add hl, de
            ld [hl], 0
            ld hl, b_mid
            add hl, de
            ld [hl], $FF
.zn:        dec b
            bit 7, b
            jr z, .z
            call bt_order4                  ; (by class; the B variant from the highest)
            ld a, [z_10]                    ; a boss (class >= 9) first: alone in slot 0
            cp 9
            jr c, .nb
            jp bt_boss
.nb:        ld b, 0                         ; a boss type elsewhere: it alone (0B/99B0)
.bs:        ld e, b
            ld d, 0
            ld hl, z_10
            add hl, de
            ld a, [hl]
            cp 9
            jr nc, .bb
            inc b
            ld a, b
            cp 4
            jr nz, .bs
            jr .norm
.bb:        ld [z_10], a
            ld hl, b_mid
            add hl, de
            ld a, [hl]
            ld [b_mid], a
            ld hl, z_10 + 12
            add hl, de
            ld a, [hl]
            ld [z_10 + 12], a
            ld a, 1
            ld [b_mcnt], a
            xor a
            ld hl, z_10 + 1
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld hl, b_mcnt + 1
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld hl, b_mid + 1
            ld a, $FF
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            jp bt_boss
.norm:      ld b, 3                         ; widths and heights of the classes (0B/8DBE, 8DCE;
.wh:        ld e, b                         ;   classes 0-1 two rows taller)
            ld d, 0
            ld hl, z_10
            add hl, de
            ld a, [hl]
            push af
            ld e, a
            ld hl, BD_WIDTH
            add hl, de
            ld a, BD11
            call far_byte
            ld c, a
            pop af
            push af
            ld e, a
            ld d, 0
            ld hl, BD_HEIGHT
            add hl, de
            ld a, BD11
            call far_byte
            ld d, a
            pop af
            cp 2
            jr nc, .ht
            inc d
            inc d
.ht:        ld a, d
            push af
            ld e, b
            ld d, 0
            ld hl, z_bw
            add hl, de
            ld [hl], c
            ld hl, z_bh
            add hl, de
            pop af
            ld [hl], a
            dec b
            bit 7, b
            jr z, .wh
            ld hl, b_mcnt                   ; counts left to place ($14-$17)
            ld de, z_bn
            ld bc, 4
            call memcpy
            call bt_place
            ld b, 7                         ; classes 0-1: two rows less, a column on (0B/9A08)
.cl:        ld e, b
            ld d, 0
            ld hl, b_cls
            add hl, de
            ld a, [hl]
            cp 2
            jr nc, .c2
            ld hl, b_y
            add hl, de
            inc [hl]
            inc [hl]
            ld hl, b_h
            add hl, de
            dec [hl]
            dec [hl]
            jr .c3
.c2:        cp $FF
            jr z, .c4
.c3:        ld hl, b_x
            add hl, de
            inc [hl]
            inc [hl]
.c4:        dec b
            bit 7, b
            jr z, .cl
            call bt_rows
            jp bt_left


; 0B/994A: the four types in order of their class, the B variant from the highest
bt_order4:  ld b, 4
.o:         push bc
            ld c, 0
.i:         ld e, c
            ld d, 0
            ld hl, z_10
            add hl, de
            ld a, [hl+]
            cp [hl]
            jr z, .n
            ld b, a
            ld a, [b_id]
            bit 7, a
            ld a, b
            jr nz, .rev
            cp [hl]
            jr c, .n
            jr .sw
.rev:       cp [hl]
            jr nc, .n
.sw:        call .swap
.n:         inc c
            ld a, c
            cp 3
            jr nz, .i
            pop bc
            dec b
            jr nz, .o
            ret
.swap:      ld hl, z_10                     ; types c and c + 1: class, count, id, palette
            call .sw2
            ld hl, b_mcnt
            call .sw2
            ld hl, b_mid
            call .sw2
            ld hl, z_10 + 12
.sw2:       ld e, c
            ld d, 0
            add hl, de
            ld a, [hl+]
            ld b, [hl]
            ld [hl-], a
            ld [hl], b
            ret

; 0B/9AAD: the monsters into the slots, in columns from row 6 down to row 18, x from 0
bt_place:   xor a
            ld [z_00 + 8], a                ; x
            ld a, 6
            ld [z_00 + 9], a                ; y
            ld b, 0                         ; type
            ld c, 0                         ; slot
.t:         ld e, b
            ld d, 0
            ld hl, z_bn
            add hl, de
            ld a, [hl]
            and a
            jr nz, .one
            inc b
            ld a, b
            cp 4
            jr nz, .t
            ret
.one:       ld a, c
            cp 8
            ret nc
            ld hl, z_bw                     ; x + width past 18: no room
            add hl, de
            ld a, [z_00 + 8]
            add a, [hl]
            cp $13
            ret nc
            push bc
            ld b, 0                         ; slot c: class, monster, palette, x, y, width, height
            ld hl, z_10
            add hl, de
            ld a, [hl]
            ld hl, b_cls
            add hl, bc
            ld [hl], a
            ld hl, b_mid
            add hl, de
            ld a, [hl]
            ld hl, b_slot
            add hl, bc
            ld [hl], a
            ld hl, z_10 + 12
            add hl, de
            ld a, [hl]
            ld hl, b_spal
            add hl, bc
            ld [hl], a
            ld a, [z_00 + 8]
            ld hl, b_x
            add hl, bc
            ld [hl], a
            ld a, [z_00 + 9]
            ld hl, b_y
            add hl, bc
            ld [hl], a
            ld hl, z_bw
            add hl, de
            ld a, [hl]
            ld [z_00 + 6], a
            ld hl, b_w
            add hl, bc
            ld [hl], a
            ld hl, z_bh
            add hl, de
            ld a, [hl]
            ld [z_00 + 7], a
            ld hl, b_h
            add hl, bc
            ld [hl], a
            pop bc
            ld a, [z_00 + 9]                ; y + height; past 18: the next column
            ld hl, z_00 + 7
            add a, [hl]
            ld [z_00 + 9], a
            cp $12
            jr c, .ny
            ld a, 6
            ld [z_00 + 9], a
            ld a, [z_00 + 8]
            ld hl, z_00 + 6
            add a, [hl]
            ld [z_00 + 8], a
.ny:        inc c
            ld e, b
            ld d, 0
            ld hl, z_10
            add hl, de
            ld a, [hl]
            cp 8                            ; (class 8 takes two slots)
            jr nz, .n8
            inc c
.n8:        ld hl, z_bn
            add hl, de
            dec [hl]
            jp nz, .t
.nt:        ld e, b                         ; the next type with monsters
            ld d, 0
            ld hl, z_bn
            add hl, de
            ld a, [hl]
            and a
            jr nz, .nc
            inc b
            ld a, b
            cp 4
            jr nz, .nt
            ret
.nc:        ld a, [z_00 + 9]                ; a new type: a new column unless at the top, or a
            cp 6                            ;   short one, or one as wide, fits below
            jp z, .t
            ld hl, z_bh
            add hl, de
            ld a, [hl]
            cp 7
            jp c, .t
            ld hl, z_bw
            add hl, de
            ld a, [z_00 + 6]
            cp [hl]
            jp z, .t
            ld a, [z_00 + 8]
            ld hl, z_00 + 6
            add a, [hl]
            ld [z_00 + 8], a
            ld a, 6
            ld [z_00 + 9], a
            jp .t

; 0B/9A2D: back-row slots
bt_rows:    ld hl, b_rowf
            ld bc, 8
            xor a
            call memset
            ld b, 7                         ; the last slot used
.f:         ld e, b
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            inc a
            jr nz, .g
            dec b
            bit 7, b
            jr z, .f
            ret
.g:         ld a, b                         ; slots 0 .. 2 (b / 2 - 2) + 1 are in the back row
            srl a
            sub 2
            ret c
            add a, a
            ld b, a
            inc b
            ld hl, b_rowf
.s:         ld [hl], 1
            inc hl
            dec b
            bit 7, b
            jr z, .s
            ret

; 0B/9A5B: a boss in slot 0
bt_boss:    xor a
            ld [b_rowf], a
            ld a, [b_mid]
            ld [b_slot], a
            ld a, [z_10]
            ld [b_cls], a
            ld a, [z_10 + 12]
            ld [b_spal], a
            ld a, $0C
            ld [b_h], a
            ld a, 6
            ld [b_y], a
            ld a, [z_10]
            cp $0F
            ld b, $0C
            ld c, 4
            jr nz, .s
            ld b, $12
            ld c, 2
.s:         ld a, b
            ld [b_w], a
            ld a, c
            ld [b_x], a
            ; fall through
; 0B/9A97: the slots' copy, monsters remaining (the formation centred first)
bt_left:    call bt_centre
            xor a
            ld [b_left], a
            ld hl, b_slot
            ld de, b_slot2
            ld b, 8
.l:         ld a, [hl+]
            ld [de], a
            inc de
            bit 7, a
            jr nz, .n
            push hl
            ld hl, b_left
            inc [hl]
            pop hl
.n:         dec b
            jr nz, .l
            ret

; ---- 0C/9868: battle records: the members' from the save, the monsters' from 0C/87C3 (HP / MP
; 0C/8CC3, the stat tables 0C/8D03-8D63)
bt_stats:   ld hl, btl_recs
            ld bc, 4 * 48
            xor a
            call memset
            ld hl, BM
            ld bc, 8 * 48
            xor a
            call memset
            xor a
.m:         ld [z_9E], a
            call bt_ptrs
            AT p_7E, $35                    ; the row inverted (0 back during the battle)
            ld a, [hl]
            xor 1
            ld [hl], a
            AT p_80, 7
            ld [hl], $14                    ; haste / slow modifier 20
            GET p_7A, 1                     ; status 1 from the save
            PUT p_80, 8
            PUT p_80, $2C
            ld a, [z_9E]                    ; the fourth member away (row bit 7): dead
            cp 3
            jr nz, .ng
            GET p_7E, $35
            bit 7, a
            jr z, .ng
            ld a, $80
            PUT p_80, 8
            PUT p_80, $2C
.ng:        GET p_7A, 8                     ; HP, max HP, MP, max MP: record 1 +8..+$0F ->
            PUT p_80, $0A                   ;   +$0A/+$0B, +$0E/+$0F, +$0C/+$0D, +$10/+$11
            GET p_7A, 9
            PUT p_80, $0B
            GET p_7A, $0A
            PUT p_80, $0E
            GET p_7A, $0B
            PUT p_80, $0F
            GET p_7A, $0C
            PUT p_80, $0C
            GET p_7A, $0D
            PUT p_80, $0D
            GET p_7A, $0E
            PUT p_80, $10
            GET p_7A, $0F
            PUT p_80, $11
            ld hl, p_80
            ld a, [hl+]
            ld [p_A1], a
            ld a, [hl]
            ld [p_A1 + 1], a
            call bt_lowhp
            ld a, [z_9E]
            inc a
            cp 4
            jp nz, .m
            xor a                           ; the monsters
.n:         ld [z_76], a
            add a, 4
            call ent
            SETP p_44
            ld a, [z_76]
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            bit 7, a
            jr z, .mv
            AT p_44, 8                      ; no monster: dead
            ld [hl], $80
            jp .nn
.mv:        ld l, a                         ; its properties: 0C/87C3 + 10 id -> z_10
            ld h, 0
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, BD_MPROPS
            add hl, de
            ld de, z_10
            ld bc, 10
            ld a, BD12
            call far_copy
            ld a, [z_10 + 1]                ; HP -> +$0A, +$0E
            call bt_hpmp
            AT p_44, $0A
            ld [hl], e
            inc hl
            ld [hl], d
            AT p_44, $0E
            ld [hl], e
            inc hl
            ld [hl], d
            ld a, [z_10 + 2]                ; MP -> +$0C, +$10
            call bt_hpmp
            AT p_44, $0C
            ld [hl], e
            inc hl
            ld [hl], d
            AT p_44, $10
            ld [hl], e
            inc hl
            ld [hl], d
            ld a, [z_10 + 3]                ; byte 3: high -> +$18 (8D03), low -> +$19 (8D13)
            ld bc, $1819
            ld de, $0010
            call bt_nyb
            ld a, [z_10 + 4]                ; byte 4: +$1A (8D23), +$1D (8D33)
            ld bc, $1A1D
            ld de, $2030
            call bt_nyb
            ld a, [z_10 + 5]                ; byte 5: +$00 (8D03), +$01 (8D13)
            ld bc, $0001
            ld de, $0010
            call bt_nyb
            ld a, [z_10 + 6]                ; byte 6: +$02 (8D23), +$03 (8D03)
            ld bc, $0203
            ld de, $2000
            call bt_nyb
            ld a, [z_10 + 7]                ; byte 7: +$04 (8D13), +$15 (8D43)
            ld bc, $0415
            ld de, $1040
            call bt_nyb
            ld a, [z_10 + 8]                ; byte 8: +$05 (8D53), +$16 (8D63)
            ld bc, $0516
            ld de, $5060
            call bt_nyb
            ld a, [z_10 + 9]                ; byte 9: +$14 (8D23), +$17 (8D63)
            ld bc, $1417
            ld de, $2060
            call bt_nyb
            AT p_44, 7
            ld [hl], $14
.nn:        ld a, [z_76]
            inc a
            cp 8
            jp nz, .n
            ret
; the HP / MP value A (0C/8CC3 + 2 A) -> DE
bt_hpmp:    ld l, a
            ld h, 0
            add hl, hl
            ld de, BD_HPMP
            add hl, de
            ld a, BD12
            call far_byte
            ld e, a
            inc hl
            ld a, BD12
            call far_byte
            ld d, a
            ret
; A = a property byte: its high nibble through table BD_TBASE + D into field B, its low nibble
; through BD_TBASE + E into field C of the monster's record (p_44)
bt_nyb:     push af
            push de
            swap a
            and $0F
            add a, d
            call .tab
            ld e, b
            call .put
            pop de
            pop af
            and $0F
            add a, e
            call .tab
            ld e, c
.put:       push af
            ld a, [p_44]
            add a, e
            ld l, a
            ld a, [p_44 + 1]
            adc a, 0
            ld h, a
            pop af
            ld [hl], a
            ret
.tab:       ld l, a
            ld h, 0
            push de
            ld de, BD_TBASE
            add hl, de
            pop de
            ld a, BD12
            jp far_byte

; 0C/AEE0: the target's low-HP status (status 2 bit 1): HP <= max HP / 4 (not 0)
bt_lowhp:   GET p_A1, $0A
            ld e, a
            inc hl
            ld d, [hl]
            or d
            ret z
            GET p_A1, $0E
            ld c, a
            inc hl
            ld b, [hl]
            srl b
            rr c
            srl b
            rr c
            ld a, c                         ; max / 4 - HP: no borrow -> low
            sub e
            ld a, b
            sbc a, d
            jr c, .no
            GET p_A1, 9
            PUT p_A1, $2D
            or 2
            PUT p_A1, 9
            ret
.no:        GET p_A1, 9
            and 2
            ret z
            ld a, [hl]
            PUT p_A1, $2D
            and $FD
            PUT p_A1, 9
            ret

; z_9E = member: p_7A, p_7E (its records in the save), p_80 (its battle record)
bt_ptrs:    ld a, [z_9E]
            rrca
            rrca
            and $C0
            ld l, a
            ld h, high(save_page) + 1
            SETP p_7A
            inc h
            SETP p_7E
            ld a, [z_9E]
            call ent
            SETP p_80
            ret

; ---- 0C/A35E: the monsters' actions
bt_mact:    xor a
            ld [z_76], a
            ld hl, b_cf1
            ld bc, 16
            call memset
.mon:       ld a, [z_76]
            add a, 4
            call ent
            SETP p_44
            GET p_44, 8                     ; dead or stone: nothing
            and $C0
            jp nz, .none
            GET p_44, 9                     ; asleep or paralyzed: nothing
            and $48
            jp nz, .none
            ld a, [b_norun]
            and a
            jp nz, .nrun
            ld hl, btl_recs                 ; (the members' HP) - (the monsters' HP), min 0, / 32
            ld b, 4
            call bt_hpsum
            push de
            ld hl, BM
            ld b, 8
            call bt_hpsum
            pop hl
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            jr nc, .p
            ld hl, 0
.p:         ld b, 5
.d32:       srl h
            rr l
            dec b
            jr nz, .d32
            GET p_44, $14                   ; + fear - 170, min 0
            add a, l
            sub $AA
            jr nc, .f
            xor a
.f:         ld [z_48], a
            ld b, 1
            ld a, 100
            call brnd
            ld hl, z_48
            cp [hl]
            jr nc, .nrun
            jp .run
.nrun:      GET p_44, $0C                   ; no MP: fight
            inc hl
            or [hl]
            jp z, .fight
            ld a, [z_76]                    ; its properties' byte 0: the special attack set
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld l, [hl]
            ld h, 0
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, BD_MPROPS
            add hl, de
            ld a, BD12
            call far_byte
            bit 7, a
            jp nz, .fight
            ld l, a                         ; 0C/8D73 + 8 x
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, BD_SPEC
            add hl, de
            push hl
            ld b, 0
            ld a, $63
            call brnd
            ld c, a
            ld e, 7                         ; (0C/A718: 100 80 60 40 30 20 10 5)
            ld hl, .prob + 7
.pr:        ld a, [hl-]
            cp c
            jr nc, .pk
            dec e
            bit 7, e
            jr z, .pr
.pk:        pop hl
            ld d, 0                         ; (E = $FF: FF2 reads the byte before the set)
            bit 7, e
            jr z, .pd
            dec d
.pd:        add hl, de
            ld a, BD12
            call far_byte
            and a
            jp z, .fight
            cp $FE
            jp z, .run
            dec a                           ; 0C/8336 + 5 (id - 1)
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, BD_ATTACK
            add hl, de
            ld de, z_00
            ld bc, 5
            ld a, BD12
            call far_copy
            ld a, [z_00 + 1]
            PUT p_44, $25                   ; spell level, mod. spell %
            ld a, [z_00 + 2]
            PUT p_44, $26
            ld a, [z_00 + 3]
            ld [z_48], a                    ; (target type)
            ld a, [z_00]                    ; magic id = byte 0 - 1
            dec a
            ld c, a
            ld a, [z_76]
            ld e, a
            ld d, 0
            ld hl, b_mspl
            add hl, de
            ld [hl], c
            ld l, c                         ; 0C/85D9 + 7 id
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            ld de, BD_MAGIC
            add hl, de
            ld de, z_00
            ld bc, 7
            ld a, BD12
            call far_copy
            ld a, [z_00]                    ; battle command; a spell (< $28) and mute / amnesia: fight
            ld [z_48 + 1], a
            cp $28
            jr nc, .sp
            GET p_44, 9
            and $10
            jp nz, .fight
            GET p_44, 8
            and $10
            jp nz, .fight
.sp:        ld a, [z_00 + 2]
            PUT p_44, $27                   ; power, parameters, special, penalty
            ld a, [z_00 + 3]
            PUT p_44, $28
            ld a, [z_00 + 4]
            PUT p_44, $29
            ld a, [z_00 + 5]
            PUT p_44, $23
            ld a, [z_00 + 6]
            PUT p_44, $24
            ld a, [z_48 + 1]
            PUT p_44, $2A
            ld a, [z_48]
            PUT p_44, $2B
            jr .targ
.fight:     xor a
            PUT p_44, $2A
.targ:      GET p_44, 9                     ; 0C/A522: confused: a random monster
            bit 7, a
            jr z, .nconf
.cf:        ld b, 0
            ld a, 7
            call brnd
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            bit 7, [hl]
            jr nz, .cf
            ld a, e
            or $80
            jp .set
.nconf:     GET p_44, $2A
            and a
            jr nz, .spl
            ld a, [z_76]                    ; fight: a back-row monster does nothing
            ld e, a
            ld d, 0
            ld hl, b_rowf
            add hl, de
            ld a, [hl]
            and a
            jp nz, .none
.fc:        ld b, 0                         ; a random member alive in the front row
            ld a, 3
            call brnd
            ld [z_9E], a
            call bt_ptrs
            GET p_80, 8
            and $C0
            jr nz, .fc
            GET p_7E, $35
            rrca
            jr c, .fc
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_phit
            add hl, de
            inc [hl]
            ld a, [z_9E]
            jp .set
.spl:       GET p_44, $2B                   ; spells by target type
            cp 1
            jr nz, .t2
            ld a, 8                         ; 1: all members (FF2 counts it at $7D3B + 8)
            jp .cnt
.t2:        cp 2
            jr nz, .t5
.t2l:       ld b, 0                         ; 2: a member alive
            ld a, 3
            call brnd
            ld [z_9E], a
            call bt_ptrs
            GET p_80, 8
            and $C0
            jr nz, .t2l
            ld a, [z_9E]
            jp .cnt
.t5:        cp 5
            jr nz, .t6
            ld a, [z_76]                    ; 5: itself
            or $80
            jp .set
.t6:        cp 6
            jr nz, .t7
            ld a, $88                       ; 6: all monsters
            jp .set
.t7:        cp 7
            jr nz, .tx
.t7l:       ld b, 0                         ; 7: a monster alive
            ld a, 7
            call brnd
            ld [z_4E], a
            add a, 4
            call ent
            ld de, 8
            add hl, de
            bit 7, [hl]
            jr nz, .t7l
            ld a, [z_4E]
            jp .set
.tx:        ld b, 0                         ; else: any of the 12 alive (a monster only when its
            ld a, $0B                       ;   slot shares no bit with this one's: FF2's test)
            call brnd
            ld [z_4E], a
            cp 4
            jr nc, .txm
            call ent
            ld de, 8
            add hl, de
            bit 7, [hl]
            jr nz, .tx
            ld a, [z_4E]
            jr .set
.txm:       sub 4
            ld [z_4E], a
            add a, 4
            call ent
            ld de, 8
            add hl, de
            bit 7, [hl]
            jr nz, .tx
            ld a, [z_76]
            ld b, a
            ld a, [z_4E]
            and b
            jr nz, .tx
            ld a, [z_4E]
            or $80
            jr .set
.cnt:       ld e, a                         ; a member targeted by magic: counted
            ld d, 0
            ld hl, b_mhit
            add hl, de
            inc [hl]
.set:       PUT p_44, $2B
.next:      ld a, [z_76]
            inc a
            ld [z_76], a
            cp 8
            jp nz, .mon
            ret
.none:      ld a, $FF                       ; nothing
            PUT p_44, $2A
            jr .next
.run:       ld a, $FE                       ; run away
            PUT p_44, $2A
            jr .next
.prob:      db 100, 80, 60, 40, 30, 20, 10, 5

; HL = the first record, B records: DE = the sum of the HP of those not dead or stone
bt_hpsum:   ld de, 0
.l:         push hl
            push bc
            ld bc, 8
            add hl, bc
            ld a, [hl]
            and $C0
            jr nz, .n
            inc hl
            inc hl
            ld a, [hl+]
            add a, e
            ld e, a
            ld a, [hl]
            adc a, d
            ld d, a
.n:         pop bc
            pop hl
            ld a, l
            add a, 48
            ld l, a
            jr nc, .c
            inc h
.c:         dec b
            jr nz, .l
            ret

; ---- 0C/A68A: the turn order: each one's evade % (+1) + a roll of 1..40, sorted high first
bt_order:   ld c, 0
.v:         push bc
            ld b, 1
            ld a, $28
            call brnd
            pop bc
            push bc
            ld b, a
            ld a, c
            call ent
            inc hl
            ld a, [hl]
            add a, b
            ld b, a
            ld hl, b_vals + 1
            ld e, c
            ld d, 0
            add hl, de
            ld [hl], b
            pop bc
            inc c
            ld a, c
            cp 12
            jr nz, .v
            ld hl, b_order                  ; (indices 0-11, then sorted with the values)
            xor a
.i:         ld [hl+], a
            inc a
            cp 12
            jr nz, .i
            ; fall through
; 0C/8F5E: FF2's sort (high values first; its exact order for equal values): values b_vals[1..12],
; indices b_order[0..11]. FF2 recurses into the two parts; they are apart, so a list of segments
; to sort gives the same result
bt_sort:    ld hl, b_stk
            ld a, 1
            ld [hl+], a
            ld a, 12
            ld [hl+], a
.seg:       ld a, l
            cp low(b_stk)
            ret z
            dec hl
            ld a, [hl-]
            ld c, a                         ; C = right, B = left
            ld b, [hl]
            push hl
            ld a, b
            ld [z_sv + 2], a                ; (the segment's ends)
            ld a, c
            ld [z_sv + 3], a
            ld a, b
            call sv_val
            ld [z_sv + 4], a                ; pivot = the first value
.part:      ld a, c                         ; while right >= left
            cp b
            jr c, .done
.r:         ld a, c                         ; from the right: a value >= the pivot
            call sv_val
            ld hl, z_sv + 4
            cp [hl]
            jr nc, .l
            dec c
            jr .r
.l:         ld a, b                         ; from the left: a value <= the pivot
            call sv_val
            ld hl, z_sv + 4
            cp [hl]
            jr z, .ls
            jr c, .ls
            inc b
            jr .l
.ls:        ld a, c
            cp b
            jr c, .done
            call sv_swap
            dec c
            inc b
            jr .part
.done:      pop hl
            ld a, [z_sv + 2]                ; right > first: first .. right
            cp c
            jr nc, .s2
            ld [hl+], a
            ld a, c
            ld [hl+], a
.s2:        ld a, [z_sv + 3]                ; left < last: left .. last
            cp b
            jr z, .seg
            jr c, .seg
            ld a, b
            ld [hl+], a
            ld a, [z_sv + 3]
            ld [hl+], a
            jr .seg
sv_val:     push hl
            ld hl, b_vals
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl]
            pop hl
            ret
sv_swap:    push bc                         ; positions B, C (1-based)
            ld hl, b_vals
            ld d, 0
            ld e, b
            add hl, de
            push hl
            ld hl, b_vals
            ld e, c
            add hl, de
            pop de
            ld a, [de]
            push af
            ld a, [hl]
            ld [de], a
            pop af
            ld [hl], a
            ld hl, b_order - 1
            ld d, 0
            ld e, b
            add hl, de
            push hl
            ld hl, b_order - 1
            ld e, c
            add hl, de
            pop de
            ld a, [de]
            push af
            ld a, [hl]
            ld [de], a
            pop af
            ld [hl], a
            pop bc
            ret

; ---- 0C/A308: a round: the strike-first message, the turn order, the actions
bt_round:   ld a, [b_type]
            and a
            jr z, .o
            ld c, $09                       ; A chance to strike first!! / The monsters strike first!
            cp 2
            jr z, .m
            inc c
.m:         ld a, c
            FAR BTL2_BANK, bs_msg1
.o:         call bt_order
            ; fall through
; ---- 0C/A741: the actions in turn order
bt_acts:    xor a
            ld [b_turn], a
.turn:      xor a
            ld [z_A6], a
            ld [z_2B], a
            ld [b_ran], a
.again:     xor a
            ld [b_7fde], a
            ld [z_AD], a
            ld [z_AE], a
            ld [z_E4], a
            ld [b_mesc], a
            ld a, $80
            ld [z_28], a
            ld [z_AE + 1], a
            ld a, 8
            ld [z_E3], a
            ld hl, b_msgq
            ld bc, 20
            ld a, $FF
            call memset
            ld a, [b_turn]
            ld e, a
            ld d, 0
            ld hl, b_order
            add hl, de
            ld a, [hl]
            ld [z_26], a
            cp 4
            jp c, .chr
            ld a, [b_type]                  ; a monster (the members strike first: nothing)
            cp 2
            jr nz, .mn
            call bt_nothing
            jp .shown
.mn:        ld a, [z_26]
            sub 4
            ld [b_actm], a
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $7F
            jr z, .m7
            or $80
.m7:        ld [z_E1], a
            ld a, [z_26]
            call ent
            SETP p_9F
            GET p_9F, 8                     ; dead, asleep or paralyzed: nothing this round
            and $80
            jr nz, .mno
            inc hl
            ld a, [hl]
            and $48
            jr z, .mc
.mno:       call bt_nothing
            jp .shown
.mc:        GET p_9F, $2A
            bit 7, a
            jp z, .attack
            cp $FF
            jr nz, .mrun
            call bt_msg0                    ; Did nothing
            ld a, $13
            ld [b_msgq], a
            jp .shown
.mrun:      ld a, $C0                       ; it ran: gone
            PUT p_9F, 8
            ld a, 1
            ld [b_mesc], a
            call bt_msg0
            ld a, $0F                       ; Ran away
            ld [b_msgq], a
            jp .shown
.chr:       ld [z_9E], a                    ; a member (surprised: nothing)
            ld [z_E1], a
            ld a, [b_type]
            cp 1
            jr nz, .cn
            call bt_nothing
            jp .shown
.cn:        call bt_ptrs
            ld hl, p_7A
            ld a, [hl+]
            ld [p_A3], a
            ld a, [hl]
            ld [p_A3 + 1], a
            ld hl, p_80
            ld a, [hl+]
            ld [p_9F], a
            ld a, [hl]
            ld [p_9F + 1], a
            GET p_9F, 8
            and $C0
            ld [z_4E], a
            jr nz, .cx
            inc hl
            ld a, [hl]
            and $48
            ld [z_4F], a
            jr z, .cc
.cx:        ld a, $FF                       ; dead / stone, asleep / paralyzed: no command
            PUT p_9F, $2A
            ld a, [z_4E]
            and a
            jr nz, .cdead
            ld a, [z_4F]
            ld c, $12                       ; Is paralyzed / Is asleep
            bit 6, a
            jr nz, .cpm
            dec c
.cpm:       ld a, c
            call bt_queue
            call bt_nodmg
            xor a
            ld [z_A6], a
            jp .shown
.cdead:     call bt_nothing
            jp .shown
.cc:        GET p_9F, $2A
            bit 7, a
            jr z, .cf
            cp $FE
            jr nz, .cdead
            ld a, [b_norun]                 ; run: a roll under the evade % (FF2's borrow: one less)
            and a
            jr nz, .cant
            ld b, 0
            ld a, 100
            call brnd
            ld b, a
            GET p_9F, 1
            ld c, a
            ld a, b
            scf
            ccf
            sbc a, c
            jr nc, .cant
            ld a, 1
            ld [b_ran], a
            call bt_msg0
            ld a, $0F                       ; Ran away
            ld [b_msgq], a
            jp .shown
.cant:      call bt_msg0
            ld a, $10                       ; Can't escape!
            ld [b_msgq], a
            jp .shown
.cf:        and a
            jr nz, .attack
            GET p_7E, $35                   ; fight from the back row: only with a bow
            rrca
            jr nc, .attack
            GET p_80, $2E
            cp 7
            jr z, .attack
            inc hl
            ld a, [hl]
            cp 7
            jr z, .attack
            call bt_noeff
            xor a
            ld [z_E4], a
            ld a, $FF
            PUT p_9F, $2A
.attack:    ld a, [z_A6]                    ; all targets: the count, from the first
            and a
            jr nz, .one
            GET p_9F, $2B
            bit 3, a
            jr z, .one
            ld c, a
            bit 7, a
            jr nz, .am
            sub 4
.am:        and $7F
            ld [z_A6], a
            ld a, c
            and $80
            PUT p_9F, $2B
.one:       GET p_9F, $2B
            ld [z_E3], a
            ld [z_27], a
            bit 7, a
            jr nz, .tm
            and $7F
            call ent
            SETP p_A1
            jr .tg
.tm:        and $7F
            ld c, a
            ld e, a
            ld d, 0
            ld hl, b_slot2
            add hl, de
            ld a, [hl]
            cp $7F
            jr z, .t7f
            or $80
.t7f:       ld [z_E3], a
            ld a, c
            add a, 4
            ld [z_27], a
            call ent
            SETP p_A1
.tg:        GET p_A1, 8                     ; the target dead or stone
            and $C0
            jr z, .go
            ld a, [z_A6]
            and a
            jr nz, .nth
            call bt_mretgt                  ; (a monster at a fallen member: another member
            jp nc, .one                     ;   standing, picked as its turn runs)
            call bt_retgt                   ; (Config's Auto Retarget, off by default: another
            jp nc, .one                     ;   standing monster; else FF2's wasted action)
            jr .ne
.nth:       ld a, [z_A6]
            and a
            jr z, .ne
            call bt_nothing
            jp .shown
.ne:        call bt_noeff
.go:        GET p_9F, $2A
            and a
            jr nz, .mg
            ld a, $80
            ld [z_28], a
            FAR BTL3_BANK, b3_fight
            jp .shown
.mg:        cp $FF
            jp z, .shown
            xor a
            ld [z_28], a
            FAR BTL3_BANK, b3_magic
            ld a, [z_2B]
            and a
            jr nz, .shown
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_cf1
            add hl, de
            ld a, [hl]
            and a
            jr nz, .item
            push de
            GET p_9F, $0C                   ; MP - the spell's level, min 0
            ld c, a
            inc hl
            ld b, [hl]
            push bc
            GET p_9F, $25
            pop bc
            pop de
            ld e, a
            ld a, c
            sub e
            ld c, a
            ld a, b
            sbc a, 0
            ld b, a
            jr nc, .mp
            ld bc, 0
.mp:        AT p_9F, $0C
            ld [hl], c
            inc hl
            ld [hl], b
            jr .shown
.item:      ld hl, b_cf2                    ; an item used up
            add hl, de
            ld a, [hl]
            and a
            jr z, .shown
            add a, $1B
            ld e, a
            AT p_A3, 0
            ld d, 0
            add hl, de
            ld [hl], 0
.shown:     FAR BTL2_BANK, bs_show          ; 0C/A98C: the action shown, the dead taken off
            FAR BTL2_BANK, bs_sall          ; (the members' looks by their statuses now)
            ld a, [b_turn]                  ; (0C/AB93)
            cp $0B
            jr z, .chk
            ld a, [z_E1]
            cp $FF
            jr z, .nx
.chk:       ld a, [b_ran]
            and a
            jr z, .nr
            call bt_rows2                   ; the party ran
            call bt_save
            ld a, 2
            ld [b_end], a
            FAR BTL2_BANK, bs_runoff
            ret
.nr:        call bt_defeat
            ret c
            ld a, [b_left]
            and a
            jr nz, .nx
            ld a, $18                       ; Won the battle!!
            ld [b_msgq], a
            FAR BTL2_BANK, bs_vsong
            FAR BTL2_BANK, bs_msgk
            call bt_rows2
            FAR BTL2_BANK, bs_vdance        ; (0C/ABDF: the victory song and poses)
            call bt_save
            ld a, 1
            ld [b_end], a
            FAR BTL4_BANK, b4_victory
            ret
.nx:        ld a, [z_A6]                    ; the next target of an action on all
            and a
            jr z, .nt
            dec a
            ld [z_A6], a
            jr z, .nt
            AT p_9F, $2B
            inc [hl]
            jp .again
.nt:        ld a, [b_turn]
            inc a
            ld [b_turn], a
            cp 12
            jp nz, .turn
            xor a                           ; 0C/AC10: the end of the round
            ld [b_type], a
            call bt_recover
            ret c
            call bt_rows                    ; (0C/AC13 -> 0B/9A30: the back rows again: with the front
                                            ;   row gone, the back row can be hit; else Fight's target
                                            ;   choice found no monster and Down looped for good)
            call bt_rows2
            FAR BTL2_BANK, bs_party
            ret

; FF2's message settings: do nothing, no damage shown
bt_nothing: xor a                           ; 0C/AC93
            ld [z_AE], a
            ld [z_E4], a
            dec a
            ld [z_E1], a
            ld [b_msgq], a
            ld [z_AE + 1], a
            ret
bt_msg0:    xor a                           ; (0C/ACA2 ...: no hits, no damage; the message after)
            ld [z_AE], a
            ld [z_E4], a
            dec a
            ld [z_AE + 1], a
            ret
bt_noeff:   xor a                           ; 0C/ACCF Had no effect
            ld [z_AE], a
            ld a, $80
            ld [z_AE + 1], a
            ld a, $14
            ld [b_msgq], a
            ret
bt_nodmg:   ld a, $FF                       ; 0C/BE7E (no damage message)
            ld [z_AE + 1], a
            ret
; A = a message: added to the queue (0C/BF92)
bt_queue:   push hl
            push de
            ld c, a
            ld a, [z_AD]
            ld e, a
            ld d, 0
            ld hl, b_msgq
            add hl, de
            ld [hl], c
            inc a
            ld [z_AD], a
            pop de
            pop hl
            ret

; ---- 0C/ADEA: no member alive in the front row: all who live move to it
bt_rows2:   xor a
.f:         ld [z_9E], a
            call bt_ptrs
            GET p_7E, $35
            rrca
            jr c, .n
            GET p_80, 8
            and $C0
            ret z
.n:         ld a, [z_9E]
            inc a
            cp 4
            jr nz, .f
            xor a
.m:         ld [z_9E], a
            call bt_ptrs
            GET p_80, 8
            and $C0
            jr nz, .k
            AT p_7E, $35
            res 0, [hl]
.k:         ld a, [z_9E]
            inc a
            cp 4
            jr nz, .m
            ret

; ---- 0C/AD2F: the members' records back to the save
bt_save:    xor a
.m:         ld [z_9E], a
            call bt_ptrs
            ld a, [z_9E]                    ; net HP / MP lost (for the growth)
            add a, a
            ld e, a
            ld d, 0
            push de
            GET p_7A, 8
            ld c, a
            inc hl
            ld b, [hl]
            push bc
            GET p_80, $0A
            ld e, a
            inc hl
            ld d, [hl]
            pop bc
            ld a, c
            sub e
            ld c, a
            ld a, b
            sbc a, d
            ld b, a
            jr nc, .h
            ld bc, 0
.h:         pop de
            push de
            ld hl, b_hpl
            add hl, de
            ld [hl], c
            inc hl
            ld [hl], b
            GET p_7A, $0C
            ld c, a
            inc hl
            ld b, [hl]
            push bc
            GET p_80, $0C
            ld e, a
            inc hl
            ld d, [hl]
            pop bc
            ld a, c
            sub e
            ld c, a
            ld a, b
            sbc a, d
            ld b, a
            jr nc, .mp
            ld bc, 0
.mp:        pop de
            ld hl, b_mpl
            add hl, de
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, [b_id]                    ; (the last battle: the save kept as it is)
            cp $7F
            jr z, .w
            GET p_80, 8                     ; status 1; dead: to the back row
            PUT p_7A, 1
            and $C0
            jr z, .hp
            AT p_7E, $35
            set 0, [hl]
.hp:        GET p_80, $0A
            PUT p_7A, 8
            GET p_80, $0B
            PUT p_7A, 9
            GET p_80, $0C
            PUT p_7A, $0C
            GET p_80, $0D
            PUT p_7A, $0D
.w:         AT p_7A, $1C                    ; bare hands back to nothing
            ld a, [hl]
            cp $30
            jr nz, .r
            ld [hl], 0
.r:         inc hl
            ld a, [hl]
            cp $30
            jr nz, .l
            ld [hl], 0
.l:         AT p_7E, $35                    ; the row back
            ld a, [hl]
            xor 1
            ld [hl], a
            ld a, [z_9E]
            inc a
            cp 4
            jp nz, .m
            ret

; ---- 0C/AE28: the end of a round: status 2 wearing off (0C/8E4B), poison and venom
bt_recover: xor a
.e:         ld [z_9E], a
            call ent
            SETP p_80
            GET p_80, 9
            PUT p_80, $2D
            ld [z_44 + 1], a                ; ($45 the status, $47 shifted)
            ld [z_46 + 1], a
            xor a
            ld [z_44], a
.b:         ld a, [z_46 + 1]
            srl a
            ld [z_46 + 1], a
            jr nc, .nb
            ld b, 1
            ld a, 100
            call brnd
            ld c, a
            ld a, [z_44]
            ld e, a
            ld d, 0
            ld hl, BD_RECOV
            add hl, de
            ld a, BD12
            call far_byte
            sub c
            jr c, .nb
            ld a, [z_44]
            call bit_mask
            cpl
            ld b, a
            ld a, [z_44 + 1]
            and b
            ld [z_44 + 1], a
            PUT p_80, 9
.nb:        ld a, [z_44]
            inc a
            ld [z_44], a
            cp 8
            jr nz, .b
            GET p_80, 9                     ; poison: 0-2 HP
            and 4
            jr z, .np
            ld b, 0
            ld a, 2
            call brnd
            call bt_hploss
.np:        GET p_80, 8                     ; venom: 2-4 HP
            and 4
            jr z, .nv
            ld b, 2
            ld a, 4
            call brnd
            call bt_hploss
.nv:        ld a, [z_9E]
            inc a
            cp 12
            jp nz, .e
            FAR BTL2_BANK, bs_party
            jp bt_defeat
; A = HP lost (0C/AEB0); 0: dead
bt_hploss:  ld c, a
            GET p_80, $0A
            sub c
            ld [hl+], a
            ld e, a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            jr c, .z
            or e
            ret nz
.z:         AT p_80, $0A
            xor a
            ld [hl+], a
            ld [hl], a
            GET p_80, 8
            PUT p_80, $2C
            or $80
            PUT p_80, 8
            ret

; ---- 0C/AF30: every member dead, stone or a toad: lost (carry)
bt_defeat:  ld hl, btl_recs + 8
            ld de, 48
            ld b, 4
.l:         ld a, [hl]
            and $E0
            jr z, .alive
            add hl, de
            dec b
            jr nz, .l
            ld hl, btl_recs + $2A           ; (no commands)
            ld b, 4
.c:         ld [hl], $FF
            add hl, de
            dec b
            jr nz, .c
            ld a, $17                       ; 's party was wiped out
            ld [b_msgq], a
            xor a
            ld [z_E3], a
            FAR BTL2_BANK, bs_msgq
            call bt_save
            ld a, 3
            ld [b_end], a
            scf
            ret
.alive:     and a
            ret

; a monster's single action at a member who fell (or turned to stone) since it chose: a standing
; member picked at random as its turn runs (owner's rule; FF2 wastes it). Fight: the front row
; first, as FF2 chooses (0C/A522); the times-targeted count (evasion growth) moves with it.
; NC: retargeted; carry: a member acting, a monster target, or no member standing
bt_mretgt:  ld a, [z_26]
            cp 4
            ret c
            GET p_9F, $2B
            bit 7, a
            scf
            ret nz
            ld [z_4E], a                    ; (the old target)
            GET p_9F, $2A
            and a
            ld d, 0                         ; D = pass: 0 front row only (Fight), 1 any row
            jr z, .p
            inc d
.p:         ld e, 0                         ; E = the standing members' mask
            ld c, 0
.l:         ld a, c
            call ent
            push de
            ld de, 8
            add hl, de
            pop de
            ld a, [hl]
            and $C0
            jr nz, .n
            ld a, d
            and a
            jr nz, .y
            ld a, c                         ; (the back row: save page $200 + 64 m + $35 bit 0)
            rrca
            rrca
            and $C0
            add a, $35
            ld l, a
            ld h, high(save_page) + 2
            bit 0, [hl]
            jr nz, .n
.y:         ld a, c
            call bit_mask
            or e
            ld e, a
.n:         inc c
            ld a, c
            cp 4
            jr nz, .l
            ld a, e
            and a
            jr nz, .pick
            inc d
            ld a, d
            cp 2
            jr c, .p
            scf
            ret
.pick:      push de                         ; a random one of them
            ld b, 0
            ld a, 3
            call brnd
            pop de
            ld c, a
            call bit_mask
            and e
            jr z, .pick
            ld a, c
            PUT p_9F, $2B
            GET p_9F, $2A
            and a
            ld hl, b_phit
            jr z, .h
            ld hl, b_mhit
.h:         push hl
            ld a, [z_4E]
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl]
            and a
            jr z, .h0
            dec [hl]
.h0:        pop hl
            ld e, c
            add hl, de
            inc [hl]
            and a
            ret

; Auto Retarget (Config, off by default; FF1's option): a single action at a fallen monster goes to
; the first standing one instead (Fight: the front row, FF2's rule). NC: retargeted; carry: off, a
; member target, or none standing (FF2's "ineffective" follows)
bt_retgt:   ld a, [CF_FLAGS]
            bit 2, a
            scf
            ret z
            GET p_9F, $2B
            bit 7, a
            scf
            ret z
            GET p_9F, $2A                   ; (fight: 0)
            ld d, a
            ld c, 0
.l:         ld a, c
            push bc
            push de
            ld e, a
            ld a, d
            and a
            ld a, e
            jr nz, .mg
            FAR BTL2_BANK, bs_mok
            jr .t
.mg:        FAR BTL2_BANK, bs_mok0
.t:         pop de
            pop bc
            jr nc, .got
            inc c
            ld a, c
            cp 8
            jr nz, .l
            scf
            ret
.got:       ld a, c
            or $80
            PUT p_9F, $2B
            and a
            ret
