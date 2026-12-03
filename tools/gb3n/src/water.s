; ---- water.s (bank 0's free space): the world maps' and the towns' moving water (owner, 2026-11-28 /
; 2026-12-03: FF1's logic; towns: twater.py, a town's tables in its entry's bytes 14 / 15),
; coastlines too; tables: water.py, banks WATER_BANK-). wa_vbl is the main loop's frame wait: on a
; world map (0-3) with the picture on, one water step a frame: a new sea step every 4 frames (lists
; from the step before), the rivers' 2 frames later when theirs changes; a list goes to VRAM bank 0
; inside the V-Blank (lines 144-151, a record at a time), the rest the next frame. A map's load
; (wa_vcopy: its tiles back as drawn) asks for the full list of the current step: the water keeps
; its step through battles, menus and loads.
section bank 0, $3EC0
wa_vbl:     call wait_vbl
            ld a, 1                         ; (the field's tables are WRAM bank 1: whatever a
            ldh [rSVBK], a                  ;   screen before left, the main loop runs with it)
            ldh a, [is_world]
            and a
            jp z, wa_town
            ld a, [cur_world]
            cp 4
            ret nc
            ldh a, [rLCDC]
            add a, a
            ret nc
            ld a, [rom_bank]
            push af
            ldh a, [wa_hi]                  ; (a list under way: on with it; else the next)
            and a
            jr nz, wa_vcp
            ld a, CODE13                    ; (wsel.s)
            ld hl, wa_sel
            call far_call
wa_vcp:     call wa_cp
            pop af
            ld [MBC5_BANKL], a
            ret

section bank 0, $3E40                       ; (free: the generated stubs end below, bank0_end)
wa_vcopy:   push af
            xor a
            ldh [wa_ok], a
            ldh [wa_hi], a
            pop af
            jp vcopy
wa_town:    ld a, [M_ENT + 14]              ; a town with water (its tables' bank: twater.py; wsel.s
            and a                           ;   wt_sel)
            ret z
            ldh a, [rLCDC]
            add a, a
            ret nc
            ldh a, [wa_hi]                  ; (a step staged, not sent yet: reflv.s tw_vbl)
            and a
            ret nz
            ld a, [rom_bank]
            push af
            ld a, CODE13
            ld hl, wt_sel
            call far_call
            pop af
            ld [MBC5_BANKL], a
            ret

section bank 0, $3F80
; the list under way to VRAM bank 0, a record at a time while the V-Blank lasts (lines 144-151)
wa_cp:      ldh a, [wa_hi]
            and a
            ret z
            ld h, a
            xor a
            ldh [rVBK], a
            ldh a, [wa_bk]
            ld [MBC5_BANKL], a
            ldh a, [wa_lo]
            ld l, a
.r:         ldh a, [rLY]
            cp 144
            jr c, .sv
            cp 152
            jr nc, .sv
            di
            ld a, [hl+]                     ; a record: the address (bit 0: 16 bytes, else 8)
            ld e, a
            ld a, [hl+]
            ld d, a
            or e
            jr z, .dn
            ld b, 8
            bit 0, e
            jr z, .c
            dec e
            ld b, 16
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ei
            jr .r
.dn:        ei
            ldh [wa_hi], a
            ret
.sv:        ld a, l
            ldh [wa_lo], a
            ld a, h
            ldh [wa_hi], a
            ret

; ---- (text.s wait_keys) any button after all were released, B held (the dash) apart (owner,
; 2026-11-28: holding B must not eat A presses): then a button newly pressed
wk_new:     call wait_vbl
            call read_pad
            ldh a, [pad]
            and $FD
            jr nz, wk_new
            ldh a, [pad]
.w:         ld [pad_old], a
            call wait_vbl
            call read_pad
            ld a, [pad_old]
            cpl
            ld b, a
            ldh a, [pad]
            and b
            ldh a, [pad]
            jr z, .w
            ld [pad_old], a
            ret
; (main.s vcopy) until a V-Blank has room for its next copy (64 blocks at most): begun by line 147 (up to
; 64 blocks, 14 a line: ends inside the V-Blank even after a long handler - Lot Check), by line 150 for
; 16 or fewer; at once in this V-Blank if it still has that room (the field's people, 16 blocks each,
; took a V-Blank apiece at every menu close)
vc_win:     ld a, [vc_left]                 ; (lines 144-149 for a big copy - at most 64 blocks, about
            dec a                           ;   2.3 lines at double speed - and 144-150 for up to 16:
            cp 16                           ;   with 144-147 the battle, whose V-Blank returns at 147,
            ld b, 6                         ;   missed it whenever a line more was taken)
            jr nc, .c
            ld b, 7
.c:         ldh a, [rLY]
            sub 144
            cp b
            ret c
            call wait_vbl
            jr .c
