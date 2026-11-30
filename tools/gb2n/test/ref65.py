"""Run FF2's own 6502 routines from the user's English NES ROM in py65, as the reference for the native
port's rules (docs/ff2-native.md, method: same results as FF2's code). PRG banks are 16 KB; the
fixed bank 31 sits at $C000; FF2's bank switch (fix:FE1A) is intercepted: A selects the bank at $8000.

    from ref65 import Ref
    r = Ref('build/ff2_en.nes'); r.load(0x6000, save_page); r.call(0x98A2, bank=0, a=member)"""
import sys
from py65.devices.mpu6502 import MPU
from py65.memory import ObservableMemory

HDR, BANK = 16, 0x4000
SENTINEL = 0xFFF0


class Ref:
    def __init__(self, path):
        self.rom = open(path, 'rb').read()
        self.mem = bytearray(0x10000)
        self.mem[0xC000:0x10000] = self.bank(31)
        self.mpu = MPU(memory=self.mem)
        self.cur = None

    def bank(self, n):
        return self.rom[HDR + n * BANK:HDR + (n + 1) * BANK]

    def map(self, n):
        self.cur = n
        self.mem[0x8000:0xC000] = self.bank(n)

    def load(self, addr, data):
        self.mem[addr:addr + len(data)] = data

    def call(self, pc, bank=0, a=0, x=0, y=0, limit=2000000):
        self.map(bank)
        m = self.mpu
        self.mem[0x01FF] = (SENTINEL - 1) >> 8
        self.mem[0x01FE] = (SENTINEL - 1) & 0xFF
        m.sp = 0xFD; m.pc = pc; m.a = a; m.x = x; m.y = y
        n = 0
        while m.pc != SENTINEL:
            if m.pc == 0xFE1A:                       # FF2's bank switch: A = bank; RTS
                self.map(m.a & 0x3F)
                lo = self.mem[0x100 + ((m.sp + 1) & 0xFF)]; hi = self.mem[0x100 + ((m.sp + 2) & 0xFF)]
                m.sp = (m.sp + 2) & 0xFF
                m.pc = ((hi << 8) | lo) + 1
                continue
            m.step(); n += 1
            if n > limit: raise RuntimeError('no return from %04X' % pc)
        return n
