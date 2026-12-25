; ---- Sonic Pocket Adventure for Game Boy Color: the link cable (the Duel Room; link.c does it by the NGPC's serial
; port), bank LINKB. The clock's console sends a byte from the timer's interrupt every 2.4 ms, the other answers from
; the serial one; both at once a packet each way every 7 bytes: LK_SYNC, the tag, 4 bytes of data, a sum. A packet not
; whole is dropped; the newest whole one counts. The interrupts' routine runs in WRAM 5 (LKR; lk_int).
; The tag: bits 0-4 the meeting's number, bit 6 the other's value for it is here, bit 7 the value is given for good.
; A meeting (lk_begin, lk_show / lk_give, lk_poll): each side shows values that change, then gives one and waits for the
; other's of the same number; it is over when the other has ours too, or has gone on to the next one.
LKW        = 5                      ; (the levels, the boards never use it; the rooms' menus' programs end below)
LKR        = $DE00
LK_SYNC    = $C3
LK_SUM     = $A5
LK_CALL    = $A6                    ; (lk_find: the clock's side's call; the listener's answer)
LK_HERE    = $5A
LK_OFF     = 90                     ; frames without a packet: the cable is out
LKV        = LKR + $100             ; its variables (one page)
lk_rs      = LKV + 0                ; (a byte dropped)
lk_rb      = LKV + 1                ; the packet coming in (7)
lk_in      = LKV + 8                ; the newest whole one: the tag, 4 bytes
lk_got     = LKV + 13               ;   it is new
lk_ri      = LKV + 14               ; the next byte's place (low)
lk_ti      = LKV + 15               ; the next one to send
lk_tb      = LKV + 16               ; the packet going out (7: the sync first)
lk_out     = LKV + 23               ; ours: the tag, 4 bytes
lk_his     = LKV + 28               ; the other's newest value of this meeting (4)
lk_have    = LKV + 32               ;   it is here
lk_vc      = LKV + 33               ; the V-Blank count at the last look
lk_age     = LKV + 34               ; frames since the last whole packet
lk_rnd     = LKV + 35               ; (lk_find: a random number)
lk_ok      = LKV + 36               ; the other has ours too
lk_tg      = LKV + 37               ; (the packet's tag)
lk_mine    = LKV + 38               ; (a menu's: our choice, $FF none)

#if T_LINK
section bank 0, $0050                       ; the timer (the clock's side), the serial port
            jp lk_int
section bank 0, $0058
            jp lk_int
section bank 0, $0000
lk_int:     push af                         ; (the line interrupt may come in: the lines' colours keep their time; the
            ldh a, [rSVBK]                  ;   V-Blank waits: it may put this stack away, game.s co_susp)
            push af
            ld a, LKW
            ldh [rSVBK], a
            ldh a, [rIE]
            push af
            and 2
            ldh [rIE], a
            ei
            call LKR
            di
            pop af
            ldh [rIE], a
            jp cd_xs
#endif
section bank LINKB, LINK_AT
; ---- the interrupts' routine (copied to LKR; HL, BC kept here, A and the WRAM bank by lk_int)
lk_ram:     ldh a, [rSC]                    ; (the clock's: the last byte not over yet)
            rlca
            ret c
            push hl
            push bc
            ldh a, [rSB]
            ld b, a
            ld h, high(LKV)
            ld a, [lk_ri]
            ld l, a
            cp low(lk_rb)
            jr nz, .r1
            ld a, b
            cp LK_SYNC                      ; (its first byte: waited for)
            jr nz, .t
.r1:        ld [hl], b
            inc l
            ld a, l
            cp low(lk_rb) + 7
            jr nz, .r2
            ld l, low(lk_rb) + 1
            xor a
            add a, [hl]
            inc l
            add a, [hl]
            inc l
            add a, [hl]
            inc l
            add a, [hl]
            inc l
            add a, [hl]
            inc l
            add a, [hl]
            cp LK_SUM
            ld a, low(lk_rs)                ; (not whole: a byte dropped, so that a sync among the data is left)
            jr nz, .r2
            dec l                           ; (from the end: the tag last)
            ld b, [hl]
            dec l
            ld c, [hl]
            ld l, low(lk_in) + 4
            ld [hl], b
            dec l
            ld [hl], c
            ld l, low(lk_rb) + 3
            ld b, [hl]
            dec l
            ld c, [hl]
            dec l
            ld a, [hl]
            ld l, low(lk_in) + 2
            ld [hl], b
            dec l
            ld [hl], c
            dec l
            ld [hl], a
            ld l, low(lk_got)
            ld [hl], 1
            ld a, low(lk_rb)
.r2:        ld [lk_ri], a
.t:         ld l, low(lk_ti)
            ld a, [hl]
            ld l, a
            cp low(lk_tb)
            jr nz, .t1
            ld l, low(lk_out)               ; the next packet: ours as they are now
            ld a, [hl+]
            ld b, [hl]
            ld l, low(lk_tb) + 1
            ld [hl+], a
            ld [hl], b
            add a, b
            ld c, a
            ld l, low(lk_out) + 2
            ld a, [hl+]
            ld b, [hl]
            ld l, low(lk_tb) + 3
            ld [hl+], a
            ld [hl], b
            add a, b
            add a, c
            ld c, a
            ld a, [lk_out + 4]
            ld l, low(lk_tb) + 5
            ld [hl+], a
            add a, c
            cpl
            add a, LK_SUM + 1
            ld [hl], a
            ld l, low(lk_tb)
.t1:        ld a, [hl+]
            ldh [rSB], a
            ld a, l
            cp low(lk_tb) + 7
            jr nz, .t2
            ld a, low(lk_tb)
.t2:        ld [lk_ti], a
lk_rsc:     ld a, $80                       ; ($81: the clock's)
            ldh [rSC], a
            pop bc
            pop hl
            ret
lk_ram_end:

; ---- far calls (the WRAM bank kept)
; the link off: no interrupts, no variables
lk_stop:    di
            xor a
            ld [lk_on], a
            ldh [rSC], a
            ldh a, [rIE]
            and 3
            ldh [rIE], a
            reti
; the variables, the routine; no role yet
lk_ini:     ldh a, [rSVBK]
            push af
            ld a, LKW
            ldh [rSVBK], a
            ld hl, LKV
            ld bc, $60
            call memclr
            ld hl, lk_ram
            ld de, LKR
            ld bc, lk_ram_end - lk_ram
            call memcpy
            ld a, low(lk_rb)
            ld [lk_ri], a
            ld a, low(lk_tb)
            ld [lk_ti], a
            ld a, LK_SYNC
            ld [lk_tb], a
            ldh a, [rDIV]
            ld [lk_rnd], a
            pop af
            ldh [rSVBK], a
; listening: the other's clock, our answer ready
lk_lis:     ld a, LK_HERE
            ldh [rSB], a
            ld a, $80
            ldh [rSC], a
            ret
; a frame of looking for the other: it called: we follow its clock; else now and then (at random: two calls at once are
; lost) a call of our own, answered: ours is the clock. -> carry: found (the packets go)
lk_find:    ldh a, [rSVBK]
            push af
            ld a, LKW
            ldh [rSVBK], a
            call .f
            pop bc
            ld a, b
            ldh [rSVBK], a
            ret
.f:         ldh a, [rSC]
            rlca
            jr c, .c
            ldh a, [rSB]                    ; a byte came
            cp LK_CALL
            ld b, 8
            jr z, lk_role
            cp LK_SYNC                      ; (its packets already: the call missed)
            jr z, lk_role
            call lk_lis
            and a
            ret
.c:         ld hl, lk_rnd                   ; (x 5 + the clock's divider)
            ld a, [hl]
            add a, a
            add a, a
            add a, [hl]
            ld b, a
            ldh a, [rDIV]
            add a, b
            inc a
            ld [hl], a
            and $70
            ret nz                          ; (one in 8)
            di
            ld a, LK_CALL
            ldh [rSB], a
            ld a, $81
            ldh [rSC], a
.w:         ldh a, [rSC]
            rlca
            jr c, .w
            ei
            ldh a, [rSB]
            cp LK_HERE
            ld b, 4
            jr z, .m
            call lk_lis
            and a
            ret
.m:         ld b, 4                         ; (the other looks once a frame: time for it)
.m1:        push bc
            call wait_chg
            pop bc
            dec b
            jr nz, .m1
            ld b, 4
; the role B (its interrupt's bit: 4 the clock's, 8 not)
lk_role:    di
            ld a, b
            cp 4
            ld a, $80
            jr nz, .s
            inc a
.s:         ld [LKR + lk_rsc - lk_ram + 1], a
            ldh a, [vbl_cnt]
            ld [lk_vc], a
            xor a
            ld [lk_age], a
            ld a, b
            ld [lk_on], a
            cp 4
            jr nz, .n
            ld a, 256 - 20                  ; (4096 Hz x 2: 2.44 ms)
            ldh [rTMA], a
            ldh [rTIMA], a
            ld a, 4
            ldh [rTAC], a
            jr .e
.n:         ld a, LK_SYNC                   ; (the first answer)
            ldh [rSB], a
            ld a, low(lk_tb) + 1
            ld [lk_ti], a
            ld a, $80
            ldh [rSC], a
.e:         ldh a, [rIF]
            and 3
            ldh [rIF], a
            ldh a, [rIE]
            or b
            ldh [rIE], a
            ei
            scf
            ret

; ---- a meeting (LKW mapped; the values: B, C, D, E). The next one begins, no value given yet; ours so far: 0
lk_begin:   di
            ld hl, lk_out
            ld a, [hl]
            inc a
            and $1F
            ld [hl+], a
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld [lk_have], a
            ld [lk_ok], a
            reti
; ours as it stands (the play's), or given for good
lk_show:    di
            ld hl, lk_out + 1
            jr lk_put
lk_give:    di
            ld hl, lk_out
            set 7, [hl]
            inc hl
lk_put:     ld a, b
            ld [hl+], a
            ld a, c
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld [hl], e
            reti
; what has come (once a frame or a step): A bit 0: the other's value given (lk_his), bit 1: the meeting over (both have
; both); carry: no packet for LK_OFF frames
lk_poll:    ldh a, [vbl_cnt]
            ld hl, lk_vc
            ld b, [hl]
            ld [hl], a
            sub b
            ld b, a                         ; (frames since the last look)
            di
            ld hl, lk_got
            ld a, [hl]
            ld [hl], 0
            and a
            jr z, .no
            ld hl, lk_in
            ld a, [hl+]
            ld [lk_tg], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld e, a
            ld b, [hl]
            ei
            xor a
            ld [lk_age], a
            ld a, [lk_tg]
            ld hl, lk_out
            xor [hl]
            and $1F
            jr nz, .nx
            ld hl, lk_his
            ld a, c
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld [hl], b
            ld a, [lk_tg]
            bit 7, a
            jr z, .d
            ld hl, lk_out
            set 6, [hl]
            ld hl, lk_have
            ld [hl], 1
            bit 6, a
            jr z, .d
            jr .ok
.nx:        ld a, [hl]                      ; (the other in the next meeting: this one's over for it)
            inc a
            ld hl, lk_tg
            xor [hl]
            and $1F
            jr nz, .d
.ok:        ld a, 1
            ld [lk_ok], a
.d:         ld a, [lk_have]
            and a
            ret z
            ld b, a
            ld a, [lk_out]
            rlca
            ld a, b
            ret nc                          ; (carry clear)
            ld a, [lk_ok]
            add a, a
            or b
            ret
.no:        ei                              ; nothing new
            ld hl, lk_age
            ld a, [hl]
            add a, b
            jr nc, .a
            ld a, $FF
.a:         ld [hl], a
            cp LK_OFF
            ccf
            ret c
            cp 8                            ; (the other's clock: a byte missed: waiting for the next one again)
            jr c, .d
            ld a, [lk_on]
            cp 8
            jr nz, .d
            ld a, $80
            ldh [rSC], a
            jr .d

; ---- far calls: a menu's choice shared (Comm_SyncChoice): lkm_new, then each step lkm_step with B: ours, $FF none yet;
; -> A: the one agreed on (the first made; two at once: the lower), $FF not yet
lkm_new:    ldh a, [rSVBK]
            push af
            ld a, LKW
            ldh [rSVBK], a
            call lk_begin
            ld a, $FF
            ld [lk_mine], a
            jr lkm_x
lkm_step:   ldh a, [rSVBK]
            push af
            ld a, LKW
            ldh [rSVBK], a
            ld a, b                         ; (none, or given already)
            inc a
            jr z, .p
            ld a, [lk_mine]
            inc a
            jr nz, .p
            ld a, b
            call lkm_g
.p:         call lk_poll
            jp c, du_lost
            ld c, a
            rra
            ld a, $FF
            jr nc, lkm_r
            ld a, [lk_mine]                 ; (the other's: ours too)
            inc a
            jr nz, .m
            push bc
            ld a, [lk_his]
            call lkm_g
            pop bc
.m:         bit 1, c
            ld a, $FF
            jr z, lkm_r
            ld a, [lk_mine]
            ld b, a
            ld a, [lk_his]
            cp b
            jr c, lkm_r
            ld a, b
lkm_r:      ld b, a
            pop af
            ldh [rSVBK], a
            ld a, b
            ret
; both to say so (a screen left with A): -> A: 0 not yet
lkm_meet:   ldh a, [rSVBK]
            push af
            ld a, LKW
            ldh [rSVBK], a
            ld a, [lk_mine]
            inc a
            call z, lkm_g                   ; (A: 0)
            call lk_poll
            jp c, du_lost
            and 2
            jr lkm_r
lkm_x:      pop af
            ldh [rSVBK], a
            ret
lkm_g:      ld [lk_mine], a
            ld b, a
            ld c, 0
            ld d, c
            ld e, c
            jp lk_give
link_end:
