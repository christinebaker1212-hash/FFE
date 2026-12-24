; ==== the SEGA screen's voice (SegaScr_PlaySnd, WAVE_OUT; its samples from the owner's ROM: voice.py), in a bank of its
; own with them. The wave channel: 31 samples a block, started again for each (the DAC off while its RAM is
; written), its volume (NR50) with the block's first sample. The screen stands still meanwhile: no interrupts, the
; blocks timed by the timer's flag, the V-Blanks counted here for the screen's steps and keys
section bank VOICEB, $4000
; -> B: the steps passed (2 frames each); carry: A / B pressed (the screen left at once)
vo_play:    di
            xor a
            ldh [$FF25], a
            ldh [$FF1A], a
            ldh [$FF1B], a
            ld a, $20                       ; (NR32: full)
            ldh [$FF1C], a
            ld a, 256 - 127                 ; a block: 31 x 262 = 8122 cycles; the timer 127 x 64 = 8128
            ldh [rTMA], a
            ldh [rTIMA], a
            ld a, 7
            ldh [rTAC], a
            ldh a, [rIF]
            and $F8
            ldh [rIF], a
            ld hl, VO_DAT
            ld de, VO_N
            ld b, 0                         ; (frames)
            ld a, $44
            ldh [$FF25], a                  ; (the wave channel alone, both sides)
.blk:       ldh a, [rIF]
            and 4
            jr z, .blk
            ldh a, [rIF]
            and $FB
            ldh [rIF], a
            ld c, [hl]                      ; NR50, for the block's first sample
            inc hl
            xor a
            ldh [$FF1A], a
            ld a, [hl+]
            ldh [$FF30], a
            ld a, [hl+]
            ldh [$FF31], a
            ld a, [hl+]
            ldh [$FF32], a
            ld a, [hl+]
            ldh [$FF33], a
            ld a, [hl+]
            ldh [$FF34], a
            ld a, [hl+]
            ldh [$FF35], a
            ld a, [hl+]
            ldh [$FF36], a
            ld a, [hl+]
            ldh [$FF37], a
            ld a, [hl+]
            ldh [$FF38], a
            ld a, [hl+]
            ldh [$FF39], a
            ld a, [hl+]
            ldh [$FF3A], a
            ld a, [hl+]
            ldh [$FF3B], a
            ld a, [hl+]
            ldh [$FF3C], a
            ld a, [hl+]
            ldh [$FF3D], a
            ld a, [hl+]
            ldh [$FF3E], a
            ld a, [hl+]
            ldh [$FF3F], a
            ld a, $80
            ldh [$FF1A], a
            ld a, low(2048 - 262)           ; (2097152 / 262: 8004 samples a second)
            ldh [$FF1D], a
            ld a, $80 | high(2048 - 262)
            ldh [$FF1E], a
            ld a, 64                        ; (a sample: 262 cycles)
.w:         dec a
            jr nz, .w
            ld a, c
            ldh [$FF24], a
            ldh a, [rIF]                    ; a frame passed
            rra
            jr nc, .nv
            ldh a, [rIF]
            and $FE
            ldh [rIF], a
            inc b
            bit 0, b
            jr nz, .nv
            push hl
            push de
            push bc
            ld hl, scr_keys                 ; (every other one: the screen's step, scr.s)
            ld a, SCR_BANK
            call far_call
            pop bc
            pop de
            pop hl
            and $30
            jr nz, .key
.nv:        dec de
            ld a, d
            or e
            jr nz, .blk
.e:         ldh a, [rIF]                    ; the last block to its end
            and 4
            jr z, .e
            and a
            jr .out
.key:       scf
.out:       push af
            xor a
            ldh [rTAC], a
            ldh [$FF25], a
            ldh a, [rIF]                    ; (a V-Blank gone by is only counted: its handler late would write
            rra                             ;   the video memory in the picture)
            jr nc, .nb
            inc b
.nb:        ldh a, [rIF]
            and $F8
            ldh [rIF], a
            srl b
            push bc
            ld hl, snd_init                 ; (the sound chip as the driver starts it)
            ld a, SND_BANK
            call far_call
            pop bc
            pop af
            ei
            ret
VO_DAT:     incbin_bytes VO_DATA
