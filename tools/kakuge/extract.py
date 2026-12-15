#!/usr/bin/env python3
"""Kakuge Yarou - Fighting Game Creator (Japan, SLPS-02595): script extractor.

Usage:  python3 -I tools/kakuge/extract.py "<path to .bin>" [outdir]

Reads the Mode 2/2352 disc image, pulls SLPS_025.95 out of the ISO9660
filesystem and writes the Japanese text to script/kakuge/*.json
(fields: id, addr, cap, ja, en, plus table-specific fields).
An existing "en" value in the output file is kept, so re-running is safe.

addr = RAM address of the string (EXE loads at 0x80010000, file offset +0x800).
cap  = bytes available in place (string + terminator + zero padding).
"""
import hashlib, json, os, struct, sys

DISC_SHA1 = '412a7d7058a8685d21fd76871d7ce93a1c71e539'
BASE = 0x80010000
GP = 0x80069D80

CHARS = ['L-BISS', 'Battery Kudo', 'Okuda Kei', 'Shigihara Ai',
         'Shia Chen', 'Kai Mitnick', 'Yatsuzuki Tetsu']

# Strings printed only to the debug console (printf with \n), never on screen.
DEBUG = {0x800124e0, 0x800131fc, 0x80013348, 0x80012e2c, 0x800141e0, 0x8001448c}


def read_exe(binpath):
    h = hashlib.sha1()
    with open(binpath, 'rb') as f:
        for blk in iter(lambda: f.read(1 << 20), b''):
            h.update(blk)
    if h.hexdigest() != DISC_SHA1:
        sys.exit('disc SHA-1 mismatch: %s (want %s)' % (h.hexdigest(), DISC_SHA1))
    f = open(binpath, 'rb')

    def sec(n):
        f.seek(n * 2352)
        return f.read(2352)[24:24 + 2048]
    pvd = sec(16)
    root = pvd[156:190]
    lba, size = struct.unpack('<I', root[2:6])[0], struct.unpack('<I', root[10:14])[0]
    data = b''.join(sec(lba + i) for i in range((size + 2047) // 2048))
    i = 0
    while i < len(data):
        l = data[i]
        if l == 0:
            i = (i // 2048 + 1) * 2048
            continue
        r = data[i:i + l]
        if r[33:33 + r[32]] == b'SLPS_025.95;1':
            el, es = struct.unpack('<I', r[2:6])[0], struct.unpack('<I', r[10:14])[0]
            return b''.join(sec(el + k) for k in range((es + 2047) // 2048))[:es]
        i += l
    sys.exit('SLPS_025.95 not found')


def text_at(d, a):
    o = a - BASE
    e = d.index(b'\0', o)
    k = e
    while k < len(d) and d[k] == 0:
        k += 1
    return d[o:e].decode('cp932'), k - o


def refs(d):
    """Addresses referenced by data words, lui/addiu pairs or $gp offsets."""
    n = len(d) // 4
    W = struct.unpack('<%dI' % n, d[:n * 4])
    out = set()
    lui = {}
    for i, w in enumerate(W):
        if BASE <= w < BASE + len(d):
            out.add(w)
        op, rs, rt, imm = w >> 26, (w >> 21) & 31, (w >> 16) & 31, w & 0xffff
        simm = imm - 0x10000 if imm & 0x8000 else imm
        if op == 0x0f:
            lui[rt] = (imm << 16, i)
            continue
        if op in (0x09, 0x0d, 0x20, 0x21, 0x23, 0x24, 0x25):
            if rs in lui and i - lui[rs][1] < 64:
                out.add((lui[rs][0] + (imm if op == 0x0d else simm)) & 0xffffffff)
            if rs == 28:
                out.add((GP + simm) & 0xffffffff)
    return out


def is_text(t):
    jp = 0
    for c in t:
        o = ord(c)
        if (0x3040 <= o <= 0x30ff or 0x4e00 <= o <= 0x9fff or 0xff01 <= o <= 0xff5e
                or 0x3000 <= o <= 0x303f or 0x2500 <= o <= 0x25ff or c in '・～…‥―'):
            jp += 1
        elif c in ' \n' or c.isascii() and (c.isalnum() or c in '%.,!?:-()/'):
            pass
        else:
            return False
    return jp >= 1 and (jp >= 2 or len(t) <= 4)


def scan(d, lo, hi, R):
    """Zero-terminated Shift-JIS strings in [lo,hi) that are referenced or
    sit in a referenced block (multi-line messages built from pieces)."""
    out = []
    o = lo - BASE
    while o < hi - BASE:
        if d[o] and not d[o - 1]:
            e = d.index(b'\0', o)
            try:
                t = d[o:e].decode('cp932')
            except UnicodeDecodeError:
                t = None
            if t and is_text(t) and BASE + o not in DEBUG:
                out.append(BASE + o)
                o = e
                continue
        o += 1
    return out


def main():
    binpath = sys.argv[1]
    outdir = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
        os.path.dirname(__file__), '..', '..', 'script', 'kakuge')
    exe = read_exe(binpath)
    d = exe[0x800:]
    R = refs(d)
    tables = {}

    def add(name, a, **extra):
        t, cap = text_at(d, a)
        e = dict(id=len(tables.setdefault(name, [])), addr='%08X' % a, cap=cap)
        e.update(extra)
        e['ja'] = t.rstrip(' ')
        e['en'] = ''
        tables[name].append(e)

    # Character profiles: (description, name) pairs
    for a in scan(d, 0x80010038, 0x80010178, R):
        add('profiles', a)
    # Move names: per character a block of 26-byte slots then 10-byte slots
    ch, prev = -1, None
    for a in scan(d, 0x80010178, 0x8001227c, R):
        t, cap = text_at(d, a)
        slot = 26 if cap == 28 else 10
        if slot == 26 and prev != 26:
            ch += 1
        prev = slot
        add('moves', a, char=CHARS[ch], slot=slot)
    for a in scan(d, 0x8001250c, 0x80012670, R):
        add('voices', a)
    for a in scan(d, 0x80012bbc, 0x80012e90, R) + scan(d, 0x80013f2c, 0x80014540, R):
        add('memcard', a)
    # strings right after a jump table (so the scan's "starts after a NUL" test
    # misses them): the creator-name prompt and the "Story Director %s" credit line
    for a in scan(d, 0x80013278, 0x80013bd0, R) + [0x8001325C, 0x800156C8]:
        add('editor', a)
    for a in scan(d, 0x80014ac4, 0x80015600, R):
        add('story', a)
    for a in scan(d, 0x80069ea0, 0x8006a050, R):
        add('system', a, gp_rel='%+d' % (a - GP))

    os.makedirs(outdir, exist_ok=True)
    total = 0
    for name, rows in tables.items():
        p = os.path.join(outdir, name + '.json')
        if os.path.exists(p):
            old = {r['addr']: r['en'] for r in json.load(open(p, encoding='utf-8'))}
            for r in rows:
                r['en'] = old.get(r['addr'], '')
        with open(p, 'w', encoding='utf-8') as f:
            json.dump(rows, f, ensure_ascii=False, indent=1)
            f.write('\n')
        total += len(rows)
        print('%-9s %4d' % (name, len(rows)))
    print('total     %4d' % total)


if __name__ == '__main__':
    main()
