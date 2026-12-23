#!/usr/bin/env python3
"""Puyo Puyo Quest (QUEST.EXE + RPG_SEQ.VDD) window text.

Text is a stream of 16-bit words: Shift-JIS characters, or 0xFFnn commands with
fixed-size arguments (dispatch table at 0x800B2998 in QUEST.EXE).
Tokens in the JSON round-trip exactly:
  \\n        FF04 new line            {clr}      FF05 clear the window
  {key}     FF0F 0100 wait for a button (with arrow)
  {spd:N}   FF0B N   frames per character      {wait:N}  FF02 N
  {XX:hex}  every other command with its raw argument bytes
"""
import struct, re, sys, json, os

ARG = {0: 4, 1: 0, 2: 2, 3: 0, 4: 0, 5: 0, 6: 2, 7: 4, 8: 4, 9: 4, 10: 2, 11: 2, 12: 2, 13: 2,
       14: 2, 15: 2, 16: 2, 17: 2, 18: 2, 19: 6, 20: 4, 21: 0, 22: 2, 23: 2, 24: 2, 25: 2,
       26: 4, 27: 6, 28: 2, 29: 2, 30: 2}


def decode(b, o):
    """-> (token text, end offset).  FF03 (end) is implied; its script resume point is (o+9)&~3."""
    s = []
    while 1:
        w, = struct.unpack_from('<H', b, o)
        if w < 0xff00:
            s.append(b[o:o + 2].decode('cp932')); o += 2; continue
        k = w & 255
        if k == 3:
            return ''.join(s), (o + 9) & ~3
        a = b[o + 2:o + 2 + ARG[k]]; o += 2 + ARG[k]
        if k == 4: s.append('\n')
        elif k == 5: s.append('{clr}')
        elif k == 15 and a == b'\1\0': s.append('{key}')
        elif k == 11 and a[1] == 0: s.append('{spd:%d}' % a[0])
        elif k == 2: s.append('{wait:%d}' % struct.unpack('<H', a)[0])
        else: s.append('{%02X%s%s}' % (k, ':' if a else '', a.hex()))
        if k in (0, 26):
            return ''.join(s), o


TOK = re.compile(r'\{[^}]*\}|\n|[^{\n]+')


def cmd(t):
    """bytes of one {token} or newline"""
    if t == '\n': return b'\x04\xff'
    t = t[1:-1]
    if t == 'clr': return b'\x05\xff'
    if t == 'key': return b'\x0f\xff\1\0'
    if t.startswith('spd:'): return b'\x0b\xff' + bytes([int(t[4:]), 0])
    if t.startswith('wait:'): return b'\x02\xff' + struct.pack('<H', int(t[5:]))
    k, _, a = t.partition(':')
    a = bytes.fromhex(a); assert len(a) == ARG[int(k, 16)], t
    return bytes([int(k, 16), 0xff]) + a


def encode_ja(s):
    out = b''
    for t in TOK.findall(s):
        out += cmd(t) if t[0] in '{\n' else t.encode('cp932')
    if not re.search(r'\{(00|1A):[0-9a-f]*\}$', s): out += b'\x03\xff'
    return out


def messages(b, o=0):
    """every message: VM opcode 0x21 followed by the text itself"""
    R = []
    while o < len(b) - 8:
        if b[o:o + 4] == b'\x21\0\0\0' and (b[o + 5] == 0xff or 0x81 <= b[o + 4] <= 0x9f):
            try: s, e = decode(b, o + 4)
            except (UnicodeDecodeError, KeyError, struct.error): o += 4; continue
            assert encode_ja(s) == b[o + 4:o + 4 + len(encode_ja(s))], hex(o)
            R.append((o + 4, e, s)); o = e
        else: o += 4
    return R


def merge(path, rows):
    """write rows, keeping 'en' (and notes) of rows whose ja is unchanged"""
    old = {r['id']: r for r in json.load(open(path))} if os.path.exists(path) else {}
    for r in rows:
        p = old.get(r['id'])
        r['en'] = p['en'] if p and p['ja'] == r['ja'] else ''
        if p and p['ja'] == r['ja'] and 'note' in p: r['note'] = p['note']
    with open(path, 'w') as f:
        json.dump(rows, f, ensure_ascii=False, indent=1); f.write('\n')


ITEM_BASE = 0x801a1a70


def items(b):
    """ITEM_DAT: pointer table, 20-byte records {.., price, name ptr, description ptr}"""
    n = 0; R = []; seen = set()
    first, = struct.unpack_from('<I', b, 0)
    for i in range((first - ITEM_BASE) // 4):
        p, = struct.unpack_from('<I', b, 4 * i)
        if p in seen: continue
        seen.add(p); o = p - ITEM_BASE
        if not 0 <= o < len(b) - 16: continue
        a, c = struct.unpack_from('<II', b, o + 12)
        for k, q in (('name', a), ('desc', c)):
            q -= ITEM_BASE
            if not 0 < q < len(b): print('item', i, k, hex(o), 'ptr?', hex(q)); continue
            if k == 'name':
                s = b[q:b.index(b'\0', q)].decode('cp932')
            else: s, _ = decode(b, q)
            R.append((i, k, q, s))
    return R


if __name__ == '__main__':
    root, out = sys.argv[1:3]
    N = 'SUKE TOWN00 TOWN10 TOWN20 TOWN30 HASI MORI KAWA TOU MITI ISEKI SHEZ'.split()
    for i, n in enumerate(N, 1):
        b = open('%s/%03d_%s.SEQ.bin' % (root, i, n), 'rb').read()
        merge('%s/quest_%s.json' % (out, n.lower()),
              [{'id': '%s:%04X' % (n, o), 'ja': s, 'en': ''} for o, e, s in messages(b)])
    b = open(sys.argv[3], 'rb').read(); A = 0x80010000 - 0x800
    merge(out + '/quest_exe.json', [{'id': 'EXE:%08X' % (o + A), 'ja': s, 'en': ''} for o, e, s in messages(b, 0x70000)])
    b = open(root + '/013_ITEM_DAT.SEQ.bin', 'rb').read()
    merge(out + '/quest_items.json', [{'id': 'ITEM:%03d:%s' % (i, k), 'ja': s, 'en': ''} for i, k, q, s in items(b)])
