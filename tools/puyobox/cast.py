#!/usr/bin/env python3
"""The introductions of the opponents before each stage of Puyo Puyo Tsu (PUYO2.EXE).

Script operation 1C with function 0x80017A5C: {1C, 08, 0, 0, function?, pointer}; text in two-byte codes: rr new line, wN wait,
pp finished, ee end of a page; characters come from a list in the program (0x800100FC) = 256 squares of DEMOFONT.
PUYO1.EXE holds the same scripts (members 056-088) but neither the font nor a way to reach them.

cast.py extract IMAGE      cast.py draft FILE      one line per page, / = new line"""
import struct, sys, re, os
import disc, font
from common import rows, save, Archive, Fit, patch_src, ROOT

SEQ, FIRST, LAST = 'PUYO2/PP2_SEQ.VDD', 59, 91
BASE = 0x801b5270
RUN = re.compile(rb'(?:[\x81-\x9f\xe0-\xef][\x40-\xfc]|rr|w[\x00-\xff]|pp|\$ )+ee')
WIDTH, LINES = 252, 3
FONT = ('roboto-condensed-500', 14, 16, 12); SPACE = 4


def texts(b):
    """(offset of the pointer, start, end) of every page"""
    for o in range(0x1000, len(b) - 3, 4):
        p = struct.unpack_from('<I', b, o)[0] - BASE
        if 0x1000 < p < len(b) and (m := RUN.match(b, p)): yield o, p, m.end()


def decode(s):
    o = ''; i = 0
    while s[i:i + 2] != b'ee':
        c = s[i:i + 2]; i += 2; o += '\n' if c == b'rr' else '{w:%d}' % c[1] if c[:1] == b'w' else '{p}' if c == b'pp' else '\u3000' if c == b'$ ' else c.decode('cp932')
    return o


def extract(D):
    A = Archive(SEQ, D.get(SEQ)); old = {r['id']: r for r in rows('cast')} if os.path.exists(os.path.join(ROOT, 'script', 'puyobox', 'cast.json')) else {}; R = []
    for i in range(FIRST, LAST + 1):
        b = A.get(i); n = A.M[i][0].split('_')[0]
        for o, p, e in texts(b):
            k = '%s:%04X' % (n, p); ja = decode(b[p:e]); assert k not in [r['id'] for r in R]
            R.append({'id': k, 'ja': ja, 'en': old[k]['en'] if k in old and old[k]['ja'] == ja else ''})
    save('cast', R); print(len(R))


G = font.glyphs(*FONT, metric=True)
adv = lambda c: SPACE if c == ' ' else G[c][0]


def check(R):
    bad = []
    for r in R:
        t = re.sub(r'\{[^}]*\}', '', r['en']); L = t.split('\n')
        if re.findall(r'\{[^}]*\}', r['ja']) != re.findall(r'\{[^}]*\}', r['en']): bad.append((r['id'], 'tokens'))
        if len(L) > LINES or not t: bad.append((r['id'], len(L), 'lines'))
        bad += [(r['id'], sum(map(adv, l)), l) for l in L if sum(map(adv, l)) > WIDTH]
    return bad


def encode(s):
    o = b''
    for k in re.findall(r'\{[^}]*\}|[^{]', s): o += bytes([1, int(k[3:-1])]) if k[:2] == '{w' else b'\2' if k == '{p}' else k.encode('ascii')
    return o + b'\0'


def build(C):
    R = {r['id']: r for r in rows('cast')}; bad = check(R.values()); assert not bad, bad
    x = C.exe('PUYO2'); A = C.arc(SEQ); g = x.alloc(96); a = x.alloc(96); L = [chr(c) for c in range(33, 127)]
    x.put(g, bytes([0] + list(range(94)) + [0])); x.put(a, bytes([SPACE] + [G[c][0] for c in L] + [0]))
    s = x.compile(patch_src('cast.c'), dict(G_RUN=0x800b6ba4, G_READY=0x800b6bec, new_task=0x80014cf0, end_task=0x80014eac, sound=0x8005fc58, letter_task=0x800179c8, glyph=g, adv=a))
    x.divert(0x80016f30, s['intro'])
    grey = b'\0\0' + b''.join(struct.pack('<H', 0x8000 | round(v * 31 / 15) * 0x421) for v in range(1, 16))
    for i in range(FIRST, LAST + 1):
        b = A.get(i); n = A.M[i][0].split('_')[0]; F = Fit(b, BASE, max(len(b), 0x2c00)); T = list(texts(b)); new = {}
        o = b.find(bytes.fromhex('33100000 011f1f1f')); assert o > 0 and struct.unpack_from('<I', b, o + 8)[0] == BASE + 0xc44; assert b[0xc64:0xc84] == b'\0\0' + b'\0\x80' * 15
        F.d[o + 4] = 2; F.d[0xc64:0xc84] = grey
        for k in range(94): struct.pack_into('<4H2h', F.d, 0x1c + k * 12, k % 16 * 16, k // 16 * 16, 16, 16, 0, 0)
        for _, p, e in T: F.gap(p, e - p)
        F.join()
        for o, p, e in T:
            if p not in new: new[p] = F.add(encode(R['%s:%04X' % (n, p)]['en']))
            struct.pack_into('<I', F.d, o, new[p])
        A.set(i, F.d)
    P = C.arc('PUYO2/PP2_GRP.VDD'); d = bytearray(P.get(133))
    for y in range(256): d[y * 256:y * 256 + 128] = bytes(128)
    for k, c in enumerate(L):
        w, im = G[c]; p = im.load()
        for y in range(16):
            for x_ in range(min(w, 16)):
                u = k % 16 * 16 + x_; d[(k // 16 * 16 + y) * 256 + u // 2] |= round(p[x_, y] / 17) << (u & 1) * 4
    P.set(133, d); C.info['cast texts'] = len(R)


if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(disc.Disc(sys.argv[2]))
    if sys.argv[1] == 'draft':
        R = rows('cast'); L = [l.rstrip('\n').replace('/', '\n') for l in open(sys.argv[2])]; assert len(L) == len(R), (len(L), len(R))
        for r, l in zip(R, L): r['en'] = l
        save('cast', R); [print(b) for b in check(R)]
