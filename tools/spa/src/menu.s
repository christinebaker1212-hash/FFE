; ---- Sonic Pocket Adventure for Game Boy Color: the rooms' menus (Room Select, Puzzle Room, Trial Room, RANKING). Their
; palettes are rewritten line by line (scr.s hc_*); two copies of the program (WRAM 5, 6): a fade's step or an item's
; highlight is put into the one behind the picture, shown whole from the next V-Blank on. Colours: screens.py menu_screen.

section bank MOVB, tend_end
HM_COL     = $DA00                 ; in each copy's bank: the colours as shown (64 words)
HM_FT      = $DA80                 ;   the fade's table (32)
HM_STB     = $DAC0                 ;   line 0's palettes
HM_D       = $DB00                 ;   the screen's data (menu_screen)
HM_WB2     = 6
HMV        = SCRF                  ; ($CC00)
hm_bk      = HMV + 0               ; the copy behind: its bank
hm_go      = HMV + 1               ;   made: shown next
hm_st      = HMV + 2               ; the state: 0 plain, 1 + the item lit
hm_rec     = HMV + 3               ; the menu's record: its table,
hm_db      = HMV + 5               ;   its colours: bank, address, bytes
hm_da      = HMV + 6
hm_dn      = HMV + 8
hm_it      = HMV + 10              ;   its items: 5 bytes: the code, the item up, right, down, left ($FF: none)
hm_bc      = HMV + 12              ;   B's code
hm_pk      = HMV + 13              ; (hm_duel: ours chosen, $FF not)

hm_scr:     ld a, SCR_BANK
            jp far_call

; the menu DE, first item B (its codes: the rooms' numbers) -> A the item's code; carry: B
hm_menu:    ld a, b
            ld [sv_cur], a
            push de
            ld h, d                         ; (the record: 10 bytes)
            ld l, e
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld hl, scr_ldde
            call hm_scr
            pop hl
            ld de, hm_rec
            ld bc, 10
            call memcpy
            call hm_ini
            xor a
            ld [sv_ct], a
            ld a, 1
            call hm_fade
.m:         call hm_step
            call hm_tick
            ld a, [sv_sp]
            and $0F
            jr z, .k
            call hm_dir
            jr .m
.k:         ld a, [sv_sp]
            bit 4, a
            jr nz, .a
            bit 5, a
            jr z, .bl
            ld hl, $81                      ; (Menu Cancel)
            call snd_play
            call hm_out
            ld a, [hm_bc]
            scf
            ret
.bl:        ld hl, sv_ct                    ; the blink
            inc [hl]
            ld a, [hl]
            cp 10
            jr c, .b5
            ld [hl], 0
            xor a
            call hm_set
            jr .m
.b5:        cp 5
            jr nz, .m
            ld a, [sv_cur]
            inc a
            call hm_set
            jr .m
.a:         ld hl, $80                      ; (Menu Select)
            call snd_play
            ld a, 30
            ld [sv_ct], a
.f:         call hm_step
            call hm_tick
            ld hl, sv_ct
            dec [hl]
            ld a, [hl]
            and 3
            cp 2
            jr nz, .f0
            ld a, [sv_cur]
            inc a
            call hm_set
            jr .fc
.f0:        and a
            jr nz, .fc
            xor a
            call hm_set
.fc:        ld a, [sv_ct]
            and a
            jr nz, .f
            call hm_out
            call hm_item
            ld a, [hl]
            and a
            ret
; HL = the item's row of the table
hm_item:    ld a, [sv_cur]
            ld c, a
            add a, a
            add a, a
            add a, c
            ld c, a
            ld b, 0
            ld hl, hm_it
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, bc
            ret
; a move: the item's row (KeyMask2Dir: up 1, right 2, down 3, left 4); the old item plain, the new one's blink
; restarted (on at the next step)
hm_dir:     ld b, 1
            bit 2, a
            jr nz, .d
            inc b
            bit 0, a
            jr nz, .d
            inc b
            bit 3, a
            jr nz, .d
            inc b
.d:         push bc
            call hm_item
            pop bc
            ld c, b
            ld b, 0
            add hl, bc
            ld a, [hl]
            cp $FF
            ret z
            ld [sv_cur], a
            ld hl, $82                      ; (Cursor Move)
            call snd_play
            ld a, 4
            ld [sv_ct], a
            xor a
; ---- the state A shown from the next frame on
hm_set:     ld [hm_st], a
; the colours at the level, the state, into the copy behind
hm_comp:    ld a, [hm_bk]
            ldh [rSVBK], a
            ld a, [HM_D + 1]                ; the state's: past the places (3 each), the states before
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, HM_D + 34
            add hl, de
            ld a, [HM_D]
            add a, a
            ld e, a
            ld d, 0
            ld a, [hm_st]
            and a
            jr z, .s0
.s:         add hl, de
            dec a
            jr nz, .s
.s0:        ld de, HM_COL
            ld a, [HM_D]
            ld b, a
            ld a, [sv_lvl]
            cp 15
            jr z, .pl
            push hl                         ; the fade's table
            push bc
            swap a
            ld l, a
            ld h, 0
            add hl, hl
            ld de, hm_ftab
            add hl, de
            ld de, HM_FT
            ld bc, 32
            call memcpy
            pop bc
            pop hl
            ld de, HM_COL
.c:         push bc
            push de
            call hm_f1
            pop de
            ld a, c
            ld [de], a
            inc e
            ld a, b
            ld [de], a
            inc e
            pop bc
            dec b
            jr nz, .c
            jr .st
.pl:        ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .pl
.st:        ld hl, HM_D + 2                 ; line 0's palettes
            ld de, HM_STB
            ld b, high(HM_COL)
.l0:        ld a, [hl+]
            ld c, a
            ld a, [bc]
            ld [de], a
            inc e
            inc c
            ld a, [bc]
            ld [de], a
            inc e
            jr nz, .l0
            ld a, [HM_D + 1]                ; the places
            and a
            jr z, .x
.l:         push af
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld a, [bc]
            ld [de], a
            inc de
            inc de
            inc c
            ld a, [bc]
            ld [de], a
            pop af
            dec a
            jr nz, .l
.x:         ld a, 1
            ldh [rSVBK], a
            ld [hm_go], a
            ret
; the colour at HL through HM_FT -> BC
hm_f1:      ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            push hl
            ld h, high(HM_FT)
            ld a, c
            and $1F
            or low(HM_FT)
            ld l, a
            ld e, [hl]                      ; red
            ld a, c                         ; green
            rlca
            rlca
            rlca
            and 7
            ld l, a
            ld a, b
            and 3
            add a, a
            add a, a
            add a, a
            or l
            or low(HM_FT)
            ld l, a
            ld d, [hl]
            ld a, b                         ; blue
            rrca
            rrca
            and $1F
            or low(HM_FT)
            ld l, a
            ld b, [hl]
            sla b
            sla b
            ld a, d
            rrca
            rrca
            rrca
            ld d, a
            and 3
            or b
            ld b, a
            ld a, d
            and $E0
            or e
            ld c, a
            pop hl
            ret

; the screen loaded (its program in WRAM HC_WB): the second copy, the colours' data in both; black, then the program on
hm_ini:     ld a, [sv_bk]
            push af
            ld a, [sv_hcb]
            ld [sv_bk], a
            ld a, HM_WB2
            ldh [rSVBK], a
            ld hl, sv_hcn
            ld a, [hl+]
            ld b, [hl]
            ld c, a
            ld hl, -67
            add hl, bc
            ld b, h
            ld c, l
            ld hl, sv_hc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, 67
            add hl, de
            ld de, HC_ORG
            call dcopy
            ld a, [hm_db]
            ld [sv_bk], a
            call .d
            ld a, HC_WB
            ldh [rSVBK], a
            ld [hm_bk], a
            call .d
            pop af
            ld [sv_bk], a
            xor a
            ld [sv_lvl], a
            call hm_set
            call hm_stc
            ld a, HM_WB2
            ld [hm_bk], a
            xor a
            ld [hm_go], a
            inc a
            ld [sv_hcw], a
            jp hm_fr
.d:         ld hl, hm_da
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld b, [hl]
            ld c, a
            ld h, d
            ld l, e
            ld de, HM_D
            jp dcopy
; the start of the copy hm_bk to HC_ST
hm_stc:     ld a, [hm_bk]
            ldh [rSVBK], a
            ld hl, HM_STB
            ld de, HC_ST
            ld b, 8
.l:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .l
            ld a, 1
            ldh [rSVBK], a
            ret

; ---- frames: the V-Blank writes line 0's palettes (the new copy's, put at HC_ST before it), then the line interrupt's
; bank is the new copy's
hm_fr:      ld a, [hm_go]
            and a
            jr z, .w0
.ly:        ldh a, [rLY]                    ; (time for it before the V-Blank?)
            cp 144
            jr nc, .c
            cp 138
            jr nc, .ly
.c:         call hm_stc
.w0:        ldh a, [vbl_cnt]
            ld b, a
            call wait_chg
            ld a, [hm_go]
            and a
            jr z, .v
            xor a
            ld [hm_go], a
            ld a, [hm_bk]
            ld [stat_vec + 6], a
            xor HC_WB ^ HM_WB2
            ld [hm_bk], a
.v:         ld hl, scr_vbl
            call hm_scr
            ld hl, sv_fr
            inc [hl]
            jp read_pad
hm_step:    call hm_fr
            call hm_fr
            ld hl, scr_key1
            jr hm_sc1
hm_tick:    ld hl, scr_tick
hm_sc1:     jp hm_scr
; the fades: a level a step; out: the program off, all black
hm_fade:    ld b, 15
.l:         push bc
            push af
            ld hl, sv_lvl
            add a, [hl]
            ld [hl], a
            call hm_comp
            call hm_tick
            call hm_step
            pop af
            pop bc
            dec b
            jr nz, .l
            ret
hm_out:     ld a, -1
            call hm_fade
            ld hl, fade_set
            call hm_scr
            ld hl, hc_kill
            jr hm_sc1

; the Duel Room's menu (duel.s; r03_Duel_*), first item B -> A the item both consoles agreed on: left / right, the lit
; one blinking 5 steps on, 5 off; A: shared (link.s), then 40 steps of 2 on, 2 off. No way back
hm_duel:    ld a, b
            ld [sv_cur], a
            ld de, SCRT_DUM
            ld hl, scr_ldde
            call hm_scr
            ld hl, pm_dum
            ld de, hm_rec
            ld bc, 10
            call memcpy
            call hm_ini
            ld hl, lkm_new
            ld a, LINKB
            call far_call
            xor a
            ld [sv_ct], a
            ld a, $FF
            ld [hm_pk], a
            ld a, 1
            call hm_fade
.m:         call hm_step
            call hm_tick
            ld a, [hm_pk]
            inc a
            jr nz, .k
            ld a, [sv_sp]
            push af
            and 3
            call nz, hm_dir
            pop af
            bit 4, a
            jr z, .k
            ld a, [sv_cur]
            ld [hm_pk], a
.k:         ld a, [hm_pk]
            ld b, a
            ld hl, lkm_step
            ld a, LINKB
            call far_call
            cp $FF
            jr nz, .a
            ld hl, sv_ct                    ; the blink
            inc [hl]
            ld a, [hl]
            cp 10
            jr c, .b5
            ld [hl], 0
            xor a
            call hm_set
            jr .m
.b5:        cp 5
            jr nz, .m
            ld a, [sv_cur]
            inc a
            call hm_set
            jr .m
.a:         ld [sv_cur], a
            ld hl, $80                      ; (Menu Select)
            call snd_play
            ld a, 40
            ld [sv_ct], a
.f:         call hm_step
            call hm_tick
            ld hl, sv_ct
            dec [hl]
            ld a, [hl]
            bit 0, a
            jr nz, .fc
            and 2
            jr z, .f0
            ld a, [sv_cur]
            inc a
.f0:        call hm_set
.fc:        ld a, [sv_ct]
            and a
            jr nz, .f
            call hm_out
            ld a, [sv_cur]
            ret

pm_dum:     dw SCRT_DUM
            db SCRB_DUM_HM
            dw scr_dum_hm, SCRN_DUM_HM, dum_tab
            db $FF
dum_tab:    incbin_bytes DUM_TAB
pm_room:    dw SCRT_ROOM
            db SCRB_ROOM_HM
            dw scr_room_hm, SCRN_ROOM_HM, room_tab
            db $FF
pm_puz:     dw SCRT_PUZ
            db SCRB_PUZ_HM
            dw scr_puz_hm, SCRN_PUZ_HM, puz_tab
            db 1
pm_trl:     dw SCRT_TRL
            db SCRB_TRL_HM
            dw scr_trl_hm, SCRN_TRL_HM, trl_tab
            db 0
pm_rnk:     dw SCRT_RNK
            db SCRB_RNK_HM
            dw scr_rnk_hm, SCRN_RNK_HM, rnk_tab
            db 0
room_tab:   incbin_bytes ROOM_TAB
puz_tab:    incbin_bytes PUZ_TAB
trl_tab:    incbin_bytes TRL_TAB
rnk_tab:    incbin_bytes RNK_TAB
hm_ftab:    incbin_bytes S_FADETAB
menu_end:
