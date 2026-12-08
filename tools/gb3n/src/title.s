; ---- the boot screens (docs/gb-title-screen.md; owner, 2026-12-02): the SquareSoft logo, the prophecy
; (3A/8726: the narration, here as GB pages; A shows a page whole / turns it, START skips to the title),
; the title (ttl.s: the Final Fantasy I-II cartridge's logo for FF III, New Game / Continue; one Down past
; the last choice shows "Extras" alone - the only way into the Sound Test and the Bestiary, owner).
; New Game: FF3's new-game state and the name entry (3D/B895); Continue: the suspend point's question
; when there is one, then the file screen (svm.s). Song 1 from the prophecy on, through the title into
; New Game / the file screen, never restarted (owner). Returns A: 0 new game, 1 a file loaded, 2 the
; suspend point resumed.

tl_flow:    ld a, CODE15                    ; the default window colour and gradient on the title
            ld hl, cfg_defwin               ;   and for a new game, never a file's (cfg.s; a
            call far_call                   ;   suspend point brings its own: sus_load)
            call menu_pals                  ; (window palette 7, the font in bank 0, the hand)
            xor a
            call font_ld
            call hand_ld
            ld a, PAL_TXT
            ld [m_tattr], a
            ld a, 2
            ldh [rSVBK], a
            ld a, 1
            ld [menu_on], a
            xor a
            ld [tt_q], a
            ld [tt_k], a
            ld a, CODE15                    ; SquareSoft (ttl.s)
            ld hl, t_logo
            call far_call
            call tl_prophecy
.title:     call tl_okchk                   ; something to continue?
            ld a, CODE15                    ; the title (ttl.s): tt_k = 0 New Game, 1 Continue, 2 Extras
            ld hl, t_title
            call far_call
            ld a, 1                         ; (back on the title later: shown at once, faded in)
            ld [tt_q], a
            ld a, [tt_k]
            and a
            jr z, .ng
            dec a
            jr z, .cont
            ld a, CODE11                    ; Extras (bst.s: the Sound Test, the Bestiary), then the
            ld hl, u_open                   ;   title again
            call far_call
            ld a, CODE13
            ld hl, xm_run
            call far_call
            jr .title
.cont:      call sus_check                  ; a suspend point: Continue from Suspend point? (nme.s;
            jr c, .files                    ;   No: the files, B: the title)
            ld a, CODE13
            ld hl, cs_ask
            call far_call
            ld a, [u_eres]
            cp 2
            jr z, .title
            and a
            jr nz, .files
            call sus_load
            call sus_erase
            ld a, 2
            jr .out
.files:     ld a, CODE11                    ; the file screen (svm.s): u_eres 1 a file loaded, 2 B
            ld hl, svm_load
            call far_call
            ld a, [u_eres]
            cp 1
            jr nz, .title
            ld a, [kn_plc]                  ; (a file with its place, the Sound Test code's Save: 2,
            inc a                           ;   resumed there as a suspend point - kn.s)
            jr .out
.ng:        ld a, CODE11                    ; New Game: the menus' layer (the title faded out), the
            ld hl, u_open                   ;   Game Style (MP: gst.s), then the name entry (nme.s)
            call far_call
            ld a, CODE15
            ld hl, gst_open
            call far_call
            ld a, CODE13
            ld hl, nme_open
            call far_call
            xor a
.out:       ld [tl_res], a
            push af
            call cur_hide
            call wait_vbl
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [menu_on], a
            call wait_vbl
            pop af
            ret

; tt_ok = 1 when a file is in use or a suspend point is kept (the title's Continue), else 0
tl_okchk:   xor a
.f:         ld [tt_ok], a
            call sv_valid
            push af
            call sram_off
            pop af
            jr nc, .y
            ld a, [tt_ok]
            inc a
            cp 3
            jr nz, .f
            call sus_check
            ld a, 0
            jr c, .n
.y:         ld a, 1
.n:         ld [tt_ok], a
            ret

; ---- the suspend point (cart RAM bank 0 $B000-$B7FF: selmenu.s sus_save)
sus_check:  call sus_on                     ; carry if none (or damaged: the sum of $B000-$B7FE
            ld a, [$B7FF]                   ;   is $FF, selmenu.s sus_save)
            cp SUS_MAGIC
            jr nz, .no
            ld hl, $B000
            ld bc, $07FF
            ld e, 0
.s:         ld a, [hl+]
            add a, e
            ld e, a
            dec bc
            ld a, b
            or c
            jr nz, .s
            ld a, e
            inc a
            jr nz, .no
            call sus_off
            and a
            ret
.no:        call sus_off
            scf
            ret
sus_on:     xor a
            ld [$4000], a
            ld a, $0A
            ld [$0000], a
            ret
sus_off:    push af
            xor a
            ld [$0000], a
            ld [$4000], a
            pop af
            ret
sus_erase:  call sus_on
            xor a
            ld [$B7FF], a
            jp sus_off
sus_load:   call sus_on
            ld hl, $B000
            ld de, GS
            ld bc, $400
            call memcpy
            ld hl, $B400
            ld de, sus_vars
            ld bc, sus_end - sus_vars
            call memcpy
            ldh a, [rSVBK]                  ; (the map stack: WRAM 5)
            push af
            ld a, 5
            ldh [rSVBK], a
            ld de, $B500                    ; the place (the order of sus_pos)
            ld hl, sus_pos
.p:         ld a, [hl+]
            and a
            jr z, .pd
            ld c, a
            ld a, [hl+]
            push hl
            ld h, [hl]
            ld l, a
.pc:        ld a, [de]
            inc de
            ld [hl+], a
            dec c
            jr nz, .pc
            pop hl
            inc hl
            jr .p
.pd:
            pop af
            ldh [rSVBK], a
            ld a, [opt_spd]
            ld [msg_speed], a
            call sus_off
            ld a, CODE15                    ; (the Sound Test code just played: the point gets it -
            ld hl, sc_apply                 ;   kn.s)
            call far_call
            ld a, CODE15                    ; (the main menu's place: kn.s)
            ld hl, mp_find
            call far_call
            ld a, CODE15                    ; (impossible records mended, MP within its mode's
            ld hl, sv_mend                  ;   max: mpx.s)
            jp far_call

; the prophecy's next byte from bank CODE10 (HL + 1)
pr_get:     ld a, CODE10
            jp rd_byte
; ---- the prophecy as FF3 shows it (3A/8726-3A/8883): the screen NES blue ($02); each page's lines
; 16 pixels apart, each line hidden (ink blue), then faded in (ink $00 -> $10 -> $20 -> $30, a step
; every 16 frames, on odd frames a step lower: FF3's flicker), then kept at that white while the next
; one fades in (FF3 drops it to light grey $10; owner, 2026-12-08: kept at the brightest). Before the
; title (docs/gb-title-screen.md, owner 2026-12-02): A while a page fades in shows all of it, A on a
; whole page fades it out (light grey, grey, then gone) and turns to the next - the
; last: the title; START at any time: the title at once. The page waits for A. CGB palettes 4 / 5 / 6 =
; hidden / fading / shown, on the SquareSoft screen's blue; left all blue at the end (the title's slide
; begins on it: ttl.s; the menus bring their own palettes: ui.s u_open).
PR_HID     = 4
PR_FADE    = 5
PR_DONE    = 6
PR_INK     = $30                        ; the shown lines' ink: the white they faded in to (owner,
                                        ;   2026-12-08: FF3 drops them to light grey $10)
pr_prev    = xtr_k                      ; (the encounter transition's bytes: free at the title)
pr_f       = xtr_k + 1
pr_v       = xtr_k + 2
pr_n       = xtr_k + 3
pr_r0      = xtr_k + 4
pr_k       = xtr_k + 5
tl_prophecy: ld a, 1                        ; song 1 (3A/8798; on through the title: owner)
            call snd_song
            ld a, $FF
            ld [pr_prev], a                 ; (a button still held from before: not a press)
            ld b, 12                        ; palettes 4-6: all NES blue; 6's ink light grey
            ld hl, pal_sh + 8 * PR_HID
.pb:        push bc
            push hl
            ld a, $02
            call pr_col
            pop hl
            pop bc
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            dec b
            jr nz, .pb
            ld a, PR_INK
            ld hl, pal_sh + 8 * PR_DONE + 6
            call pr_set
            ld a, 1                         ; (uploaded by the V-Blank below, before the window shows:
            ldh [pal_dirty], a              ;   without it the first page showed whole for a frame in
                                            ;   palettes 4-6's old colours - green - then blanked)
            ld a, low(TL_PRO)               ; (the pages read from bank CODE10 as they are drawn:
            ld [tl_ptr], a                  ;   copied into WRAM 2 at $D800 they ran over the menus'
            ld a, high(TL_PRO)              ;   gradient tables and counts, which stay in use: black
            ld [tl_ptr + 1], a              ;   windows after a new game, the first battle's hang)
            call wait_vbl                   ; (the menus' canvas over the whole screen: the window,
            ld a, 7                         ;   hidden on the SquareSoft screen - all of it blue)
            ldh [rWX], a
            xor a
            ldh [rWY], a
.page:      call m_clear
            ld hl, MC_ATTR                  ; (every cell hidden-blue)
            ld bc, 32 * 18
.at:        ld a, PR_HID
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .at
            ld hl, tl_ptr                   ; the page's lines: counted, then drawn 2 rows apart
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld c, 1
.cnt:       call pr_get
            and a
            jr z, .cn
            cp $0B
            jr z, .cn
            cp $01
            jr nz, .cnt
            inc c
            jr .cnt
.cn:        ld a, c
            ld [pr_n], a
            add a, a                        ; first row (19 - 2 n) / 2
            cpl
            add a, 20
            srl a
            ld [pr_r0], a
            ld a, PR_HID
            ld [m_attr], a
            ld hl, tl_ptr
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [pr_r0]
            ld c, a
            ld b, 1
.ch:        call pr_get
            and a
            jr z, .drawn
            cp $0B
            jr z, .drawn
            cp $01
            jr nz, .put
            ld b, 1
            inc c
            inc c
            jr .ch
.put:       call m_put2
            inc b
            jr .ch
.drawn:     dec hl                          ; (the end code: $0B next page, 0 the last)
            call pr_get
            push af
            ld a, l
            ld [tl_ptr], a
            ld a, h
            ld [tl_ptr + 1], a
            ld a, 1
            ld [m_dirty], a
            call cur_hide
.md:        call wait_vbl                   ; (the page's cells hidden before the shown lines' grey
            ld a, [m_dirty]                 ;   is back: the last page faded out with it)
            and a
            jr nz, .md
            ld a, PR_INK
            ld hl, pal_sh + 8 * PR_DONE + 6
            call pr_set
            xor a
            ld [pr_k], a
.line:      ld a, PR_FADE                   ; 3A/87E6: this line fades in
            call pr_row
            call pr_fade
            jr c, .key
            ld a, PR_DONE                   ; then stays at that white (PR_INK)
            call pr_row
            ld hl, pr_k
            inc [hl]
            ld a, [pr_n]
            cp [hl]
            jr nz, .line
.wait:      call pr_frame                   ; (the whole page waits for A)
            jr nc, .wait
.key:       bit 3, a                        ; START: the title
            jr nz, .start
            ld a, [pr_n]                    ; A on a page still fading in: all of it
            ld hl, pr_k
            cp [hl]
            jr z, .turn
.all:       xor a
            ld [pr_k], a
.al:        ld a, PR_DONE
            call pr_row
            ld hl, pr_k
            inc [hl]
            ld a, [pr_n]
            cp [hl]
            jr nz, .al
            jr .wait
.turn:      ld a, $10                       ; A on a whole page: light grey, grey, then gone (the
            call pr_out                     ;   fade-in's steps back down, 6 frames each)
            ld a, $00
            call pr_out
            ld a, $02
            call pr_out
            pop af
            and a
            jp nz, .page
            jr .end
.start:     pop af
.end:       ld a, $02                       ; the text gone, the blue kept (palettes 5 / 6's inks)
            ld hl, pal_sh + 8 * PR_FADE + 6
            call pr_set
            ld a, $02
            ld hl, pal_sh + 8 * PR_DONE + 6
            call pr_set
            ld a, 1
            ldh [pal_dirty], a
.rel:       call wait_vbl                   ; (the button that ended it let go first: it must
            call read_pad                   ;   not carry into the title)
            ldh a, [pad]
            and a
            jr nz, .rel
            ret
; the shown lines' ink A for 6 frames
pr_out:     ld hl, pal_sh + 8 * PR_DONE + 6
            call pr_set
            ld b, 6
.w:         push bc
            call pr_frame
            pop bc
            dec b
            jr nz, .w
            ret
; line pr_k's row (pr_r0 + 2 k): its 20 cells to palette A, the attributes copied next V-Blank
pr_row:     push af
            ld a, [pr_k]
            add a, a
            ld hl, pr_r0
            add a, [hl]
            ld l, a                         ; MC_ATTR + 32 row
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, MC_ATTR
            add hl, de
            pop af
            ld b, 20
.l:         ld [hl+], a
            dec b
            jr nz, .l
            ld a, 2
            ld [m_dirty], a
            ret
; 3A/8801: the fading line's ink $00 / $10 / $20 / $30, 16 frames each, odd frames a step lower
; ($01 below $00); C set on a new A / START (A: those keys)
pr_fade:    xor a
            ld [pr_v], a
            ld [pr_f], a
.f:         ld a, [pr_f]
            ld b, a
            and $0F
            ld a, [pr_v]
            jr z, .c
            bit 0, b
            jr z, .c
            sub $10
            jr nc, .c
            ld a, $01
.c:         ld hl, pal_sh + 8 * PR_FADE + 6
            call pr_set
            call pr_frame
            ret c
            ld hl, pr_f
            inc [hl]
            ld a, [hl]
            and $0F
            jr nz, .f
            ld a, [pr_v]
            add a, $10
            ld [pr_v], a
            cp $40
            jr c, .f
            and a
            ret
; a frame (3A/884C): the palettes up, the music, the pad; C set on a new A / START (A: those keys)
pr_frame:   ld a, 1
            ldh [pal_dirty], a
            call wait_vbl
            call read_pad
            ldh a, [pad]
            ld b, a
            ld a, [pr_prev]
            cpl
            and b
            ld c, a
            ld a, b
            ld [pr_prev], a
            ld a, c
            and $09                         ; (A, START)
            ret z
            scf
            ret
; NES colour A -> RGB555 at [HL] (pr_col: -> DE)
pr_set:     push hl
            call pr_col
            pop hl
            ld a, e
            ld [hl+], a
            ld [hl], d
            ret
pr_col:     and $3F                         ; (NES_RGB: 2 bytes a colour)
            add a, a
            ld l, a
            ld h, 0
            ld de, NES_RGB
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            ret

section wram, $CFF4
tt_wx:      ds 1                            ; (ttl.s: the slide's WX for this frame)
tl_res:     ds 1
tl_ptr:     ds 2
nm_ch:      ds 1
nm_pos:     ds 1
nm_cur:     ds 1
nm_case:    ds 1
np_last:    ds 1
tt_k:       ds 1                            ; the title's choice: 0 New Game, 1 Continue, 2 Extras
tt_ok:      ds 1                            ; 1: something to continue (a file, the suspend point)
tt_q:       ds 1                            ; 1: the title again (no slide: shown, faded in)
