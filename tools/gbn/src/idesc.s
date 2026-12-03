; FF1 native engine: item descriptions on SELECT (owner, 2026-12-03: 'Pressing Select on an item (even in
; shops!) should show text that describes what that item does'). Our own code and text (tools/gbn/itemdesc.py,
; ROM banks IDESC_BANK / IDESC_BANK2: 3 bytes a name index at $4000 = bank, address; bank 0: none).
;
; id_sel (bank 2): DE = the item's name index (FF1's name codes 0-255; Dawn of Souls' consumables 256 + k).
; The screen's lower half (rows 9-17 of the map copy and its colours), the gradient's window list and the
; sprites are kept in cart RAM bank 3 (on only around each copy: Lot Check), the sprites over rows 9-17
; hidden; a window (0,9,20,9) shows the item's icon and name, the text typed below it (the game's typing
; speed); A, B or SELECT closes it and everything is put back as it was. No description: the error sound.

ID_RAM     = $A000          ; cart RAM bank 3: the map rows, their colours, the window list, the sprites
ID_MAP     = ID_RAM
ID_ATR     = ID_RAM + 9 * 32
ID_GRW     = ID_RAM + 18 * 32
ID_GRN     = ID_GRW + 64
ID_OAM     = ID_GRW + 80

section wram, $DBB7                         ; (free fixed RAM: 5 bytes)
id_bk:      ds 1                            ; the text's bank, address
id_ad:      ds 2

section bank 2, $7E60                       ; (free space)
; ---- the item under the hand on each screen -> its name index
; the shops' list: sh_list[sh_cur] (an item shop's C_CONS + k: Dawn of Souls' consumable k; a magic shop's
; spells have none: the error sound)
id_shop:    ld a, [sh_cur]
            ld e, a
            ld d, 0
            ld hl, sh_list
            add hl, de
            ld a, [sh_type]
            cp 6
            ld a, [hl]
            ld e, a
            jr z, id_item
            jr id_sel
; Equip screen: slot byte A of kind eqm_ft (0 weapons) -> its name code
id_slot:    and $7F
            jp z, sfx_err                   ; (an empty slot)
            ld b, a
            ld a, [eqm_ft]
            and a
            ld a, b
            call gcodez
            ld e, a
            ld d, 0
            jr id_sel
; Equip screen, the slot view: the slot under the hand (on Optimize / Packs: the packs, as before)
eqm_sel:    ld a, [eqm_ot]
            and a
            jr z, .s
            pop hl
            jp eqm_pk
.s:         ld a, [eqm_t]
            ld [eqm_ft], a
            ld e, a
            ld d, 0
            ld hl, eqm_rows
            add hl, de
            ld a, [hl]
            cp $FE
            jp nc, sfx_err                  ; (empty)
            ld [eqm_fj], a
            call eqm_slotj
            ld a, [hl]
            jr id_slot
; the list view: the entry under the hand (Remove: the error sound)
eqm_lsel:   call eqm_entry
            cp $FF
            jp z, sfx_err
            ld b, a
            ld a, [eqm_t]
            ld [eqm_ft], a
            ld a, b
            call eqm_mslot
            ld a, [hl]
            jr id_slot
; Items screen: code A (FF1's 1-27; C_CONS + k)
id_item:    ld e, a
            ld d, 0
            cp C_CONS
            jr c, id_sel
            sub C_CONS
            ld e, a
            inc d
; DE = name index: its description over the screen, back when closed
id_sel:     push de
            ld a, PG_BANK
            ld hl, id_open9
            call bank_call
            pop de
            jp c, sfx_err                   ; (none)
            ld hl, mtxt
            call pen_type
            ld a, PG_BANK
            ld hl, id_wait9
            jp bank_call

section bank 110, $5D00                     ; (free space)
id_open9:   push de
            ld h, d
            ld l, e
            add hl, hl
            add hl, de                      ; 3 x index
            ld de, $4000
            add hl, de
            ld de, scr_buf
            ld bc, 3
            ld a, IDESC_BANK
            call far_copy
            pop de
            ld a, [scr_buf]
            and a
            scf
            ret z
            ld [id_bk], a
            ld a, [scr_buf + 1]
            ld [id_ad], a
            ld a, [scr_buf + 2]
            ld [id_ad + 1], a
            push de
            call id_ram3                    ; the lower half, the window list, the sprites kept
            ld hl, smap + 9 * 32
            ld de, ID_MAP
            ld bc, 9 * 32
            call memcpy
            ld hl, sattr + 9 * 32
            ld de, ID_ATR
            ld bc, 9 * 32
            call memcpy
            ld hl, gr_win
            ld de, ID_GRW
            ld bc, 64
            call memcpy
            ld a, [gr_wn]
            ld [ID_GRN], a
            ld hl, oam_buf
            ld de, ID_OAM
            ld bc, 160
            call memcpy
            call id_ram0
            ld hl, oam_buf                  ; the sprites over rows 9-17 hidden (8 x 8: OAM y 81 on)
            ld b, 40
.o:         ld a, [hl]
            cp 81
            jr c, .on
            ld [hl], 0
.on:        ld a, l
            add a, 4
            ld l, a
            dec b
            jr nz, .o
            ld bc, $0009                    ; the window, the item's icon and name on its first line
            ld de, $1409
            call scr_win
            ld bc, $010A
            call pen_at
            pop hl
            call pen_inx
            ld a, [id_ad]                   ; the text -> mtxt, the pen on the second line
            ld l, a
            ld a, [id_ad + 1]
            ld h, a
            ld de, mtxt
            ld bc, 160
            ld a, [id_bk]
            call far_copy
            ld bc, $010B
            call pen_at
            call scr_upd
            and a
            ret

; closed by A, B or SELECT; the screen put back
id_wait9:   call scr_frame
            ldh a, [pad_new]
            and 7
            jr z, id_wait9
            call id_ram3
            ld hl, ID_MAP
            ld de, smap + 9 * 32
            ld bc, 9 * 32
            call memcpy
            ld hl, ID_ATR
            ld de, sattr + 9 * 32
            ld bc, 9 * 32
            call memcpy
            ld hl, ID_GRW
            ld de, gr_win
            ld bc, 64
            call memcpy
            ld a, [ID_GRN]
            ld [gr_wn], a
            ld hl, ID_OAM
            ld de, oam_buf
            ld bc, 160
            call memcpy
            call id_ram0
            ld a, 1                         ; (the gradient for the windows as they were)
            ld [gr_dirty], a
            jp scr_upd

; cart RAM on, bank 3 / bank 0, off
id_ram3:    ld a, $0A
            ld [$0000], a
            ld a, 3
            ld [$4000], a
            ret
id_ram0:    xor a
            ld [$4000], a
            ld [$0000], a
            ret
