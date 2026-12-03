; ---- mm.s (bank CODE11): the main menu (FF3 3D/A52F; owner, 2026-11-28: spaced out, one small
; font, every member's picture as FF1's main menu; the cursor reaches every command). Layout:
; party (0,0,12,18): a member every 4 rows from row 1, the battle picture at x 6 in the front row,
; x 14 in the back row (as FF3 shifts the back row); name + LV, job, HP from cell 4; commands
; (11,0,9,11, on the party window's border) from cell 14, the hand at cells 12-13; Gil / Capacity
; and the place (11,11,9,7). Commands FF3's (t8200 $31) and Config, Suspend, in the order MM_ORD;
; Save only on a world map (3D/A59F: greyed elsewhere, the error sound).
MM_N       = 9

mn_open:    call u_openb                    ; (the field fades while the menu is drawn: ui.s; the
                                            ;   menu kept from before if nothing it shows changed -
                                            ;   battles and cutscenes clear it: uflush.s mc_ok)
            ld a, CODE1                     ; (each member's values from the equipment: equip.s; after
            ld hl, eq_all                   ;   the fade's start - before it, the press waited a frame
            call far_call                   ;   and more)
            xor a
            ld [mn_cur], a
.re:        call mn_drawc
            call u_flush
.re1:       call u_fadein
            ld a, [mc_drawn]                ; (drawn afresh: kept from now on, a part each frame)
            and a
            call nz, mc_begin
.l:         call mn_hnd
            call mc_step
            call wait_vbl
            call u_keys
            ld a, [m_new]
            and $0A                         ; B or START: back to the field
            jp nz, u_close
            ld a, [m_new]
            bit 0, a
            jr nz, .a
            ld hl, mn_cur
            bit 6, a                        ; up / down, wrapping
            jr z, .d
            ld a, [hl]
            dec a
            cp $FF
            jr nz, .s
            ld a, MM_N - 1
            jr .s
.d:         bit 7, a
            jr z, .l
            ld a, [hl]
            inc a
            cp MM_N
            jr c, .s
            xor a
.s:         ld [hl], a
            ld a, $98
            ld [S49], a
            jr .l
.a:         call mc_fin                     ; (a kept menu's tiles all back in U_BUF before anything draws)
            ld a, [mn_cur]                  ; (the command at the hand: MM_ORD)
            call mn_id
            ld [mn_cmd], a
            cp 6                            ; Save: world maps only (FF3), anywhere with the
            jr nz, .ns                      ;   Sound Test code (kn.s)
            call mn_svok
            jr nz, .ns
            ld a, $86
            ld [S49], a
            jr .l
.ns:        ld a, $85
            ld [S49], a
            ld a, [mn_cmd]
            cp 4
            jp z, mn_order0
            cp 8
            jp z, mn_sus
            cp 7
            jr z, .cfg
            and a                           ; Item: rebuilt (itm.s)
            jr nz, .ni
            call u_fadeoutb                 ; (the next view drawn while this one fades: ui.s)
            call itm_open
            ld a, [mgm_quit]                ; (the Sea Otter Head: out as Exit)
            and a
            jp z, .re
            jp .mq
.ni:
            cp 6
            jr nz, .nsv
            call u_fadeoutb                 ; Save: rebuilt (svm.s)
            call svm_save
            call u_mpal                     ; (the pictures: the files' were shown)
            call mn_drawc
            call u_flush
            call u_gron                     ; (the gradient as Config has it: at black)
            jp .re1
.nsv:
            call mn_pick                    ; Magic, Equip, Status, Job: a member first
            jr c, .l
            ld b, a
            ld a, [mn_cmd]
            cp 5                            ; Job (3D/A617): a crystal's jobs, not the dead
            jr nz, .old1
            ld a, [GS + $21]
            and $1F
            jr nz, .old1
            ld a, $86
            ld [S49], a
            jr .l
.old:       ld b, 0
.old1:      ld a, [mn_cmd]
            cp 1                            ; Magic: rebuilt (mgm.s)
            jr nz, .nm
            push bc
            call u_fadeoutb
            pop bc
            ld a, b
            call mgm_open
.mq:        ld a, [mgm_quit]                ; Exit / Warp: out of the menu, the map changes
            and a
            jp z, .re
            cp 2
            jr z, .sight
            ld b, a
            ldh a, [is_world]               ; (Exit on a world map: nothing more)
            and a
            jp nz, u_close
            ld a, [stk_n]                   ; (the map stack: Exit to its bottom, the world map
            and a                           ;   where the party entered; Warp n maps back; none:
            ld c, $C0                       ;   the map's exit to the world, main.s do_act)
            jr z, .act
            ld c, a
            ld a, b
            cp $C1
            ld a, 1
            jr z, .stk
            ld a, [mgm_quit + 1]
            ld b, a
            ld a, c
            sub b
            jr nc, .k
            xor a
.k:         inc a
.stk:       ld [stk_n], a
            ld c, $40
.act:       ld a, c
            ld [act], a
            jp u_closeb
.sight:     call wm_sight                   ; Sight: the minimap, then the menu again (3D/A525)
            jp mn_open
.nm:        cp 3                            ; Status: rebuilt (sts.s)
            jr nz, .ns2
            push bc
            call u_fadeoutb
            pop bc
            ld a, b
            call sts_open
            jp .re
.ns2:       cp 5                            ; Job: rebuilt (jbm.s)
            jr nz, .nj
            push bc
            call u_fadeoutb
            pop bc
            ld a, b
            call jbm_open
            call u_mpal                     ; (the pictures in their jobs again)
            jp .re
.nj:        cp 2                            ; Equip: rebuilt (eqm.s)
            jr nz, .old2
            push bc
            call u_fadeoutb
            pop bc
            ld a, b
            call eqm_open
            jp .re
.old2:      jp .re                          ; (every command has its rebuilt screen)
.cfg:       call u_fadeoutb
            ld a, CODE15                    ; (Config: bank CODE15, on its own copy of the UI)
            ld hl, cfg_open
            call far_call
            jp .re

; the command at row A of the list -> A (owner, 2026-11-28: the list reordered: the party's
; commands, then Config, Save, Suspend)
mn_id:      push hl
            add a, low(MM_ORD)
            ld l, a
            ld a, high(MM_ORD)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            ret
MM_ORD:     db 0, 1, 2, 3, 5, 4, 7, 6, 8    ; Item, Magic, Equip, Status, Job, Order, Config, Save, Suspend

; member A's picture x: 8 in the front row, 16 in the back row ($620F + $40 m bit 0) -> B
mn_px:      rrca
            rrca
            add a, $0F
            ld l, a
            ld h, high(GS + $200)
            ld b, 6                         ; (x 6 front / 14 back: a pixel's gap from the frame
            bit 0, [hl]                     ;   and from the name at x 32 for the outline)
            ret z
            ld b, 14
            ret

; a member chosen on the party window (the hand at the picture) -> A = member, C if cancelled;
; the dead and stone refused for Magic / Job (3D/A5D7)
mn_pick:    ld a, [mn_mem]
            and 3
            ld [mn_mem], a
            ld a, [mn_cur]                  ; (the command's hand stays at the command, parked: FF1's
            inc a                           ;   main menu; OAM 32-35)
            add a, a
            add a, a
            add a, a
            ld c, a
            ld b, 14 * 8
            ld hl, oam_buf + 4 * 32
            call u_handh
.l:         ld a, [mn_mem]                  ; the hand: left of the picture (x 0), its finger at
            add a, a                        ;   the picture's middle (top 8 + 32 m + 8)
            add a, a
            add a, a
            add a, a
            add a, a
            add a, 16
            ld c, a
            ld a, [mn_mem]                  ; (at its picture: front or back row)
            call mn_px
            ld a, b                         ; (front row, x 6: the fingertip 4 pixels into the picture's
            cp 8                            ;   margin - at its edge only the fingertip showed, the rest
            jr nc, .k                       ;   of the hand off the screen)
            add a, 4
            ld b, a
.k:         call u_handp
            call wait_vbl
            call u_keys
            ld a, [mn_cmd]                  ; (Order: the Konami Code - kn.s)
            cp 4
            jr nz, .nk
            ld a, CODE15
            ld hl, kn_feed
            call far_call
.nk:        ld a, [m_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld hl, mn_mem
            bit 6, a
            jr z, .d
            ld a, [hl]
            dec a
            and 3
            jr .s
.d:         bit 7, a
            jr z, .l
            ld a, [hl]
            inc a
            and 3
.s:         ld [hl], a
            ld a, $98
            ld [S49], a
            jr .l
.b:         call .ph                        ; (back to the commands: the parked hand off)
            scf
            ret
.ph:        ld hl, oam_buf + 4 * 32
            ld b, 4
            xor a
.pz:        ld [hl+], a
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .pz
            ret
.a:         ld a, [mn_cmd]                  ; (Magic and Job: not the dead / stone)
            cp 1
            jr z, .ck
            cp 5
            jr nz, .ok
.ck:        ld a, [mn_mem]
            rrca
            rrca
            add a, 2
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl]
            and $C0
            jr z, .ok
            ld a, $86
            ld [S49], a
            jr .l
.ok:        ld a, $85
            ld [S49], a
            ld a, [mn_mem]
            and a
            ret

; Suspend (owner: in the main menu): "Create a Suspend Point and return to the Title?" Yes / No
; (No first); Yes: the point to cart RAM bank 1 (selmenu.s sus_save), then the title
mn_sus:     ld bc, $0405                    ; (cells 4-18: clear of the party's pictures and their
            ld de, $0F08                    ;   outlines, which stay shown - owner: nothing hidden)
            call u_box
            ld a, 140
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld bc, $0606
            ld hl, U_SUSQ
.ln:        push bc
            call u_text
            pop bc
            dec hl
            ld a, [hl+]
            cp 1
            jr nz, .yn
            inc c
            jr .ln
.yn:        ld bc, $080A
            ld hl, U_YES
            call u_text
            ld bc, $0E0A
            ld hl, U_NO
            call u_text
            call u_hoff
            call u_flush
            ld a, 1
            ld [mn_t], a
.l:         ld a, [mn_t]                    ; the hand: Yes (cell 8) / No (cell 14)
            add a, a
            ld b, a
            add a, a
            add a, b
            add a, 8
            ld b, a
            ld c, $0A
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .no
            bit 0, a
            jr nz, .a
            and $30
            jr z, .l
            ld a, [mn_t]
            xor 1
            ld [mn_t], a
            ld a, $98
            ld [S49], a
            jr .l
.a:         ld a, [mn_t]
            and a
            jr nz, .no
            ld a, $85
            ld [S49], a
            call u_fadeout
            call u_groff
            ld a, CODE1
            ld hl, sus_save
            call far_call
            call oam_hide
            call wait_vbl
            di
            ld a, $11                       ; (start checks for a Color by A, as after a reset)
            jp start
.no:        ld a, $85
            ld [S49], a
            call u_hoff
            call mn_draw
            call u_flush
            jp mn_open.l

; Order (3D/A696): a member's battle row toggled ($620F + $40 m bit 0); again until B
mn_order0:  xor a                           ; (the Konami Code from its start: kn.s)
            ld [kn_st], a
mn_order:   call mn_pick
            jp c, mn_open.l                 ; (B: back to the commands as they are; it went through
                                            ;   .re, the menu drawn again and faded in from black)
            ld [u_k], a
            rrca
            rrca
            add a, $0F
            ld l, a
            ld h, high(GS + $200)
            ld a, [hl]
            xor 1
            ld [hl], a
            ld hl, oam_buf + 4 * 36         ; (the hand kept on screen through the cut: u_sout
            ld de, qbuf + 160               ;   hides it; its four entries into the held copy)
            ld bc, 16
            call memcpy
            call u_sout                     ; (the move as one cut: picture, outline, all in the
            ld hl, qbuf + 160               ;   same frame - owner: they moved one after another)
            ld de, qbuf + 4 * 36
            ld bc, 16
            call memcpy
            ld a, [u_k]
            add a, a                        ; (only the picture moves: front / back row)
            add a, a
            inc a
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [u_k]
            call mn_px
            call u_pic
            ld a, [mn_mem]                  ; (the hand at the picture's new place, in the same cut:
            add a, a                        ;   as mn_pick puts it)
            add a, a
            add a, a
            add a, a
            add a, a
            add a, 16
            ld c, a
            ld a, [mn_mem]
            call mn_px
            call u_handp
            call u_fadein                   ; (u_cut: its outline with it, ul.s)
            jr mn_order

; Save open: NZ on a world map (FF3), or anywhere on a file with the Sound Test code (kn.s)
mn_svok:    ldh a, [is_world]
            and a
            ret nz
            ld a, [SC_MARK]
            cp $5A
            jr nz, .no
            and a
            ret
.no:        xor a
            ret

mn_back:    call u_fadeout
            call oam_hide
            ld a, 2
            ldh [rSVBK], a
            call u_tiles
            ld hl, U_PALS
            ld de, u_palt
            ld bc, 128
            call memcpy
            call u_wcol
            call u_gron
            call u_mpal
            ld a, 1
            ld [menu_on], a
            ret

mn_none:    db 0
; the guest (FF3 $600B; 3C/80CB, called at 3D/A5B3 / A6D7: its picture in the main menu's guest window).
; None: Z, its sprites hidden. Else NZ: its picture (FF3 3F/E034: CHGFX_BANK $7C00 + $60 ((guest - 1)
; & 7), 6 tiles -> VRAM bank 0 tiles $18-$1D - the menu's bank 1 has none free; the field's, loaded
; again at close: ui.s u_closeb) sent with the canvas (uflush.s uf_pics, picture 4), its colours (3C/8119:
; palette $82D8 [$19 + guest - 1], all members toads 3C/8224: palette 2 - ui.py U_GCOL / U_GTOAD) ->
; OBJ palette 4, the sprites (OAM 24-29) centred in the window's rows 14-16, outlined as the members'
; (ul.s slot 4)
mn_guest:   ld a, [GUEST]
            and a
            jr nz, .g
            ld hl, oam_buf + 4 * 24
            ld b, 6
.h:         ld [hl+], a
            inc l
            inc l
            inc l
            dec b
            jr nz, .h
            xor a
            ret
.g:         ld a, CODE10                    ; (its tiles and colours: uflush.s ug_req)
            ld hl, ug_req
            call far_call
            ld a, [u_k]                     ; the sprites: x 116 - the window's middle, 124 - y 112
            push af
            ld a, 4
            ld [u_k], a
            ld b, 116
            ld c, 112
            call u_pic
            ld hl, oam_buf + 4 * 24 + 3
            ld de, 4
            ld b, 6
.a:         ld [hl], 4                      ; (OBJ palette 4, VRAM bank 0)
            add hl, de
            dec b
            jr nz, .a
            pop af
            ld [u_k], a
            or 1
            ret
; member u_k's picture (sprites, its job's tiles and colours)
mn_mpic:    ld a, [u_k]
            add a, a
            add a, a
            inc a
            ld [mn_row], a
            add a, a                        ; the picture: x 6 (front row) / 14 (back row: FF3
            add a, a                        ;   shows the back row further right), y 8 row
            add a, a
            ld c, a
            ld a, [u_k]
            call mn_px
            jp u_pic

; the main menu: the kept one put back (uflush.s mc_put) or drawn afresh (mc_drawn 1: kept after)
; the hand at the command
mn_hnd:     ld a, [mn_cur]
            inc a
            ld c, a
            ld b, 14
            jp u_hand
mn_drawc:   ld a, CODE10
            ld hl, mc_put
            call far_call
            ld a, [mc_drawn]
            and a
            jp nz, mn_draw
            xor a                           ; (put back: its pictures - sprites, tiles, colours)
            ld [u_k], a
.p:         call mn_mpic
            ld hl, u_k
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .p
            jp mn_guest
mc_begin:   ld a, CODE10
            ld hl, mc_begin9
            jp far_call
mc_step:    ld a, CODE10
            ld hl, mc_step9
            jp far_call
mc_fin:     ld a, CODE10
            ld hl, mc_fin9
            jp far_call

; ---- the screen
mn_draw:    call u_cls
            ld bc, $0000                    ; windows
            ld de, $0C12
            call u_box
            ld bc, $0B00                    ; (the commands' window on the party window's right
            ld de, $090B                    ;   border: room for the longest word, Suspend)
            call u_box
            ld bc, $0B0A                    ; (Gil, Capacity, Time; the place below: 3 lines, or 4
            ld de, $0908                    ;   from Capacity's row - joined to the commands'
            call u_box                      ;   window by a divider, as the file screen's parts; with a
                                            ;   guest its picture below them instead: mn_guest)
            call mn_div
            xor a
            ld [u_k], a
.m:         call mn_member
            ld hl, u_k
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .m
            xor a                           ; the commands
            ld [mn_t], a
.c:         ld a, [mn_t]                    ; (row mn_t: command MM_ORD)
            call mn_id
            push af
            add a, a
            ld e, a
            ld d, 0
            ld hl, U_CMD
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, UP_WHITE
            ld [u_pal], a
            pop af
            cp 6
            jr nz, .cw
            call mn_svok
            jr nz, .cw
            ld a, UP_GREY
            ld [u_pal], a
.cw:        ld a, [mn_t]
            inc a
            ld c, a
            ld b, 14
            call u_text
            ld hl, mn_t
            inc [hl]
            ld a, [hl]
            cp MM_N
            jr nz, .c
            call mn_guest                   ; a guest (owner, 2026-12-03): Gil, Capacity, Time on the
            jr z, .np                       ;   window's top rows, its picture below (FF3 3C/80CB: the
            ld a, $0E                       ;   main menu's guest window); no place line - no room
            ld [mn_row], a
            jr .gil
.np:        ldh a, [is_world]               ; the place first (its lines: 4 take Capacity's row)
            and a
            ld hl, U_WORLD
            jr nz, .pl
            ld a, [m_place]                 ; (the map's title id + 1, kept through untitled maps:
            dec a                           ;   main.s mp_set; its name from CODE12)
            ld hl, mn_none                  ; ($FF: a map with no title - FF3 shows no banner for it -
            cp $FF                          ;   no place line either; t8200's entry $FF is a name)
            jr z, .pl
            ld hl, U_TITLE
            call u_fstr
.pl:        push hl                         ; (the lines centred in the window's inside - lines 88-138,
            ld b, 0                         ;   under the divider - as near as whole rows go: Gil,
            ld c, $10                       ;   Capacity, Time, then the place - no place: rows 13-15,
            ld a, [hl]                      ;   1 or 2 lines: 12-15 / 12-16, 3: 11-16, 4: Capacity's
            and a                           ;   row taken; at the top they left the window's lower
            jr z, .c3                       ;   half empty, owner; centred better, owner 2026-12-03)
            dec c
.cn:        ld a, [hl+]
            and a
            jr z, .c4
            dec a
            jr nz, .cn
            inc b
            jr .cn
.c4:        ld a, b
            cp 2
            jr c, .c3
            dec c
            cp 3
            jr c, .c3
            dec c
.c3:        ld a, c
            ld [mn_row], a
            pop hl
            ld a, UP_WHITE
            ld [u_pal], a
            ld b, $0C
.ln:        push bc
            call u_text
            pop bc
            dec hl                          ; (another line after a {01})
            ld a, [hl+]
            cp 1
            jr nz, .gil
            inc c
            jr .ln
.gil:       ld a, UP_LABEL                  ; Gil, Capacity
            ld [u_pal], a
            call mn_grow
            ld c, a
            ld b, $0C
            ld hl, U_GIL
            call u_text
            ld a, [mn_row]
            cp $0D
            jr z, .nc
            call mn_grow
            inc a
            ld c, a
            ld b, $0C
            ld hl, U_CAP
            call u_text
.nc:        ld a, UP_WHITE
            ld [u_pal], a
            ld a, [GS + $1C]                ; (gil: up to 999999; shown as FF3 does, 6 digits)
            ld e, a
            ld a, [GS + $1D]
            ld d, a
            ld a, [GS + $1E]
            ld c, a
            call mn_gil
            call mn_grow
            ld c, a
            ld b, $13
            call u_textr
            call mn_time
            ld a, [mn_row]
            cp $0D
            ret z
            ld a, [GS + $1B]
            ld e, a
            ld d, 0
            call u_ntoa
            call mn_grow
            inc a
            ld c, a
            ld b, $13
            jp u_textr
; A = Gil's row: three above the place's first (mn_row), two when Capacity's row went to the place
mn_grow:    ld a, [mn_row]
            sub 3
            cp $0A
            ret nz
            inc a
            ret
; the play time (FF1's [22]: main.s pt_tick) "h:mm", 999:59 at most, on the row before the place
mn_time:    ld a, UP_LABEL
            ld [u_pal], a
            ld a, [mn_row]
            dec a
            ld c, a
            ld b, $0C
            ld hl, U_TIME
            push bc
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld hl, PT_F + 3                 ; (hours)
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, d                         ; (999 at most: then 999:59)
            cp high(1000)
            jr c, .h
            jr nz, .cap
            ld a, e
            cp low(1000)
            jr c, .h
.cap:       ld de, 999
            ld b, 59
            jr .hm
.h:         ld a, [PT_F + 2]
            ld b, a
.hm:        push bc
            call u_ntoa                     ; (HL = the digits)
            ld de, mn_buf
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            dec de
            ld a, $C8                       ; ":"
            ld [de], a
            inc de
            pop bc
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
            xor a
            ld [de], a
            ld hl, mn_buf
            pop bc
            ld b, $13
            jp u_textr
; the divider joining the commands' window and Gil's (row 10: its ends on the frames, the right one
; x-flipped; ui.s U_DIV)
mn_div:     ld a, UP_WHITE | 8
            ld [u_at], a
            ld bc, $0B0A
            ld a, U_DIV + 1
            call u_cellt
.m:         inc b
            ld a, U_DIV
            call u_cellt
            ld a, b
            cp $12
            jr nz, .m
            inc b
            ld a, UP_WHITE | 8 | $20
            ld [u_at], a
            ld a, U_DIV + 1
            jp u_cellt

; member u_k: the picture, name, LV, job, HP (rows 1 + 4 m ..)
mn_member:  call mn_mpic
            ld a, [u_k]
            rrca
            rrca
            ld [mn_t], a                    ; the record $6100 + $40 m
            add a, 6                        ; the name (6 codes, $FF after)
            ld l, a
            ld h, high(GS + $100)
            ld de, mn_buf
            ld b, 6
.n:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .n
            xor a
            ld [de], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [mn_row]
            ld c, a
            ld b, 4
            ld hl, mn_buf
            call u_text
            ld a, UP_LABEL                  ; LV (label ending at cell 9), the level at cell 11
            ld [u_pal], a
            ld a, [mn_row]
            ld c, a
            ld b, 9
            ld hl, U_LV
            call u_textr
            ld a, [mn_t]
            inc a
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl]
            inc a                           ; (FF3 counts from 0)
            ld e, a
            ld d, 0
            call u_ntoa
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [mn_row]
            ld c, a
            ld b, 11
            call u_textr
            ld a, [mn_t]                    ; the job
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl]
            and $3F
            add a, a
            ld e, a
            ld d, 0
            ld hl, U_JOBN
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [mn_row]
            inc a
            ld c, a
            ld b, 4
            call u_text
            ld a, UP_LABEL                  ; HP
            ld [u_pal], a
            ld a, [mn_row]
            add a, 2
            ld c, a
            ld b, 4
            ld hl, U_HP
            call u_text
            ld a, [mn_t]                    ; cur / max (+$0C / +$0E): yellow at a quarter,
            add a, $0C                      ;   red when 0
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            ld b, a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, d
            or e
            jr nz, .alive
            ld a, UP_RED
            ld [u_pal], a
            jr .hp
.alive:     push de                         ; 4 cur <= max: yellow
            ld h, d
            ld l, e
            add hl, hl
            add hl, hl
            ld a, l
            sub c
            ld a, h
            sbc b
            pop de
            jr nc, .hp
            ld a, UP_YELLOW
            ld [u_pal], a
.hp:        push bc
            call u_ntoa                     ; "cur/max" in mn_buf
            ld de, mn_buf
.cp1:       ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .cp1
            dec de
            ld a, $C7                       ; "/"
            ld [de], a
            inc de
            pop bc
            push de
            ld d, b
            ld e, c
            call u_ntoa
            pop de
.cp2:       ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .cp2
            ld a, [mn_row]
            add a, 2
            ld c, a
            ld b, 11
            ld hl, mn_buf
            jp u_textr

; gil CDE (24 bits) -> HL = its digits (u_num: 7 at most)
mn_gil:     ld hl, mn_buf + 7               ; digits from the right
            ld [hl], 0
.d:         push hl                         ; CDE / 10, remainder in A
            ld b, 24
            xor a
.l:         sla e
            rl d
            rl c
            rla
            cp 10
            jr c, .n
            sub 10
            inc e
.n:         dec b
            jr nz, .l
            pop hl
            dec hl
            add a, $80
            ld [hl], a
            ld a, c
            or d
            or e
            jr nz, .d
            ret

section wram, $CEE8                         ; (after equip.s e_ids)
mn_cur:     ds 1
mn_mem:     ds 1
mn_row:     ds 1
mn_t:       ds 1
mn_cmd:     ds 1
mn_arg:     ds 1
mn_buf:     ds 16
