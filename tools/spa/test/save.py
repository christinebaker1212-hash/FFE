"""Sonic Pocket Adventure (GBC port) tests: the save (src/save.s). A new cart, a damaged copy put right from the other,
both damaged (the message, erased on A), an act's end saved, the title's CONTINUE. save.py [ROM [PICTURE]]"""
import struct
import sys

from emu import Emu, ram

ROM = sys.argv[1] if len(sys.argv) > 1 else '/home/user/FFE/build/spa.gbc'
LEN = 0xD00


def whole(e, o):
    d = e.c(o, LEN + 2)
    return d[:4] == b'SPA1' and (sum(d[:LEN]) + 0x5350) & 0xFFFF == struct.unpack_from('<H', d, LEN)[0]


def reset(e):
    e.f(2, 'abst')
    e.f(60)


def check(name, ok):
    print('ok  ' if ok else 'BAD ', name)
    return ok


R = ram(ROM)
e = Emu(ROM)
e.f(400)
a, b = e.c(0, LEN + 2), e.c(0x1000, LEN + 2)
check('a new save, both copies', whole(e, 0) and a == b)
check('its fields', a[4:12] == bytes([0, 0xFF, 0, 1, 3, 1, 1, 0]) and a[0x20:0x24].hex() == '99590900' and
      a[0x100:0x160] == b'\xff' * 96 and a[0x200:0x214] == b'SEGA' + bytes(12) + bytes([0x99, 0x59, 9, 0]))
e.C(4, '05')
e.f(200)
reset(e)
check('A damaged: from B', whole(e, 0) and e.c(0, LEN + 2) == b)
e.C(0x1004, '05')
reset(e)
check('B damaged: from A', whole(e, 0x1000) and e.c(0x1000, LEN + 2) == a)
e.C(4, '05')
e.C(0x1004, '05')
reset(e)
if len(sys.argv) > 2:                              # (the message's picture)
    e.shot(sys.argv[2], 2)
check('both damaged: kept until A', not whole(e, 0) and not whole(e, 0x1000))
e.f(5, 'a')
e.f(400)
check('erased', whole(e, 0) and e.c(0, LEN + 2) == a)
print('violations', e.v())
