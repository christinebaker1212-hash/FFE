"""Test save pages for the FF2 native menus (docs/ff2-native.md): a 768-byte FF2 save page ($6000-$62FF)
made from the English NES ROM's own records (the new game's party, Minwu's join template in bank 0),
filled in as a mid-game party. Test data only; the output goes to build/ (never committed).

usage: python3 tools/gb2n/testsave.py [--nes build/ff2_en.nes] OUT.bin"""
import os, sys, json
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import build as B

ENC = None


def name(s):
    b = bytes(ENC[c] for c in s)
    return b + b'\xff' * (6 - len(b))


def w16(p, o, v):
    p[o] = v & 0xFF; p[o + 1] = v >> 8


def main():
    global ENC
    a = sys.argv[1:]
    nes = a[a.index('--nes') + 1] if '--nes' in a else os.path.join(ROOT, 'build', 'ff2_en.nes')
    out = a[-1]
    rom = B.Rom(nes)
    ENC = B.encoder()
    nm = {e['en']: e['id'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'names.json')))}
    page = bytearray(0x300)
    b0 = rom.bank(0)
    tmpl = b0[0x1100:0x1100 + 0x80]                         # (Minwu's join template: records 1 and 2)
    page[0x00:0x20] = b0[0x0AE0:0x0B00]                     # a new game's start (00/9C51): $6000-$601F,
    page[0x40:0x60] = b0[0x0AC0:0x0AE0]                     #   event switches,
    page[0x20:0x40] = b'\xff' * 0x20                        #   treasure switches (set: not opened)
    page[0x1C:0x1F] = (124580).to_bytes(3, 'little')        # gil
    for k, kw in enumerate(['Mythril', 'Great Battleship', 'Wild Rose', 'Palamecia', 'Airship', "Goddess's Bell",
                            'Sunfire', 'Mysidia', 'Book of Ultima']):
        page[0x80 + k] = [i for n, i in nm.items() if n == kw and i >= 0xF0][0]
    inv = ['Potion', 'Potion', 'Potion', 'Antidote', 'Eye Drops', 'Phoenix Down', 'Ether', 'Elixir', 'Cottage',
           'Book of Holy', '[73]Mythril Sword', '[6F]Mythril Shield', 'Garlic', 'High Potion']
    for k, it in enumerate(inv):
        page[0x60 + k] = nm[it]
    party = [
        dict(id=0, name='Firion', hp=(486, 512), mp=(38, 52), st=0x00, stats=(24, 18, 21, 9, 11, 14),
             eq=('Leather Cap', 'Bronze Armor', 'Leather Gloves', '[73]Longsword', '[6F]Bronze Shield'),
             skills=[(1, 10), (4, 31), (0, 0), (0, 0), (0, 0), (6, 72), (0, 0), (2, 55)], ev=(3, 40), mev=(2, 15),
             spells=[('Fire', 4, 63), ('Cure', 3, 20), ('Blink', 2, 88)], front=True),
        dict(id=1, name='Maria', hp=(301, 330), mp=(91, 96), st=0x04, stats=(12, 20, 13, 22, 17, 19),
             eq=('Leather Cap', 'Leather Armor', 'Leather Gloves', '[75]Longbow', None),
             skills=[(0, 0), (0, 0), (0, 0), (3, 66), (0, 0), (0, 0), (0, 0), (5, 40)], ev=(4, 12), mev=(3, 70),
             spells=[('Cure', 5, 12), ('Raise', 2, 41), ('Holy', 1, 80), ('Basuna', 3, 5)], front=False),
        dict(id=2, name='Guy', hp=(744, 790), mp=(12, 20), st=0x00, stats=(31, 11, 29, 6, 8, 7),
             eq=('Bronze Helm', 'Bronze Armor', 'Bronze Gauntlets', '[74]Battle Axe', '[74]Axe'),
             skills=[(3, 90), (0, 0), (0, 0), (0, 0), (0, 0), (0, 0), (7, 18), (0, 0)], ev=(1, 60), mev=(1, 0),
             spells=[('Change', 1, 30)], front=True),
    ]
    for m, d in enumerate(party):
        r1, r2 = 0x100 + 64 * m, 0x200 + 64 * m
        page[r1] = d['id']; page[r1 + 1] = d['st']; page[r1 + 2:r1 + 8] = name(d['name'])
        w16(page, r1 + 8, d['hp'][0]); w16(page, r1 + 10, d['hp'][1])
        w16(page, r1 + 12, d['mp'][0]); w16(page, r1 + 14, d['mp'][1])
        for k, v in enumerate(d['stats']):
            page[r1 + 0x10 + k] = v; page[r1 + 0x20 + k] = v
        page[r1 + 0x16], page[r1 + 0x17], page[r1 + 0x18] = 4, 92, 86       # hits, hit %, attack
        page[r1 + 0x29] = 41                                                # defence
        page[r1 + 0x2A], page[r1 + 0x2B] = d['ev'][0], d['ev'][1] + 20       # evade (hits, %)
        page[r1 + 0x2C], page[r1 + 0x2D] = d['mev'][0], d['mev'][1] + 10
        for k, e in enumerate(d['eq']):
            if e: page[r1 + 0x19 + k] = nm[e]
        for k, (sp, lv, ex) in enumerate(d['spells']):
            page[r1 + 0x30 + k] = nm[sp]
            page[r2 + 0x10 + 2 * k] = lv - 1; page[r2 + 0x11 + 2 * k] = ex
        for k, (lv, ex) in enumerate(d['skills']):
            page[r2 + 2 * k] = max(lv - 1, 0); page[r2 + 2 * k + 1] = ex
        page[r2 + 0x30], page[r2 + 0x31] = d['ev'][0] - 1, d['ev'][1]
        page[r2 + 0x32], page[r2 + 0x33] = d['mev'][0] - 1, d['mev'][1]
        page[r2 + 0x35] = 0x01 if d['front'] else 0x00
    m = 3                                                   # Minwu, from the ROM's template
    page[0x100 + 64 * m:0x140 + 64 * m] = tmpl[:0x40]
    page[0x200 + 64 * m:0x240 + 64 * m] = tmpl[0x40:0x80]
    page[0x235 + 64 * m] &= 0x7F
    sys.path.insert(0, os.path.join(HERE, 'test'))         # derived values by FF2's own routine
    from ref65 import Ref                                   #   (00/9880 as the menus call it)
    r = Ref(nes)
    r.load(0x6000, page)
    for k in range(4):
        r.call(0x9880, bank=0, a=k)
    page = bytearray(r.mem[0x6000:0x6300])
    open(out, 'wb').write(page)
    print('wrote', out)


if __name__ == '__main__':
    main()
