; ---- arena.s (bank CODE15, on the UI copy): the Arena and the Boss Rush (owner, 2026-12-07: FF1's,
; tools/gbn/src/extras.s, in FF3), on the title's Extras list (bst.s xm_run) with FF1's conditions:
; the Arena once a save file is good and a monster has been met, the Boss Rush once a file is good
; and the Cloud of Darkness has been met.
; Arena: a file (the file screen), then a monster met (the Bestiary's list, bst.s bs_open with
; ar_mode); each fight with the file's party as saved, in the battle FF3 itself fights that monster in
; (build.py arena_table, BDATA_BANK AR_TAB); won, lost or run: back to the list. Nothing kept: no EXP,
; Gil or items, no game over (the file is never written).
; Boss Rush: a file's party against FF3's last bosses one after another, no healing between - Xande,
; the four guardians of the World of Darkness, the Cloud of Darkness (FF3's battles $173-$178, each on
; its own map's backdrop: btl.s btl_bg); the time from the first fight to the Cloud's end, the best
; kept in cart RAM (BR_AT).
BR_AT      = $AE40              ; cart RAM bank 0: $42, $52, hours (2), minutes, seconds, a check
BR_N       = 6

; ---- the Arena
ar_main:    ld a, [sc_arm]                  ; (the Sound Test code kept for a real load: svx_load
            ld [ar_scarm], a                ;   would give it to the Arena's file - kn.s sc_apply)
            xor a
            ld [sc_arm], a
            ld [ar_cur], a
            ld [ar_top], a
            ld a, CODE11                    ; the file (the file screen: u_eres 1 loaded, 2 B)
            ld hl, svm_load
            call far_call
            ld a, [u_eres]
            cp 1
            jp nz, ar_back
.l:         ld a, 1                         ; a monster (bst.s bs_open: ar_sel 1 picked, ar_mon)
            ld [ar_mode], a
            xor a
            ld [ar_sel], a
            ld a, CODE13
            ld hl, bs_open
            call far_call
            xor a
            ld [ar_mode], a
            ld a, [ar_sel]
            and a
            jp z, ar_back
            ld a, CODE1                     ; (the file's party as saved, every fight; mgm_t kept)
            ld hl, svx_load
            call far_call
            xor a
            ld [ar_bg], a                   ; (FF3's grassland backdrop, no map flags)
            ld a, [ar_mon]
            call ar_fight
            call ar_result
            jr .l

; back to the Extras: the default window colour (a file's was loaded), the menus again, the title's song
ar_back:    ld a, [ar_scarm]
            ld [sc_arm], a
            call cfg_defwin
            ld a, CODE11
            ld hl, u_open
            call far_call
            ld a, [S43]                     ; (the title's song, unless it plays: never restarted)
            cp 1
            ret z
            ld a, 1
            jp snd_song

; monster A's battle (AR_TAB) with the party in GS, from the menus (black): the menus off as the
; title leaves them for the game (title.s tl_flow, main.s), the battle, the menus on again (black).
; -> A = 0 won, 1 lost, 2 ran
ar_fight:   ld l, a
            ld h, 0
            add hl, hl
            ld de, AR_TAB
            add hl, de
            ld a, BDATA_BANK
            call rd_byte
            ld [btl_id], a
            ld a, BDATA_BANK
            call rd_byte
            ld [cur_world], a               ; (the boss half: btl.s btl_init, $7CEE = world <> 0)
            call cur_hide
            call wait_vbl
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [menu_on], a
            call wait_vbl
            xor a
            ldh [gr_held], a
            ld a, [wp_on]
            cp 2
            jr nz, .w
            xor a
            ld [wp_on], a
.w:         ld a, 1
            ld [ar_on], a
            ld a, CODE2
            ld hl, btl_main
            call far_call
            xor a
            ld [ar_on], a
            call mpx_clampall               ; (MP within the mode's max, as battle_go)
            call menu_pals                  ; the menus again, as title.s tl_flow
            xor a
            call font_ld
            call hand_ld
            ld a, PAL_TXT
            ld [m_tattr], a
            ld a, 2
            ldh [rSVBK], a
            ld a, 1
            ld [menu_on], a
            ld a, CODE11
            ld hl, u_open
            call far_call
            ld a, [btl_res]                 ; ($78D3: $80 the party out, $02 ran, else won)
            bit 7, a
            ld b, 1
            jr nz, .r
            and 2
            ld b, a
.r:         ld a, b
            ld [ar_res], a
            ret

; the outcome A (0-2): a window, A / B on; the title's song again
ar_result:  push af
            call oam_hide
            call u_cls
            ld bc, $0006
            ld de, $1405
            call u_box
            ld a, UP_WHITE
            ld [u_pal], a
            pop af
            ld hl, U_ARWON
            and a
            jr z, .t
            ld hl, U_ARLOST
            dec a
            jr z, .t
            ld hl, U_ARRAN
.t:         ld bc, $0108
            ld d, 18
            call u_textc
            ld a, 1
            ld [uf_req], a
            call ar_song
            call u_flush
            call u_fadein
ar_wait:    call wait_vbl                   ; (A or B, then black)
            call u_keys
            ld a, [m_new]
            and 3
            jr z, ar_wait
            ld a, $85
            ld [S49], a
            jp u_fadeout
ar_song:    ld a, [S43]
            cp 1
            ret z
            ld a, 1
            jp snd_song

; ---- the Boss Rush: the file, then the six fights; the play time's clock from 0 for the run (GS:
; the file is never written, and loaded again for any game)
BR_MON:     db $E0, $E1, $E2, $E3, $E4, $E5         ; Xande, Cerberus, the Two-Headed Dragon, Echidna,
BR_MAP:     db $CC, $DC, $DD, $DE, $DF, $D9         ;   Ahriman, the Cloud; their maps (group 1: 204,
                                                    ;   the guardians' rooms 220-223, 217)
br_main:    ld a, [sc_arm]
            ld [ar_scarm], a
            xor a
            ld [sc_arm], a
            ld a, CODE11
            ld hl, svm_load
            call far_call
            ld a, [u_eres]
            cp 1
            jp nz, ar_back
            ld hl, PT_F                     ; (the clock: GS's play time, from 0)
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld [br_k], a
.f:         ld a, [br_k]                    ; the next fight: its map's backdrop (FF3 39/BC00 + 256
            ld e, a                         ;   group + map, as btl_bg)
            ld d, 0
            ld hl, BR_MAP
            add hl, de
            ld l, [hl]
            ld h, $5D
            ld a, JOB_BANK
            call rd_byte
            ld [ar_bg], a
            ld a, [br_k]
            ld e, a
            ld d, 0
            ld hl, BR_MON
            add hl, de
            ld a, [hl]
            call ar_fight
            ld a, [ar_res]
            and a
            jr nz, .out
            ld hl, br_k
            inc [hl]
            ld a, [hl]
            cp BR_N
            jr c, .f
            ld hl, PT_F + 1                 ; all six: the time (seconds, minutes, hours) kept
            ld de, br_t
            ld bc, 4
            call memcpy
            call br_best
            call oam_hide
            call u_cls
            ld bc, $0004
            ld de, $140A
            call u_box
            ld a, UP_LABEL
            ld [u_pal], a
            ld hl, U_BRDONE
            ld bc, $0106
            ld d, 18
            call u_textc
            ld hl, U_BRTM
            ld bc, $0308
            call u_text
            ld hl, U_BRBT
            ld bc, $030A
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld hl, br_t
            call br_time
            ld bc, $1108
            call u_textr
            ld hl, br_b
            call br_time
            ld bc, $110A
            call u_textr
            ld a, [br_new]
            and a
            jr z, .sh
            ld a, UP_YELLOW
            ld [u_pal], a
            ld hl, U_BRNEW
            ld bc, $010C
            ld d, 18
            call u_textc
.sh:        ld a, 1
            ld [uf_req], a
            call ar_song
            call u_flush
            call u_fadein
            call ar_wait
            jp ar_back
.out:       call ar_result                  ; (lost or ran: that, then the Extras)
            jp ar_back

; the time at HL (seconds, minutes, hours 16 bits) -> mn_buf as h:mm:ss (999:59:59 at most), HL = it
br_time:    push hl
            inc hl
            inc hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, d
            cp high(1000)
            jr c, .h
            jr nz, .cap
            ld a, e
            cp low(1000)
            jr c, .h
.cap:       ld de, 999
.h:         call u_ntoa
            ld de, mn_buf
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            dec de
            pop hl
            push hl
            inc hl
            ld a, [hl]                      ; (minutes)
            call .dd
            pop hl
            ld a, [hl]                      ; (seconds)
            call .dd
            xor a
            ld [de], a
            ld hl, mn_buf
            ret
.dd:        ld b, a
            ld a, $C8                       ; ":"
            ld [de], a
            inc de
            ld a, b
            ld c, $80 - 1                   ; (tens, ones)
.t:         inc c
            sub 10
            jr nc, .t
            add a, 10 + $80
            ld b, a
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            ret

; br_t against the best in cart RAM (BR_AT, whole: "BR", its check): kept if better or none yet;
; br_new = 1 if so; br_b = the best now (seconds, minutes, hours 16 bits as br_t)
br_best:    xor a
            ld [br_new], a
            call bx_on15
            ld hl, BR_AT
            ld a, [hl+]
            cp $42
            jr nz, .new
            ld a, [hl+]
            cp $52
            jr nz, .new
            call br_sum
            cp [hl]
            jr nz, .new
            ld a, [BR_AT + 3]               ; better? (hours, then minutes, then seconds)
            ld b, a
            ld a, [br_t + 3]
            cp b
            jr c, .new
            jr nz, .keep
            ld a, [BR_AT + 2]
            ld b, a
            ld a, [br_t + 2]
            cp b
            jr c, .new
            jr nz, .keep
            ld a, [BR_AT + 4]
            ld b, a
            ld a, [br_t + 1]
            cp b
            jr c, .new
            jr nz, .keep
            ld a, [BR_AT + 5]
            ld b, a
            ld a, [br_t]
            cp b
            jr nc, .keep
.new:       ld hl, BR_AT
            ld a, $42
            ld [hl+], a
            ld a, $52
            ld [hl+], a
            ld a, [br_t + 2]
            ld [hl+], a
            ld a, [br_t + 3]
            ld [hl+], a
            ld a, [br_t + 1]
            ld [hl+], a
            ld a, [br_t]
            ld [hl+], a
            call br_sum
            ld [hl], a
            ld a, 1
            ld [br_new], a
.keep:      ld a, [BR_AT + 5]               ; the best -> br_b (seconds, minutes, hours)
            ld [br_b], a
            ld a, [BR_AT + 4]
            ld [br_b + 1], a
            ld a, [BR_AT + 2]
            ld [br_b + 2], a
            ld a, [BR_AT + 3]
            ld [br_b + 3], a
            xor a                           ; (cart RAM off: Lot Check)
            ld [$0000], a
            ret
; the check of BR_AT + 2..5 (xor, $5A) -> A; HL = BR_AT + 6
br_sum:     ld hl, BR_AT + 2
            ld a, $5A
            ld b, 4
.s:         xor [hl]
            inc hl
            dec b
            jr nz, .s
            ret
bx_on15:    xor a
            ld [$4000], a
            ld a, $0A
            ld [$0000], a
            ret

section wram, $C2CF                         ; (bank 0 WRAM, free: kept through a battle and the menus)
ar_on:      ds 1                            ; 1 while an Arena / Boss Rush battle runs (btl*.s)
ar_mode:    ds 1                            ; 1 while the Bestiary's list picks a monster (bst.s)
ar_sel:     ds 1
ar_mon:     ds 1
ar_cur:     ds 1                            ; (the list's hand and top, kept between fights)
ar_top:     ds 1
ar_bg:      ds 1                            ; the battle's backdrop and flags (btl.s btl_bg)
ar_res:     ds 1
ar_scarm:   ds 1
br_k:       ds 1
br_new:     ds 1
br_t:       ds 4
br_b:       ds 4
xm_n:       ds 1                            ; the Extras' rows (bst.s xm_run): how many, their ids,
xm_keep:    ds 1                            ;   the one last chosen
xm_ids:     ds 4
