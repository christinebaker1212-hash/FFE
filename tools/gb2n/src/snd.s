; FF2 native engine: sound (bank 0; data in ROM bank MUS_BANK). Our own code.
; FF2's music driver (0D/9800-9C6C: update music, init song, song state saved / restored, channel
; scripts, volume and pitch envelopes, APU register updates) written natively from what it does,
; on the same memory layout (its zero page $B0-$E7 at MZ + $nn, its $6F00 page at MW + n, so the
; driver's own overlaps behave as on the NES). Its tables and songs come from the user's ROM: NES
; bank 13 $9800-$BFFF is copied to MUS_BANK $5800-$7FFF at build time (NES address - $4000), with
; the NES period -> GB frequency table at $4000 (sound.py).
; Output: the NES-style register writes go to the GB channels through FF1's output layer (pulses to
; CH1 / CH2 with zombie-mode volume steps, the triangle to CH3, $4015 mutes; docs/gb-lessons.md).
; FF2's menu sounds (fix:DB2E / DB45 / DE67) play on square 2 while the music leaves it alone ($E5
; frames), with the NES sweep unit run here (two half-frame clocks a frame).
; Clock: the timer at the NES's 60.0988 Hz (FF1's), the tick with interrupts on (V-Blank and the
; gradient's STAT handler may interrupt it).

MZ         = $CE50          ; NES zero page $nn ($B0-$E7) at MZ + $nn: $CF00-$CF37
MW         = $CF40          ; NES $6F00 + n at MW + n ($6F00-$6F5D)
MUS_OFS    = $4000          ; NES bank 13 address - MUS_OFS = address in MUS_BANK
S_FREQ     = $4000          ; (MUS_BANK) NES period -> GB frequency, 2048 x 2
S_SFX      = $5000          ; (MUS_BANK) 05/BB5F-BFFF (FF2's sound effects): NES address - $6B5F
S_NZ       = $5500          ; (MUS_BANK) NES noise period -> NR43
SFX_MOVE   = 1
SFX_OK     = 2
SFX_ERR    = 3

section wram, $CF00
mus_zp:     ds $38          ; FF2's driver: its zero page $B0-$E7 (MZ + $nn)
section wram, $CF40
mus_w:      ds $5E          ;   and its $6F00-$6F5D (MW + n)
section wram, $CFA0
snd_sh:     ds 24           ; the NES-style registers' values ($00-$15)
snd_fh:     ds 4            ; GB frequency high bits per channel
snd_cv:     ds 2            ; the pulses' GB volume now ($FF: unknown)
snd_tv:     ds 2            ; the volume asked for this tick ($FF: none)
snd_mute:   ds 1            ; pulses silenced by $4015 until a new note (bits 0 / 1)
snd_pair:   ds 1            ; 1: a step down is NRx2 $F7, $F8 (both writes)
snd_nr2:    ds 1
snd_zmb:    ds 1            ; 1: zombie mode works (volume steps), 0: restarts
tri_on:     ds 1            ; the wave channel started and not stopped since
tri_dac:    ds 1            ; the last NR30 value
tri_lc:     ds 1            ; the triangle's linear counter runs out in N frames
tri_len:    ds 1            ; its length counter
sfx_req:    ds 1            ; a menu sound to start (SFX_*)
sfx_err:    ds 1            ; the error sound: frames left
sw_r:       ds 1            ; square 2's NES sweep ($4005), its divider, its period
sw_d:       ds 1
sw_per:     ds 2
sw_mute:    ds 1
tm_base:    ds 1            ; the timer's period (counts), its fraction, the running fraction
tm_frac:    ds 1
tm_acc:     ds 1
mus_busy:   ds 1
snd_on:     ds 1            ; 1 once the sound is set up
fx_req:     ds 1            ; FF2's battle sound effects (05/BA00): one to start (id | $40, 0 none)
fx_on:      ds 1            ;   playing ($6F60 bit 7)
fx_p:       ds 4            ;   the two streams (square 2, noise): GB addresses (high $FF: done)
fx_c:       ds 2            ;   frames left on the current step
fx_l:       ds 2            ;   loop counters
fx_nv:      ds 1            ;   the noise's $400C, $400E
fx_np:      ds 1
fx_ch:      ds 1

section bank 0, $1000
; ---- boot: sound on, the triangle's wave, the music clock (the timer at 60.0988 Hz)
snd_init:   ld hl, snd_sh                   ; (the output layer's state; the driver's page)
            ld b, $60
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            ld hl, MZ + $B0
            ld b, $A0
.c2:        ld [hl+], a
            dec b
            jr nz, .c2
            ld a, $80
            ldh [$FF26], a                  ; NR52 on
            ld a, $77
            ldh [$FF24], a
            ld a, $FF
            ldh [$FF25], a
            xor a
            ldh [$FF10], a
            ldh [$FF1A], a
            ld hl, snd_wave
            ld de, $FF30
            ld b, 16
.w:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .w
            ld a, $20
            ldh [$FF1C], a
            ld a, $FF
            ld [snd_cv], a
            ld [snd_cv + 1], a
            ld [snd_tv], a
            ld [snd_tv + 1], a
            ld [MZ + $B1], a                ; (no song: every channel inactive)
            ld [MZ + $B3], a
            ld [MZ + $B5], a
            ld a, 1
            ld [snd_zmb], a                 ; (zombie mode: the hardware's rule; a Color's
            ldh a, [is_cgb]                 ;   step down is two writes, a plain Game Boy's
            and a                           ;   fifteen steps up: FF1's findings)
            jr z, .np
            ld a, 1
.np:        ld [snd_pair], a
            ldh a, [is_cgb]                 ; (a Color: zombie mode tested, FF1's boot test)
            and a
            jr z, .nz
            push hl
            ld a, OL_BANK
            ld hl, snd_ztest
            call bank_call
            pop hl
.nz:        ldh a, [is_cgb]                 ; the clock: 4096 Hz, 68.156 counts a tick (188 or
            and a                           ;   187 by 40 / 256); double speed: 8192 Hz, 136.31
            ld a, 188                       ;   (120 or 119 by 79 / 256)
            ld b, 40
            jr z, .tn
            ld a, 120
            ld b, 79
.tn:        ld [tm_base], a
            ldh [rTMA], a
            ldh [rTIMA], a
            ld a, b
            ld [tm_frac], a
            ld a, 4
            ldh [rTAC], a
            ld a, 1
            ld [snd_on], a
            ldh a, [rIE]
            or $04
            ldh [rIE], a
            ret


; ---- the timer: the next period (68 / 136 counts, one less at the fraction), then the tick
timer_int:  ei                              ; (at once: the gradient's H-Blank handler must
            push af                         ;   not wait behind this one)
            push hl
            ld hl, tm_cnt                   ; (the clock of the Super Game Boy's packets: sgb.s)
            inc [hl]
            ld a, [tm_acc]
            ld hl, tm_frac
            add a, [hl]
            ld [tm_acc], a
            ld a, [tm_base]
            jr nc, .p
            dec a
.p:         ldh [rTMA], a
            ld a, [mus_busy]
            and a
            jr nz, .x
            inc a
            ld [mus_busy], a
            push bc
            push de
            ld a, [rombank]
            push af
            ld a, MUS_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            call snd_tick
            di
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            pop de
            pop bc
            xor a
            ld [mus_busy], a
.x:         pop hl
            pop af
            ei
            ret

; ---- once a tick: a menu sound started, the music, square 2's sweep, the volumes
snd_tick:   ld a, [tri_lc]                  ; (the triangle's linear counter)
            and a
            jr z, .nt
            dec a
            ld [tri_lc], a
            jr nz, .nt
            call nr30_w
.nt:        ld a, [sfx_req]
            and a
            call nz, sfx_start
            call fx_tick
            ld a, [sfx_err]                 ; (FF2's error sound: its own 16 frames, the music
            and a                           ;   held as the NES's loop holds it)
            jr z, .mu
            dec a
            ld [sfx_err], a
            call sfx_errf
            jr .sw
.mu:        ld a, [tr_mute]                 ; (held: the encounter transition, trans.s)
            and a
            call z, mus_update
.sw:        call sw_tick
            call sw_tick
            jp vol_apply

; A = SFX_* (FF2's menu sounds: square 2 written as fix:DB45 / DB2E / DE67 do)
sfx_start:  push af
            xor a
            ld [sfx_req], a
            pop af
            cp SFX_ERR
            jr z, .er
            cp SFX_OK
            ld bc, $0C20                    ; move: $7C, $BA, $20, $20; 12 frames
            ld e, $20
            ld a, $7C
            jr nz, .s
            ld bc, $1040                    ; confirm: $7D, $BA, $40, $10; 16 frames
            ld e, $10
            ld a, $7D
.s:         ld l, $04
            call aw
            ld a, $BA
            ld l, $05
            call sw_w
            ld a, c
            ld l, $06
            call aw2
            ld a, e
            ld l, $07
            call aw2
            ld a, b
            ld [MZ + $E5], a
            ret
.er:        ld a, 1                         ; error: the others silenced, 16 frames of square 2
            ld [MZ + $E5], a
            ld a, $30
            ld l, $00
            call aw
            ld l, $08
            call aw
            ld a, 16
            ld [sfx_err], a
            ret
; a frame of the error sound (fix:DE89); its end: square 2 off (fix:DE7E)
sfx_errf:   jr z, .end
            ld a, $7C
            ld l, $04
            call aw
            ld a, $89
            ld l, $05
            call sw_w
            ld a, $80
            ld l, $06
            call aw2
            xor a
            ld l, $07
            jp aw2
.end:       ld a, $30
            ld l, $04
            call aw
            xor a
            ld [sw_r], a
            ld l, $06
            jp aw2

; square 2's period byte (L = $06 / $07): kept for the sweep, then written
aw2:        push af
            ld a, l
            cp $06
            jr nz, .h
            pop af
            ld [sw_per], a
            jp aw
.h:         pop af
            push af
            and 7
            ld [sw_per + 1], a
            xor a
            ld [sw_mute], a
            pop af
            jp aw
; $4005 = A: the sweep's register (its divider reloaded)
sw_w:       ld [sw_r], a
            and $70
            swap a
            ld [sw_d], a
            ret
; one half-frame clock of square 2's NES sweep (only while a menu sound owns square 2): the
; period - (period >> shift) (negate) or + (period >> shift); below 8 or above $7FF: silent
sw_tick:    ld a, [MZ + $E5]
            and a
            ret z
            ld a, [sw_r]
            bit 7, a
            ret z
            and 7
            ret z
            ld a, [sw_mute]
            and a
            ret nz
            ld a, [sw_d]
            and a
            jr z, .go
            dec a
            ld [sw_d], a
            ret
.go:        ld a, [sw_r]
            and $70
            swap a
            ld [sw_d], a
            ld a, [sw_r]
            and 7
            ld b, a
            ld a, [sw_per]
            ld e, a
            ld a, [sw_per + 1]
            ld d, a
.sh:        srl d
            rr e
            dec b
            jr nz, .sh
            ld a, [sw_per]
            ld l, a
            ld a, [sw_per + 1]
            ld h, a
            ld a, [sw_r]
            bit 3, a
            jr z, .add
            ld a, l                         ; (negate: square 2 subtracts)
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            jr .chk
.add:       add hl, de
.chk:       ld a, h
            cp 8
            jr nc, .mute
            and a
            jr nz, .ok
            ld a, l
            cp 8
            jr c, .mute
.ok:        ld a, l
            ld [sw_per], a
            ld a, h
            ld [sw_per + 1], a
            push hl                         ; the new period to CH2 (no restart)
            ld hl, snd_sh + 6
            ld a, [sw_per]
            ld [hl+], a
            ld a, [sw_per + 1]
            ld [hl], a
            dec hl
            ld c, 1
            call aw.freq
            ld [hl+], a
            ld a, d
            ld [bc], a
            ld [hl], d
            pop hl
            ret
.mute:      ld a, 1
            ld [sw_mute], a
            ld c, 1
            jp sq_silence

; ---- FF2's driver ---------------------------------------------------------------------------
; [ update music ] (0D/9800)
mus_update: xor a
            ld [MZ + $C0], a
            ld [MZ + $C1], a
            ld [MZ + $C2], a
            ld a, [MZ + $E5]                ; a menu sound: its frames counted; at the end
            and a                           ;   square 2 muted
            jr z, .ns
            dec a
            ld [MZ + $E5], a
            jr nz, .ns
            ld a, $30
            ld l, $04
            call aw
            xor a
            ld [sw_r], a
            ld [MW + $1F], a
.ns:        ld a, [MZ + $E0]                ; pending song: bit 7 the saved song back, bit 6
            bit 7, a                        ;   a new one
            jr z, .n7
            call mus_rest
            xor a
            ld [MZ + $E0], a
            ld [MW + $1B], a
            ld [MW + $1F], a
            ld [MW + $23], a
            jr .upd
.n7:        bit 6, a
            jr z, .upd
            and $3F
            ld [MZ + $E0], a
            ld hl, MW + $25
            cp [hl]
            jr z, .same
            call mus_save
            jp mus_init
.same:      cp 9
            jp z, mus_init
            ld a, $30
            ld l, $00
            call aw
            ld l, $04
            call aw
            ld a, $80
            ld l, $08
            call aw
            xor a
            ld [MW + $1B], a
            ld [MW + $1F], a
            ld [MW + $23], a
.upd:       jp mus_chans

; [ init song ] (0D/9867)
mus_init:   ld a, [MZ + $E0]
            ld [MW + $25], a
            add a, a
            ld l, a
            ld h, 0
            ld de, MUS_SONGS - MUS_OFS
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, l                         ; (FF2 keeps the pointer in $C8 / $C9)
            ld [MZ + $C8], a
            ld a, h
            ld [MZ + $C9], a
            ld de, -MUS_OFS
            add hl, de
            ld de, MZ + $B0
            ld b, 6
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            call mus_reset
            xor a
            ld [MZ + $E6], a
            ret

; [ the song's state saved ] (0D/988E): $B0-$C1 and $6F00-$6F25 to $6F26-
mus_save:   ld hl, MZ + $B0
            ld de, MW + $26
            ld b, $12
            call .cp
            ld hl, MW
            ld b, $26
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            ret
; [ the saved song back ] (0D/98A9)
mus_rest:   ld hl, MW + $26
            ld de, MZ + $B0
            ld b, $12
            call mus_save.cp
            ld de, MW
            ld b, $26
            jp mus_save.cp

; (0D/98C4): envelopes off, counters 0, volumes 15, tempo $4B, channels off, registers reset
mus_reset:  ld a, $FF
            ld hl, MZ + $B6
            ld b, 10
.f:         ld [hl+], a
            dec b
            jr nz, .f
            xor a
            ld hl, MW + $06
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld a, $0F
            ld [MW + $04], a
            ld [MW + $05], a
            ld a, $4B
            ld [MW + $00], a
            xor a
            ld l, $15
            call aw
            ld hl, mus_regs0
            ld de, MW + $19
            ld b, 12
.r:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .r
            ret
mus_regs0:  db $30, $08, $00, $00, $30, $08, $00, $00, $80, $00, $00, $00

; [ update music channels ] (0D/990E): the tempo counter, a tick per 75, envelopes, registers
mus_chans:  ld a, [MW + $00]
            ld hl, MW + $06
            add a, [hl]
            ld [hl], a
.t:         ld a, [MW + $06]
            cp $4B
            jr c, .e
            sub $4B
            ld [MW + $06], a
            call mus_ticks
            jr .t
.e:         call mus_envs
            jp mus_apu

; [ decrement tick counters ] (0D/9931)
mus_ticks:  xor a
            ld [MZ + $C5], a
.ch:        ld a, [MZ + $C5]
            add a, a
            ld [MZ + $C6], a
            add a, a
            ld [MZ + $C7], a
            ld a, [MZ + $C6]                ; script pointer
            add a, low(MZ + $B0)
            ld l, a
            ld h, high(MZ + $B0)
            ld a, [hl+]
            ld [MZ + $C3], a
            ld a, [hl]
            ld [MZ + $C4], a
            cp $FF
            jr z, .nx
            call mus_chx
            ld a, [hl]                      ; tick counter
            and a
            jr nz, .dec
            ld e, 0                         ; (E = the script's Y)
            call mus_script
            ld a, [MZ + $C6]
            add a, low(MZ + $B0)
            ld l, a
            ld h, high(MZ + $B0)
            ld a, [MZ + $C3]
            add a, e
            ld [hl+], a
            ld a, [MZ + $C4]
            adc a, 0
            ld [hl], a
.dec:       call mus_chx
            dec [hl]
.nx:        ld a, [MZ + $C5]
            inc a
            ld [MZ + $C5], a
            cp 3
            jr c, .ch
            ret
; HL = $6F07 + channel (its tick counter)
mus_chx:    ld a, [MZ + $C5]
            add a, low(MW + $07)
            ld l, a
            ld h, high(MW + $07)
            ret

; A = the script's byte at Y (E), Y + 1
mus_rd:     push hl
            ld a, [MZ + $C3]
            add a, e
            ld l, a
            ld a, [MZ + $C4]
            adc a, 0
            sub high(MUS_OFS)
            ld h, a
            ld a, [hl]
            inc e
            pop hl
            ret

; [ execute channel script ] (0D/9971)
mus_script: call mus_rd
            cp $E0
            jp c, mus_note
            jr nz, .n0
            call mus_rd                     ; $E0 tempo
            ld [MW + $00], a
            jr mus_script
.n0:        cp $F0
            jr nc, .n1
            and $0F                         ; $E1-$EF volume
            ld b, a
            ld a, [MZ + $C5]
            add a, low(MW + $04)
            ld l, a
            ld h, high(MW + $04)
            ld [hl], b
            jr mus_script
.n1:        cp $F6
            jr nc, .n2
            and $0F                         ; $F0-$F5 octave
            ld b, a
            ld a, [MZ + $C5]
            add a, low(MW + $01)
            ld l, a
            ld h, high(MW + $01)
            ld [hl], b
            jr mus_script
.n2:        jr nz, .n3
            call mus_rd                     ; $F6 envelopes
            ld b, a
            ld a, [MZ + $C7]
            add a, low(MW + $19)
            ld l, a
            ld h, high(MW + $19)
            ld [hl], b
            ld a, [MZ + $C6]
            add a, low(MZ + $B6)
            ld l, a
            ld h, high(MZ + $B6)
            call mus_rd
            ld [hl+], a
            call mus_rd
            ld [hl], a
            ld a, [MZ + $C6]
            add a, low(MZ + $BA)
            ld l, a
            call mus_rd
            ld [hl+], a
            call mus_rd
            ld [hl], a
            jr mus_script
.n3:        cp $FC
            jr nc, .n4
            ld b, a                         ; $F7-$FB loop start
            ld a, [MZ + $C5]
            add a, low(MW + $10)
            ld l, a
            ld h, high(MW + $10)
            ld a, b
            cp $F8
            jr c, .f7
            sub $F6
            ld [hl], a
            jr mus_script
.f7:        call mus_rd
            ld [hl], a
            jr mus_script
.n4:        jr nz, .n5
            call mus_addr                   ; $FC loop end
            ld a, [MZ + $C5]
            add a, low(MW + $10)
            ld l, a
            ld h, high(MW + $10)
            dec [hl]
            jp z, mus_script
            call mus_jump
            jp mus_script
.n5:        cp $FE
            jr nc, .n6
            call mus_addr                   ; $FD jump on the 2nd repeat
            ld a, [MZ + $C5]
            add a, low(MW + $10)
            ld l, a
            ld h, high(MW + $10)
            bit 0, [hl]
            jp z, mus_script
            call mus_jump
            jp mus_script
.n6:        jr nz, mus_end
            call mus_rd                     ; $FE jump (FF2: the low byte through $C8, the high
            ld [MZ + $C8], a                ;   byte straight to $C4; $C9 untouched)
            call mus_rd
            ld [MZ + $C4], a
            ld a, [MZ + $C8]
            ld [MZ + $C3], a
            ld e, 0
            jp mus_script
; the next two bytes -> C8 / C9
mus_addr:   call mus_rd
            ld [MZ + $C8], a
            call mus_rd
            ld [MZ + $C9], a
            ret
mus_jump:   ld a, [MZ + $C8]
            ld [MZ + $C3], a
            ld a, [MZ + $C9]
            ld [MZ + $C4], a
            ld e, 0
            ret

; [ $FF: end of script ] (0D/9ADF)
mus_end:    ld a, [MZ + $C6]
            ld b, $FF
            add a, low(MZ + $B6)
            ld l, a
            ld h, high(MZ + $B6)
            ld [hl], b
            inc l
            ld [hl], b
            ld a, [MZ + $C6]
            add a, low(MZ + $BA)
            ld l, a
            ld [hl], b
            inc l
            ld [hl], b
            ld a, [MZ + $C6]
            add a, low(MZ + $B0)
            ld l, a
            ld [hl], b
            inc l
            ld [hl], b
            ld a, b
            ld [MZ + $C3], a
            ld [MZ + $C4], a
            ld e, 0
            ld a, [MZ + $C5]
            add a, low(MZ + $C0)
            ld l, a
            ld [hl], 1
            ld a, [MZ + $C7]
            ld c, a
            add a, low(MW + $1B)
            ld l, a
            ld h, high(MW + $1B)
            ld [hl], 0
            dec l
            dec l
            ld a, c
            cp 8
            ld a, $F0
            jr nz, .v
            xor a
.v:         ld [hl], a
            ld hl, MZ + $B0                 ; every channel done: the saved song back
            ld b, 6
.a:         ld a, [hl+]
            cp $FF
            ret nz
            dec b
            jr nz, .a
            ld a, $80
            ld [MZ + $E0], a
            ret

; [ $00-$DF: play note ] (0D/99C8)
mus_note:   ld [MZ + $C8], a
            and $0F
            add a, low(MUS_DUR - MUS_OFS)
            ld l, a
            ld a, high(MUS_DUR - MUS_OFS)
            adc a, 0
            ld h, a
            ld b, [hl]
            call mus_chx
            ld [hl], b
            ld a, [MZ + $C8]
            cp $D0
            ret nc                          ; (a rest)
            cp $C0
            jr c, .note
            ld a, [MZ + $C5]                ; $C0-$CF: the note held off (volume 0)
            add a, low(MZ + $C0)
            ld l, a
            ld h, high(MZ + $C0)
            ld [hl], 1
            ld a, [MZ + $C7]
            ld c, a
            add a, low(MW + $1B)
            ld l, a
            ld h, high(MW + $1B)
            ld [hl], 0
            ld a, c
            cp 8
            jr z, .tri
            dec l
            dec l
            ld a, [hl]
            and $F0
            ld [hl], a
            ret
.tri:       ld a, $80
            ld [MW + $21], a
            ret
.note:      ld a, [MZ + $C5]
            ld c, a
            cp 2
            jr nz, .nt
            ld a, $FF
            ld [MW + $21], a
.nt:        xor a                           ; envelope counters and indexes 0
            ld b, a
            ld hl, MW + $13
            add hl, bc
            ld [hl], a
            ld hl, MW + $0A
            add hl, bc
            ld [hl], a
            ld hl, MW + $16
            add hl, bc
            ld [hl], a
            ld hl, MW + $0D
            add hl, bc
            ld [hl], a
            ld hl, MZ + $C0
            add hl, bc
            ld [hl], $0F
            ld hl, MW + $01                 ; octave x 12 + the note's pitch
            add hl, bc
            ld a, [hl]
            ld b, a
            add a, a
            add a, b
            add a, a
            add a, a
            ld b, a
            ld [MZ + $C9], a
            ld a, [MZ + $C8]
            swap a
            and $0F
            add a, b
            add a, a
            add a, low(MUS_FREQ - MUS_OFS)
            ld l, a
            ld a, high(MUS_FREQ - MUS_OFS)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld b, [hl]
            ld c, a
            ld [MZ + $C8], a
            ld a, b
            ld [MZ + $C9], a
            ld a, [MZ + $C7]
            add a, low(MW + $1B)
            ld l, a
            ld h, high(MW + $1B)
            ld [hl], c
            inc l
            ld [hl], b
            ret

; [ update channel envelopes ] (0D/9B22)
mus_envs:   xor a
            ld [MZ + $C5], a
.ch:        ld a, [MZ + $C5]
            add a, a
            ld [MZ + $C6], a
            add a, a
            ld [MZ + $C7], a
            add a, low(MW + $1B)
            ld l, a
            ld h, high(MW + $1B)
            ld a, [hl]
            and a
            jr z, .nx
            ld a, [MZ + $C6]
            add a, low(MZ + $B6)
            ld l, a
            ld h, high(MZ + $B6)
            ld a, [hl+]
            ld [MZ + $C3], a
            ld a, [hl]
            ld [MZ + $C4], a
            call mus_venv
            ld a, [MZ + $C6]
            add a, low(MZ + $BA)
            ld l, a
            ld h, high(MZ + $BA)
            ld a, [hl+]
            ld [MZ + $C3], a
            ld a, [hl]
            ld [MZ + $C4], a
            call mus_penv
.nx:        ld a, [MZ + $C5]
            inc a
            ld [MZ + $C5], a
            cp 3
            jr c, .ch
            ret

; the envelope byte at index [HL] (C3 / C4 + index) -> A
mus_erd:    ld e, [hl]
            jp mus_rd

; [ update volume envelope ] (0D/9B56)
mus_venv:   ld a, [MZ + $C4]
            cp $FF
            ret z
            ld a, [MZ + $C5]
            ld c, a
            ld b, 0
            ld hl, MW + $0A
            add hl, bc
            ld a, [hl]
            and a
            jr nz, .dec
.l:         ld hl, MW + $13
            add hl, bc
            call mus_erd
            ld d, a
            and $F0
            jr nz, .st
            ld a, d                         ; (a jump back by the low nibble; 0: hold)
            and $0F
            jr z, .dec
            ld d, a
            ld [MZ + $C8], a
            ld a, [hl]
            sub d
            ld [hl], a
            jr .l
.st:        swap a
            push hl
            ld hl, MW + $0A
            add hl, bc
            ld [hl], a
            pop hl
            inc [hl]
            ld hl, MW + $04                 ; volume x 16 + the level -> the volume table
            add hl, bc
            ld a, [hl]
            swap a
            and $F0
            ld e, a
            ld a, d
            and $0F
            or e
            add a, low(MUS_VOL - MUS_OFS)
            ld l, a
            ld a, high(MUS_VOL - MUS_OFS)
            adc a, 0
            ld h, a
            ld d, [hl]
            ld a, d
            ld [MZ + $C8], a
            ld a, [MZ + $C7]
            add a, low(MW + $19)
            ld l, a
            ld h, high(MW + $19)
            ld a, [hl]
            and $F0
            or d
            ld [hl], a
            ld hl, MZ + $C0
            add hl, bc
            set 0, [hl]
.dec:       ld hl, MW + $0A
            add hl, bc
            dec [hl]
            ret

; [ update pitch envelope ] (0D/9BB6)
mus_penv:   ld a, [MZ + $C4]
            cp $FF
            ret z
            ld a, [MZ + $C5]
            ld c, a
            ld b, 0
            ld hl, MW + $0D
            add hl, bc
            ld a, [hl]
            and a
            jr nz, .dec
.l:         ld hl, MW + $16
            add hl, bc
            call mus_erd
            ld d, a
            and $F0
            jr nz, .st
            ld a, d
            and $0F
            jr z, .dec
            ld d, a
            ld [MZ + $C8], a
            ld a, [hl]
            sub d
            ld [hl], a
            jr .l
.st:        swap a
            push hl
            ld hl, MW + $0D
            add hl, bc
            ld [hl], a
            pop hl
            inc [hl]
            ld a, [MZ + $C7]
            add a, low(MW + $1B)
            ld l, a
            ld h, high(MW + $1B)
            ld a, d
            and $0F
            ld [MZ + $C8], a
            bit 3, a
            jr nz, .dn
            add a, [hl]                     ; up: + n, unless it carries
            jr c, .dec
            jr .w
.dn:        and 7                           ; down: - n, unless it reaches 0 or below
            ld [MZ + $C8], a
            ld d, a
            ld a, [hl]
            sub d
            jr z, .dec
            jr c, .dec
.w:         ld [hl], a
            ld hl, MZ + $C0
            add hl, bc
            set 2, [hl]
.dec:       ld hl, MW + $0D
            add hl, bc
            dec [hl]
            ret

; [ update apu registers ] (0D/9C1F): channels on, then each channel's flagged registers (square
; 2 left to a menu sound while it plays)
mus_apu:    ld a, $0F
            ld l, $15
            call aw
            ld a, [MZ + $E6]
            ld [MZ + $E7], a
            ld c, 0
.ch:        ld hl, MZ + $E7
            srl [hl]
            jr c, .nx
            ld a, c
            cp 1
            jr nz, .go
            ld a, [MZ + $E5]
            and a
            jr nz, .nx
.go:        ld a, c                         ; L = 4 channel: the register; DE = its value
            add a, a
            add a, a
            ld l, a
            add a, low(MW + $19)
            ld e, a
            ld d, high(MW + $19)
            ld a, c
            add a, low(MZ + $C0)
            ld b, a
            ld b, 4
.r:         push hl
            ld a, c
            add a, low(MZ + $C0)
            ld l, a
            ld h, high(MZ + $C0)
            srl [hl]
            pop hl
            jr nc, .nr
            ld a, [de]
            call aw
.nr:        inc de
            inc l
            dec b
            jr nz, .r
.nx:        inc c
            ld a, c
            cp 3
            jr c, .ch
            ret

; ---- FF1's output layer (tools/gbn/src/snd.s): NES-style registers to the GB channels -------
tri_lens:   db 10, 254, 20, 2, 40, 4, 80, 6, 160, 8, 60, 10, 14, 12, 26, 14     ; the NES length table
            db 12, 16, 24, 18, 48, 20, 96, 22, 192, 24, 72, 26, 16, 28, 32, 30
snd_wave:   db $78, $9A, $BC, $DE, $FF, $ED, $CB, $A9, $87, $65, $43, $21, $00, $12, $34, $56
                                            ; (the triangle from its middle: a restart plays
                                            ;   sample 1 first, 8, next to the DAC's rest level
                                            ;   (7.5): no click at a note's start; owner,
                                            ;   2026-11-24. The NES triangle never jumps)

; L = NES-style register of the engine ($00-$15), A = value, only if changed
awf:        push hl
            ld h, high(snd_sh)
            push af
            ld a, l
            add a, low(snd_sh)
            ld l, a
            pop af
            cp [hl]
            pop hl
            ret z
; the value to the GB channel (keeps A, BC, DE, HL)
aw:         push af
            push bc
            push de
            push hl
            ld e, a
            ld a, l
            add a, low(snd_sh)
            ld c, a
            ld b, high(snd_sh)
            ld a, e
            ld [bc], a
.go:        ld a, l
            cp $00
            jr z, .vol1
            cp $04
            jr z, .vol2
            cp $02
            jr z, .f1l
            cp $03
            jr z, .f1h
            cp $06
            jr z, .f2l
            cp $07
            jr z, .f2h
            cp $08
            jr z, .tlin
            cp $0A
            jr z, .ftl
            cp $0B
            jr z, .fth
            cp $15
            jp z, .en
.x:         pop hl
            pop de
            pop bc
            pop af
            ret
.vol1:      ld hl, $FF11                    ; CH1: duty, volume; restarted when it changed
            ld c, 0
            jr .vol
.vol2:      ld hl, $FF16
            ld c, 1
.vol:       ld a, e                         ; the duty now; the volume a target, applied when
            and $C0                         ;   the tick's writes are done (vol_apply: with
            ld [hl+], a                     ;   the note's restart, if one follows, so the
            ld a, e                         ;   old note never plays at the new volume)
            and $0F                         ; (the NES's 16 steps as they are: FF2's
            ld b, a                         ;   envelopes step 9-7-6-5-4; scaled to 7/8 (FF1's
                                            ;   balance) the steps 4 / 5 and 12 / 13 merged,
                                            ;   the prelude's echo held its tail; owner,
                                            ;   2026-12-03)
            ld a, c
            add a, low(snd_tv)
            ld l, a
            ld h, high(snd_tv)
            ld [hl], b
            jp .x
.f1l:       ld hl, snd_sh + 2
            ld c, 0
            jr .fl
.f1h:       ld hl, snd_sh + 2
            ld c, 0
            jr .fh
.f2l:       ld hl, snd_sh + 6
            ld c, 1
            jr .fl
.f2h:       ld hl, snd_sh + 6
            ld c, 1
            jr .fh
.ftl:       ld hl, snd_sh + $0A
            ld c, 2
            jr .fl
.fth:       ld a, e                         ; (a new note: the length counter loaded, the
            rrca                            ;   linear counter reloaded)
            rrca
            rrca
            and $1F
            add a, low(tri_lens)
            ld l, a
            ld h, high(tri_lens)
            jr nc, .fl2
            inc h
.fl2:       ld a, [hl]
            ld [tri_len], a
            ld a, [snd_sh + 8]
            bit 7, a
            jr nz, .ft1
            ld e, a
            call .tlc
.ft1:       ld hl, snd_sh + $0A
            ld c, 2
            jr .fh
.fl:        call .freq                      ; the period's low byte: NRx3, NRx4 (no restart)
            ld [hl+], a
            ld [hl], d
            ld a, d
            ld [bc], a
            jr .x
.fh:        call .freq                      ; the high byte: restart (the pulses with their
            push af                         ;   current volume in NRx2 first)
            ld a, c
            sub low(snd_fh)
            cp 2
            jr nc, .ft
            and a                           ; (square 1: no hardware sweep; FF1's music
            jr nz, .fs                      ;   never sweeps, and an effect's sweep left
            ldh [$FF10], a                  ;   on bent every later note: owner, 2026-11-23)
            xor a
.fs:        push de
            push hl
            ld l, a                         ; (unmuted: snd_mute bit 0 / 1 = the channel)
            inc a
            cpl
            ld e, a
            ld a, [snd_mute]
            and e
            ld [snd_mute], a
            ld a, l
            add a, low(snd_tv)
            ld l, a
            ld h, high(snd_tv)
            ld e, a
            ld a, [hl]                      ; the target volume (else the current, else 0)
            cp $FF
            jr nz, .fv
            ld a, e
            sub low(snd_tv) - low(snd_cv)
            ld l, a
            ld h, high(snd_cv)
            ld a, [hl]
            cp $FF
            jr nz, .fv
            xor a
.fv:        ld h, a                         ; (the volume: in H, popped below; B is BC's, the
            ld a, e                         ;   frequency shadow's pointer: with the volume in B
            sub low(snd_tv) - low(snd_cv)   ;   the write below went to $0x00-$0FFF, the MBC's
            ld e, a                         ;   RAM enable, and cut cart RAM off mid-save /
            ld d, high(snd_cv)              ;   mid-load while music played; 2026-11-25)
            ld a, h
            ld [de], a
            pop hl
            swap a                          ; (NRx3 first; then NRx2 and the restart back to
            or $08                          ;   back: a write to NRx2 moves a playing
            ld [snd_nr2], a                 ;   channel's level by one until the restart
            pop de                          ;   sets it, so the two come 3 cycles apart)
            pop af
            ld [hl+], a                     ; NRx3
            ld a, d
            ld [bc], a
            or $80
            ld d, a                         ; D = NRx4 with the restart
            ld a, [snd_nr2]
            dec hl
            dec hl
            ld [hl+], a                     ; NRx2
            inc l
            ld [hl], d                      ; NRx4
            jp .x
.ft:        pop af                          ; a new note (the triangle)
            ld [hl+], a
            ld a, d
            ld [bc], a
            ld e, a
            ld a, c                         ; (the pulses: always restarted; they ran into
            sub low(snd_fh)                 ;   the triangle's legato below, and on a plain
            cp 2                            ;   Game Boy with the wave sounding their notes
            jr z, .ftr                      ;   never started: square 2 silent)
            ld a, e
            or $80
            ld [hl], a
            jp .x
.ftr:       ldh a, [is_cgb]                 ; the triangle (a Color: restarted every note; its
            and a                           ;   wave RAM does not suffer, and the ModRetro
            jr nz, .ftc                     ;   Chromatic, an FPGA Color, wants the restart)
            ld a, [tri_on]
            and a
            jr z, .ftg
            ld [hl], e                      ; sounding: the new pitch only, no restart (as the
            jp .x                           ;   NES triangle, which keeps its phase; and a
.ftg:       xor a                           ;   restart while the wave plays corrupts the
            ldh [$FF1A], a                  ;   wave RAM on a plain Game Boy). Stopped: the
            push hl                         ;   wave RAM written again (safe with the DAC off)
            ld hl, snd_wave                 ;   and the note started
            ld c, $30
            ld b, 16
.fw:        ld a, [hl+]
            ldh [c], a
            inc c
            dec b
            jr nz, .fw
            pop hl
            ld a, [tri_dac]
            ldh [$FF1A], a
            and a
            jp z, .x                        ; (DAC off: no note, as before)
            ld [tri_on], a
            ld a, e
            or $80
            ld [hl], a
            jp .x
.ftc:       ld a, e
            or $80
            ld [hl], a
            ld a, [tri_dac]
            ld [tri_on], a
            jp .x
; HL = the period's bytes, C = channel -> A = GB frequency low, D = high; HL = NRx3; BC =
; its high-bits shadow
.freq:      ld a, [hl+]
            ld e, a
            ld a, [hl]
            and 7
            ld d, a
            sla e
            rl d                            ; x 2
            ld hl, S_FREQ
            add hl, de
            ld a, [hl+]
            ld d, [hl]
            push af
            ld a, c
            add a, low(snd_fh)
            ld e, a
            ld b, high(snd_fh)
            ld a, c
            ld hl, snd_nrx3
            add a, l
            ld l, a
            jr nc, .n3
            inc h
.n3:        ld a, [hl]
            ld l, a
            ld h, $FF
            ld c, e
            pop af
            ret
.tlin:      xor a                           ; the triangle: control bit set: on while its
            ld [tri_lc], a                  ;   linear counter value is set; clear: it runs
            bit 7, e                        ;   out after value / 4 frames (FF1 ends a song
            jr nz, .tl1                     ;   with $70: ~0.47 s)
            call .tlc
            jp .x
.tl1:       ld a, e
            and $7F
            ld a, 0
            jr z, .toff
            ld a, $80
.toff:      call nr30_w
            jp .x
.tlc:       ld a, e                         ; (the countdown: the linear counter's (v + 3) / 4
            and $7F                         ;   frames or the length counter's len / 2,
            jr z, .tl0                      ;   whichever runs out first: both count while
            add a, 3                        ;   the control bit is clear)
            srl a
            srl a
            ld e, a
            ld a, [tri_len]
            inc a
            srl a
            jr z, .tl0
            cp e
            jr c, .tls
            ld a, e
.tls:       ld [tri_lc], a
            ld a, $80
            jp nr30_w
.tl0:       jp nr30_w
.en:        bit 0, e                        ; $15: channels off: silent as the NES (volume 0
            jr nz, .e1                      ;   with the DAC on: turning it off moves the
            ld c, 0                         ;   output level, a pop), muted until a new note
            call sq_silence
.e1:        bit 1, e
            jr nz, .e2
            ld c, 1
            call sq_silence
.e2:        bit 2, e
            jp nz, .x
            xor a
            call nr30_w
            jp .x
snd_nrx3:   db $13, $18, $1D
; NR30 = A (the wave channel's DAC): remembered; off also stops the channel (tri_on 0)
nr30_w:     and a                           ; (off while sounding, a Color: when the wave is
            jr nz, .w                       ;   at its middle, read from PCM34, briefly: the
            ld a, [tri_on]                  ;   DAC off jumps to its rest level, 7.5; the NES
            and a                           ;   triangle holds its step instead, no click)
            jr z, .z
            ldh a, [is_cgb]
            and a
            jr z, .z
            push bc
            ld b, 0
.q:         ldh a, [$FF77]
            and $0F
            sub 6
            cp 4
            jr c, .qd
            dec b
            jr nz, .q
.qd:        pop bc
.z:         xor a
.w:         ldh [$FF1A], a
            ld [tri_dac], a
            and a
            ret nz
            ld [tri_on], a
            ret


vol_apply:  ld c, 0
            call .one
            ld c, 1
.one:       ld a, c
            and a
            jr nz, .g
.g:         ld a, c
            inc a
            ld b, a
            ld a, [snd_mute]                ; (silenced by $4015: until a new note)
            and b
            ret nz
            ld a, c
            add a, low(snd_tv)
            ld l, a
            ld h, high(snd_tv)
            ld a, [hl]
            cp $FF
            ret z
            ld b, a                         ; B = the volume asked for
            ld a, l
            sub low(snd_tv) - low(snd_cv)
            ld e, a
            ld d, h                         ; DE = the volume now
            ld a, c
            and a
            ld hl, $FF12
            jr z, .h
            ld hl, $FF17
.h:         ld a, [de]
            cp b
            ret z
            cp $FF
            jr z, .vr                       ; (unknown: set with a restart)
            ld a, [snd_zmb]
            cp 2
            jr z, .vs                       ; (a test build: volumes at note starts only)
            and a
            jr z, .vr                       ; (no zombie mode here: restarts)
            ld a, b
            and a
            jr z, .vr                       ; (to 0: a silent restart)
            ld a, [de]
            push af
            ld a, b
            ld [de], a
            pop af                          ; A = the volume before, B = after
            cp b
            jr c, .up
            sub b                           ; down by A (1-15)
            ld e, a
            ld a, [snd_pair]
            and a
            jr z, .dn15
            ld a, 15                        ; two writes a step: into the unrolled pairs at
            sub e                           ;   4 (15 - steps)
            add a, a
            add a, a
            ld e, a
            ld d, 0
            push hl
            ld hl, .pr
            add hl, de
            ld b, h
            ld c, l
            pop hl
            ld de, $F7F8
            push bc                         ; (the jump target)
            ld a, l                         ; (a Color: right before the writes, in the
            cp $17                          ;   output's low phase)
            ld c, 0
            jr nz, .c0
            inc c
.c0:        call vol_low
            ret
.dn15:      ld a, 16                        ; (no two-write step here: 16 - steps up)
            sub e
            jr .inc
.up:        ld e, a
            ld a, b
            sub e                           ; steps up
.inc:       ld e, a                         ; into the unrolled writes at 15 - steps
            ld a, 15
            sub e
            ld e, a
            ld d, 0
            ld a, l                         ; (a Color: in the output's low phase)
            cp $17
            ld c, 0
            jr nz, .c1
            inc c
.c1:        call vol_low
            ld c, l
            ld hl, .ui
            add hl, de
            ld a, $F8
            jp hl
.ui:        ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ldh [c], a
            ret
.pr:        ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ld [hl], d
            ld [hl], e
            nop
            nop
            ret
.vs:        ld a, b
            ld [de], a
            ret
.vr:        ld a, b                         ; NRx2 = the volume, restart (NRx4), 3 cycles
            ld [de], a                      ;   apart
            ld a, c
            add a, low(snd_fh)
            ld e, a
            ld d, high(snd_fh)
            ld a, [de]
            or $80
            ld d, a
            ld a, b
            swap a
            or $08
            ld [hl+], a
            inc l
            ld [hl], d
            ret
; a Color: wait (briefly) for channel C's output to be 0, so the writes are not heard
vol_low:    ldh a, [is_cgb]
            and a
            ret z
            push bc
            ld a, c
            and a
            ld a, $0F
            jr z, .m
            ld a, $F0
.m:         ld c, a
            ld b, 0
.q:         ldh a, [$FF76]
            and c
            jr z, .x
            dec b
            jr nz, .q
.x:         pop bc
            ret
; pulse C silenced as the NES's $4015 does: volume 0 with the DAC on (turning it off moves the
; output level: a pop), muted until its next note
sq_silence: ld a, c
            and a
            jr nz, .g
.g:         ld a, c
            inc a
            ld b, a
            ld a, [snd_mute]
            or b
            ld [snd_mute], a
            ld a, c
            add a, low(snd_cv)
            ld l, a
            ld h, high(snd_cv)
            ld [hl], 0
            ld a, l
            add a, low(snd_tv) - low(snd_cv)
            ld l, a
            ld [hl], $FF
            ld a, c
            and a
            ld hl, $FF12
            jr z, .h
            ld hl, $FF17
.h:         ld a, c
            add a, low(snd_fh)
            ld e, a
            ld d, high(snd_fh)
            ld a, [de]
            or $80
            ld d, a
            ld a, $08                       ; volume 0, DAC on; the restart 3 cycles after
            ld [hl+], a
            inc l
            ld [hl], d
            ret

; ---- test builds: BC driver ticks at once (MUS_BANK mapped meanwhile)
snd_ticks:  ld a, [rombank]
            push af
            ld a, MUS_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
.l:         push bc
            call mus_update
            pop bc
            dec bc
            ld a, b
            or c
            jr nz, .l
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            ret

; ---- battles: FF2's sound effect A (0-32, 05/BA03), started at the next tick
bsfx_play:  or $40
            ld [fx_req], a
            ret

; FF2's sound effects (05/BA34): two streams, square 2 and the noise, of steps (duration, the
; channel's four registers), $00 n loop count, $FE address loop, $FF the end. Square 2 is left by
; the music for each step's frames ($E5) as with the menus' sounds. (MUS_BANK is mapped.)
fx_tick:    ld a, [fx_req]
            and a
            jr z, .run
            ld b, a
            xor a
            ld [fx_req], a
            ld a, [fx_on]                   ; (05/BA03: the playing one's channels silenced)
            and a
            jr z, .new
            ld a, [fx_p + 1]
            inc a
            call nz, fx_off0
            ld a, [fx_p + 3]
            inc a
            call nz, fx_off1
.new:       ld a, b                         ; (05/BA44: its two streams)
            and $3F
            add a, a
            ld l, a
            ld h, high(S_SFX)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            jr z, .run
            call fx_tr
            ld de, fx_p
            ld b, 2
.ps:        ld a, [hl+]
            ld c, a
            ld a, [hl+]
            push hl
            ld h, a
            ld l, c
            cp $FF
            call nz, fx_tr
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            pop hl
            dec b
            jr nz, .ps
            xor a
            ld [fx_c], a
            ld [fx_c + 1], a
            inc a
            ld [fx_on], a
.run:       ld a, [fx_on]
            and a
            ret z
            xor a
.ch:        ld [fx_ch], a
            add a, a
            add a, low(fx_p)
            ld e, a
            ld d, high(fx_p)
            ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            cp $FF
            jr z, .nx
            ld a, [fx_ch]
            add a, low(fx_c)
            ld c, a
            ld b, high(fx_c)
            ld a, [bc]
            and a
            jr nz, .dec
.rd:        ld a, [hl+]
            cp $FF
            jr z, .end
            cp $FE
            jr z, .loop
            and a
            jr z, .cnt
            ld [bc], a                      ; a step: its frames, its four registers
            push af
            ld a, [fx_ch]
            and a
            jr nz, .nz
            pop af
            ld [MZ + $E5], a
            ld a, [hl+]
            push hl
            ld l, $04
            call aw
            pop hl
            ld a, [hl+]
            call sw_w
            ld a, [hl+]
            push hl
            ld l, $06
            call aw2
            pop hl
            ld a, [hl+]
            push hl
            ld l, $07
            call aw2
            pop hl
            jr .st
.nz:        pop af
            ld a, [hl+]
            ld [fx_nv], a
            inc hl
            ld a, [hl+]
            ld [fx_np], a
            inc hl
            call fx_noise
.st:        ld a, [fx_ch]                   ; (the pointer kept, the step's first frame counted)
            add a, a
            add a, low(fx_p)
            ld e, a
            ld d, high(fx_p)
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            ld a, [fx_ch]
            add a, low(fx_c)
            ld c, a
            ld b, high(fx_c)
.dec:       ld a, [bc]
            dec a
            ld [bc], a
.nx:        ld a, [fx_ch]
            inc a
            cp 2
            jr nz, .ch
            ret
.cnt:       ld a, [fx_ch]                   ; $00 n: the loop count
            add a, low(fx_l)
            ld e, a
            ld d, high(fx_l)
            ld a, [hl+]
            ld [de], a
            jr .rd
.loop:      ld a, [hl+]                     ; $FE address: again while the count lasts
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, [fx_ch]
            add a, low(fx_l)
            ld l, a
            ld h, high(fx_l)
            dec [hl]
            pop hl
            jr z, .rd
            ld h, d
            ld l, e
            call fx_tr
            jr .rd
.end:       ld a, [fx_ch]                   ; $FF: the stream done, its channel silenced; both
            add a, a                        ;   done: the effect over
            add a, low(fx_p)
            ld e, a
            ld d, high(fx_p)
            ld a, $FF
            ld [de], a
            inc de
            ld [de], a
            ld a, [fx_ch]
            and a
            call z, fx_off0
            ld a, [fx_ch]
            and a
            call nz, fx_off1
            ld a, [fx_p + 1]
            inc a
            jr nz, .nx
            ld a, [fx_p + 3]
            inc a
            jr nz, .nx
            ld [fx_on], a
            jr .nx
; HL = a NES address in 05/BB5F-BFFF -> its copy in MUS_BANK
fx_tr:      ld a, l
            sub low($6B5F)
            ld l, a
            ld a, h
            sbc a, high($6B5F)
            ld h, a
            ret
fx_off0:    push hl
            ld a, $30
            ld l, $04
            call aw
            xor a
            call sw_w
            xor a
            ld l, $06
            call aw2
            xor a
            ld l, $07
            call aw2
            pop hl
            ret
fx_off1:    xor a
            ldh [$FF21], a                  ; (NR42 0: the noise's DAC off)
            ret
; the noise from $400C (--LC VVVV: constant volume V, else a decay of period V) and $400E (mode,
; period: S_NZ) on the GB's channel 4, restarted ($400F)
fx_noise:   push hl
            ld a, [fx_nv]
            bit 4, a
            jr z, .env
            and $0F
            swap a
            jr .v
.env:       and $0F                         ; (NES: a step each (V + 1) / 240 s; GB n / 64 s)
            inc a
            srl a
            srl a
            jr nz, .e1
            inc a
.e1:        or $F0
.v:         ldh [$FF21], a
            ld a, [fx_np]
            ld b, a
            and $0F
            add a, low(S_NZ)
            ld l, a
            ld h, high(S_NZ)
            ld a, b
            and $80
            rrca
            rrca
            rrca
            rrca
            or [hl]
            ldh [$FF22], a
            ld a, $80
            ldh [$FF23], a
            pop hl
            ret

; ---- menus: a sound (A = SFX_*), started at the next tick; snd_err: FF2's error sound
sfx_play:   ld [sfx_req], a
            ret
snd_err:    ld a, SFX_ERR
            ld [sfx_req], a
            ret
