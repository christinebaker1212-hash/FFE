section bank CARDB, res_end
; ---- the special stage (special_stage.c): LoadSpcStage .. SpcStg_Return, the tube (SSTube, DoSSTubeScript), the
; stage's script (DoSpcStgScript), the fades from and to white (FadeInFromWhite, FadeOutToWhite). Entered from the
; act's end with the warp set (game.s, objs.s Obj11's touch: ss_go), the stage cur_level / 2; the game goes on with
; the next level after it.
; The tube: its pictures composed at build time (sstage.py: one BG picture for the NGPC's two planes, the
; palettes written line by line); a picture's tiles, map and attributes go by general DMA from ROM in the V-Blanks into
; the hidden buffer (VRAM bank 0 / 1 tiles from $8800, BG map $9800 / $9C00), shown from the V-Blank after the
; last (LCDC bit 3); its palette table (line 0's, then the colours to load before given lines) in a table buffer
; read by the line interrupt (ss_stat: the line before's LYC, then its H-Blank). The fades: the tables made
; again with the colours whitened (SetGlobalFade: added to each component).
; The V-Blank and line interrupt routines run from WRAM (ssram, copied to SSRAM: relative jumps only).

SST0       = $C800                  ; the palette tables (512 bytes each: sstage.py checks)
SST1       = $CA00
PJRAM      = HUDB                  ; pj_tl's copy, then bd_tl's (BDRAM) (the HUD's requests as shown: reset at each level's start, hud_reset)
BDRAM      = PJRAM + bd_tl - pj_tl
SSRDRAM    = $C5B0                  ; ss_rd4's copy (after ss2.s ssc's at $C500: the level's work RAM)
SSRAM      = $CC00                  ; the interrupt routines' copy (ssram .. ssram_end)
SSTMP      = $D480                  ; (WRAM 3) a picture's palette table as read, at +720
SS_WB      = 3
SS_DIRA    = $7000                  ; (the directory bank: sstage.py pack)
SS_INIT    = 0                      ; SpcStg_Init's wait (15 steps of white)
SS_FADEIN  = 1                      ; the fade in from white; the tube runs from here on
SS_PLAY    = 2                      ; the script (SpcStg_Main)
SS_END     = 3                      ; a wait after the script's end
SS_FADEOUT = 4
SS_DONE    = 5

; the special stage (game.s, the act's end with ss_go): A = the stage (0-7)
ss_run:     xor a
            ld [ss_go], a
            ld a, [cur_level]               ; (Game_ActResult: Signal = CurLevel / 2; LoadSpcStage: 8 and up 0)
            res 7, a                        ; (bit 7: played from the Game Option, opt.s)
            srl a
            cp 8
            jr c, .s
            xor a
.s:         ld [ss_stg], a
            ld hl, lv_white                 ; white, then the display off (bgc.s)
            ld a, 2
            call far_call
            di
            ld a, 1
            ldh [rIE], a
            xor a
            ldh [rSTAT], a
            ldh [rIF], a
            ld hl, ssram                    ; the interrupt routines into RAM
            ld de, SSRAM
            ld bc, ssram_end - ssram
            call memcpy
            ld hl, ss_rd4                   ; (and the ROM reads)
            ld de, SSRDRAM
            ld bc, ss_rd4_end - ss_rd4
            call memcpy
            ld hl, pj_tl
            ld de, PJRAM
            ld bc, pj_tl_end - pj_tl
            call memcpy
            ld hl, SSV + 1                  ; the variables (the stage kept)
            ld bc, ssv_end - SSV - 1
            call memclr
            ld hl, SSV2
            ld bc, ssv2_end - SSV2
            call memclr
            ld a, 6                         ; (the sprites' frame cache, ospr.s: nothing in the tiles yet; what the
            ldh [rSVBK], a                  ;   act or the results before left there was taken for Sonic's frames)
            ld hl, FC_OWN0
            ld bc, $E000 - FC_OWN0
            call memclr
            xor a
            ld [upq_n], a
            inc a
            ldh [rSVBK], a
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            ld a, 1                         ; (the OAM up, empty, in the first V-Blank)
            ld [ss_oam], a
            ld a, 1                         ; the BG maps: tile $80 (the buffers' first), palette 0 (white)
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $0800
            call memclr
            xor a
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $0800
            ld a, $80
            call ss_fill
            ld hl, SST0                     ; the tables: white, no loads
            call ss_white
            ld hl, SST1
            call ss_white
            ld a, [ss_stg]                  ; the stage's palette set, the tube's start, the script's start
            ld e, a
            ld d, 0
            ld hl, SS_DIRA
            add hl, de
            ld de, ss_set
            ld bc, 1
            call ss_rdd
            ld hl, SS_DIRA + 8
            ld de, ss_ins
            ld bc, 2
            call ss_rdd
            ld a, [ss_stg]
            add a, a
            add a, $10
            ld l, a
            ld h, high(SS_DIRA)
            ld de, ss_sp
            ld bc, 2
            call ss_rdd
            ld a, 4                         ; byte_68F4: the tube's delay
            ld [ss_tdel], a
            ld a, 15                        ; SpcStg_Init's wait; white (FadeIn's global fade)
            ld [ss_t], a
            ld [ss_fl], a
            ld a, $C3                       ; the interrupt routines
            ldh [vbl_vec], a
            ld [stat_vec], a
            ld a, low(SSRAM + ss_vbl - ssram)
            ldh [vbl_vec + 1], a
            ld a, high(SSRAM + ss_vbl - ssram)
            ldh [vbl_vec + 2], a
            ld a, low(SSRAM + ss_stat - ssram)
            ld [stat_vec + 1], a
            ld a, high(SSRAM + ss_stat - ssram)
            ld [stat_vec + 2], a
            ld a, $0A                       ; LoadSoundGroup $0A
            call snd_group
            ld a, $87                       ; the display: BG $9800, tiles from $8800, 8 x 16 sprites
            ldh [rLCDC], a
            xor a                           ; (the pictures start at the NGPC's line 4: no scroll)
            ldh [rSCY], a
            ldh [rSCX], a
            ldh [rIF], a
            ld a, 3 + T_SAMP * 4            ; (--samp: the sampler's timer too)
            ldh [rIE], a
            ldh a, [vbl_cnt]
            ld [ss_vl], a
            ei
; the steps (30 a second, as the game's)
.loop:      call ss_wait
            call ss_pz                      ; (pause.s: Option pauses the stage)
            call ss_step
            call ss_half
            ld a, [ss_st]
            cp SS_DONE
            jr nz, .loop
            ld a, [ss_pf]                   ; (a staged picture dropped, the uploads over)
            and a
            call nz, ss_cancel
            call ss_idle
            call ssr_run                    ; the results (ssr.s)
            di                              ; the game's interrupt routines again, then the display off
            xor a
            ldh [rSTAT], a
            ld a, $C3
            ld [stat_vec], a
            ldh [vbl_vec], a
            ld a, low(stat_isr)
            ld [stat_vec + 1], a
            ld a, high(stat_isr)
            ld [stat_vec + 2], a
            ld a, low(vbl_isr)
            ldh [vbl_vec + 1], a
            ld a, high(vbl_isr)
            ldh [vbl_vec + 2], a
            ld a, 1
            ldh [rIE], a
            xor a
            ldh [rIF], a
            ldh [rVBK], a
            ld a, 1
            ldh [rSVBK], a
            ei
            ld a, [cur_level]               ; (from the Game Option: black stays)
            rlca
            ret c
            ld hl, lv_white
            ld a, 2
            jp far_call

; wait for the step's V-Blank (every second one)
ss_wait:
#if T_SAMP
            xor a
            ldh [SAMP_SG], a
#endif
            ld a, [ss_vl]
            add a, 2
            ld b, a
.w:         ldh a, [vbl_cnt]
            sub b
            bit 7, a
            jr z, .go
            halt
            jr .w
.go:        cp 2                            ; (a step a frame late: the next one starts at once, on the
            jr nc, .rs                      ;   steps' time again when it is lighter; later: from now)
            ld a, b
            ld [ss_vl], a
            ret
.rs:        ldh a, [vbl_cnt]
            ld [ss_vl], a
            ret

; the V-Blank between two steps (the sprites' frames up), then the step's sprites (ss2.s ssp_oam)
ss_half:
#if T_SAMP
            ld a, 8
            ldh [SAMP_SG], a
#endif
            ld a, [ss_vl]
            inc a
            ld b, a
.w:         ldh a, [vbl_cnt]
            sub b
            bit 7, a
            jr z, .go
            halt
            jr .w
.go:        ld a, [ss_st]
            cp SS_FADEIN
            ret c
            cp SS_DONE
            ret nc
            ld hl, ssp_oam
            ld a, SS2B
            call far_call
#if T_SAMP
            push af
            ld a, 7
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af                         ; (--ssprof: the stage's time, frame count and line)
            ldh a, [vbl_cnt]
            ld [$CFDC], a
            ldh a, [rLY]
            ld [$CFDD], a
            pop af
#endif
            ret

; until the uploads and the flip are over
ss_idle:    ld a, [ss_jn]
            ld b, a
            ld a, [ss_flip]
            or b
            ret z
            halt
            jr ss_idle

; ---- a step: SpcStg's states, the fade, the tube
ss_step:    ld a, [ss_st]
            and a
            jr nz, .s1
            ld hl, ss_t                     ; SpcStg_FadeIn's countdown: then the palettes, the music, the fade in
            ld a, [hl]
            dec [hl]
            cp 2
            ret nc
            ld a, $2C                       ; PlaySound $2C (the special stage's music)
            ld l, a
            ld h, 0
            call snd_play
            ld a, 2                         ; FadeInFromWhite, its delay 2 (Signal): a step every third step
            ld [ss_fsg], a
            ld [ss_fdl], a
            ld a, $FF
            ld [ss_fdir], a
            ld a, SS_FADEIN
            ld [ss_st], a
            ld a, 3                         ; SpcStg_Spawn: the tube (SSTube_SetWait's first count), Sonic
            ld [ss_tw], a
            ld hl, ssp_init
            ld a, SS2B
            call far_call
            call ss_opal
            jp ss_fade
.s1:
#if T_SAMP
            push af
            ld a, 1
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af
            ldh a, [vbl_cnt]
            ld [$CFD0], a
            ldh a, [rLY]
            ld [$CFD1], a
            pop af
#endif
            call ss_fade                    ; (the original's list: the stage, the objects its script made, the
            ld hl, ssp_pre                  ;   tube, Sonic, the rings he drops, his shadow; ss2.s)
            ld a, SS2B
            call far_call
#if T_SAMP
            push af
            ld a, 2
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af                         ; (--ssprof: the stage's time, frame count and line)
            ldh a, [vbl_cnt]
            ld [$CFD2], a
            ldh a, [rLY]
            ld [$CFD3], a
            pop af
#endif
            call ss_spc
#if T_SAMP
            push af
            ld a, 3
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af                         ; (--ssprof: the stage's time, frame count and line)
            ldh a, [vbl_cnt]
            ld [$CFD4], a
            ldh a, [rLY]
            ld [$CFD5], a
            pop af
#endif
            ld hl, ssp_objs
            ld a, SS2B
            call far_call
#if T_SAMP
            push af
            ld a, 4
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af                         ; (--ssprof: the stage's time, frame count and line)
            ldh a, [vbl_cnt]
            ld [$CFD6], a
            ldh a, [rLY]
            ld [$CFD7], a
            pop af
#endif
            call ss_tube
#if T_SAMP
            push af
            ld a, 5
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af                         ; (--ssprof: the stage's time, frame count and line)
            ldh a, [vbl_cnt]
            ld [$CFD8], a
            ldh a, [rLY]
            ld [$CFD9], a
            pop af
#endif
            ld hl, ssp_son                  ; (their frames asked for at the end, up in the V-Blank between)
            ld a, SS2B
            call far_call
#if T_SAMP
            push af
            ld a, 6
            ldh [SAMP_SG], a
            pop af
#endif
#if T_SSPROF
            push af                         ; (--ssprof: the stage's time, frame count and line)
            ldh a, [vbl_cnt]
            ld [$CFDA], a
            ldh a, [rLY]
            ld [$CFDB], a
            pop af
#endif
            ld a, [ss_opr]                  ; (their palettes changed)
            and a
            ret z
            jp ss_opal
; SpcStg's states after the fade-in began: SS_PLAY runs ss_ctl (the stage's states, ss_ph) and then ss_mso (its message
; object's, which runs after it: its signal seen by the stage a step later)
ss_spc:     ld a, [ss_st]
            cp SS_FADEIN
            jr nz, .s2
            ld a, [ss_fdir]                 ; SpcStg_WaitFade: the fade over: the opening message next
            and a
            ret nz
            ld a, SS_PLAY
            ld [ss_st], a
            xor a
            ld [ss_ph], a
            ret
.s2:        cp SS_PLAY
            jr nz, .s4
            call ss_ctl
            jp ss_mso
.s4:        cp SS_FADEOUT
            ret nz
            ld a, [ss_fdir]
            and a
            ret nz
            ld a, SS_DONE
            ld [ss_st], a
            ret

PH_SMSG    = 0                         ; (ss_ph: SpcStg's states)
PH_WMSG    = 1
PH_START   = 2
PH_PAUSE   = 3
PH_WGOAL   = 4
PH_MAIN    = 5
PH_RWAIT   = 6
PH_NGOAL   = 7
PH_FAIL    = 8
PH_FSLOW   = 9
PH_FSTOP   = 10
PH_FWT1    = 11
PH_FWT2    = 12
PH_END     = 13
PH_CLR1    = 14
PH_CSPAWN  = 15
PH_EMUS    = 16
PH_CLR2    = 17
PH_GETE    = 18
ss_ctl:     ld a, [ss_ph]
            add a, a
            ld e, a
            ld d, 0
            ld hl, .tab
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
.tab:       dw .smsg, .wmsg, .start, .goal, .wgoal, .main, .rwait, .ngoal, .fail, .fslow, .fstop, .fwt1, .fwt2
            dw .ending, .clr1, .cspawn, .emus, .clr2, .gete
.smsg:      ld b, 0                         ; SpcStg_StartMsg: the opening message (SSMsg_StartInit: its letters)
            ld hl, ssm_addb
            call .far
            ld a, 1
            ld [ss_ms], a
            ld a, PH_WMSG
            jr .ph
.wmsg:      call .sig                       ; SpcStg_WaitMsg
            ret z
            ld a, PH_START
            jr .ph
.start:     ld a, 1                         ; SpcStg_Start: the ring count, the script
            ld [ssp_on], a
            call ss_script
            ld a, PH_PAUSE
            jr .ph
.goal:      ld a, 1                         ; SpcStg_PauseOn (PauseEnable_Set) / SpcStg_ShowGoal: the rings needed
            ld [ss_pzen], a                 ;   (SSMsg_GoalInit)
            xor a
            ld [ss_sig], a
            ld a, [ss_rchk]
            ld b, a
            ld hl, ssm_goalb
            call .far
            ld a, 3
            ld [ss_ms], a
            ld a, PH_WGOAL
.ph:        ld [ss_ph], a
            ret
.wgoal:     call .sig                       ; SpcStg_WaitGoal: then SpcStg_Main at once
            ret z
            ld a, PH_MAIN
            ld [ss_ph], a
.main:      call ss_script                  ; SpcStg_Main
            jr nc, .chk
            xor a                           ; (the script's end: no turn; enough rings?; SpcStg_RingWait at once)
            ld [ss_ndir], a
            call .enough
            ld a, 10
            ld [ss_t2], a
            ld a, PH_RWAIT
            ld [ss_ph], a
            jr .rwait
.chk:       ld a, [ss_reach]                ; (a checkpoint: enough rings: the passed sign, SpcStg_NextGoal)
            and a
            ret z
            xor a
            ld [ss_reach], a
            call .enough
            ld a, [ss_en]
            and a
            jr z, .fset
            xor a
            ld [ss_sig], a
            ld b, 1
            ld hl, ssm_signb
            call .far
            ld a, PH_NGOAL
            jr .ph
.rwait:     ld hl, ss_t2                    ; SpcStg_RingWait
            dec [hl]
            ret nz
            ld a, [ss_en]
            and a
            jr z, .fset
.toclr:     ld hl, ssp_f10                  ; (PauseEnable_Off, byte_6910 bit 0: the controls locked, no turn; 30
            set 0, [hl]                     ;   steps: SpcStg_ClrMsg1 at once)
            xor a
            ld [ss_ndir], a
            ld a, 30
            ld [ss_t2], a
            ld a, PH_CLR1
            ld [ss_ph], a
            jr .clr1
.ngoal:     call .sig                       ; SpcStg_NextGoal: the next checkpoint's rings, or the clear
            ret z
            ld a, [ss_nchk]
            cp $FF
            jr z, .toclr
            ld [ss_rchk], a
            jr .goal
.fset:      ld hl, ssp_f10                  ; SpcStg_FailSet
            set 0, [hl]
            ld a, PH_FAIL
            jr .ph
.fail:      xor a                           ; SpcStg_Fail: the failed sign; SpcStg_FailSlow at once
            ld [ss_sig], a
            ld b, a
            ld hl, ssm_signb
            call .far
            ld a, 1
            ld [ss_t2], a
            ld a, PH_FSLOW
            ld [ss_ph], a
.fslow:     call .slow                      ; SpcStg_FailSlow: the tube slower each 10 steps up to delay 8
            ld a, [ss_tdel]
            cp 8
            ret c
            ld hl, ssp_f10
            set 3, [hl]
            ld a, 10
            ld [ss_t2], a
            ld a, PH_FSTOP
            ld [ss_ph], a
.fstop:     call .slow                      ; SpcStg_FailStop: up to 15, then stopped
            ld a, [ss_tdel]
            cp 15
            ret c
            ld hl, ssp_f11
            set 7, [hl]
            ld a, $FF
            ld [ss_tdel], a
            ld a, 10
            ld [ss_t2], a
            ld a, PH_FWT1
            ld [ss_ph], a
.fwt1:      ld hl, ss_t2                    ; SpcStg_FailWt1
            dec [hl]
            ret nz
            ld hl, ssp_f10
            set 4, [hl]
            ld a, 10
            ld [ss_t2], a
            ld a, PH_FWT2
            jp .ph
.fwt2:      ld hl, ss_t2                    ; SpcStg_FailWt2: SpcStg_Ending at once
            dec [hl]
            ret nz
            ld hl, ssp_f11
            set 3, [hl]
            ld a, 30
            ld [ss_t2], a
            ld a, PH_END
            ld [ss_ph], a
.ending:    ld hl, ss_t2                    ; SpcStg_Ending
            dec [hl]
            ret nz
            jp ss_fout
.clr1:      ld hl, ss_t2                    ; SpcStg_ClrMsg1: the first clear sign
            dec [hl]
            ret nz
            ld hl, ssp_f10
            set 3, [hl]
            xor a
            ld [ss_sig], a
            ld hl, ssm_clr1
            call .far
            ld a, PH_CSPAWN
            jp .ph
.cspawn:    call .sig                       ; SpcStg_ClrSpawn: the emerald (SpcStg_Object 2, angle $C0), the music
            ret z                           ;   off, 60 steps (SpcStg_EmrMusic at once)
            ld b, 2
            ld e, $C0
            ld hl, ssp_add
            call .far
            ld hl, 0
            call snd_play
            ld a, 60
            ld [ss_t2], a
            ld a, PH_EMUS
            ld [ss_ph], a
.emus:      ld hl, ss_t2                    ; SpcStg_EmrMusic: the count off, Sonic's pose (byte_6911 bit 2), the
            dec [hl]                        ;   tube stopped, the emerald's music; 20 steps (SpcStg_ClrMsg2 at once)
            ret nz
            xor a
            ld [ssp_on], a
            ld hl, ssp_f11
            ld a, [hl]
            or $84
            ld [hl], a
            ld a, $FF
            ld [ss_tdel], a
            ld hl, $2D
            call snd_play
            ld a, 20
            ld [ss_t2], a
            ld a, PH_CLR2
            ld [ss_ph], a
.clr2:      ld hl, ss_t2                    ; SpcStg_ClrMsg2: the second clear sign
            dec [hl]
            ret nz
            xor a
            ld [ss_sig], a
            ld hl, ssm_clr2
            call .far
            ld a, PH_GETE
            jp .ph
.gete:      call .sig                       ; SpcStg_GetEmr: the stage's emerald (below 6, not from the Game
            ret z                           ;   Option), then the fade out
            ld a, [cur_level]
            rla
            jr c, .ge
            ld a, [ss_stg]
            cp 6
            jr nc, .ge
            inc a
            ld b, a
            xor a
            scf
.gb:        rla
            dec b
            jr nz, .gb
            ld [ss_go], a                   ; (save.s act_done: the one got here)
            ld hl, ss_emr
            or [hl]
            ld [hl], a
.ge:        jp ss_fout
.sig:       ld a, [ss_sig]                  ; (the child's signal, taken: NZ)
            and a
            ret z
            xor a
            ld [ss_sig], a
            inc a
            ret
.enough:    ld a, [ssp_rng + 1]             ; EnoughSSRings: SSRingCheck <= CurSSRings
            and a
            ld a, 1
            jr nz, .en
            ld a, [ss_rchk]
            ld b, a
            ld a, [ssp_rng]
            cp b
            ld a, 1
            jr nc, .en
            xor a
.en:        ld [ss_en], a
            ret
.slow:      ld hl, ss_t2
            dec [hl]
            ret nz
            ld [hl], 10
            ld hl, ss_tdel
            inc [hl]
            ret
.far:       ld a, SS2B
            jp far_call

; SpcStg_FadeOut: the music off, the fade to white (its delay EnoughSSRings + 2)
ss_fout:    ld a, [ss_en]
            add a, 2
            ld [ss_fsg], a
            ld [ss_fdl], a
            ld a, 1
            ld [ss_fdir], a
            ld a, SS_FADEOUT
            ld [ss_st], a
            ld hl, 0
            call snd_play
            jp ss_fade

; the message object (SSMsg_StartWait / _StartEnd: its letters gone, 15 steps; SSMsg_GoalWait: its letters gone):
; then the stage told
ss_mso:     ld a, [ss_ms]
            and a
            ret z
            ld hl, ssm_cnt                  ; (the letters alive now)
            call ss_ctl.far
            ld a, [ss_ms]
            dec a
            jr z, .sw
            dec a
            jr z, .se
            ld a, [ssm_n]
            and a
            ret nz
            jr .tell
.sw:        ld a, [ssm_n]
            and a
            ret nz
            ld a, 15
            ld [ss_mt], a
            ld a, 2
            ld [ss_ms], a
.se:        ld hl, ss_mt
            dec [hl]
            ret nz
.tell:      xor a
            ld [ss_ms], a
            inc a
            ld [ss_sig], a
            ret

; ---- the global fade (FadeInWht_Main / FadeOutWht_Main): a step after each delay (ss_fsg)
ss_fade:    ld a, [ss_fdir]
            and a
            ret z
            ld hl, ss_fdl
            dec [hl]
            bit 7, [hl]
            ret z
            ld a, [ss_fsg]
            ld [hl], a
            ld hl, ss_fl
            ld a, [ss_fdir]
            add a, [hl]
            ld [hl], a
            jr z, .e
            cp 15
            jr nz, ss_refade
.e:         xor a
            ld [ss_fdir], a
            ; (on)
; the palettes faded again: the hidden picture's table if one is coming, else the shown one's into the other
; table, flipped in the next V-Blank
ss_refade:  ld a, 1                         ; (no flip while a table is being made: ss_vbl)
            ld [ss_lk], a
            ld a, [ss_jn]
            and a
            jr nz, .p
            ld a, [ss_flip]
            dec a
            jr z, .p
            xor a
            ld [ss_flip], a
            ld a, [ss_has]
            and a
            jr z, .w
            ld hl, ss_rec                   ; (the shown picture's record)
            call ss_table
            jr .f
.p:         ld hl, ss_prec                  ; (the coming one's)
            call ss_table
            jr .u
.w:         ld a, [ss_tab]                  ; (none yet: white)
            xor 1
            add a, a
            add a, high(SST0)
            ld h, a
            ld l, 0
            call ss_white
.f:         ld a, 2
            ld [ss_flip], a
.u:         xor a
            ld [ss_lk], a
            ; (on: the sprites' palettes too)
; the sprites' palettes (ss_opb) faded (ss_opf), up in the next V-Blank
ss_opal:    xor a
            ld [ss_opd], a
            ld [ss_opr], a
            ld hl, ss_opb
            ld de, ss_opf
            ld b, 32
.c:         call ss_col
            dec b
            jr nz, .c
            ld a, 1
            ld [ss_opd], a
            ret

; HL: 64 bytes of white (or the fade's backdrop), then the end
ss_white:   ld b, 32
.c:         ld a, $FF
            ld [hl+], a
            ld a, $7F
            ld [hl+], a
            dec b
            jr nz, .c
            ld [hl], $FF
            ret

; ---- the tube (SSTube_SetWait, DoSSTubeScript): its graph's instructions (sstage.py tube_graph)
ss_tube:    ld hl, ss_tw
            ld a, [hl]
            dec [hl]
            cp 2
            jr nc, ss_pre                   ; (a step between: the next picture staged early)
.i:         ld hl, ss_ins
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, ss_ib
            ld bc, 6
            call ss_rdd
            ld a, [ss_ib]
            and a
            jr z, .pic
            dec a
            jr nz, .dir
            ld a, [ss_ndir]                 ; DirJump: the next turn the one asked
            ld hl, ss_ib + 1
            cp [hl]
            ld hl, ss_ib + 2
            jr z, .j
.n:         ld hl, ss_ib + 4
.j:         ld a, [hl+]
            ld [ss_ins], a
            ld a, [hl]
            ld [ss_ins + 1], a
            jr .i
.dir:       ld a, [ss_ib + 1]               ; CurDir
            ld [ss_cdir], a
            jr .n
.pic:       ld a, [ss_ib + 4]               ; BGData: the picture, then the wait
            ld [ss_ins], a
            ld a, [ss_ib + 5]
            ld [ss_ins + 1], a
            ld a, [ss_tdel]
            ld [ss_tw], a
            ld a, [ss_ib + 2]
            ld b, a
            ld a, [ss_pf]                   ; staged already (ss_pre): shown in the V-Blank 2 frames on, as the
            and a                           ;   NGPC's copy shows it
            jr z, .np
            ld a, [ss_pfp]
            cp b
            jr nz, .cx
            ld a, [ss_set]
            ld hl, ss_pfs
            cp [hl]
            jr nz, .cx
            xor a
            ld [ss_pf], a
            ld a, 2
            ld [ss_hold], a
            ret
.cx:        push bc                         ; (another picture: that one as before, late)
            call ss_cancel
            pop bc
.np:        ld a, b
            jp ss_show
; ---- the steps between: the next picture (the instructions walked with the turn asked now) uploaded into the
; hidden buffer once the one before is shown, held (ss_hold $FF) until its BGData; staged again if the turn asked
; changes the picture
ss_pre:     ld a, [ss_pf]
            and a
            jr z, .new
            call ss_peek
            ld hl, ss_pfp
            cp [hl]
            jr nz, .chg
            ld a, [ss_set]
            ld hl, ss_pfs
            cp [hl]
            ret z
.chg:       call ss_cancel
.new:       ld a, [ss_jn]
            ld b, a
            ld a, [ss_flip]
            or b
            ret nz
            call ss_peek
            ld [ss_pfp], a
            ld b, a
            ld a, [ss_set]
            ld [ss_pfs], a
            ld a, $FF
            ld [ss_hold], a
            ld a, 1
            ld [ss_pf], a
            ld a, b
            jr ss_show

; the uploads of a staged picture dropped (its buffer hidden)
ss_cancel:  di
            xor a
            ld [ss_jn], a
            ld [ss_flip], a
            ld [ss_hold], a
            ld [ss_pf], a
            ei
            ret

; A: the next BGData's picture, the instructions walked with the turn asked now (no CurDir)
ss_peek:    ld hl, ss_ins
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.i:         ld de, ss_ib
            ld bc, 6
            call ss_rdd
            ld a, [ss_ib]
            and a
            jr z, .pic
            dec a
            jr nz, .n
            ld a, [ss_ndir]
            ld hl, ss_ib + 1
            cp [hl]
            ld hl, ss_ib + 2
            jr z, .j
.n:         ld hl, ss_ib + 4
.j:         ld a, [hl+]
            ld h, [hl]
            ld l, a
            jr .i
.pic:       ld a, [ss_ib + 2]
            ret

; ---- picture A of the stage's set: read, staged, its uploads started (shown after them)
ss_show:    push af
            call ss_idle                    ; (the one before up and shown)
            pop af
            ld e, a
            ld d, 0
            ld l, a
            ld h, d
            add hl, hl
            add hl, de                      ; 3 A
            ld a, [ss_set]
            ld e, a
            add a, a
            add a, e
            add a, high($7100)
            ld d, a
            ld e, 0
            add hl, de
            ld de, ss_prec
            ld bc, 3
            call ss_rdd
            ld hl, ss_prec + 1              ; the record's head: tiles, the table's length
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, ss_hd
            ld bc, 3
            ld a, [ss_prec]
            call ss_rdf
            ld a, SS_WB
            ldh [rSVBK], a
            ld a, [ss_hd]                   ; the palette table (after the tiles, the map and the two attributes'
            ld l, a                         ;   versions: 3 x 576) to SSTMP + 720
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, 16
            add hl, de
            ld a, [ss_prec + 1]
            ld e, a
            ld a, [ss_prec + 2]
            ld d, a
            add hl, de
            ld a, l
            ld [ss_mpa], a                  ; (the map's address)
            ld a, h
            ld [ss_mpa + 1], a
            ld de, 3 * 576
            add hl, de
            ld a, [ss_hd + 1]
            ld c, a
            ld a, [ss_hd + 2]
            ld b, a
            ld de, SSTMP + 720
            ld a, [ss_prec]
            call ss_rdf
            ld hl, ss_prec
            call ss_table0                  ; (SSTMP + 720: read already)
            ld hl, ss_jobs                  ; the uploads: tiles, map, attributes
            ld a, [ss_prec]
            ld [hl+], a
            ld a, 1
            ld [hl+], a
            ld a, [ss_prec + 1]
            add a, 16
            ld [hl+], a
            ld a, [ss_prec + 2]
            adc a, 0
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, $88
            ld [hl+], a
            ld a, [ss_buf]
            xor 1
            ld [hl+], a
            ld a, [ss_hd]
            ld [hl+], a
            ld a, [ss_mpa]                  ; the map (ROM), then the attributes for the hidden buffer's VRAM bank
            ld e, a
            ld a, [ss_mpa + 1]
            ld d, a
            ld c, 0
            call .job
            push hl
            ld hl, 576
            ld a, [ss_buf]
            and 1
            jr nz, .a0
            add hl, hl                      ; (VRAM bank 1's: the second)
.a0:        add hl, de
            ld d, h
            ld e, l
            pop hl
            ld c, 1
            call .job
            ld a, [ss_hd]                   ; (no tiles: from the map's job)
            and a
            ld a, 3
            ld hl, ss_jobs
            jr nz, .t
            ld a, 2
            ld hl, ss_jobs + 8
.t:         ld [ss_jn], a
            ld a, l
            ld [ss_jp], a
            ld a, h
            ld [ss_jp + 1], a
            ret
.job:       ld a, [ss_prec]                 ; (the picture's bank)
            ld [hl+], a
            ld a, 1
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, [ss_buf]
            xor 1
            rrca
            rrca
            rrca
            rrca
            rrca
            rrca                            ; ($98 / $9C)
            add a, $98
            ld [hl+], a
            ld a, c
            ld [hl+], a
            ld a, 36
            ld [hl+], a
            ret

; the palette table of the record at HL (bank, address: its head in ss_hd) into the hidden table, faded
ss_table:   push hl
            ld a, [hl+]                     ; (read again: SSTMP + 720)
            push af
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, ss_hd
            ld bc, 3
            pop af
            push af
            push hl
            call ss_rdf
            pop hl
            ld a, [ss_hd]
            ld e, a
            ld d, 0
            ld b, 4
.m:         sla e
            rl d
            dec b
            jr nz, .m
            add hl, de
            ld de, 16 + 3 * 576
            add hl, de
            ld a, SS_WB
            ldh [rSVBK], a
            ld a, [ss_hd + 1]
            ld c, a
            ld a, [ss_hd + 2]
            ld b, a
            ld de, SSTMP + 720
            pop af
            call ss_rdf
            pop hl
ss_table0:  ld a, SS_WB
            ldh [rSVBK], a
            ld a, [ss_tab]
            xor 1
            add a, a
            add a, high(SST0)
            ld d, a
            ld e, 0
            ld hl, SSTMP + 720
            ld b, 32                        ; line 0's
.l0:        call ss_col
            dec b
            jr nz, .l0
.e:         ld a, [hl+]                     ; the lines'
            ld [de], a
            inc de
            inc a
            jr z, .x
            ld a, [hl+]
            ld [de], a
            inc de
            ld c, a
.r:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld b, a
.c:         call ss_col
            dec b
            jr nz, .c
            dec c
            jr nz, .r
            jr .e
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; a colour at HL to DE, whitened by the fade (ss_fl: each component + 2 x the step, 31 at most; 15 white)
ss_col:     ld a, [ss_fl]
            and a
            jr nz, .f
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ret
.f:         cp 15
            jr nz, .g
            inc hl
            inc hl
            ld a, $FF
            ld [de], a
            inc de
            ld a, $7F
            ld [de], a
            inc de
            ret
.g:         push bc
            push de
            add a, a
            ld c, a                         ; C: the amount
            ld a, [hl+]
            ld e, a                         ; E: low, D: high
            ld a, [hl+]
            ld d, a
            push hl
            ld a, e                         ; red: bits 0-4
            and 31
            add a, c
            cp 32
            jr c, .r
            ld a, 31
.r:         ld l, a
            ld a, e                         ; green: bits 5-9
            swap a
            rrca
            and 7
            ld b, a
            ld a, d
            and 3
            add a, a
            add a, a
            add a, a
            or b
            add a, c
            cp 32
            jr c, .gg
            ld a, 31
.gg:        ld h, a
            ld a, d                         ; blue: bits 10-14
            rrca
            rrca
            and 31
            add a, c
            cp 32
            jr c, .bb
            ld a, 31
.bb:        ld b, a
            ld a, h                         ; low: red | green << 5; high: green >> 3 | blue << 2
            swap a
            add a, a
            and $E0
            or l
            ld e, a
            ld a, h
            rrca
            rrca
            rrca
            and 3
            ld d, a
            ld a, b
            add a, a
            add a, a
            or d
            ld b, a
            ld c, e
            pop hl
            pop de
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            pop bc
            ret

; ---- the stage's script (DoSpcStgScript, ssc00 .. ssc0C): carry at its end
ss_script:  ld hl, ss_sp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld de, ss_cb
            ld bc, 4
            call ss_rdd
            pop hl
            ld a, [ss_cb]                   ; $FF n: the rings needed (the wait 1)
            inc a
            jr nz, .w
            ld a, 1
            ld [ss_sw], a
            xor a
            ld [ss_sw + 1], a
            ld a, [ss_cb + 1]
            ld [ss_rchk], a
            inc hl
            inc hl
            jr .sp
.w:         ld a, [ss_sw]                   ; the wait: a 16-bit count, signed
            ld c, a
            ld a, [ss_sw + 1]
            ld b, a
            dec bc
            ld a, c
            ld [ss_sw], a
            ld a, b
            ld [ss_sw + 1], a
            inc bc
            bit 7, b
            jr nz, .cmd
            ld a, b
            and a
            jr nz, .ret
            ld a, c
            cp 2
            jr nc, .ret
.cmd:       ld a, [ss_cb]                   ; the commands
            inc hl
            ld de, ss_cb + 1
            cp 13
            jr nc, .ret
            ld [ss_cmd], a
            add a, a
            ld c, a
            ld b, 0
            push hl
            ld hl, .tab
            add hl, bc
            ld a, [hl+]
            ld b, [hl]
            ld c, a
            pop hl                          ; (HL: past the command's byte)
            push bc
            ret                             ; (to the command: DE its arguments)
.ret:       and a
            ret
.sp:        ld a, l
            ld [ss_sp], a
            ld a, h
            ld [ss_sp + 1], a
            and a
            ret
.tab:       dw .c0, .c1, .c2, .c3, .c2, .c3, .c2, .c3, .c8, .c9, .ca, .cb, .cc
.c0:        ld a, [de]                      ; Wait n (the whole count: 85 steps from TubeDir 1 to 0 in stage 1, as the
            ld [ss_sw], a                   ;   NGPC; after a GoSub / Return the count is $FFFF)
            xor a
            ld [ss_sw + 1], a
            inc hl
            jr .sp
.c1:        ld a, [de]                      ; TubeDir d
            ld [ss_ndir], a
            inc hl
            jr .next
.c2:        call .obj                       ; Ring / Bomb / Flower a
            inc hl
            jr .next
.c3:        call .obj                       ; RingWait / BombWait / FlowerWait a w16
            inc de
            ld a, [de]
            ld [ss_sw], a
            inc de
            ld a, [de]
            ld [ss_sw + 1], a
            inc hl
            inc hl
            inc hl
            jr .sp
.c8:        ld a, [de]                      ; GoTo p: then the script again (its wait counted down once more)
            ld c, a
            inc de
            ld a, [de]
            ld h, a
            ld l, c
            jr .again
.c9:        ld a, [de]                      ; Checkpoint n
            ld [ss_nchk], a
            ld a, 1
            ld [ss_reach], a
            inc hl
            jr .sp
.ca:        scf                             ; Finish
            ret
.cb:        push hl                         ; GoSub p: back past its pointer
            inc hl
            inc hl
            inc hl
            ld a, l
            ld [ss_ret], a
            ld a, h
            ld [ss_ret + 1], a
            pop hl
            jr .c8
.cc:        ld a, [ss_ret]                  ; Return
            ld l, a
            ld a, [ss_ret + 1]
            ld h, a
.again:     ld a, l
            ld [ss_sp], a
            ld a, h
            ld [ss_sp + 1], a
            jp ss_script
.obj:       push hl                         ; the object (ss2.s ssp_add): B the type, E the angle
            push de
            ld a, [de]
            ld e, a
            ld a, [ss_cmd]
            sub 2
            srl a                           ; (0 ring, 1 bomb, 2 flower: type 3)
            cp 2
            jr nz, .o1
            inc a
.o1:        ld b, a
            ld hl, ssp_add
            ld a, SS2B
            call far_call
            pop de
            pop hl
            ret
.next:      push hl                         ; the next command at once
            ld de, ss_cb
            ld bc, 4
            call ss_rdd
            pop hl
            jr .cmd

; ---- ROM reads: BC bytes at HL of the directory bank (ss_rdd) or of bank 256 + A (ss_rdf) to DE
ss_rdd:     ld a, SS_DIR
ss_rdf:     jp SSRDRAM                      ; (ss_rd4)

; BC (> 0) bytes from ROM bank 256 + A at HL to DE, four a pass; the caller's bank (hbank) back (copied to SSRDRAM
; with the interrupt routines: relative jumps only)
ss_rd4:     ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, c
            and 3
            jr z, .q
.r:         ld a, [hl+]                     ; (BC mod 4 first)
            ld [de], a
            inc de
            dec bc
            ld a, c
            and 3
            jr nz, .r
.q:         srl b
            rr c
            srl b
            rr c
            ld a, b
            or c
            jr z, .x
            ld a, c
            and a
            jr z, .l
            inc b
.l:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .l
            dec b
            jr nz, .l
.x:         xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
ss_rd4_end:

; the projection table (build.py SS_PJB, 4 banks: n x 50 / (300 - d), at most 255; d >> 6 the bank, (d & 63, n)
; the place): A = d, D / E = two n -> D / E their quotients (ss2.s ss_proj0; run from PJRAM)
pj_tl:      ld b, a
            rlca
            rlca
            and 3
            add a, SS_PJB
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, b
            and 63
            or $40
            ld h, a
            ld l, d
            ld d, [hl]
            ld l, e
            ld e, [hl]
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, SS2B                      ; (called from ss2.s only)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
; the turns' tables (build.py SS_BDB): A = the bank (256 + A), HL = the place -> D, E = its two bytes
bd_tl:      ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, [hl+]
            ld d, a
            ld e, [hl]
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, SS2B
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
pj_tl_end:

; HL: BC bytes of A
ss_fill:    ld e, a
.c:         ld a, e
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .c
            ret

; ---- copied to SSRAM: only relative jumps inside -------------------------------------------------------------
ssram:
; the V-Blank: counted; the flip (the hidden picture or table shown); line 0's palettes and the first line's
; interrupt; the uploads by general DMA with the time left; the frame's sound (interrupts on)
ss_vbl:     push af
            push bc
            push de
            push hl
            ldh a, [vbl_cnt]
            inc a
            ldh [vbl_cnt], a
            ld a, [ss_lk]
            and a
            jr nz, .nf
            ld hl, ss_hold                  ; (a staged picture: shown when its count, from its BGData, is over)
            ld a, [hl]
            inc a
            cp 2
            jr c, .hk
            dec [hl]
.hk:        ld a, [ss_flip]
            and a
            jr z, .nf
            dec a
            jr nz, .tb
            or [hl]
            jr nz, .nf
            ldh a, [rLCDC]                  ; (the picture: the other BG map)
            xor 8
            ldh [rLCDC], a
            ld a, [ss_buf]
            xor 1
            ld [ss_buf], a
            ld hl, ss_prec                  ; (its record now the shown one's)
            ld de, ss_rec
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ld a, 1
            ld [ss_has], a
.tb:        ld a, [ss_tab]
            xor 1
            ld [ss_tab], a
            xor a
            ld [ss_flip], a
.nf:        ld a, [ss_tab]                  ; line 0's palettes
            add a, a
            add a, high(SST0)
            ld h, a
            ld l, 0
            ld a, $80
            ldh [rBCPS], a
            ld c, low(rBCPD)
            ld b, 8
.p:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .p
            ld a, [hl]                      ; the first line with loads: its line before's LYC
            inc a
            jr z, .ns
            sub 2
            ldh [rLYC], a
            ld a, l
            ld [ss_tp], a
            ld a, h
            ld [ss_tp + 1], a
            xor a
            ld [ss_sm], a
            ld a, $40
            jr .st
.ns:        xor a
.st:        ldh [rSTAT], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ld a, [ss_oam]                  ; the sprites (every other frame with the messages' cells reversed:
            and a                           ;   ss2.s ssp_o2)
            jr z, .no
            ld a, [ss_o2]
            and a
            jr z, .o1
            ldh a, [vbl_cnt]
            rrca
            jr nc, .o1
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld a, high(OAMMID)
            call hram_dma + 2
            pop af
            ldh [rSVBK], a
            jr .no
.o1:        call hram_dma
.no:
            ld a, [ss_opd]                  ; their palettes
            and a
            jr z, .np
            xor a
            ld [ss_opd], a
            ld a, $80
            ldh [rOCPS], a
            ld hl, ss_opf
            ld c, low(rOCPD)
            ld b, 16
.op:        ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .op
.np:        ld a, [upq_n]                   ; their frames (ospr.s fc_upload: its banks back after)
            and a
            jr z, .nu
            ldh a, [cur_rb]
            push af
            ldh a, [rSVBK]
            push af
            xor a                           ; (the frames' banks: 0-255; the step may be reading a picture
            ld [MBC5_BANKH], a              ;   from 256 and up)
            call fc_upload
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop af
            ldh [rSVBK], a
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            xor a
            ldh [rVBK], a
.nu:
            ld a, [ss_jn]                   ; the uploads: pieces of up to 16 blocks while the V-Blank lasts
            and a
            jp z, SSRAM + .snd - ssram      ; (run in RAM: the copy's address)
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
.j:         ldh a, [rLY]                    ; (only in lines 144-152: a V-Blank begun late uploads nothing; a
            sub 144                         ;   piece of 16 started at 151-152 was found to end in line 0's
            cp 153 - 144                    ;   drawing: there 8)
            jr nc, .jx
            cp 151 - 144
            ld a, 16
            jr c, .lm
            rrca
.lm:        ld e, a
            ld a, [ss_jp]
            ld l, a
            ld a, [ss_jp + 1]
            ld h, a
            ld a, [hl+]                     ; the source's bank (low, high; $FF $FF: WRAM 3)
            ld b, a
            ld a, [hl+]
            inc a
            jr nz, .rom
            ld a, SS_WB
            ldh [rSVBK], a
            jr .src
.rom:       dec a
            ld [MBC5_BANKH], a
            ld a, b
            ld [MBC5_BANKL], a
.src:       ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl+]
            ldh [rHDMA1], a
            ld a, [hl+]
            ldh [rHDMA4], a
            ld a, [hl+]
            ldh [rHDMA3], a
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl]                      ; blocks left: this piece (up to E)
            cp e
            jr c, .all
            ld a, e
.all:       ld b, a
            dec a
            ldh [rHDMA5], a                 ; (general: done when this returns)
            ld a, [hl]
            sub b
            ld [hl-], a
            jr z, .jd
            ld a, b                         ; the job on: source and destination + 16 a block
            swap a
            ld c, a
            and $0F
            ld b, a
            ld a, c
            and $F0
            ld c, a                         ; BC = 16 x blocks
            dec hl
            dec hl
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl-], a
            dec hl
            dec hl
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            jr .j
.jd:        ld a, [ss_jp]                   ; the next job
            add a, 8
            ld [ss_jp], a
            ld a, [ss_jp + 1]
            adc a, 0
            ld [ss_jp + 1], a
            ld hl, ss_jn
            dec [hl]
            jr nz, .j
            ld a, 1                         ; all up: shown from the next V-Blank
            ld [ss_flip], a
.jx:        pop af
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            ldh a, [cur_rb]
            ld [MBC5_BANKL], a
.snd:       xor a                           ; the frame's sound (its banks 0-255), the line interrupts free
            ld [MBC5_BANKH], a
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop hl
            pop de
            pop bc
            pop af
            ret

; the line interrupt: LYC (the line before a load's line) -> its H-Blank's interrupt; there the loads (runs of
; colours), then the next load's line before (LYC), or that H-Blank's at once when it is the next line
ss_stat:    push af
            ld a, [ss_sm]
            and a
            jr nz, .m0
            inc a
            ld [ss_sm], a
            ld a, $08
            ldh [rSTAT], a
            pop af
            reti
.m0:        push bc
            push de
            push hl
            ld a, [ss_tp]
            ld l, a
            ld a, [ss_tp + 1]
            ld h, a
            inc hl
            ld a, [hl+]
            ld b, a
            ld c, low(rBCPD)
.r:         ld a, [hl+]
            ldh [rBCPS], a
            ld a, [hl+]
            ld e, a
.c:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec e
            jr nz, .c
            dec b
            jr nz, .r
            ld a, l
            ld [ss_tp], a
            ld a, h
            ld [ss_tp + 1], a
            ld a, [hl]
            inc a
            jr z, .off
            sub 2                           ; the next load's line before
            ld b, a
            ldh a, [rLY]
            inc a
            cp b
            jr nc, .x                       ; (the next line, or late: this interrupt again)
            ld a, b
            ldh [rLYC], a
            xor a
            ld [ss_sm], a
            ld a, $40
            ldh [rSTAT], a
.x:         pop hl
            pop de
            pop bc
            pop af
            reti
.off:       xor a
            ldh [rSTAT], a
            jr .x
ssram_end:

section wram, $C63D                 ; (outside the level's RAM)
ss_go:      ds 1                            ; DoSpecialStage: the act's end goes to the special stage
ss_emr:     ds 1                            ; the emeralds got (SetEmerald: bit by stage; game.s game_start)
conts:      ds 1                            ; the continues (AddContinue: ssr.s; game.s game_start)

section wram, $CE0C                 ; (after ssram's copy at SSRAM: up to $CE0B)
SSV:
ss_stg:     ds 1                            ; the stage (0-7), its palette set (first: not cleared at the start)
ss_set:     ds 1
ss_st:      ds 1                            ; SpcStg's state (SS_*)
ss_t:       ds 1                            ; its count
ss_vl:      ds 1                            ; the last step's V-Blank count
ss_ins:     ds 2                            ; the tube's instruction (the directory bank)
ss_ib:      ds 6                            ;   as read
ss_tw:      ds 1                            ; its wait (SSTube.unk_48)
ss_tdel:    ds 1                            ; byte_68F4: its delay
ss_ndir:    ds 1                            ; SSNextTubeDir, SSCurTubeDir
ss_cdir:    ds 1
ss_cmd:     ds 1                            ; the script's command being run
ss_sp:      ds 2                            ; the script's place, its GoSub's way back, its wait (16 bits)
ss_ret:     ds 2
ss_sw:      ds 2
ss_cb:      ds 4                            ;   a command as read
ss_rchk:    ds 1                            ; SSRingCheck, NextSSRingChk, ReachSSChkpnt
ss_nchk:    ds 1
ss_reach:   ds 1
ss_fl:      ds 1                            ; the global fade (0-15 white), its direction (+1 / -1, 0 none), delay
ss_fdir:    ds 1
ss_fdl:     ds 1
ss_fsg:     ds 1
ss_buf:     ds 1                            ; the buffer shown (0: VRAM bank 0 tiles, $9800)
ss_tab:     ds 1                            ; the table read by the line interrupt (0: SST0)
ss_flip:    ds 1                            ; for the next V-Blank: 1 the hidden picture shown, 2 the hidden table
ss_has:     ds 1                            ; a picture shown (ss_rec)
ss_rec:     ds 3                            ; the shown picture's record (bank - 256, address), the coming one's
ss_prec:    ds 3
ss_hd:      ds 3                            ; a record's head as read: tiles, the table's length
ss_jn:      ds 1                            ; the uploads left, the one going on, the list (8 bytes each: source
ss_jp:      ds 2                            ;   bank low, high ($FF $FF WRAM 3), source, destination, VRAM bank,
ss_jobs:    ds 24                           ;   blocks)
ss_opb:     ds 64                           ; the sprites' palettes (ss2.s), faded, up in the V-Blank, changed
ss_opf:     ds 64
ss_en:      ds 1
ss_ms:      ds 1                            ; the message object's state (1-2 the opening one's, 3 the goal's), count
ss_mt:      ds 1
ss_pzen:    ds 1                            ; PauseEnable (SpcStg_PauseOn; off with byte_6910 bit 0: pause.s ss_pz)
ssv_end:

section wram, $CFE0                 ; (after ss2.s's $CF00 section; cleared at the stage's start: ss_run)
SSV2:
ss_mpa:     ds 2                            ; the picture's map in ROM (its attributes after: 576 each)
ss_tp:      ds 2                            ; the line interrupt: the table's next load, its state (1: H-Blank)
ss_sm:      ds 1
ss_oam:     ds 1                            ; the OAM shadow up in the V-Blank
ss_lk:      ds 1                            ; a table being made: no flip
ss_opd:     ds 1
ss_opr:     ds 1
ss_ph:      ds 1                            ; SpcStg's state in SS_PLAY (PH_*), its count (unk_48), the child's
ss_t2:      ds 1                            ;   signal, EnoughSSRings
ss_sig:     ds 1
ss_pf:      ds 1                            ; a picture staged early (ss_pre), its number and set, the V-Blanks
ss_pfp:     ds 1                            ;   before it shows ($FF: until its BGData)
ss_pfs:     ds 1
ss_hold:    ds 1
ssv2_end:
