; ---- Sonic Pocket Adventure for Game Boy Color: the Game Option's unlocked lines (OptScr_Load): the sound test (SndTest_*,
; its arm SndTest_Char*), the special stages one after the other (OptScr_SSPlay, _SSNext) and ALL CLEAR! (AllClear_*).
; Pictures and tables: screens.py sound_test, all_clear; the screens' framework: scr.s.

section bank SAVEB, tr_end
ot_song    = PZV + 0               ; the song shown
ot_lit     = PZV + 1               ; the last button pressed + 1 (its sign orange; 0 none)
ot_tm      = PZV + 2               ; the song's steps left ($FFFF: endless, or none) (2)
ot_on      = PZV + 4               ; the arm: its steps to the next beat ($FF: still)
ot_ps      = PZV + 5               ;   its place in the beat, its steps left
ot_pt      = PZV + 6
ot_bg      = PZV + 7               ; the backdrop: 0 orange, 1 green
ot_hf      = PZV + 8               ; the step's first frame is over (the backdrop's patch: scr.s ta_fade0)
ot_play    = PZV + 9               ; the song the arm beats to
ot_a       = PZV + 10              ; ALL CLEAR!: the seven emeralds' steps

; ---- the lines unlocked: 1 from three pictures finished, 2 from six with the first stage's emerald (GetPuzzleOpts) ->
; sv_ct; the ones never shown before (bits 0, 1 -> sv_ct2: they flash) noted in the save
opt_unl:    xor a
            ld [sv_at], a
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld a, [PUZMEM + 97]
            ld c, a
            pop af
            ldh [rSVBK], a
            ld de, 8                        ; (the clear bits counted: E of 8 -> D)
.n:         rrc c
            jr c, .o
            inc d
.o:         dec e
            jr nz, .n
            ld a, d
            ld b, 0
            cp 3
            jr c, .s
            inc b
            cp 6
            jr c, .s
            push bc
            ld e, SV_EMR
            call sav_rd
            pop bc
            rra
            jr nc, .s
            inc b
.s:         ld a, b
            ld [sv_ct], a
            and a                           ; C: the lines' bits (0, 1, 3)
            jr z, .z
            cp 2
            jr c, .z
            ld a, 3
.z:         ld c, a
            push bc
            ld e, SV_SEEN
            call sav_rd
            pop bc
            ld b, a                         ; the new ones
            rrca
            rrca
            cpl
            and c
            ld [sv_ct2], a
            ret z
            rlca
            rlca
            or b
            ld b, a
            call sav_on
            ld hl, SV_A + SV_SEEN
            ld [hl], b
            call sv_commit
            jp sav_off

; ---- line B chosen (4 the sound test, 5 the special stages); the options come back after it
opt_far:    ld hl, 0                        ; (the options' music out)
            call snd_play
            ld a, b
            cp 5
            jp z, os_run

; ---- the sound test
            ld de, SCRT_SNT
            ld hl, scr_ldde
            call scrc
            ld a, low(SCRR_SNT)
            ld [sv_rv], a
            ld a, high(SCRR_SNT)
            ld [sv_rv + 1], a
            ld a, SNT_RB                    ; (its row variants' bank)
            ld [sv_bk], a
            xor a
            ld [sv_gs], a
            ld [sv_gs + 1], a
            ld [sv_gs + 2], a
            ld [ot_song], a
            ld [ot_play], a
            ld [ot_lit], a
            ld [ot_hf], a
            inc a
            ld [ot_bg], a
            inc a
            ld [sv_cur], a
            ld a, $FF
            ld [ot_on], a
            ld [ot_pt], a
            ld [ot_tm], a
            ld [ot_tm + 1], a
            ld [sv_fst], a
            call ot_hand
            ld hl, scr_show
            call scrc
; a step's keys (SndTest_Keys): the song's end first
ot_keys:    ld hl, ot_tm
            ld a, [hl+]
            and [hl]
            inc a
            jr z, .k
            dec hl
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld c, a
            ld a, [hl]
            sbc 0
            ld [hl], a
            or c
            jr nz, .k
            dec a                           ; (over: all as at the start, the arm still)
            ld [ot_tm], a
            ld [ot_tm + 1], a
            xor a
            ld [ot_lit], a
            call ot_but
            call ot_still
            ld b, 1
            call ot_back
            call ot_step
            jr ot_keys
.k:         call ot_step
            ld b, a
            ld hl, sv_cur
            bit 1, b                        ; left, right (no sound)
            jr z, .r
            ld a, [hl]
            and a
            jr z, .r
            dec [hl]
.r:         bit 0, b
            jr z, .h
            ld a, [hl]
            cp 4
            jr z, .h
            inc [hl]
.h:         bit 5, b                        ; B: EJECT
            jr z, .a
            ld [hl], 4
            jr .p
.a:         bit 4, b
            call ot_hand
            jr z, ot_keys
; the button pressed (SndTest_Press), three steps
.p:         call ot_hand
            ld a, [sv_cur]
            inc a
            ld b, a                         ; (6 x the button + the lit one)
            add a, a
            add a, b
            add a, a
            ld b, a
            ld a, [ot_lit]
            add a, b
            call ot_bset
            ld a, [sv_cur]
            and a
            jr z, .rew
            dec a
            jr z, .ff
            dec a
            jr z, .play
            dec a
            jr z, .stop
            jr .w
.rew:       ld a, [ot_song]                 ; the song before: from the first the last one there is
            sub 1
            jr nc, .sg
            call ot_last
            jr .sg
.ff:        call ot_last                    ; the next
            ld b, a
            ld a, [ot_song]
            cp b
            inc a
            jr nz, .sg
            xor a
.sg:        ld [ot_song], a
            ld [sv_gs], a
            ld b, 0
            call ot_grp
.stop:      ld a, $FF
            ld [ot_tm], a
            ld [ot_tm + 1], a
            ld hl, $7F
            call snd_play
            call ot_still
            ld b, 1
            jr .bk
.play:      call ot_song_p
            ld a, [hl+]                     ; its sound group, itself
            push hl
            call snd_group
            pop hl
            ld a, [hl+]
            push hl
            ld l, a
            ld h, 0
            call snd_play
            pop hl
            ld a, [hl+]                     ; the arm's beat (from the next step)
            inc a
            ld [ot_on], a
            inc hl
            ld a, [hl+]                     ; its steps
            ld [ot_tm], a
            ld a, [hl]
            ld [ot_tm + 1], a
            ld a, [ot_song]
            ld [ot_play], a
            call ot_beat
            ld b, 0
.bk:        call ot_back
.w:         ld b, 3
.wl:        push bc
            call ot_step
            pop bc
            dec b
            jr nz, .wl
            ld a, [sv_cur]                  ; released (SndTest_Release): its sign lit
            inc a
            ld [ot_lit], a
            call ot_but
            ld a, [sv_cur]
            cp 4
            jp nz, ot_keys
            ld hl, scr_black                ; EJECT
            jp scrc

; the last song: the ending's ones only once the game is over (GetClearedLevel)
ot_last:    ld e, SV_CLR
            call sav_rd
            cp $0E
            ld a, $20
            ret nc
            ld a, $1D
            ret
; the song's record -> HL (6 bytes: group, song, beat, 0, steps)
ot_song_p:  ld a, [ot_song]
            add a, a
            ld c, a
            add a, a
            add a, c
            ld c, a
            ld b, 0
            ld hl, ot_songs
            add hl, bc
            ret
; the buttons as they are (the lit one's sign), or as A
ot_but:     ld a, [ot_lit]
ot_bset:    ld [sv_gs + 2], a
            ld b, 2
ot_grp:     ld hl, scr_grpb                 ; the rows of group B
            jp scrc
; the backdrop B (0 orange, 1 green), in the per-line program behind the beam
ot_back:    ld a, [ot_bg]
            cp b
            ret z
            ld a, b
            ld [ot_bg], a
            push bc
            ld [sv_fst], a
            ld hl, scr_snt_hcr
            and a
            jr z, .s
            ld de, SCRL_SNT
            add hl, de
.s:         ld de, SCRF
            ld bc, SCRL_SNT
            ld a, SCRB_SNT_HCR
            ld [sv_bk], a
            call dcopy
            ld a, SNT_RB
            ld [sv_bk], a
            pop bc
            ld hl, ta_fade0
            call scrc
            ret z
            ld a, 1
            ld [ot_hf], a
            ret
; a step: the arm, then two frames -> A the keys pressed
ot_step:    call ot_arm
            ld a, [ot_hf]
            and a
            ld hl, scr_step
            jp z, scrc
            xor a
            ld [ot_hf], a
            ld hl, scr_step1
            jp scrc
; the arm after a button: still (its beat's last place), or a beat from its start (AniScr_3E6077, AniScr_3E603F); its
; picture changes a step later, as the original's (and the staged rows' queue holds eight)
ot_still:   ld a, $FF
            ld [ot_on], a
            ld a, 4
            jr ot_beat.s
ot_beat:    xor a
.s:         ld [ot_ps], a
            ld a, 2
            ld [ot_pt], a
            ret
; its step (SndTest_CharRun): the beat goes on; the next one when the count is over (its length by the song, quicker
; towards the end of two of them)
ot_arm:     ld a, [ot_pt]
            inc a
            jr z, .c
            ld hl, ot_pt
            dec [hl]
            jr nz, .c
            ld a, [ot_ps]
            ld e, a
            inc a
            ld [ot_ps], a
            ld d, 0
            ld hl, .beat
            add hl, de
            add hl, de
            ld a, [hl+]
            push af
            ld a, [hl]
            ld [ot_pt], a
            pop af
            call ot_pose
.c:         ld hl, ot_on
            ld a, [hl]
            inc a
            ret z
            dec [hl]
            ret nz
            call ot_blen
            ld [ot_on], a
            xor a
            ld [ot_ps], a
            inc a
            ld [ot_pt], a
            ret
.beat:      db 0, 3, 1, 1, 2, 5, 1, 1, 0, $FF
ot_pose:    ld hl, sv_gs + 1
            cp [hl]
            ret z
            ld [hl], a
            ld b, 1
            jr ot_grp
; the beat's length -> A
ot_blen:    ld a, [ot_tm]
            ld l, a
            ld a, [ot_tm + 1]
            ld h, a
            bit 7, a                        ; (endless: as a number below 0)
            jr z, .p
            ld hl, 0
.p:         ld a, [ot_play]
            cp $1B
            jr nz, .n1
            ld de, $00C0
            call .cmp
            jr nc, .tab
            ld e, $4A
            call .cmp
            ld a, 13
            ret nc
            ld a, 5
            ret
.n1:        cp $17
            jr nz, .tab
            ld de, $0107
            call .cmp
            jr nc, .tab
            ld de, $00AF
            call .cmp
            ld a, 8
            ret nc
            ld a, 5
            ret
.cmp:       ld a, l
            sub e
            ld a, h
            sbc a, d
            ret
.tab:       ld a, [ot_play]
            ld b, a
            add a, a
            add a, b
            add a, a
            ld c, a
            ld b, 0
            ld hl, ot_songs + 2
            add hl, bc
            ld a, [hl]
            ret
; the hand under the button chosen (all registers but A kept, the flags too)
ot_hand:    push af
            push bc
            push de
            push hl
            ld a, [sv_cur]
            ld e, a
            ld d, 0
            ld hl, ot_curx
            add hl, de
            ld c, [hl]
            ld hl, ot_hnd
            ld de, OAMBUF
            ld a, [hl+]
            ld b, a
.l:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            add a, c
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            xor a
            ld [de], a
            inc e
            dec b
            jr nz, .l
            pop hl
            pop de
            pop bc
            pop af
            ret
ot_songs:   incbin_bytes SNT_SONGS
ot_curx:    incbin_bytes SNT_CURX
ot_hnd:     incbin_bytes SNT_HAND

; ---- the special stages (OptScr_SSPlay): the first, then each one whose emerald is held, as long as they are cleared;
; after the sixth ALL CLEAR!. The options fade to white first
os_run:     ld b, 15
.f:         push bc
            ld hl, pal_cur
            ld b, 64
.c:         ld a, [hl+]                     ; %gggrrrrr, %0bbbbbgg: each up by 2, at most 31
            ld e, a
            ld a, [hl-]
            ld d, a
            ld a, e
            and $1F
            add a, 2
            cp 32
            jr c, .r
            ld a, 31
.r:         ld c, a
            ld a, e                         ; (green: 3 bits here, 2 in D)
            and $E0
            swap a
            rrca
            ld e, a
            ld a, d
            and 3
            add a, a
            add a, a
            add a, a
            or e
            add a, 2
            cp 32
            jr c, .g
            ld a, 31
.g:         ld e, a
            and 7
            swap a
            add a, a
            or c
            ld [hl+], a
            ld a, e
            rrca
            rrca
            rrca
            and 3
            ld e, a
            ld a, d
            and $7C
            add a, 8
            bit 7, a
            jr z, .b
            ld a, $7C
.b:         or e
            ld [hl+], a
            dec b
            jr nz, .c
            ld a, 1
            ld [sv_dirty], a
            ld hl, scr_step
            call scrc
            pop bc
            dec b
            jr nz, .f
            ld hl, score                    ; ClearScore
            ld bc, 4
            call memclr
            ld a, [ss_emr]                  ; (the emeralds shown: the saved ones)
            push af
            ld e, SV_EMR
            call sav_rd
            ld [ss_emr], a
            ld b, 0
.s:         push bc
            ld a, b
            add a, a
            or $80                          ; (not from an act: ss.s)
            ld [cur_level], a
            ld hl, ss_run
            ld a, CARDB
            call far_call
            pop bc
            ld a, [ss_en]                   ; (cleared?)
            rra
            jr nc, .x
            inc b
            ld a, b
            cp 6
            jr z, .all
            ld c, b                         ; the next one's emerald (GetEmeraldBMask)
            ld a, [ss_emr]
.e:         rrca
            dec c
            jr nz, .e
            rra
            jr c, .s
.x:         call .scr
            jr .o
.all:       call .scr
            call ac_run
.o:         xor a
            ld [cur_level], a
            pop af
            ld [ss_emr], a
            ret
; the screens' framework again after a stage (its tables lay there): black, the display on
.scr:       ld hl, SCRW
            ld bc, $0100
            call memclr
            ld hl, PZV
            ld bc, $00C0
            call memclr
            ld hl, scr_none
            ld a, l
            ld [scr_tickf], a
            ld a, h
            ld [scr_tickf + 1], a
            ld hl, scr_black
            jp scrc

; ---- ALL CLEAR!: the seven emeralds round Sonic until A
ac_run:     ld a, 5
            call snd_group
            ld hl, $26
            call snd_play
            ld de, SCRT_CLR
            ld hl, scr_ldde
            call scrc
            ld hl, ac_st
            ld de, ot_a
            ld bc, 7
            call memcpy
            ld b, 0
            call ac_oam
            ld hl, scr_show
            call scrc
.l:         call ac_step
            bit 4, a
            jr z, .l
            ld b, 15                        ; (the fade to black, the emeralds going on)
.f:         push bc
            ld hl, sv_lvl
            dec [hl]
            ld hl, fade_set
            call scrc
            call ac_step
            pop bc
            dec b
            jr nz, .f
            ld hl, $226
            jp snd_play
; a step: two frames, the sprites in the other order in the second (more than ten on a line take turns); the emeralds
; on -> A the keys pressed
ac_step:    ld b, 0
            call ac_oam
            ld hl, scr_frame
            call scrc
            ld b, 1
            call ac_oam
            ld hl, ot_a
            ld b, 7
.l:         ld a, [hl]
            inc a
            and 127
            ld [hl+], a
            dec b
            jr nz, .l
            ld hl, scr_step1
            jp scrc
; the sprites: Sonic's own cells, then the emeralds from the first (B = 0) or the last
ac_oam:     ld hl, ac_ex
            ld de, OAMBUF
            ld a, [hl+]
            ld c, a
.x:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, 7
            ld [de], a
            inc e
            dec c
            jr nz, .x
            ld c, 0
            ld a, b
            and a
            jr z, .l
            ld c, 6
.l:         push bc
            ld b, 0
            ld hl, ot_a
            add hl, bc
            ld l, [hl]                      ; its place: y, x, tile, bank
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, c                         ; (its palette: its number)
            ld bc, ac_at
            add hl, bc
            ld c, a
            call .cell
            dec hl
            dec hl
            dec hl
            dec hl
            ld b, 1
            call .cell2
            pop bc
            ld a, b
            and a
            jr nz, .d
            inc c
            ld a, c
            cp 7
            jr nz, .l
            ret
.d:         dec c
            bit 7, c
            jr z, .l
            ret
.cell:      ld b, 0
.cell2:     ld a, [hl+]
            ld [de], a
            inc e
            ld a, b
            add a, a
            add a, a
            add a, a
            add a, [hl]
            inc hl
            ld [de], a
            inc e
            ld a, b
            add a, a
            add a, [hl]
            inc hl
            ld [de], a
            inc e
            ld a, [hl+]
            or c
            ld [de], a
            inc e
            ret
ac_st:      incbin_bytes CLR_ST
ac_ex:      incbin_bytes CLR_EX
ac_at:      incbin_bytes CLR_AT
opt_end:
