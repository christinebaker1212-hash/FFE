; ---- 35/BB49 battle victory: each monster type's experience (split among the living), gil,
; capacity and item drops; the messages; each living member's job experience (commands used x
; the job's multipliers) and job level, experience and level ups (39/A0B0, max hp from vitality,
; the job's stat bonuses 39/A1D6, MP); then the end of the battle (34/8306, 8170): equipment,
; status / hp / mp back to the save block, rows, the inventory consolidated.

victory:    xor a
            ld [W7 + $7570], a
            ld [W7 + $7571], a
            ld [BZ + $52], a
            ld b, a                         ; living members -> $53
.lv:        push bc
            call chr_ofs
            inc a
            ld c, a
            ld a, $5B
            call zpy
            pop bc
            ld a, [hl]
            and $C0
            jr nz, .lv1
            inc b
.lv1:       ld a, [BZ + $52]
            inc a
            ld [BZ + $52], a
            cp 4
            jr nz, .lv
            ld a, b
            ld [BZ + $53], a
            xor a
            ld [BZ + $52], a
            ld hl, W7 + $7400               ; $7400-$7433 cleared, $7434-$747F $FF
            ld b, $34
.c0:        ld [hl+], a
            dec b
            jr nz, .c0
            ld a, $FF
            ld b, $80 - $34
.c1:        ld [hl+], a
            dec b
            jr nz, .c1
.type:      ld a, [W7 + $7570]              ; each type with experience
            ld e, a
            ld d, 0
            ld hl, W7 + $7DD3
            add hl, de
            ld a, [hl]
            ld [BZ + $2C], a
            and a
            jp z, .ntype
            ld hl, W7 + $7D6B
            add hl, de
            ld a, [hl]
            ld [BZ + $32], a
            ld [BZ + $18], a
            ld e, a                         ; experience id -> $7400
            ld d, 0
            ld hl, BD_MEXPID
            add hl, de
            call bd_rd
            ld [W7 + $7400], a
            ld [BZ + $18], a
            ld l, a                         ; experience -> $7401
            ld h, 0
            add hl, hl
            ld de, BD_MEXP
            add hl, de
            ld de, W7 + $7401
            ld bc, 2
            ld a, BDATA_BANK
            call rd_copy
            ld a, [BZ + $32]                ; monster properties -> $7403
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, BD2_MON
            add hl, de
            ld de, W7 + $7403
            ld bc, 16
            ld a, BDATA2_BANK
            call rd_copy
            ld a, [W7 + $7412]              ; item set -> $7413
            and $1F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, BD_MITEMS
            add hl, de
            ld de, W7 + $7413
            ld bc, 8
            ld a, BDATA_BANK
            call rd_copy
            ld a, [BZ + $32]                ; gold -> $741B
            ld l, a
            ld h, 0
            add hl, hl
            ld de, BD2_GOLD
            add hl, de
            ld de, W7 + $741B
            ld bc, 2
            ld a, BDATA2_BANK
            call rd_copy
            ld a, [BZ + $32]                ; capacity -> $741D
            ld e, a
            ld d, 0
            ld hl, JB_CP
            add hl, de
            ld a, JOB_BANK
            call rd_byte
            ld [W7 + $741D], a
            ld a, [BZ + $32]                ; (FFDA6's last $18 / $1A / $20 / $21)
            ld [BZ + $18], a
            ld a, 1
            ld [BZ + $1A], a
            ld a, $AE
            ld [BZ + $20], a
            ld a, $B2
            ld [BZ + $21], a
            ld a, [W7 + $7401]              ; experience / the living
            ld [BZ + $18], a
            ld a, [W7 + $7402]
            ld [BZ + $19], a
            ld a, [BZ + $53]
            ld [BZ + $1A], a
            xor a
            ld [BZ + $1B], a
            call bdiv16
            ld a, [BZ + $1C]
            ld [W7 + $7401], a
            ld a, [BZ + $1D]
            ld [W7 + $7402], a
.mon:       ld hl, W7 + $7424               ; each monster of the type: experience, gil
            ld a, [W7 + $7401]
            add a, [hl]
            ld [hl+], a
            ld a, [W7 + $7402]
            adc a, [hl]
            ld [hl+], a
            ld a, 0
            adc a, [hl]
            ld [hl+], a
            ld a, [W7 + $741B]
            add a, [hl]
            ld [hl+], a
            ld a, [W7 + $741C]
            adc a, [hl]
            ld [hl+], a
            ld a, 0
            adc a, [hl]
            ld [hl], a
            ld a, [W7 + $7412]              ; a drop: (0..6) < the set's rate
            swap a
            rrca
            and 7
            ld [BZ + $2E], a
            ld a, 6
            call rnd_0a
            ld b, a
            ld a, [BZ + $2E]
            ld c, a
            ld a, b
            cp c
            jr nc, .cp
            ld a, $FF                       ; which of the 8 (48 48 48 48 24 24 12 4 / 256)
            call rnd_0a
            ld hl, drop_t
            ld b, 0
.dp:        cp [hl]
            jr c, .dp1
            inc hl
            inc b
            ld c, a
            ld a, b
            cp 7
            ld a, c
            jr nz, .dp
.dp1:       ld e, b
            ld d, 0
            ld hl, W7 + $7413
            add hl, de
            ld a, [hl]
            and a
            jr z, .cp
            call give_item
            jr nc, .cp
            ld b, a
            ld a, [W7 + $7571]
            cp $30
            jr nc, .cp
            ld e, a
            ld d, 0
            ld hl, W7 + $7434
            add hl, de
            ld [hl], b
            ld hl, W7 + $7571
            inc [hl]
.cp:        ld a, [W7 + $741D]
            ld b, a
            ld a, [W7 + $742A]
            add a, b
            ld [W7 + $742A], a
            ld hl, BZ + $2C
            dec [hl]
            jp nz, .mon
.ntype:     ld hl, W7 + $7570
            inc [hl]
            ld a, [hl]
            cp 4
            jp nz, .type
            call kn_rew                     ; (the hidden codes' multipliers: kn.s)
            ld hl, GS + $1C                 ; gil
            ld a, [W7 + $7427]
            add a, [hl]
            ld [hl+], a
            ld a, [W7 + $7428]
            adc a, [hl]
            ld [hl+], a
            ld a, [W7 + $7429]
            adc a, [hl]
            ld [hl], a
            ld a, [W7 + $742A]              ; capacity / 4 + 1 (255 at most)
            and a
            jr z, .msg
            srl a
            srl a
            inc a
            call kn_cpx
            ld [W7 + $742A], a
            ld b, a
            ld a, [GS + $1B]
            add a, b
            jr nc, .cp1
            ld a, $FF
.cp1:       ld [GS + $1B], a
.msg:       ld a, 2                         ; Gil, Capacity, EXP, the items found: FF3's lines in one
            ld [W7 + $78D5], a              ;   window, four a page (FF1's [18, 46]: rs_*)
            ld [W7 + $7EC2], a
            call rs_reset
            ld a, [W7 + $7427]
            ld e, a
            ld a, [W7 + $7428]
            ld d, a
            ld a, $2D
            call rs_num
            ld a, [W7 + $742A]
            ld e, a
            ld d, 0
            ld a, $2E
            call rs_num
            ld a, [W7 + $7424]
            ld e, a
            ld a, [W7 + $7425]
            ld d, a
            ld a, $40
            call rs_num
            xor a
            ld [BZ + $3C], a
.it:        ld a, [BZ + $3C]
            ld e, a
            ld d, 0
            ld hl, W7 + $7434
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .its
            call rs_item
            ld hl, BZ + $3C
            inc [hl]
            jr .it
.its:       call rs_show
.chr:       call chr_ofs                    ; each living member
            call rs_snap                    ; (what it has now: rs_lv shows what rose)
            ld a, [BZ + $5F]                ; (the offset again: rs_snap left a stat in A, so the
            inc a                           ;   dead / stone test read the wrong byte and KO'd
                                            ;   members gained EXP - owner, 2026-12-02)
            ld c, a
            ld a, $5B
            call zpy
            ld a, [hl]
            and $C0
            jp nz, .next
            xor a
            ld [BZ + $1E], a
            ld [BZ + $1F], a
            ld [BZ + $20], a
            ld a, [BZ + $52]
            add a, a
            add a, a
            ld [BZ + $1C], a
            ld a, [BZ + $5F]
            add a, $35
            ld c, a
            ld a, $5B
            call zpy
            ld a, [hl]
            ld [BZ + $22], a
.je:        ld a, [BZ + $22]                ; job experience: uses x 2 bits each
            ld b, 0
            add a, a
            rl b
            add a, a
            rl b
            ld [BZ + $22], a
            ld a, b
            ld [BZ + $23], a
            ld b, a
            ld a, [BZ + $1C]
            ld e, a
            ld d, 0
            ld hl, W7 + $78F0
            add hl, de
            ld a, [hl]
            call bmul8
            ld [BZ + $1A], a
            ld e, a
            ld a, b
            ld [BZ + $1B], a
            ld d, a
            ld a, [BZ + $1E]
            add a, e
            ld [BZ + $1E], a
            ld a, [BZ + $1F]
            adc a, d
            ld [BZ + $1F], a
            ld hl, BZ + $1C
            inc [hl]
            ld hl, BZ + $20
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .je
            ld hl, BZ + $1E                 ; x 4, + the job experience
            sla [hl]
            inc hl
            rl [hl]
            dec hl
            sla [hl]
            inc hl
            rl [hl]
            ld a, [BZ + $5F]
            add a, $11
            ld c, a
            ld a, $57
            call zpy
            ld a, [BZ + $1E]
            add a, [hl]
            ld [BZ + $1E], a
            ld [hl], a
            ld a, [BZ + $1F]
            adc a, 0
            ld [BZ + $1F], a
            ld a, [BZ + $1E]
            sub $64
            ld a, [BZ + $1F]
            sbc 0
            jr c, .ex
            ld [hl], 0                      ; 100: the job level + 1 (99 at most)
            dec hl
            ld a, [hl]
            inc a
            cp $63
            jr nc, .ex
            ld [hl], a
.ex:        ld a, [BZ + $5F]                ; experience (9,999,999 at most)
            add a, 3
            ld c, a
            ld a, $57
            call zpy
            ld a, [W7 + $7424]
            add a, [hl]
            ld [BZ + $2F], a
            ld [hl+], a
            ld a, [W7 + $7425]
            adc a, [hl]
            ld [BZ + $30], a
            ld [hl+], a
            ld a, [W7 + $7426]
            adc a, [hl]
            ld [BZ + $31], a
            ld [hl-], a
            dec hl
            ld a, [hl+]                     ; (FF3: sbc with the carry of the last adc)
            ccf
            sbc $7F
            ld a, [hl+]
            sbc $96
            ld a, [hl]
            sbc $98
            jr c, .lvl
            ld a, $98
            ld [hl-], a
            ld [BZ + $31], a
            ld a, $99
            ld [hl-], a
            ld [BZ + $30], a
            ld a, $7F
            ld [hl], a
            ld [BZ + $2F], a
.lvl:       ld a, [BZ + $5F]                ; the next level's experience (39/A0B0 + 3 level)
            inc a
            ld c, a
            ld a, $57
            call zpy
            ld a, [hl]
            ld [BZ + $18], a
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, JB_LVEXP
            add hl, de
            ld de, W7 + $741E
            ld bc, 3
            ld a, JOB_BANK
            call rd_copy
            ld a, 3
            ld [BZ + $1A], a
            ld a, [BZ + $2F]
            ld hl, W7 + $741E
            sub [hl]
            inc hl
            ld a, [BZ + $30]
            sbc [hl]
            inc hl
            ld a, [BZ + $31]
            sbc [hl]
            jp c, .next
            ld a, [BZ + $5F]
            inc a
            ld c, a
            ld a, $57
            call zpy
            ld a, [hl]
            ld [BZ + $32], a
            inc a
            cp $63
            jp nc, .next
            ld [hl], a
            ld a, [BZ + $5F]                ; max hp + vitality x (1..1.5) + level x 2
            add a, $14
            ld c, a
            ld a, $57
            call zpy
            ld a, [hl]
            ld [BZ + $24], a
            srl a
            call rnd_0a
            ld b, a
            ld a, [BZ + $24]
            add a, b
            ld [BZ + $24], a
            ld a, [BZ + $5F]
            inc a
            ld c, a
            ld a, $57
            call zpy
            ld a, [hl]
            add a, a
            ld b, a
            ld a, [BZ + $24]
            add a, b
            ld [BZ + $24], a
            ld b, a
            ld a, [BZ + $5F]
            add a, $0E
            ld c, a
            ld a, $57
            call zpy
            ld a, [hl]
            add a, b
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl-], a
            ld a, [hl+]
            sub $0F
            ld a, [hl]
            sbc $27
            jr c, .bon
            ld [hl], $27
            dec hl
            ld [hl], $0F
.bon:       ld a, [BZ + $5F]                ; the job's bonuses at the old level
            ld c, a
            ld a, $57
            call zpy
            ld a, [hl]
            ld [BZ + $18], a
            ld a, $C4
            ld [BZ + $1A], a
            xor a
            ld [BZ + $19], a
            ld [BZ + $1B], a
            call bmul16
            ld a, [BZ + $1C]
            ld l, a
            ld a, [BZ + $1D]
            ld h, a
            ld de, JB_LVBON
            add hl, de
            ld a, [BZ + $32]
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld de, W7 + $7421
            ld bc, 2
            ld a, JOB_BANK
            call rd_copy
            ld a, [W7 + $7421]
            call lv_stats
            ld a, [BZ + $5F]                ; MP: + 1 for each bit of $7422 (99 at most)
            add a, $31
            ld c, a
            ld a, $57
            call zpy
            ld b, 8
.mp:        ld a, [W7 + $7422]
            srl a
            ld [W7 + $7422], a
            jr nc, .mp1
            ld a, [hl]
            inc a
            cp $64
            jr nc, .mp1
            ld [hl], a
.mp1:       inc hl
            inc hl
            dec b
            jr nz, .mp
            call kn_lvrep                   ; (an EXP multiplier: the next level too while the
            jp z, .lvl                      ;   experience reaches it - FF1's [46]; kn.s)
.next:      call rs_lv                      ; (its level / job level ups and what rose)
            ld a, [BZ + $52]
            inc a
            ld [BZ + $52], a
            cp 4
            jp nz, .chr
            ret
.say:       ld [W7 + $78DA], a
            jp act_script

; ---- the hidden codes' multipliers (kn.s; FF1's [37, 45, 46]): on a file with the Konami Code the battle's
; experience and Gil times the file's factors (kept at 65535: the results show 16 bits), Capacity in kn_cpx
; (255 at most, as FF3's), and the level check repeated while an EXP multiplier is on (FF3 levels a member
; once a battle: 128X would stop at one level a fight)
KN_FAC:     db 1, 2, 4, 8, 12, 24, 48, 64, 128
kn_rew:     ld a, [KN_MARK]
            cp $A5
            ret nz
            ld a, [KN_EXP]
            ld hl, W7 + $7424
            call kn_m24
            ld a, [KN_GIL]
            ld hl, W7 + $7427
; the 24-bit amount at HL times factor A (0 Normal: as it is), 65535 at most (65536 or more: as it is)
kn_m24:     and a
            ret z
            cp 9
            ret nc
            ld e, a
            ld d, 0
            push hl
            ld hl, KN_FAC
            add hl, de
            ld b, [hl]
            pop hl
            inc hl
            inc hl
            ld a, [hl-]
            and a
            ret nz
            ld a, [hl-]
            ld d, a
            ld e, [hl]
            push hl
            ld hl, 0
.m:         add hl, de
            jr c, .cap
            dec b
            jr nz, .m
            jr .st
.cap:       ld hl, $FFFF
.st:        ld d, h
            ld e, l
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            ret
; A = the Capacity won -> A times the file's factor, 255 at most
kn_cpx:     ld c, a
            ld a, [KN_MARK]
            cp $A5
            jr nz, .x
            ld a, [KN_CP]
            and a
            jr z, .x
            cp 9
            jr nc, .x
            ld e, a
            ld d, 0
            ld hl, KN_FAC
            add hl, de
            ld b, [hl]
            xor a
.m:         add a, c
            jr c, .cap
            dec b
            jr nz, .m
            ret
.cap:       ld a, $FF
            ret
.x:         ld a, c
            ret
; Z: the level check again (a file with the Konami Code and an EXP multiplier)
kn_lvrep:   ld a, [KN_MARK]
            cp $A5
            ret nz
            ld a, [KN_EXP]
            and a
            jr z, .no
            xor a
            ret
.no:        or 1
            ret

; ---- the results (FF1's polish [18, 46], FF3's own lines): the page built in RES_BUF (FF3's unused
; $7100 page), its lines ended by $01 (btlmsg.s msg_wput breaks there), four a page in the message
; window, A to go on. e_ids (the Equip screen's list: free in battle): 0-16 the member's level, job
; level, max HP, stats, spells' max charges before (rs_snap); 20 the page's lines, 21-22 its end
RES_BUF    = $D100
rs_reset:   xor a
            ld [e_ids + 20], a
            ld hl, RES_BUF
            ld [hl], a
            ld a, l
            ld [e_ids + 21], a
            ld a, h
            ld [e_ids + 22], a
            ret
; btl_str as the page's next line (a full page shown first)
rs_add:     ld a, [e_ids + 20]
            cp 4
            call z, rs_show
            ld a, [e_ids + 21]
            cp low(RES_BUF + $60)
            call nc, rs_show
            ld a, [e_ids + 21]
            ld e, a
            ld a, [e_ids + 22]
            ld d, a
            ld a, [e_ids + 20]
            and a
            jr z, .c
            ld a, 1
            ld [de], a
            inc de
.c:         ld hl, btl_str
.l:         ld a, [hl+]
            ld [de], a
            and a
            jr z, .e
            inc de
            jr .l
.e:         ld a, e
            ld [e_ids + 21], a
            ld a, d
            ld [e_ids + 22], a
            ld hl, e_ids + 20
            inc [hl]
            ret
; the page in the message window (over both), A to go on, then a new page
rs_show:    ld a, [e_ids + 20]
            and a
            ret z
            call res_show                   ; (btlmsg.s: the far call passes no HL)
            jp rs_reset
; battle message A ($0620 + A) -> btl_str
rs_msg:     add a, $20
            ld b, 2
            jr nc, .s
            inc b
.s:         jp bstr
; btl_str -> win_buf + 40; and appended back to btl_str
rs_save:    ld hl, btl_str
            ld de, win_buf + 40
            ld bc, 64
            jp memcpy
rs_cat:     ld hl, win_buf + 40
; the 0-ended string at HL appended to btl_str
rs_app:     ld de, btl_str
.e:         ld a, [de]
            and a
            jr z, .c
            inc de
            jr .e
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            ret
; a number line: DE, then message A (FF3's "12 points of EXP gained")
rs_num:     push de
            call rs_msg
            call rs_save
            pop de
            call dec5
            call rs_cat
            jp rs_add
; an item line: message $29, then item A's name in full ("Treasure: Potion": the English order; FF3's
; Japanese put the name first, and the name was cut at 15 letters)
rs_item:    push af
            ld a, $29
            call rs_msg
            pop af
            call rs_iname
            jp rs_add
; item A's name (NAME_BANK $4000 + 32 id) appended to btl_str after a blank, its icon dropped
rs_iname:   ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $4000
            add hl, de
            ld de, win_buf + 41
            ld bc, 23                       ; (22 at most and the 0: build.py item_names)
            ld a, NAME_BANK
            call rd_copy
            xor a
            ld [win_buf + 64], a
            ld a, $FF
            ld [win_buf + 40], a
            ld hl, win_buf + 40
            ld a, [win_buf + 41]            ; (an icon, or a blank in its place: one blank kept)
            cp $80
            jr c, .i
            inc a
            jr nz, .a
.i:         ld a, $FF
            ld [win_buf + 41], a
            inc hl
.a:         jp rs_app
; HL = the member's record ($6100 + $40 m)
rs_rec:     ld a, [BZ + $5F]
            ld l, a
            ld h, high(GS + $100)
            ret
rs_snap:    call rs_rec
            ld de, e_ids
            inc l
            ld a, [hl]                      ; level (+$01)
            ld [de], a
            inc de
            ld a, l
            add a, $10 - $01
            ld l, a
            ld a, [hl]                      ; job level (+$10)
            ld [de], a
            inc de
            ld a, l
            sub $10 - $0E
            ld l, a
            ld a, [hl+]                     ; max HP (+$0E)
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, l
            add a, $12 - $10
            ld l, a
            ld b, 5                         ; the stats (+$12-$16)
.s:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .s
            ld a, l
            add a, $31 - $17
            ld l, a
            ld b, 8                         ; each level's max charges (+$31, $33 .. $3F)
.m:         ld a, [hl+]
            ld [de], a
            inc de
            inc l
            dec b
            jr nz, .m
            ret
; the member's name and two blanks, then message A -> btl_str
rs_name:    call rs_msg
            call rs_save
            call rs_rec
            ld a, l
            add a, 6
            ld l, a
            ld de, btl_str
            ld b, 6
.n:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .n
.t:         dec de                          ; (its blanks off)
            ld a, [de]
            cp $FF
            jr z, .t
            inc de
            ld a, $FF
            ld [de], a
            inc de
            ld [de], a
            inc de
            xor a
            ld [de], a
            jp rs_cat
; a "<what> +n" line: HL = the words, DE = n
rs_up:      push hl
            call dec5
            call rs_save
            pop hl
            xor a
            ld [btl_str], a
            call rs_app
            call rs_cat
            jp rs_add
; what rose for this member: Level up! (or Skill up!) with its name, Max HP, each stat, MP, Skill up!
rs_lv:      call rs_reset
            call rs_rec
            inc l
            ld a, [e_ids]
            cp [hl]
            ld a, $20                       ; Level up!
            jr nz, .hd
            ld a, l
            add a, $10 - $01
            ld l, a
            ld a, [e_ids + 1]
            cp [hl]
            ret z                           ; (neither: nothing rose)
            ld a, $22                       ; Skill up!
.hd:        ld [e_ids + 18], a
            call rs_name
            call rs_add
            call rs_rec                     ; Max HP +n
            ld a, l
            add a, $0E
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [e_ids + 2]
            ld e, a
            ld a, [e_ids + 3]
            ld d, a
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a
            or e
            jr z, .st
            ld hl, RS_MHP
            call rs_up
.st:        xor a                           ; each stat that rose
.sl:        ld [e_ids + 17], a
            ld e, a
            ld d, 0
            ld hl, e_ids + 4
            add hl, de
            ld b, [hl]
            call rs_rec
            ld a, l
            add a, $12
            add a, e
            ld l, a
            ld a, [hl]
            sub b
            jr z, .sn
            jr c, .sn
            ld e, a
            ld d, 0
            ld a, [e_ids + 17]
            add a, a
            ld c, a
            ld b, 0
            ld hl, RS_STW
            add hl, bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call rs_up
.sn:        ld a, [e_ids + 17]
            inc a
            cp 5
            jr nz, .sl
            call rs_rec                     ; MP up (any level's max charges)
            ld a, l
            add a, $31
            ld l, a
            ld de, e_ids + 9
            ld b, 8
.ml:        ld a, [de]
            cp [hl]
            jr nz, .mp
            inc de
            inc l
            inc l
            dec b
            jr nz, .ml
            jr .jl
.mp:        ld hl, RS_MP
            xor a
            ld [btl_str], a
            call rs_app
            call rs_add
.jl:        ld a, [e_ids + 18]             ; Skill up! too (a level up and a job level up)
            cp $20
            jr nz, .x
            call rs_rec
            ld a, l
            add a, $10
            ld l, a
            ld a, [e_ids + 1]
            cp [hl]
            jr z, .x
            ld a, $22
            call rs_msg
            call rs_add
.x:         jp rs_show
RS_STW:     dw RS_ST0, RS_ST1, RS_ST2, RS_ST3, RS_ST4
RS_MHP:     db $96, $A4, $BB, $FF, $91, $99, $FF, $CE, 0                    ; Max HP +
RS_MP:      db $96, $99, $FF, $B8, $B3, 0                                   ; MP up
RS_ST0:     db $9C, $B7, $B5, $A8, $B1, $AA, $B7, $AB, $FF, $CE, 0          ; Strength +
RS_ST1:     db $8A, $AA, $AC, $AF, $AC, $B7, $BC, $FF, $CE, 0               ; Agility +
RS_ST2:     db $9C, $B7, $A4, $B0, $AC, $B1, $A4, $FF, $CE, 0               ; Stamina +
RS_ST3:     db $92, $B1, $B7, $A8, $AF, $AF, $AC, $AA, $A8, $B1, $A6, $A8, $FF, $CE, 0   ; Intelligence +
RS_ST4:     db $9C, $B3, $AC, $B5, $AC, $B7, $FF, $CE, 0                    ; Spirit +
drop_t:     db $30, $60, $90, $C0, $D8, $F0, $FC

; 35/BF7C add level up stat bonuses: A = 5 stat bits + the amount (bits 0-2), to the stats
; ($12-) and their base copies (+5), 99 at most
lv_stats:   ld [BZ + $19], a
            and 7
            ld [BZ + $18], a
            ld a, [BZ + $5F]
            add a, $12
            ld c, a
            ld a, $57
            call zpy
            ld b, 5
.s:         ld a, [BZ + $19]
            add a, a
            ld [BZ + $19], a
            jr nc, .n
            push hl
            call .add
            ld de, 5
            add hl, de
            call .add
            pop hl
.n:         inc hl
            dec b
            jr nz, .s
            ret
.add:       ld a, [BZ + $18]
            add a, [hl]
            cp $64
            jr c, .a
            ld a, $63
.a:         ld [hl], a
            ret

; 35/BFB3 give item A (the inventory as pairs at $60C0): carry clear if full; A kept
give_item:  ld [BZ + $18], a
            ld b, a
            ld hl, GS + $C0
            ld c, 0
.f:         ld a, [hl]
            cp b
            jr nz, .fn
            inc hl
            inc c
            ld a, [hl]
            inc a
            cp $64
            jr nc, .e0                      ; (99: FF3 goes on looking from the odd byte)
            ld [hl], a
            jr .ok
.fn:        inc hl
            inc hl
            inc c
            inc c
            ld a, c
            cp $40
            jr nz, .f
            ld c, 0
.e0:        ld a, c
            ld e, a
            ld d, 0
            ld hl, GS + $C0
            add hl, de
.e:         ld a, [hl]
            and a
            jr nz, .en
            ld [hl], b
            inc hl
            inc [hl]
            jr .ok
.en:        inc hl
            inc hl
            inc c
            inc c
            ld a, c
            cp $40
            jr nz, .e
            ld a, b
            and a
            ret
.ok:        ld a, b
            scf
            ret

; ---- 34/8306: equipment updated, each member's status, hp and MP back to the save block
btl_save:   xor a
            ld [BZ + $52], a
.e:         call beq_update
            ld hl, BZ + $52
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .e
            xor a
            ld [BZ + $52], a
.m:         call chr_ofs
            inc a
            ld c, a
            ld a, $5B
            call zpy
            ld a, [hl+]
            and $FE
            ld [BZ + $18], a
            inc hl
            ld a, [hl+]
            ld [BZ + $19], a
            ld a, [hl+]
            ld [BZ + $1A], a
            inc hl
            inc hl
            ld de, BZ + $1B                 ; MP (+7..)
            ld bc, 8
            call memcpy
            ld a, [BZ + $5F]
            add a, 2
            ld c, a
            ld a, $57
            call zpy
            ld a, [BZ + $18]
            ld [hl], a
            ld a, [BZ + $5F]
            add a, $0C
            ld c, a
            ld a, $57
            call zpy
            ld a, [BZ + $19]
            ld [hl+], a
            ld a, [BZ + $1A]
            ld [hl], a
            ld a, [BZ + $5F]
            add a, $30
            ld c, a
            ld a, $57
            call zpy
            ld de, BZ + $1B
            ld b, 8
.mp:        ld a, [de]
            inc de
            ld [hl+], a
            inc hl
            dec b
            jr nz, .mp
            ld hl, BZ + $52
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .m
            ret

; 34/88A4 toggle front / back row for all members (the save block's and the battle's)
rows_flip:  xor a
            ld [BZ + $52], a
.m:         call chr_ofs
            add a, $0F
            ld c, a
            ld a, $59
            call zpy
            call .t
            call chr_ofs
            add a, $33
            ld c, a
            ld a, $5B
            call zpy
            call .t
            ld hl, BZ + $52
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .m
            xor a
            ld [BZ + $52], a
            ret
.t:         ld a, [hl]
            and 1
            xor 1
            ld [BZ + $21], a
            ld b, a
            ld a, [hl]
            and $FE
            or b
            ld [hl], a
            ret

; 31/BEBF consolidate inventory: like items together (99 at most), sorted by id from $FF down
consol:     ld hl, W7 + $7280
            ld de, $0200
            call memclr
            ld hl, GS + $C0
            ld b, $20
.c:         ld a, [hl+]
            ld e, a
            ld d, 0
            push hl
            ld hl, W7 + $7280
            add hl, de
            ld [hl], a
            pop hl
            ld a, [hl+]
            push hl
            ld hl, W7 + $7380
            add hl, de
            add a, [hl]
            cp $64
            jr c, .c1
            ld a, $63
.c1:        ld [hl], a
            pop hl
            dec b
            jr nz, .c
            ld hl, GS + $C0
            ld de, $40
            call memclr
            ld de, GS + $C0
            ld c, $FF
.s:         ld b, 0
            ld hl, W7 + $7280
            add hl, bc
            ld a, [hl]
            and a
            jr z, .n
            ld [de], a
            inc de
            ld hl, W7 + $7380
            add hl, bc
            ld a, [hl]
            and a
            jr nz, .q
            dec de
            xor a
            ld [de], a
            jr .n
.q:         ld [de], a
            inc de
.n:         dec c
            jr nz, .s
            ret

; 3C/BC12 / BC2D: the inventory ids / quantities ($60C0 / $60E0) as pairs for the battle, and
; back (through $7400 as FF3)
inv_pair:   ld hl, GS + $C0
            ld de, W7 + $7400
            ld bc, $40
            call memcpy
            ld hl, W7 + $7400
            ld de, GS + $C0
            ld b, $20
.p:         ld a, [hl]
            ld [de], a
            inc de
            push hl
            ld a, l
            add a, $20
            ld l, a
            ld a, [hl]
            pop hl
            ld [de], a
            inc de
            inc hl
            dec b
            jr nz, .p
            ret
inv_unpair: ld hl, GS + $C0
            ld de, W7 + $7400
            ld bc, $40
            call memcpy
            ld hl, W7 + $7400
            ld de, GS + $C0
            ld b, $20
.p:         ld a, [hl+]
            ld [de], a
            push de
            ld a, e
            add a, $20
            ld e, a
            ld a, [hl+]
            ld [de], a
            pop de
            inc de
            dec b
            jr nz, .p
            ret
