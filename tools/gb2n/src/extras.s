; FF2 native engine: Extras (bank 1). Our own code, the approved mock-up's Extras with FF1's extras:
; the Sound Test (FF2's 31 songs from the user's ROM through the native driver, src/snd.s), the
; Bestiary and the Arena (with the battle); settings live in Config only. Up / down choose, A, B back.
; Two more once earned: Codes (the Sound Test code: gil / growth multipliers, no encounters) and
; Rewards (every monster met: the Boss Rush, gold windows, a Ribbon). The menus' code is in the
; Bestiary's bank (src/best.s, after the Bestiary).

EX_SONGS   = 31
EX_ITEMS   = 3

section wram, $D6E0
ex_song:    ds 1            ; the song under the hand (kept)
ex_k:       ds 1            ; the item under the hand (kept)

section wram, $C2F0
ex_hist:    ds 8            ; the last eight songs played (the code)
ex_n:       ds 1            ; items shown
ex_ids:     ds 5            ; their ids (0 Sound Test, 1 Bestiary, 2 Arena, 3 Codes, 4 Rewards)
ex_r:       ds 1            ; a page's row under the hand
ex_msg:     ds 1            ; the Sound Test: the code just found / the Boss Rush's outcome

section wram, $D7F5
ex_t:       ds 3            ; the Boss Rush's time (frames)
ex_f:       ds 2            ; frames at a battle's start
ex_i:       ds 1            ; the Boss Rush's battle
rw_n:       ds 1            ; Rewards: rows shown
rw_ids:     ds 3

section bank 1, $7E80
extras_run: call fcall
            db BEST_BANK
            dw ex_main
            ret
