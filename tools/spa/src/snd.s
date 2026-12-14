; ---- Sonic Pocket Adventure for Game Boy Color: the sound driver.
; Our own SM83 code, written from what the game's Z80 sound driver does (Valley Bell's notes and
; C model of it, build/ref/spa/sound-driver): 4 music and 4 effect tracks reading the game's
; bit-packed sequences, instruments with ADSR envelopes and two effect blocks (vibrato, pitch and
; volume slides), tempo, loops, subroutines, fades; effects take channels over from the music by
; priority. Every sequence, instrument and table comes from the owner's ROM at build time
; (tools/spa/sound.py). The NGPC's PSG (three square tones, one noise; attenuation 0-15 a side)
; goes out on the Game Boy's channels: tone 0 -> CH1, tone 1 -> CH2, tone 2 -> CH3 (a square in
; wave RAM), noise -> CH4.
;
; It runs once a frame (view.s stat_isr, at the HUD's line: never in V-Blank, where the frame's
; VRAM work is), with the original's timer ticks (~247 a second) counted from the frame rate.
; The game asks for sounds with snd_play (HL = the game's sound ID) and snd_group (A = a sound
; group: which sounds can play, as on the NGPC); both are queued.

SND_TK     = $D100                 ; WRAM 7: tracks (music 0-3, effects 4-7), 32 bytes each
SND_OU     = $D200                 ; the PSG channels' state, 32 bytes each
SND_G      = $D280                 ; the rest

T_RNL      = 0                     ; the note's remaining length
T_RT       = 1                     ; ticks to the next event
T_NL       = 2                     ; the last note length
T_MS       = 3                     ; main stream: position (2), last delay
T_ID       = 8                     ; the sound's ID
T_PRI      = 9
T_IM       = 10                    ; the instrument map's address (2)
T_SS       = 12                    ; the subroutine's stream
T_NV       = 17                    ; note volume (attenuation)
T_INS      = 18
T_DET      = 19
T_PAN      = 20                    ; attenuation: high nibble left, low right
T_VOL      = 21
T_NOTE     = 22                    ; high nibble octave, low note
T_SP       = 23                    ; loop stack: count, then 2 x (count, position)
T_LS       = 24
T_BK       = 30                    ; the sound's ROM bank
T_SUB      = 31                    ; in a subroutine

O_FL       = 0                     ; instrument flags
O_EI       = 1                     ; envelope step (2)
O_EL       = 3                     ; envelope level (2)
O_PH       = 5                     ; 0 off, 1 attack, 2 decay, 3 sustain, 4 release
O_ADSR     = 6                     ; attack, decay, sustain, release rates
O_DL       = 10                    ; decay level
O_FX1      = 11
O_FX2      = 20
O_WH       = 29                    ; (noise: white)
O_FC       = 30                    ; (the frequency change last used: 2)
F_INC      = 0
F_CUR      = 2
F_DEL      = 4
F_FL       = 5
F_06       = 6
F_INIT     = 7
F_08       = 8

sg_pos     = SND_G + 0             ; the stream being read: position (2), last delay
sg_ldly    = SND_G + 2
sg_bank    = SND_G + 5
mus_tempo  = SND_G + 6
mus_tick   = SND_G + 7
sfx_tempo  = SND_G + 9
sfx_tick   = SND_G + 10
mus_mask   = SND_G + 12
sfx_mask   = SND_G + 13
fade_init  = SND_G + 14
fade_rem   = SND_G + 15
tbase      = SND_G + 16
cur_snd    = SND_G + 17
acc        = SND_G + 18            ; ticks for the envelope updates
cid        = SND_G + 19            ; the track: 0-3 music, 4-7 effects
cbit       = SND_G + 20            ; 1 << (cid & 3)
ccv        = SND_G + 21            ; CurChnVol
tfrac      = SND_G + 22
qrd        = SND_G + 23
qwr        = SND_G + 24
grp        = SND_G + 25            ; the sound group ($FF none)
tp         = SND_G + 26            ; the track's offset in SND_TK
op         = SND_G + 27            ; the channel's offset in SND_OU
mute       = SND_G + 28            ; bit 0 music, bit 1 effects (sound IDs $8080-$8085)
nticks     = SND_G + 29
g_nr51     = SND_G + 30
busy       = SND_G + 31
PS         = SND_G + 32            ; per channel 8 bytes: frequency (2), attenuation left, right,
PS_F       = 0                     ;   the Game Boy's volume now ($FF: unknown), the frequency
PS_AL      = 2                     ;   written (2)
PS_AR      = 3
PS_GV      = 4
PS_GF      = 5
SNDQ       = SND_G + 64            ; the request queue: 16 x (ID low, high)

cur_eid    = SND_G + 96            ; (the sound ID a request starts / stops; $FF all)
st_bank    = SND_G + 97            ; (start_snd: the sound's bank, priority, start, track list,
st_pri     = SND_G + 98            ;   instrument map)
st_base    = SND_G + 99
st_ptr     = SND_G + 101
st_im      = SND_G + 103
fxp        = SND_G + 105           ; (fx_upd: the effect block)
g51n       = SND_G + 106           ; (gb_out: NR51, the frequency)
gfl        = SND_G + 107
gfh        = SND_G + 108
prf_ly     = SND_G + 112           ; (T_SNDPROF test builds)
prf_sum    = SND_G + 113
prf_n      = SND_G + 116
prf_max    = SND_G + 118
prf_big    = SND_G + 120
prf_ev     = SND_G + 126
prf_q      = SND_G + 127
prf_bev    = SND_G + 128
prf_bq     = SND_G + 129
prf_rb     = SND_G + 130
prf_brb    = SND_G + 132
prf_hist   = SND_G + 134           ; (16 bytes)
EVB        = SND_G + 150           ; (upd_trk: an event's bytes, 5)
fxi        = SND_G + 160           ; (the instruments' effect steps: 4 channels x 2 x 2)
pend       = SND_G + 176           ; (ticks not yet given to a channel's envelope: 4)
frc        = SND_G + 180           ; (a channel updated this frame: 4)
fpar       = SND_G + 184
nticks0    = SND_G + 185
vd_all     = SND_G + 119
g51c       = SND_G + 121           ; (gb_out: each channel's NR51 bits: 4)
g51p       = SND_G + 125           ; (a volume or pan changed: every channel updated)

sl_n       = SND_G + 109           ; (snd_ahead: frames made ahead, 0-2; the log played next, made next:
sl_rd      = SND_G + 110           ;   SLOG's low byte, $00 / $80)
sl_wr      = SND_G + 111
sl_p       = SND_G + 155           ; (the log being made: the next pair's low byte)
sl_lg      = SND_G + 156           ; (1: the hardware writes go to the log)
sl_late    = SND_G + 157           ; (frames due while one was being made ahead and none ready: made after it)
sl_bz      = SND_G + 158           ; (snd_frame: busy as found)
SND_W      = $D33A                 ; (WRAM 7: a sound register write, A to $FF00 + C: ldh [c], a / ret, or jp gw_log
                                   ;   while a frame is made ahead: sl_live / sl_logm)
SLOG       = $DB00                 ; two logs of a frame's writes (128 bytes each: the pairs' count, then
                                   ;   (register, value); register | $80: volume down by value zombie steps,
                                   ;   | $40: up by value)

TICKS_PF   = $041A                 ; timer ticks a Game Boy frame (8.8): the NGPC timer, 6.144 MHz / 256 / 98 = 244.9 a second

section bank 0, oapi_end
; ---- the game's side (any bank): queue a request
; snd_play HL = sound ID (the game's: $20-$7E music, $80-$1FF effects, +$200 stops one, +$400 plays
; an effect outside the current group, $7F stops
; the music, $00-$1F fade / tempo, $8080-$8086 mute / unmute / stop the effects)
snd_play:   push af                         ; (its body in bank 9; the caller's banks, as mapped, back)
            push bc
            push de
            push hl
            ldh a, [cur_rb]
            push af
            ldh a, [cur_rbh]
            push af
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, SND_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld d, h
            ld e, l
            call snd_playb
            pop af
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop hl
            pop de
            pop bc
            pop af
            ret
; snd_group A: load a sound group (LoadSoundGroup)
snd_group:  push hl
            ld l, a
            ld h, $FF
            call snd_play
            pop hl
            ret
; the frame's sound work (view.s stat_isr, interrupts on; not re-entered)
snd_frame:  push bc
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld a, [busy]
            cp 1
            jr z, .x                        ; (a frame being made under this one: not re-entered)
            ld [sl_bz], a                   ; (2: the frames made ahead running under this one, snd_ahead)
            ld a, 1
            ld [busy], a
            ldh a, [cur_rbh]                ; (banks 0-255 meanwhile, as the callers map them: in the
            push af                         ;   shadow too, an interrupt over the sound maps it back)
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [cur_rb]
            push af
            ld a, SND_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
#if T_SNDPROF
            di                              ; (test builds: measured alone)
            ldh a, [rLY]
            ld [prf_ly], a
#endif
            call snd_tick
#if T_SNDPROF
            call snd_prof                   ; (test builds: lines spent, sum / count / most)
#endif
            ei
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ldh [cur_rbh], a
            ld a, [sl_bz]
            ld [busy], a
.x:         pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            ret
; the sound's byte at HL (its bank: sg_bank) -> A, HL + 1 (from the driver's bank)
snd_rd:     ld a, [sg_bank]                 ; (cur_rb too: an interrupt maps it back)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]
            push af
            ld a, SND_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ret
; the event at sg_pos (its bank: sg_bank) -> EVB (5 bytes; from the driver's bank)
snd_ev:     ld hl, sg_pos
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [sg_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld de, EVB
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
            ld a, [hl]
            ld [de], a
            ld a, SND_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
snd_end0:

section bank SND_BANK, $4000
; (test builds, --sndprof: here, the fixed bank is full; called with this bank mapped)
#if T_SNDPROF
snd_prof:   ldh a, [rLY]
            ld hl, prf_ly
            sub [hl]
            jr nc, .p
            add a, 154
.p:         ld b, a
            push af                         ; (histogram: 16 x 10 lines)
            ld c, 0
.hc:        sub 10
            jr c, .hd
            inc c
            jr .hc
.hd:        ld a, c
            cp 15
            jr c, .he
            ld a, 15
.he:        add a, low(prf_hist)
            ld l, a
            ld h, high(prf_hist)
            inc [hl]
            jr nz, .hf
            dec [hl]
.hf:        pop af
            cp 40
            jr c, .s
            ld hl, prf_big
            inc [hl]
            ld a, [prf_ev]
            ld hl, prf_bev
            add a, [hl]
            ld [hl], a
            ld a, [prf_q]
            ld hl, prf_bq
            add a, [hl]
            ld [hl], a
            ld a, [prf_rb]
            ld hl, prf_brb
            add a, [hl]
            ld [hl+], a
            ld a, [prf_rb + 1]
            adc a, [hl]
            ld [hl], a
.s:         xor a
            ld [prf_rb], a
            ld [prf_rb + 1], a
            ld [prf_ev], a
            ld [prf_q], a
            ld a, b
            ld hl, prf_max
            cp [hl]
            jr c, .m
            ld [hl], a
.m:         ld hl, prf_sum
            ld a, [hl]
            add a, b
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl+], a
            inc [hl]                        ; (prf_n, 2 bytes)
            ret nz
            inc hl
            inc [hl]
            ret
#else
snd_prof:   ret
#endif
; the start: sound on, the driver cleared (main.s, at the boot: by far_call)
snd_init:   ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            call snd_init_b
            pop af
            ldh [rSVBK], a
            ret
snd_init_b: ld hl, SND_TK                   ; (WRAM 7 $D100-$D2FF)
            ld bc, $0200
            xor a
.c:         ld [hl+], a
            dec c
            jr nz, .c
            dec b
            jr nz, .c
            ld a, [SND_SFXT]
            ld [sfx_tempo], a
            call sl_live                    ; (nothing made ahead)
            xor a
            ld [sl_late], a
            ld a, $FF
            ld [grp], a
            ld [cur_snd], a
            ld hl, PS
            ld b, 4
.g:         ld a, l
            add a, PS_AL
            ld l, a
            ld a, $0F
            ld [hl+], a                     ; attenuation 15 a side
            ld [hl+], a
            ld a, $FF
            ld [hl+], a                     ; the Game Boy's volume: unknown
            ld [hl+], a
            ld [hl+], a
            ld a, 1
            ld [hl+], a                     ; (to be written)
            dec b
            jr nz, .g
            xor a
            ldh [rNR52], a
            ld a, $80
            ldh [rNR52], a                  ; sound on
            ld a, $77
            ldh [$FF24], a                  ; NR50: both sides full
            xor a
            ldh [$FF25], a                  ; NR51: nothing yet
            ld [g_nr51], a
            ld a, $80
            ldh [$FF11], a                  ; 50 % duty (the PSG's squares)
            ldh [$FF16], a
            xor a
            ldh [$FF1A], a                  ; CH3: two periods of a square in wave RAM
            ld hl, $FF30
            ld b, 2
.w:         ld a, $FF
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            dec b
            jr nz, .w
            ld a, $80
            ldh [$FF1A], a
            xor a
            ldh [$FF1C], a                  ; (silent)
            ldh [$FF1D], a
            ld a, $87
            ldh [$FF1E], a                  ; running from now on
            ret

; ---- a frame: the requests, the ticks, the envelopes, the output
snd_run:    ld a, $77
            ld c, $24
            call SND_W                         ; (NR50: on again after a load)
            call q_proc
            ld a, [tfrac]
            add a, low(TICKS_PF)
            ld [tfrac], a
            ld a, high(TICKS_PF)
            adc a, 0
            ld [nticks], a
            ld [nticks0], a
            ld a, [mus_mask]                ; DoTempoUpdate for the frame's ticks: tick + ticks x
            and a                           ;   2 x tempo, a sequence step for every 625 (at most
            jr z, .s                        ;   one a tick, as on the NGPC: 2 x tempo < 625)
            ld hl, mus_tempo
            call tempo
.m:         call tstep
            jr c, .s
            ld e, 0
            call upd_seq
            ld hl, mus_tick
            jr .m
.s:         ld a, [sfx_mask]
            and a
            jr z, .f
            ld hl, sfx_tempo
            call tempo
.x:         call tstep
            jr c, .f
            ld e, 4
            call upd_seq
            ld hl, sfx_tick
            jr .x
.f:         ld a, [fade_rem]
            and a
            jr z, .e
.fl:        call fade_upd
            ld hl, nticks
            dec [hl]
            jr nz, .fl
.e:         ld hl, fpar                     ; the envelopes and effects: a channel every other
            inc [hl]                        ;   frame (its ticks since: at once), and in the frame
            ld hl, pend                     ;   one of its notes starts (frc)
            ld a, [nticks0]
            ld b, a
            ld c, 4
.pa:        ld a, [hl]
            add a, b
            ld [hl+], a
            dec c
            jr nz, .pa
            ld a, [mus_mask]
            ld d, a
            ld e, 0
            call upd_chns
            ld a, [sfx_mask]
            ld d, a
            ld e, 4
            call upd_chns
            xor a
            ld [vd_all], a
            jp gb_out

; HL = tempo, tick (2): tick + nticks x 2 x tempo; HL = the tick
tempo:      ld a, [hl+]
            ld e, a
            ld d, 0
            sla e
            rl d                            ; 2 x tempo
            ld a, [nticks]
            ld b, a
            push hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.a:         add hl, de
            dec b
            jr nz, .a
            ld d, h
            ld e, l
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            dec hl
            ret
; HL = a tick: carry = under 625; else 625 off it (a sequence step)
tstep:      ld a, [hl+]
            sub low(625)
            ld e, a
            ld a, [hl]
            sbc a, high(625)
            ret c
            ld [hl-], a
            ld [hl], e
            ret

; ---- per track
; HL = SND_TK + the track + A
tfa:        ld l, a
            ld a, [tp]
            or l
            ld l, a
            ld h, high(SND_TK)
            ret
; HL = SND_OU + the channel + A
ofa:        ld l, a
            ld a, [op]
            or l
            ld l, a
            ld h, high(SND_OU)
            ret
; HL = HL + A
hla:        add a, l
            ld l, a
            ret nc
            inc h
            ret

; UpdateMain for the sequences: E = 0 music / 4 effects, the mask's tracks
upd_seq:    ld a, e
            and a
            ld a, [mus_mask]
            jr z, .m
            ld a, [sfx_mask]
.m:         ld d, a
            ld c, 1
.l:         ld a, d
            and c
            jr z, .n
            ld a, e                         ; (most steps: no event and no note end due; the
            swap a                          ;   counts go down, nothing else)
            add a, a
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl+]                     ; RemNoteLen
            dec a
            jr z, .full
            ld a, [hl]                      ; RemTicks
            and a
            jr z, .full
            dec [hl]
            dec l
            ld a, [hl]
            and a
            jr z, .n
            dec [hl]
            jr .n
.full:      ld hl, prf_ev
            inc [hl]
            push bc
            push de
            call sel_trk
            call s_load
            call upd_trk
            call s_save
            pop de
            pop bc
.n:         inc e
            sla c
            bit 4, c
            jr z, .l
            ret
; the track E (0-7), its bit C
sel_trk:    ld a, e
            ld [cid], a
            ld a, c
            ld [cbit], a
            ld a, e
            swap a
            add a, a
            ld [tp], a
            ret
; UpdateMain for the channels: D = the mask, E = 0 / 4
upd_chns:   ld c, 1
.l:         ld a, d
            and c
            jr z, .n
            ld a, e                         ; (a music track whose channel an effect has: skipped,
            cp 4                            ;   LoadTrkPtrIX)
            jr nc, .ok
            ld a, [sfx_mask]
            and c
            jr nz, .n
.ok:        ld a, e                         ; (due?)
            and 3
            ld b, a
            add a, low(frc)
            ld l, a
            ld h, high(frc)
            ld a, [hl]
            and a
            jr nz, .due
            ld a, [vd_all]
            and a
            jr nz, .due
            ld a, [fpar]
            xor b
            rra
            jr c, .n                        ; (the other frame)
.due:       ld [hl], 0
            ld a, l
            add a, pend - frc
            ld l, a
            ld a, [hl]
            ld [hl], 0
            ld [acc], a
            ld a, b
            swap a
            add a, a
            ld l, a                         ; the channel
            ld h, high(SND_OU)
            ld b, [hl]                      ; (its flags)
            or O_PH
            ld l, a
            ld a, [hl]
            and a
            jr z, .n                        ; (off)
            ld a, [vd_all]                  ; (steady: no effects, the envelope still, no volume
            and a                           ;   or pan change: nothing to do)
            jr nz, .go
            ld a, b
            and $CD
            jr nz, .go
            ld a, l
            xor O_PH ^ O_EI
            ld l, a
            ld a, [hl+]
            or [hl]
            jr z, .n
.go:        ld a, l
            and $E0
            ld [op], a
            push bc
            push de
            call sel_trk
            call upd_chn.go
            pop de
            pop bc
.n:         inc e
            sla c
            bit 4, c
            jr z, .l
            ret

; TrkRam_Copy: the track's active stream (position, last delay) <-> sg_* (and its bank)
s_ptr:      ld a, [tp]
            or T_SUB
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            and a
            ld a, T_MS
            jr z, .m
            ld a, T_SS
.m:         jr tfa
s_load:     ld a, [tp]
            or T_BK
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            ld [sg_bank], a
            call s_ptr
            ld de, sg_pos
cp3:        ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ret
s_save:     call s_ptr
            ld d, h
            ld e, l
            ld hl, sg_pos
            jr cp3

; LoadTrkPtrIX: carry = the music track's channel taken by an effect; else op = the channel (BC DE HL kept)
ld_out:     ld a, [cid]
            cp 4
            jr nc, .s
            push hl
            ld hl, sfx_mask
            ld a, [cbit]
            and [hl]
            pop hl
            jr z, .o
            scf
            ret
.o:         ld a, [cid]
            jr .p
.s:         sub 4
.p:         swap a
            add a, a
            ld [op], a
            and a
            ret

; UpdateTrk: the note's end (release), then the events due (the byte format of sndseq.py)
upd_trk:    ld a, [tp]
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            and a
            jr z, .rt
            dec [hl]
            jr nz, .rt
            call ld_out                     ; (the note's end: release)
            jr c, .rt
            ld a, [op]
            or O_PH
            ld l, a
            ld h, high(SND_OU)
            ld a, [hl]
            and a
            jr z, .rt
            ld a, 4
            call adsr_sw
.rt:        ld a, [tp]
            or T_RT
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            sub 1
            ld [hl], a
            ret nc
            call snd_ev                     ; (the event's bytes: EVB)
            ld hl, EVB
            ld a, [hl+]
            ld b, a                         ; B = its header
            bit 6, b
            jr nz, .ru
            ld a, [hl+]                     ; a delay
            ld [sg_ldly], a
            jr .dl
.ru:        ld a, [sg_ldly]                 ; the last delay again (a command: none, and none
            bit 7, b                        ;   kept)
            jr z, .dl
            xor a
            ld [sg_ldly], a
.dl:        ld c, a
            ld a, [tp]
            or T_RT
            ld e, a
            ld d, high(SND_TK)
            ld a, c
            ld [de], a                      ; RemTicks = the delay
            bit 7, b
            jr z, .note
            ld a, b                         ; a command: its parameter (2 bytes: a subroutine)
            and 7
            ld c, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, c                         ; the event's length: header, delay, parameter
            cp 5
            jr z, .p0
            cp 7
            jr nz, .p1
            inc l
.p1:        inc l
.p0:        dec l
            call ev_adv
            ld a, c
            add a, a
            ld hl, .tab
            call hla
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, e
            call .jp
            jr .rt
.jp:        jp hl
.tab:       dw set_ins, c_detune, c_pan, c_vol, c_lstart, c_lend, c_tempo, c_sub
.note:      call proc_note
            jr .rt
; sg_pos + (L - low(EVB)): the event read (HL: after it)
ev_adv:     ld a, l
            sub low(EVB)
            ld hl, sg_pos
            add a, [hl]
            ld [hl+], a
            ret nc
            inc [hl]
            ret

; c0_SetIns A
set_ins:    ld b, a
            ld a, [tp]
            or T_INS
            ld l, a
            ld h, high(SND_TK)
            ld [hl], b
            ld a, [tp]
            or T_BK
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            ld [sg_bank], a
            ld a, [tp]
            or T_IM
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, b
            call hla
            call snd_rd                     ; the composed instrument's number
            ld c, a
            call ld_out
            ret c
            ld l, c                         ; its 16 bytes at SND_INS + 16 n (12 of the ROM, the
            ld h, 0                         ;   effect blocks' first steps: sound.py)
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, SND_INS + 12
            add hl, de
            ld a, [op]                      ; -> fxi (4 bytes a channel)
            rrca
            rrca
            rrca
            add a, low(fxi)
            ld e, a
            ld d, high(fxi)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            pop hl
            ld de, SND_INS
            add hl, de
            ld d, h
            ld e, l
            ld a, [op]
            or O_FL
            ld l, a
            ld h, high(SND_OU)
            ld a, [de]
            inc de
            ld [hl], a                      ; flags
            ld c, a
            ld a, [op]
            or O_DL
            ld l, a
            ld h, high(SND_OU)
            ld a, [de]
            inc de
            ld [hl], a                      ; decay level
            ld a, [op]
            or O_ADSR
            ld l, a
            ld h, high(SND_OU)
            ld a, [de]
            inc de
            ld b, a
            swap a
            and $0F
            ld [hl+], a                     ; attack
            ld a, b
            and $0F
            ld [hl+], a                     ; decay
            ld a, [de]
            inc de
            ld b, a
            swap a
            and $0F
            ld [hl+], a                     ; sustain
            ld a, b
            and $0F
            ld [hl], a                      ; release
            ld a, [op]
            cp 3 << 5
            jr nz, .fx
            ld a, [op]
            or O_WH
            ld l, a
            ld h, high(SND_OU)
            ld a, c
            and $10
            ld [hl], a
.fx:        ld a, [op]
            or O_FX1 + F_06
            ld l, a
            ld h, high(SND_OU)
            ld [hl], 0
            bit 7, c
            jr z, .f2
            ld a, [op]
            or O_FX1 + F_DEL
            ld l, a
            ld h, high(SND_OU)
            call .cp4
.f2:        ld a, [op]
            or O_FX2 + F_06
            ld l, a
            ld h, high(SND_OU)
            ld [hl], 0
            bit 6, c
            ret z
            ld a, [op]
            or O_FX2 + F_DEL
            ld l, a
            ld h, high(SND_OU)
.cp4:       ld b, 4
.c4:        ld a, [de]
            inc de
            ld [hl+], a
            dec b
            jr nz, .c4
            ret

; c1_Detune A
c_detune:   sub $40
            add a, a
            ld b, a
            ld a, [tp]
            or T_DET
            ld l, a
            ld h, high(SND_TK)
            ld [hl], b
            call ld_out
            ret c
            ld hl, 0
            jp send_freq
; c2_SetPan A
c_pan:      cp $0E
            jr c, .l
            or $10
.l:         srl a
            jr nc, .s
            swap a
.s:         ld b, a
            ld a, 1
            ld [vd_all], a
            ld a, [tp]
            or T_PAN
            ld l, a
            ld h, high(SND_TK)
            ld [hl], b
            ret
; c3_SetVol A
c_vol:      ld b, a
            ld a, [fade_init]
            and a
            ret nz
            inc a
            ld [vd_all], a
            ld a, [tp]
            or T_VOL
            ld l, a
            ld h, high(SND_TK)
            ld [hl], b
            ret
; c4_LoopStart A: the loop's body is the next event
c_lstart:   and a
            jr nz, .n
            dec a
.n:         ld b, a
            ld a, [tp]
            or T_SP
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            inc [hl]
            ld c, a
            add a, a
            add a, c
            add a, T_LS
            call tfa
            ld [hl], b
            inc l
            ld a, [sg_pos]
            ld [hl+], a
            ld a, [sg_pos + 1]
            ld [hl], a
            ret
; c5_LoopEnd (in a subroutine: its return)
c_lend:     ld a, [tp]
            or T_SUB
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            and a
            jr nz, c_ret
            ld a, [tp]
            or T_SP
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            and a
            jr nz, .k
            call stop_trk                   ; (the end: the track stops)
            ld a, [tp]
            or T_RT
            ld l, a
            ld h, high(SND_TK)
            ld [hl], $FF
            ret
.k:         dec a
            ld c, a
            add a, a
            add a, c
            add a, T_LS
            ld b, a
            call tfa
            ld a, [hl]
            inc a
            jr z, .go                       ; ($FF: for ever)
            dec [hl]
            jr nz, .go
            ld a, [tp]
            or T_SP
            ld l, a
            ld h, high(SND_TK)
            dec [hl]
            ret
.go:        ld a, b
            inc a
            call tfa
            ld a, [hl+]
            ld [sg_pos], a
            ld a, [hl]
            ld [sg_pos + 1], a
            ret
; c5_Return
c_ret:      call s_save
            ld a, [tp]
            or T_SUB
            ld l, a
            ld h, high(SND_TK)
            ld [hl], 0
            jr c_sub.rl
; c6_SetTempo A
c_tempo:    ld [tbase], a
            ld [mus_tempo], a
            ret
; c7_Subroutine DE (its address)
c_sub:      push de
            call s_save
            ld a, [tp]
            or T_SUB
            ld l, a
            ld h, high(SND_TK)
            ld [hl], 1
            ld a, [tp]
            or T_SS
            ld l, a
            ld h, high(SND_TK)
            pop de
            ld [hl], e
            inc l
            ld [hl], d
.rl:        ld a, [tp]
            or T_RT
            ld l, a
            ld h, high(SND_TK)
            ld [hl], 0
            jp s_load

; StopTrack: the channel off; an effect ending gives the music its instrument back
stop_trk:   call stop_ch
            ld a, [cid]
            cp 4
            ret c
            ld a, [mus_mask]
            ld b, a
            ld a, [cbit]
            and b
            ret z
            ld a, [tp]
            push af
            sub 4 << 5
            ld [tp], a
            ld a, [tp]
            or T_INS
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            call set_ins
            pop af
            ld [tp], a
            ld a, [tp]
            or T_BK
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            ld [sg_bank], a
            ret
; sub_705: the channel silent and cleared, the track out of its mask
stop_ch:    call ld_out
            jr c, .m
            ld a, [op]
            ld l, a
            ld h, high(SND_OU)
            ld b, O_WH
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            call ps_ptr
            inc l
            inc l
            ld a, $0F
            ld [hl+], a
            ld [hl], a
            ld a, l
            or 7
            ld l, a
            ld [hl], 1
.m:         ld a, [cbit]
            cpl
            ld b, a
            ld a, [cid]
            cp 4
            ld hl, mus_mask
            jr c, .k
            inc l
.k:         ld a, [hl]
            and b
            ld [hl], a
            ret
; HL = PS + 8 x the channel
ps_ptr:     ld a, [op]
            rrca
            rrca
            add a, low(PS)
            ld l, a
            ld h, high(PS)
            ret

; ProcessTrkNote: HL = after the header and delay, B = the header
proc_note:  bit 5, b
            jr z, .k
            ld a, [hl+]                     ; a note
            ld c, a
            ld a, [cid]
            and 3
            cp 3
            ld a, c
            jr nz, .n
            add a, $30                      ; (noise notes)
.n:         ld c, a
            ld a, [tp]
            or T_NOTE
            ld e, a
            ld d, high(SND_TK)
            ld a, c
            ld [de], a
.k:         bit 4, b
            jr z, .v
            ld a, [hl+]                     ; a volume
            ld c, a
            ld a, [tp]
            or T_NV
            ld e, a
            ld d, high(SND_TK)
            ld a, c
            ld [de], a
            ld a, 1
            ld [vd_all], a
.v:         ld a, [tp]
            or T_NL
            ld e, a
            ld d, high(SND_TK)
            bit 3, b
            jr nz, .lr
            ld a, [hl+]                     ; a length (kept)
            ld [de], a
            jr .ln
.lr:        ld a, [de]
.ln:        ld c, a
            call ev_adv
            ld a, [tp]
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]                      ; RemNoteLen + the length
            ld b, a
            add a, c
            ld [hl], a
            ld a, b
            and a
            ret nz                          ; (held)
            ld a, [tp]
            or T_NV
            ld l, a
            ld a, [hl]
            cp $0F
            ret z                           ; (a rest)
            call ld_out
            ret c
            ld a, [op]                      ; (its channel updated this frame)
            swap a
            rrca
            add a, low(frc)
            ld l, a
            ld h, high(frc)
            ld [hl], 1
            ld hl, 0
            call send_freq
            ld a, O_FX1
            call fx_init
            ld a, O_FX2
            call fx_init
            ld a, [op]
            or O_EL
            ld l, a
            ld h, high(SND_OU)
            xor a
            ld [hl+], a
            ld [hl], a
            ld a, 1
            jp adsr_sw

; sub_7D7: effect block A at its start
fx_init:    push af
            add a, F_CUR
            call ofa
            xor a
            ld [hl+], a
            ld [hl+], a
            inc l
            inc l
            inc l
            ld a, [hl+]                     ; init -> v08
            ld [hl], a
            pop af                          ; the step: sub_79B(v06, delta), the instrument's
            push af                         ;   (fxi: set_ins)
            ld a, [op]
            rrca
            rrca
            rrca
            ld e, a
            pop af
            cp O_FX1
            ld a, e
            jr z, .f1
            add a, 2
.f1:        add a, low(fxi)
            ld e, a
            ld d, high(fxi)
            ld a, [de]
            inc e
            ld c, a
            ld a, [de]
            ld b, a
            ld a, l
            sub F_08
            ld l, a                         ; (the block)
            ld [hl], c
            inc l
            ld [hl], b
            ret

; ADSRSwitchPhase A
adsr_sw:    ld b, a
            ld a, [op]
            or O_PH
            ld l, a
            ld h, high(SND_OU)
            ld [hl], b
            ld a, b
            and a
            ret z
            ld e, a
.l:         ld d, 0
            cp 2
            jr c, .d
            ld d, $80
.d:         ld a, O_ADSR - 1
            add a, e
            call ofa
            ld a, [hl]
            add a, a
            jr nz, .g
            ld a, e
            inc e
            cp 2
            ld a, e
            jr z, .l
            xor a
            jr .s
.g:         inc a
            or d
.s:         ld l, a                         ; sub_79B(A, $3F): a table (sound.py)
            ld h, 0
            add hl, hl
            ld de, SND_ADSR
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            ld a, [op]
            or O_EI
            ld l, a
            ld h, high(SND_OU)
            ld [hl], e
            inc l
            ld [hl], d
            ret

; sub_79B: A (bit 7 sign, the rest a rate), C (a multiplier) -> DE = HL; C kept
frq:        ld de, 0
            add a, a
            jr z, .z
            push af
            rrca
            cpl
            inc a
            ld l, a
            and 3
            ld e, a
            ld a, l
            rrca
            rrca
            and 7
            jr z, .o0
            add a, 2
            jr .t
.o0:        ld a, e
            dec a
            ld e, d
.t:         ld b, a
            ld hl, SND_FLU
            ld a, e
            add a, a
            call hla
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, b
            cp 16
            jr c, .sh
            ld de, 0
            jr .m
.sh:        and a
            jr z, .m
.s:         srl d
            rr e
            dec b
            jr nz, .s
.m:         call mde
            pop af
            jr nc, .p
            call neghl
.p:         ld d, h
            ld e, l
            ret
.z:         ld h, d
            ld l, e
            ret
; HL = (DE x C) >> 8; BC DE kept
mde:        push bc
            xor a
            ld h, a
            ld l, a
            ld b, 8
.l:         add hl, hl
            rla
            sla c
            jr nc, .n
            add hl, de
            adc a, 0
.n:         dec b
            jr nz, .l
            ld l, h
            ld h, a
            pop bc
            ret
neghl:      xor a
            sub l
            ld l, a
            ld a, 0
            sbc a, h
            ld h, a
            ret
; NegateAtoHL: HL = -A (sign extended), doubled when not negative
negahl:     cpl
            inc a
            ld l, a
            add a, a
            sbc a, a
            ld h, a
            ret c
            add hl, hl
            ret

; SendFreq HL (an 8.8 change): the PSG frequency of the track's note
send_freq:  ld d, h                         ; (the change kept: upd_chn)
            ld e, l
            ld a, [op]
            or O_FC
            ld l, a
            ld h, high(SND_OU)
            ld [hl], e
            inc l
            ld [hl], d
            ld h, d
            ld l, e
            push hl
            ld a, [tp]
            or T_DET
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            pop hl
            and a
            jr z, .f
            ld d, h
            ld e, l
            call negahl
            add hl, de
.f:         push hl
            ld a, [tp]
            or T_NOTE
            ld l, a
            ld h, high(SND_TK)
            ld b, [hl]
            ld a, b
            and $0F
            add a, a
            ld hl, SND_PSGF
            call hla
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, b
            swap a
            and $0F
            jr z, .o
.s:         srl d
            rr e
            dec a
            jr nz, .s
.o:         pop bc                          ; BC = the change
            ld a, b
            or c
            jr z, .w
            inc b                           ; (1 + the change) x the frequency >> 8:
            call mde                        ;   (DE x C) >> 8
            push hl
            ld hl, 0                        ;   + DE x B
            ld c, 8
.mb:        add hl, hl
            sla b
            jr nc, .mn
            add hl, de
.mn:        dec c
            jr nz, .mb
            pop de
            add hl, de
            ld d, h
            ld e, l
.w:         call ps_ptr                     ; (changed: the channel's output is redone)
            ld a, [hl]
            cp e
            jr nz, .wd
            inc l
            ld a, [hl-]
            cp d
            ret z
.wd:        ld [hl], e
            inc l
            ld [hl], d
            ld a, l
            or 7
            ld l, a
            ld [hl], 1
            ret

; TrkTickUpdate: HL = a step and value (2 + 2), B flags, C the limit -> A = the value's high
; byte; BC kept. The original adds the step AccTicks times, then checks once (AccTicks is about 1
; there); here a frame's ticks come at once, so the check is made after every tick (an envelope,
; B = 0, stops at its limit: its next phase takes over).
tick_upd:   push bc
            push hl
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, d
            or e
            jr nz, .go
            ld a, h                         ; (no step: as it is)
            pop hl
            pop bc
            ret
.go:        ld a, d                         ; (a small step: the ticks at once, one check, as the
            add a, $0C                      ;   original with AccTicks; at most 10 ticks)
            cp $18
            ld a, [acc]
            jr nc, .t
.ba:        dec a
            jr z, .b1
            add hl, de
            jr .ba
.b1:        inc a
.t:         push af
            add hl, de
            ld a, h
            xor d
            bit 7, a
            jr nz, .nx                      ; (not the step's sign yet: no check)
            bit 7, h
            jr nz, .neg
            ld a, h
            cp c
            jr c, .nx
            ld a, c
            jr .cl
.neg:       xor a
            sub c
            cp h
            jr c, .nx
.cl:        ld h, a
            ld l, 0
            bit 1, b
            jr nz, .ng
            bit 2, b
            jr nz, .hd
            ld a, e                         ; (the step turns round)
            cpl
            ld e, a
            ld a, d
            cpl
            ld d, a
            inc de
            jr .hd
.ng:        call neghl
.hd:        ld a, b
            and a
            jr nz, .nx
            pop af                          ; (an envelope at its limit: done)
            jr .wb
.nx:        pop af
            dec a
            jr nz, .t
.wb:        ld b, h
            ld c, l
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, b
            pop bc
            ret

; sub_7F5: effect block A, B = the update flags, E = a value -> A, C; B kept
fx_upd:     call ofa
            ld a, l
            ld [fxp], a
            add a, F_06
            ld l, a
            ld a, [hl+]
            and a
            jr z, .k
            inc l
            ld a, [hl]                      ; v08: a delay first
            and a
            jr z, .run
            dec [hl]
.k:         ld a, [fxp]
            add a, F_FL
            ld l, a
            xor a
            ld c, a
            bit 3, [hl]
            ret z
            dec l
            ld c, [hl]
            inc l
            jr .end
.run:       ld a, [fxp]
            ld l, a
            bit 0, b
            jr z, .nb
            bit 1, b
            jr nz, .k1
            ld c, e
.k1:        inc l
            ld a, [hl]                      ; (the step's sign)
            and $80
            ld d, a
            ld a, [fxp]
            add a, F_06
            ld l, a
            ld a, [hl]
            or d
            push bc
            call frq                        ; DE
            pop bc
            ld a, [fxp]
            ld l, a
            ld h, high(SND_OU)
            ld [hl], e
            inc l
            ld [hl], d
            bit 1, b
            jr z, .ud
            ld c, d
            jr .ud
.nb:        ld a, [fxp]
            add a, F_DEL
            ld l, a
            ld c, [hl]
.ud:        push bc
            ld a, [fxp]
            add a, F_FL
            ld l, a
            ld b, [hl]
            ld a, [fxp]
            ld l, a
            call tick_upd
            bit 0, b
            jr z, .np
            bit 7, a
            ld a, c
            jr z, .np
            cpl
            inc a
.np:        pop bc
            ld e, a
            ld a, [fxp]
            add a, F_FL
            ld l, a
            ld h, high(SND_OU)
            ld a, e
.end:       bit 3, [hl]                     ; (HL at the block's flags)
            ret z
            ld e, a
            dec l
            ld a, [hl]                      ; delta
            inc l
            bit 7, [hl]
            jr nz, .ad
            cpl
            inc a
.ad:        add a, e
            ret

; GetADSRVolume -> A = the envelope's attenuation (0-15)
adsr_vol:   ld a, [op]
            or O_EI
            ld l, a
            ld h, high(SND_OU)
            ld b, 0
            ld c, $3F
            call tick_upd
            bit 7, a
            jr z, .p
            xor a
.p:         ld b, a
            ld a, [op]
            or O_PH
            ld l, a
            ld h, high(SND_OU)
            ld a, [hl]
            dec a
            jr z, .p1
            dec a
            jr z, .p2
            ld a, b
            and a
            jr nz, .r
            push bc                         ; (A = 0: off)
            call adsr_sw
            pop bc
            jr .r
.p1:        ld a, b
            cp $3F
            jr c, .r
            ld c, $3F
            jr .set
.p2:        ld a, [op]
            or O_DL
            ld l, a
            ld h, high(SND_OU)
            ld c, [hl]
            ld a, c
            cp b
            jr c, .r
.set:       ld b, c
            ld a, [op]
            or O_EL
            ld l, a
            ld h, high(SND_OU)
            ld [hl], 0
            inc l
            ld [hl], b
            ld a, [op]
            or O_PH
            ld l, a
            ld h, high(SND_OU)
            ld a, [hl]
            inc a
            push bc
            call adsr_sw
            pop bc
.r:         ld a, $3F
            sub b
            rrca
            rrca
            and $0F
            ret

; UpdateChn
upd_chn:    call ld_out
            ret c
            ld a, [op]
            or O_PH
            ld l, a
            ld h, high(SND_OU)
            ld a, [hl]
            and a
            ret z
            ld a, [vd_all]                  ; (steady: no effects, the envelope still, no volume or
            and a                           ;   pan change: nothing to do)
            jr nz, .go
            ld a, [op]
            ld l, a
            ld a, [hl+]
            and $CD
            jr nz, .go
            ld a, [hl+]
            or [hl]
            ret z
.go:
            ld a, [op]
            or O_FL
            ld l, a
            ld h, high(SND_OU)
            ld b, [hl]
            ld a, b
            or $C0
            bit 7, b
            jr z, .f2
            push bc
            res 0, b
            ld e, a
            ld a, O_FX1
            call fx_upd
            cpl
            inc a
            add a, c
            ld [ccv], a
            pop bc
.f2:        ld e, a
            ld a, O_FX2
            call fx_upd
            bit 0, b
            jr z, .nv
            ld e, a
            cpl
            inc a
            add a, c
            ld [ccv], a
            ld a, e
.nv:        bit 2, b
            jr z, .vol
            call negahl
            push hl
            ld a, [op]
            or O_FX2 + F_FL
            ld l, a
            ld h, high(SND_OU)
            bit 2, [hl]
            pop hl
            jr z, .sf
            bit 7, h
            jr z, .pos
            add hl, hl
            jr .sf
.pos:       ld a, c
            and $7F
            jr z, .sf
            dec a
            ld e, $40
.lp:        add hl, hl
            sub e
            jr c, .sf
            srl e
            jr .lp
.sf:        ld d, h                         ; (the same change as last time: the frequency stands)
            ld e, l
            ld a, [op]
            or O_FC
            ld l, a
            ld h, high(SND_OU)
            ld a, [hl+]
            cp e
            jr nz, .sd
            ld a, [hl]
            cp d
            jr z, .vol
.sd:        ld h, d
            ld l, e
            call send_freq
.vol:       call adsr_vol
            ld b, a
            ld a, [tp]
            or T_NV
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            add a, b
            ld b, a
            ld a, [tp]
            or T_VOL
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            add a, b
            ld b, a
            ld a, [op]
            or O_FL
            ld l, a
            ld h, high(SND_OU)
            bit 3, [hl]
            jr z, .np
            ld a, [ccv]
            swap a
            and $0F
            add a, b
            ld b, a
.np:        ld a, [tp]
            or T_PAN
            ld l, a
            ld h, high(SND_TK)
            ld c, [hl]
            ld d, 0
            call ps_ptr
            inc l
            inc l
            ld a, c                         ; left: the high nibble
            swap a
            and $0F
            add a, b
            cp $0F
            jr c, .l
            ld a, $0F
.l:         cp [hl]
            jr z, .l2
            ld [hl], a
            ld d, 1                         ; (changed)
.l2:        inc l
            ld a, c
            and $0F
            add a, b
            cp $0F
            jr c, .r
            ld a, $0F
.r:         cp [hl]
            jr z, .r2
            ld [hl], a
            ld d, 1
.r2:        dec d
            ret nz
            ld a, l
            or 7
            ld l, a
            ld [hl], 1
            ret

; DoFadeUpdate (a tick)
fade_upd:   ld a, [mus_mask]
            and a
            ret z
            ld hl, fade_rem
            ld a, [hl]
            and a
            ret z
            dec [hl]
            ret nz
            ld a, [fade_init]
            ld [hl], a
            ld e, 0
            ld c, 1
.l:         ld a, [mus_mask]
            and c
            jr z, .n
            push bc
            push de
            call sel_trk
            ld a, [tp]
            or T_VOL
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            cp $0F
            jr z, .st
            inc [hl]
            ld a, 1
            ld [vd_all], a
            jr .nx
.st:        call stop_ch
.nx:        pop de
            pop bc
.n:         inc e
            sla c
            bit 4, c
            jr z, .l
            ld a, [mus_mask]
            and a
            ret nz
            ld [fade_init], a
            ld [fade_rem], a
            ret

; ---- the requests
q_proc:     ld a, [qrd]
            ld b, a
            ld a, [qwr]
            cp b
            ret z
            ld a, b
            add a, low(SNDQ)
            ld l, a
            ld h, high(SNDQ)
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, [qrd]
            add a, 2
            and 31
            ld [qrd], a
            ld hl, prf_q
            inc [hl]
            call q_cmd
            jr q_proc
; BC = a request
q_cmd:      ld a, b
            cp $FF
            jp z, q_group
            cp $80
            jr nz, .n
            ld a, c
            cp $86
            ret nz
            jp stop_sfx                     ; ($8086)
.n:         and a
            jr nz, .seq
            ld a, c
            cp $7F
            jp z, stop_mus
            cp $20
            jr nc, .seq
            add a, a                        ; $00-$1F: fade / tempo (SndDrv_CmdData)
            ld hl, SND_CMDS
            call hla
            ld a, [hl+]
            ld b, [hl]
            and a
            jr nz, .tm
            ld a, b                         ; fade: (speed x $11) ticks a step
            swap a
            or b
            ld [fade_init], a
            ld [fade_rem], a
            ret
.tm:        dec a
            ret nz
            ld a, [tbase]                   ; tempo: base x param >> 6
            ld c, a
            ld d, 0
            ld e, b
            ld hl, 0
            ld b, 8
.ml:        add hl, hl
            sla c
            jr nc, .mn
            add hl, de
.mn:        dec b
            jr nz, .ml
            add hl, hl
            add hl, hl
            ld a, h
            ld [mus_tempo], a
            ret
.seq:       ld a, b                         ; $20-$1FF (+$200: stop): in the group?
            and 1
            ld h, a
            ld l, c                         ; HL = ID & $1FF
            ld a, b
            and $FA
            ld d, a                         ; D: not 0 = stop
            bit 2, b                        ; (+$400: any group: the title code's ring, scr.s t_code;
            jr nz, .ig                      ;   a Game Boy sound needs no group's instruments)
            push de
            push hl
            call in_grp
            pop hl
            pop de
            ret nc
.ig:
            ld a, h
            and a
            jr nz, .fx
            ld a, l
            cp $80
            jr nc, .fx
            ld a, d                         ; music
            and a
            jr z, .pm
            ld a, [cur_snd]
            cp l
            ret z
            jp stop_mus
.pm:        push hl
            call stop_mus
            pop hl
            ld a, l
            ld [cur_snd], a
            jp start_snd
.fx:        ld a, d
            and a
            jp z, start_snd
            ld a, l                         ; (stop the effect with this ID)
            ld [cur_eid], a
            jp stop_eid
; carry: sound HL is in the current group (64-byte bit maps)
in_grp:     ld a, [grp]
            cp $FF
            ret z                           ; (none: no carry)
            ld b, l
            srl h
            rr l
            srl l
            srl l                           ; L = the byte
            ld e, a
            ld d, 0
            ld h, d
            ld a, 6
.g:         sla e
            rl d
            dec a
            jr nz, .g
            add hl, de
            ld de, SND_GRPS
            add hl, de
            ld a, b
            and 7
            inc a
            ld b, a
            ld a, [hl]
.s:         rrca
            dec b
            jr nz, .s
            ret

; LoadSoundGroup C: the effects stop; the music too unless the new group starts with the song playing
q_group:    push bc
            call stop_sfx
            pop bc
            ld a, c
            ld [grp], a
            ld hl, SND_GFIRST
            call hla
            ld a, [cur_snd]
            cp [hl]
            ret z
            jp stop_mus

; ModeUpdateAll(7): the music stops
stop_mus:   ld a, $FF
            ld [cur_snd], a
            ld a, [mus_mask]
            ld d, a
            ld e, 0
            jp stop_all
; every effect stops (C1)
stop_sfx:   ld a, $FF
            ld [cur_eid], a
; the effects with ID cur_eid ($FF: all) stop (UpdateMain 069A)
stop_eid:   ld e, 4
            ld c, 1
.l:         ld a, [sfx_mask]
            and c
            jr z, .n
            push bc
            push de
            call sel_trk
            ld a, [cur_eid]
            cp $FF
            jr z, .st
            ld b, a
            ld a, [tp]
            or T_ID
            ld l, a
            ld h, high(SND_TK)
            ld a, [hl]
            cp b
            jr nz, .k
.st:        call stop_trk
.k:         pop de
            pop bc
.n:         inc e
            sla c
            bit 4, c
            jr z, .l
            ret
; sub_705 on the tracks of mask D from E
stop_all:   ld c, 1
.l:         ld a, d
            and c
            jr z, .n
            push bc
            push de
            call sel_trk
            call stop_ch
            pop de
            pop bc
.n:         inc e
            sla c
            bit 4, c
            jr z, .l
            ret

; SongCmdHandler for sound HL ($20-$1FF): its tracks start (by priority on the effect channels)
start_snd:  ld a, l
            ld [cur_eid], a                 ; (the ID, for the tracks)
            ld de, -$20
            add hl, de
            ld a, h
            and a
            ret nz
            ld a, l
            cp SND_NIDS
            ret nc
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, SND_TAB
            add hl, de
            ld a, [hl+]                     ; bank, address
            and a
            ret z
            ld [sg_bank], a
            ld [st_bank], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, l
            ld [st_base], a
            ld a, h
            ld [st_base + 1], a
            call snd_rd                     ; channels
            ld b, a
            call snd_rd                     ; priority
            ld [st_pri], a
            ld a, l
            ld [st_ptr], a
            ld a, h
            ld [st_ptr + 1], a
            ld a, b                         ; the instrument map after the track list
            add a, a
            add a, b
            call hla
            ld a, l
            ld [st_im], a
            ld a, h
            ld [st_im + 1], a
.t:         push bc
            ld hl, st_ptr
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call snd_rd                     ; channel
            ld c, a
            call snd_rd
            ld e, a
            call snd_rd
            ld d, a
            ld a, l
            ld [st_ptr], a
            ld a, h
            ld [st_ptr + 1], a
            ld hl, st_base
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, de                      ; the track's stream
            push hl
            ld a, [st_pri]
            rlca
            ld a, c
            jr c, .mu
            add a, 4
.mu:        ld e, a
            ld a, c
            inc a
            ld b, a
            ld a, $80
.bt:        rlca
            dec b
            jr nz, .bt
            ld c, a
            call sel_trk
            pop hl
            call trk_init
            pop bc
            dec b
            jr nz, .t
            ld a, [st_pri]
            rlca
            ret nc
            ld a, 120                       ; (music: tempo 120, no fade)
            ld [mus_tempo], a
            xor a
            ld [mus_tick], a
            ld [mus_tick + 1], a
            ld [fade_init], a
            ld [fade_rem], a
            ret

; TrkInit: HL = the stream (the track selected)
trk_init:   push hl
            ld a, [cid]
            cp 4
            ld hl, mus_mask
            jr c, .m
            inc l
.m:         ld a, [cbit]
            and [hl]
            jr z, .go
            push hl
            ld a, [tp]
            or T_PRI
            ld l, a
            ld h, high(SND_TK)
            ld b, [hl]
            pop hl
            ld a, [st_pri]
            cp b
            jr z, .go
            jr c, .go
            pop hl                          ; (a higher priority is playing there)
            ret
.go:        ld a, [cbit]
            or [hl]
            ld [hl], a
            ld a, [tp]
            ld l, a
            ld h, high(SND_TK)
            ld b, 32
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            pop de
            ld a, [tp]
            or T_MS
            ld l, a
            ld h, high(SND_TK)
            ld [hl], e
            inc l
            ld [hl], d
            ld a, [tp]
            or T_ID
            ld l, a
            ld h, high(SND_TK)
            ld a, [cur_eid]
            ld [hl+], a
            ld a, [st_pri]
            ld [hl+], a
            ld a, [st_im]
            ld [hl+], a
            ld a, [st_im + 1]
            ld [hl], a
            ld a, [tp]
            or T_BK
            ld l, a
            ld h, high(SND_TK)
            ld a, [st_bank]
            ld [hl], a
            ret

; ---- the output: the PSG's state on the Game Boy's channels. Volume changes inside a note in
; "zombie mode" (NRx2 = $F8 adds 1; $F7, $F8 takes 1: no restart, no click), as the FF1 build.
gb_out:     xor a
            ld [g51n], a
            ld e, a
.ch:        ld a, e                         ; (unchanged: its NR51 bits as before)
            add a, a
            add a, a
            add a, a
            add a, low(PS) + 7
            ld l, a
            ld h, high(PS)
            ld a, [hl]
            and a
            jr nz, .d
            ld a, e
            add a, low(g51c)
            ld l, a
            ld h, high(g51c)
            ld a, [g51n]
            or [hl]
            ld [g51n], a
            jr .nx
.d:         push de
            ld a, [g51n]
            push af
            call g_one
            pop bc                          ; (B: NR51 before this channel)
            pop de
            ld a, e                         ; (this channel's bits, kept for the next frames)
            add a, low(g51c)
            ld l, a
            ld h, high(g51c)
            ld a, b
            cpl
            ld b, a
            ld a, [g51n]
            and b
            ld [hl], a
.nx:        inc e
            ld a, e
            cp 4
            jr c, .ch
            ld a, [g51n]
            ld b, a
            ld a, [g_nr51]
            cp b
            ret z
            ld a, b
            ld [g_nr51], a
            ld c, $25
            jp SND_W
; channel E
g_one:      ld a, e
            add a, a
            add a, a
            add a, a
            add a, low(PS) + 7
            ld l, a
            ld h, high(PS)
            ld a, [hl]
            and a
            jr nz, .dirty
            ld a, e                         ; (unchanged: its NR51 bits as before)
            add a, low(g51c)
            ld l, a
            ld h, high(g51c)
            ld a, [hl]
            jp g51or
.dirty:     ld [hl], 0
            ld a, l
            sub 7
            ld l, a
            ld a, e
            add a, low(g51c)
            ld [g51p], a
            ld a, [hl+]
            ld [gfl], a
            ld a, [hl+]
            and 3                           ; (the PSG uses 10 bits)
            ld [gfh], a
            ld b, [hl]                      ; attenuation left
            inc l
            ld c, [hl]                      ; right
            inc l
            push hl                         ; (PS_GV)
            ld hl, g_chb
            ld a, e
            call hla
            ld d, [hl]                      ; D = the channel's NR51 bit
            ld a, b
            cp c
            jr c, .m
            ld a, c
.m:         ld h, a                         ; H = the louder side's attenuation
            ld a, b                         ; a side on: under 15, within 5 of the louder
            cp $0F
            jr nc, .nl
            sub h
            cp 6
            jr nc, .nl
            ld a, d
            swap a
            call g51or
.nl:        ld a, c
            cp $0F
            jr nc, .nr
            sub h
            cp 6
            jr nc, .nr
            ld a, d
            call g51or
.nr:        ld a, h
            ld hl, SND_A2V
            call hla
            ld b, [hl]                      ; B = the Game Boy's volume
            ld a, e
            cp 3
            jr z, .noise
            ld c, $12
            and a
            jr z, .p
            ld c, $17
            cp 1
            jr z, .p
            ld c, 0
.p:         ld a, [gfl]                     ; the timer value for the PSG period
            ld l, a
            ld a, [gfh]
            ld h, a
            add hl, hl
            ld de, SND_PT
            add hl, de
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            pop hl
            ld a, c
            and a
            jr nz, tone
            ld a, b                         ; the wave channel: volume -> NR32 (100 / 50 / 25 % / off)
            ld c, $20
            cp 11
            jr nc, .w2
            ld c, $40
            cp 6
            jr nc, .w2
            ld c, $60
            cp 2
            jr nc, .w2
            ld c, 0
.w2:        ld a, [hl]
            cp c
            jr z, .w3
            ld [hl], c
            ld a, c
            ld c, $1C
            call SND_W
.w3:        inc l
            call g_frq
            ret nc
            ld c, $1D
            ld a, e
            call SND_W
            inc c
            ld a, d
            jp SND_W
.noise:     ld a, [gfl]                     ; NR43 by the period, white or periodic
            ld l, a
            ld a, [gfh]
            ld h, a
            ld de, SND_NW
            ld a, [SND_OU + 3 * 32 + O_WH]
            and a
            jr nz, .wh
            ld de, SND_NP
.wh:        add hl, de
            ld e, [hl]
            pop hl
            ld c, $21
            jr tone
g51or:      push hl
            ld hl, g51n
            or [hl]
            ld [hl], a
            pop hl
            ret
g_chb:      db 1, 2, 4, 8
; carry: the frequency DE differs from the one written (HL = PS_GF; stored)
g_frq:      ld a, [hl]
            cp e
            jr nz, .fd
            inc l
            ld a, [hl]
            dec l
            cp d
            ret z
.fd:        ld [hl], e
            inc l
            ld [hl], d
            scf
            ret
; a pulse or the noise: B = volume, DE = the frequency (noise: E = NR43), HL = PS_GV, C = NRx2
tone:       ld a, b
            and a
            jr nz, .on
            ld a, [hl]                      ; silent
            and a
            ret z
            ld [hl], 0
            ld a, $08                       ; (volume 0, the DAC on: a silent restart)
            call SND_W
            inc c
            inc c
            ld a, $80
            jp SND_W
.on:        ld a, [hl]
            and a
            jr z, .st
            inc a
            jr z, .st
            dec a
            cp b
            jr z, .fq
            ld [hl], b                      ; a step: zombie mode
            jr c, .up
            sub b                           ; down by A - B
            ld b, a
            ld a, $80
            call gz
            jr .fq
.up:        cpl
            inc a
            add a, b                        ; up by B - A
            ld b, a
            ld a, $40
            call gz
.fq:        inc l
            ld a, c
            cp $21
            jr z, .nf
            push bc
            call g_frq
            pop bc
            ret nc
            inc c
            ld a, e
            call SND_W
            inc c
            ld a, d
            jp SND_W
.nf:        ld a, [hl]                      ; noise: NR43
            cp e
            ret z
            ld [hl], e
            ld a, e
            ld c, $22
            jp SND_W
.st:        ld [hl], b                      ; start: volume B, add mode, a restart
            inc l
            ld a, b
            swap a
            or $08
            call SND_W
            ld a, c
            cp $21
            jr z, .sn
            ld [hl], e
            inc l
            ld [hl], d
            inc c
            ld a, e
            call SND_W
            inc c
            ld a, d
            or $80
            jp SND_W
.sn:        ld [hl], e
            ld a, e
            ld c, $22
            call SND_W
            inc c
            ld a, $80
            jp SND_W
; snd_play's body (bank 9, by far_call: DE = the ID)
snd_playb:  ld b, d                         ; (snd_play: the ID in DE)
            ld c, e
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld a, b
            cp $80
            jr nz, .q
            ld a, c                         ; $8080-$8085: mute flags (PlaySound)
            sub $80
            cp 6
            jr nc, .q
            cp 3
            ld hl, mute
            jr nc, .un
            inc a
            or [hl]
            ld [hl], a
            jr .x
.un:        sub 2                           ; 3 -> 1, 4 -> 2, 5 -> 3: cleared
            cpl
            and [hl]
            ld [hl], a
            jr .x
.q:         ld a, b                         ; muted? (music < $80, effects $80+)
            or a
            jr nz, .fx
            ld a, c
            cp $20
            jr c, .put
            cp $7F
            jr z, .put
            cp $80
            jr nc, .fx
            ld a, [mute]
            and 1
            jr nz, .x
            jr .put
.fx:        ld a, b
            cp $80
            jr nc, .put
            ld a, [mute]
            and 2
            jr nz, .x
.put:       ld a, [qwr]
            ld l, a
            add a, 2
            and 31
            ld h, a
            ld a, [qrd]
            cp h
            jr z, .x                        ; (full: dropped)
            ld a, l
            add a, low(SNDQ)
            ld l, a
            ld a, h
            ld h, high(SNDQ)
            ld [hl], c
            inc l
            ld [hl], b
            ld [qwr], a
.x:         pop af
            ldh [rSVBK], a
            ret
; a sound register write into the frame's log (made ahead: snd_ahead; SND_W jumps here); A, HL kept
gw_log:     push hl
            push af
            ld a, [sl_p]
            ld l, a
            and $7F
            cp $7F
            jr z, .x                        ; (full: never seen; 63 pairs)
            pop af
            push af
            ld h, high(SLOG)
            ld [hl], c
            inc l
            ld [hl+], a
            ld a, l
            ld [sl_p], a
.x:         pop af
            pop hl
            ret
; SND_W: the writes to the hardware, or to the log
sl_live:    ld hl, SND_W
            ld [hl], $E2                    ; (ldh [c], a)
            inc hl
            ld [hl], $C9                    ; (ret)
            xor a
            ld [sl_lg], a
            ret
sl_logm:    ld hl, SND_W
            ld [hl], $C3                    ; (jp gw_log)
            inc hl
            ld [hl], low(gw_log)
            inc hl
            ld [hl], high(gw_log)
            ld a, 1
            ld [sl_lg], a
            ret
; B zombie-mode volume steps on register C ($FF00 + C): A = $80 down ($F7, $F8 a step), $40 up ($F8)
gz:         push hl
            ld h, a
            ld a, [sl_lg]
            and a
            jr nz, .lg
            bit 7, h
            jr z, .up
.dl:        ld a, $F7
            ldh [c], a
            ld a, $F8
            ldh [c], a
            dec b
            jr nz, .dl
            pop hl
            ret
.up:        ld a, $F8
.ul:        ldh [c], a
            dec b
            jr nz, .ul
            pop hl
            ret
.lg:        push bc
            ld a, c
            or h
            ld c, a
            ld a, b
            call gw_log
            pop bc
            pop hl
            ret
; ---- the frame's sound (snd_frame): played from a log made ahead, or made now (a frame due while one is
; being made ahead and none ready: counted, made after it)
snd_tick:   ld a, [sl_n]
            and a
            jr nz, sl_play
            ld a, [sl_bz]
            and a
            jp z, snd_run
            ld hl, sl_late
            inc [hl]
            ret
sl_play:    ld hl, sl_n
            dec [hl]
            ld a, [sl_rd]
            ld l, a
            xor $80
            ld [sl_rd], a
            ld h, high(SLOG)
            ld a, [hl+]
            and a
            ret z
            ld b, a
.l:         ld a, [hl+]
            ld c, a
            ld a, [hl+]
            bit 7, c
            jr nz, .dn
            bit 6, c
            jr nz, .up
            ldh [c], a
.n:         dec b
            jr nz, .l
            ret
.dn:        res 7, c
            ld d, a
.dl:        ld a, $F7
            ldh [c], a
            ld a, $F8
            ldh [c], a
            dec d
            jr nz, .dl
            jr .n
.up:        res 6, c
            ld d, a
            ld a, $F8
.ul:        ldh [c], a
            dec d
            jr nz, .ul
            jr .n
; NZ: the sound made ahead is due (game.s game_loop, by far_call): a frame late, or a pause waiting for it; or no
; boss in the level (the time after the step is the player's stage's, game.s pre_run: the sound's rest now); or
; a step that may leave the game loop (a death, the act's end, the demo: nothing left stopped)
snd_lt:     ldh a, [bo_v]
            and a
            jr nz, .b
            inc a
            ret
.b:         ld a, [death]
            ld hl, lvl_state
            or [hl]
            ld hl, dm_on
            or [hl]
            ld hl, pz_req
            or [hl]
            ret nz
            ldh a, [rSVBK]
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld a, [sl_late]
            ld c, a
            ld a, b
            ldh [rSVBK], a
            ld a, c
            and a
            ret
; carry: under SL_MIN lines left before the step's V-Blank
SL_MIN     = 40
sl_room:    ldh a, [vbl_last]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            ret z                           ; (its first frame)
            dec a
            scf
            ret nz
            ldh a, [rLY]
            cp 144 - SL_MIN
            ccf
            ret
; ---- the next frames' sound made in the step's spare time (game.s snd_pre: a coroutine the V-Blank may stop),
; their register writes logged (two frames: the step's), so that snd_frame at the HUD's line only plays them
snd_ahead:  ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
.l:         ld a, [sl_n]
            cp 2
            jr nc, .c
            ldh a, [bo_v]                   ; (no boss: only with time for it before the step's V-Blank, the
            and a                           ;   rest of the sound where the player's stage runs would weigh on
            jr nz, .go                      ;   the step; else made at the HUD's line as it comes)
            call sl_room
            jr c, .c
.go:        ld a, 2
            ld [busy], a
            ld a, [sl_wr]
            inc a
            ld [sl_p], a
            call sl_logm
            call snd_run
            call sl_live
            ld a, [sl_wr]
            ld l, a
            ld a, [sl_p]
            sub l
            dec a
            srl a
            ld h, high(SLOG)
            ld [hl], a
            di
            ld a, l
            xor $80
            ld [sl_wr], a
            ld hl, sl_n
            inc [hl]
            ei
            jr .l
.c:         di                              ; the frames due meanwhile
            ld a, [sl_late]
            and a
            jr z, .x
            dec a
            ld [sl_late], a
            ld a, [sl_n]
            and a
            jr z, .lv
            call sl_play
            ei
            jr .c
.lv:        ei
            call snd_run
            jr .c
.x:         ld [busy], a
            ei
            pop af
            ldh [rSVBK], a
            ret

SND_SFXT:   incbin_bytes S_SFXT
SND_FLU:    incbin_bytes S_FLU
SND_PSGF:   incbin_bytes S_PSGF
SND_CMDB:   incbin_bytes S_CMDB
SND_CMDS:   incbin_bytes S_CMDS
SND_A2V:    incbin_bytes S_A2V
SND_GFIRST: incbin_bytes S_GFIRST
SND_TAB:    incbin_bytes S_TAB
SND_INS:    incbin_bytes S_INS
SND_ADSR:   incbin_bytes S_ADSR
SND_GRPS:   incbin_bytes S_GRPS
SND_PT:     incbin_bytes S_PT
SND_NW:     incbin_bytes S_NW
SND_NP:     incbin_bytes S_NP
snd_endb:
