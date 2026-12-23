"""Drive a running game (tools/gbc) for text checks: open any message by its id."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '../gbc'))
from gbemu import GB, sheet
class Z(GB):
    def __init__(s, rom, **k):
        super().__init__(rom, **k); d = s.rom
        # showText: `ld l,$00/ld e,$00/ld a,(wFlags)/or l` ... `ld bc,textThread/ld a,$f0/jp threadStart`
        k = d.find(bytes.fromhex('2e001e00fa')); assert 0 < k < 0x4000
        s.wflags = d[k + 5] | d[k + 6] << 8; s.wact = s.wflags - 0x0E
        k2 = d.find(b'\x01', k + 30)
        while not (d[k2 + 3] == 0x3E and d[k2 + 4] == 0xF0): k2 = d.find(b'\x01', k2 + 1)
        s.thread = d[k2 + 1] | d[k2 + 2] << 8; ts = d[k2 + 6] | d[k2 + 7] << 8
        t = d.find(b'\x21', ts); s.tinit = d[t + 1] | d[t + 2] << 8
    def show(s, tid, flags=0, kind=0):
        """what showText does, from outside: tid = group*256+index"""
        w = s.wram; a = s.w(s.wact); g = tid >> 8
        s.wait_idle()
        w[s.w(s.wflags)] = flags
        for i, v in enumerate((None, kind, tid & 255, g, g, 0xFF, 2, 0x98)):
            if v is not None: w[a + i] = v
        for i in range(8): w[0x2F0 + i] = s.rom[s.tinit + 0xF0 + i]
        w[0x2F4] = s.thread & 255; w[0x2F5] = s.thread >> 8; w[a] = 1
    def busy(s): return s.wram[s.w(s.wact)] != 0
    def wait_idle(s, n=600):
        for _ in range(n):
            if not s.busy(): return
            s.run(1)
    def vars(s, a): return s.wram[0x7000 + a - 0xD000]
    def state(s): return s.vars(0xD0C0)
    def play(s, tid, limit=4000, shots=None, **k):
        """show tid, press A whenever the box waits for a key; one picture per wait.
        -> list of images, list of frame counts between presses"""
        s.show(tid, **k); im = []; t = 0; times = []; s.run(3)
        while s.busy() and limit > 0:
            s.run(1); t += 1; limit -= 1
            st = s.waiting()
            if st:
                s.run(2); im.append(s.img()); times.append(t); t = 0
                s.run(2, 'a'); s.run(2)
        return im, times
    def waiting(s):
        """state 5 = both lines full; state 2/4/a with a finished line and the stop flag; 0F = end"""
        st = s.state(); f = s.vars(0xD0C1)
        if st in (5, 0x0F): return True
        if st in (2, 4, 0x0A) and f & 2:
            e = s.vars(0xD0D0); return e >= 16 or s.wram[0x7400 + e] == 0
        return False
