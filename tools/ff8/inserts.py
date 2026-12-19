"""Text inserters for the stores outside the field files (kernel, menu archive, battle files,
misc overlays).  apply(builder) adds replaced files to builder.new."""
import json, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import enc, kernel, menu
import battle as battle_mod

SCRIPT = os.path.join(HERE, '..', '..', 'script', 'ff8')

def load(*p):
    return json.load(open(os.path.join(SCRIPT, *p), encoding='utf-8'))

# ---------------------------------------------------------------- kernel (root 129)
# The boot overlay (root 0) copies the kernel to 0x80077B20; the next data the code uses
# starts at 0x80081928, and the debug checksum in root 25 covers exactly 0x9E08 bytes.
KERNEL_LIMIT = 0x9E08
# The engine reaches a kernel string as kernel + header[section] + u16 offset (exe 0x80020F98),
# so the 25 text sections can share one blob: every text header entry points at its start and
# every u16 offset is relative to it.  Equal strings are stored once and a string that ends
# another is pointed into it.  No code reads the text area at a fixed address.

def pack_strings(strs):
    """Lay out byte strings (without terminator) with sharing; returns (blob, {bytes: offset})."""
    blob = bytearray(); where = {}
    for s in sorted(set(strs), key=lambda s: (-len(s), s)):
        i = blob.find(s + b'\0')
        if i < 0: i = len(blob); blob += s + b'\0'
        where[s] = i
    return bytes(blob), where

def build_kernel(k):
    secs = kernel.sections(k)
    n = len(secs)
    hdr = struct.unpack_from('<%dI' % n, k, 4)
    texts = {}                          # (section, ja offset) -> new bytes
    for t in range(31, 56):
        for r in load('kernel', '%02d.json' % t):
            texts[(t, r['off'])] = enc.row_bytes(r)
    blob, where = pack_strings(list(texts.values()) + [b''])
    data = [bytearray(s) for s in secs[:31]]
    for d, o, old, new in kernel.DATA_PATCHES:
        assert data[d][o] == old, (d, o, data[d][o])
        data[d][o] = new
    for d, e, f, kind, t in kernel.POINTERS:
        D = data[d]; old = secs[t]
        for i in range(len(D) // e):
            v = struct.unpack_from('<H', D, i * e + f)[0]
            if v == 0xFFFF: continue
            if (t, v) in texts: nv = where[texts[(t, v)]]
            elif v < len(old) and old[v] == 0: nv = where[b'']
            else: raise ValueError('kernel %d/%d+%d -> %d:%04X is not a string start' % (d, i, f, t, v))
            struct.pack_into('<H', D, i * e + f, nv)
    body = b''.join(bytes(x) for x in data)
    base = hdr[0]
    offs = [base]
    for x in data[:-1]: offs.append(offs[-1] + len(x))
    toff = base + len(body)
    assert offs == list(hdr[:31]), 'data sections moved'
    offs += [toff] * (n - 31)
    out = struct.pack('<I', n) + struct.pack('<%dI' % n, *offs) + bytes(base - 4 - 4 * n) + body + blob
    if len(out) > KERNEL_LIMIT:
        raise ValueError('kernel %d bytes > %d' % (len(out), KERNEL_LIMIT))
    return out

# ---------------------------------------------------------------- menu archive (root 22)
# The menu code loads root 22 piece by piece through the sub-file table in the exe at
# 0x800543F8 (u32 byte offset | 1, u32 size; 0xFFFFFFFF = unused), file 18 of the loader at
# 0x80036078.  A piece is written back in its own slot when it fits; one that grows is
# appended to root 22 and its table entry moved, inside the RAM room its loaders leave:
#   1  (0x000800 menu text) -> 0x801E1000, the menu module overlays start at 0x801E4000
#   87 (0x1A7000 Weapons Monthly) -> 0x801D2000 (root 12; next buffer 0x801D6000) and
#      0x801E7CA0 (root 19, after its own code; the main menu sits at 0x801F0000)
#   128+ (Information chunks) -> 0x801D2000; a record ref is chunk << 16 | offset and the
#      chunk is loaded as sub-file 128 + chunk (root 20), so the text may use more chunks:
#      sub-files 134-159 are unused.
SUBTAB = 0x800543F8 - 0x8000F800      # file offset in the exe
ROOM = {1: 0x3000, 87: 0x3800}
CHUNK_MAX = 0x3800
FREE_SUBS = range(134, 160)

def subtab(exe):
    out = []
    for i in range(186):
        a, s = struct.unpack_from('<II', exe, SUBTAB + 8 * i)
        out.append(None if a == 0xFFFFFFFF else (a & ~1, s))
    return out

def menu_rows(name):
    rows = load('menu', name + '.json')
    return {r['id']: r for r in rows}

def mbytes(r, orig):
    """English bytes; a row kept in Japanese (or untranslated) is written back byte for byte
    (the table has duplicate codes for some kanji, so re-encoding could change them)."""
    if r.get('keep') or not r.get('en'): return orig
    return enc.encode(r['en'])

def build_table1(r22, b, rows, seed=False):
    """1-level table: u16 n, n u16 offsets (relative to the table), strings."""
    n = struct.unpack_from('<H', r22, b)[0]
    offs = struct.unpack_from('<%dH' % n, r22, b + 2)
    strs = {}
    for i, o in enumerate(offs):
        if not o: continue
        s = mbytes(rows[i], menu.cstr(r22, b + o + (1 if seed else 0)))
        if seed: s = bytes([rows[i]['answer']]) + s
        strs[i] = s
    head = 2 + 2 * n
    blob, where = pack_strings(list(strs.values()))
    out = bytearray(struct.pack('<H', n))
    for i in range(n): out += struct.pack('<H', head + where[strs[i]] if i in strs else 0)
    return bytes(out) + blob

def build_file2(r22, b, rows):
    """2-level file: u16 N, N u16 table offsets (relative to the file); each table as above.
    All strings share one pool after the last table (offsets stay relative to their table)."""
    N = struct.unpack_from('<H', r22, b)[0]
    toffs = struct.unpack_from('<%dH' % N, r22, b + 2)
    tabs = {}
    for k, o in enumerate(toffs):
        if not o: continue
        n = struct.unpack_from('<H', r22, b + o)[0]
        so = struct.unpack_from('<%dH' % n, r22, b + o + 2)
        tabs[k] = [mbytes(rows[k * 1000 + i], menu.cstr(r22, b + o + x)) if x else None for i, x in enumerate(so)]
    pos = 2 + 2 * N; tpos = {}
    for k in sorted(tabs): tpos[k] = pos; pos += 2 + 2 * len(tabs[k])
    pos += pos & 1
    blob, where = pack_strings([s for t in tabs.values() for s in t if s is not None])
    out = bytearray(struct.pack('<H', N))
    for k in range(N): out += struct.pack('<H', tpos.get(k, 0))
    for k in sorted(tabs):
        out += struct.pack('<H', len(tabs[k]))
        for s in tabs[k]: out += struct.pack('<H', 0 if s is None else pos - tpos[k] + where[s])
    out += bytes(pos - len(out))
    return bytes(out) + blob

def build_info(r22):
    """Information records re-chunked: returns (index bytes, [chunk bytes])."""
    rows = menu_rows('info')
    recs = menu.info_records(r22)
    chunks = [bytearray()]; refs = []
    for i, a, hdr, t, body in recs:
        tb = mbytes(rows[2 * i], t); bb = mbytes(rows[2 * i + 1], body)
        rec = struct.pack('<3H', *hdr[:3]) + struct.pack('<H', 8 + len(tb) + 1 + len(bb) + 1) + tb + b'\0' + bb + b'\0'
        rec += bytes(-len(rec) % 4)
        if len(chunks[-1]) + len(rec) > CHUNK_MAX: chunks.append(bytearray())
        refs.append((len(chunks) - 1) << 16 | len(chunks[-1]))
        chunks[-1] += rec
    n = struct.unpack_from('<I', r22, menu.INFO_INDEX)[0]
    assert n == len(refs)
    idx = struct.pack('<I', n) + struct.pack('<%dI' % n, *refs)
    return idx, [bytes(c) for c in chunks]

def build_menu(b, r22, exe):
    src = bytes(r22); r22 = bytearray(r22); exe = bytearray(exe)
    tab = subtab(exe)
    sub_of = {a: i for i, e in enumerate(tab) if e for a in [e[0]]}
    pieces = {}                                   # sub-file -> bytes
    for base in menu.FILES2:
        pieces[sub_of[base]] = build_file2(src, base, menu_rows('%06X' % base))
    for base in menu.TABLES1:
        pieces[sub_of[base]] = build_table1(src, base, menu_rows('%06X' % base), base in menu.SEED_TESTS)
    idx, chunks = build_info(src)
    pieces[sub_of[menu.INFO_INDEX]] = idx
    first = sub_of[menu.INFO_CHUNKS[0]]
    subs = list(range(first, first + len(menu.INFO_CHUNKS))) + list(FREE_SUBS)
    if len(chunks) > len(subs): raise ValueError('Information needs %d chunks' % len(chunks))
    for j, c in enumerate(chunks): pieces[subs[j]] = c
    end = len(r22)
    for i, data in sorted(pieces.items()):
        size = (len(data) + 2047) & ~2047
        if tab[i] and len(data) <= tab[i][1]:
            a, s = tab[i]
            r22[a:a + s] = data + bytes(s - len(data))
            continue
        room = ROOM.get(i, CHUNK_MAX if i in subs else (tab[i][1] if tab[i] else 0))
        if len(data) > room:
            raise ValueError('menu sub-file %d: %d bytes > room %d' % (i, len(data), room))
        a = end; r22 += data + bytes(size - len(data)); end += size
        struct.pack_into('<II', exe, SUBTAB + 8 * i, a | 1, size)
    return bytes(r22), bytes(exe)

# ---------------------------------------------------------------- battle monster files
# A monster file is read whole into the battle overlay's buffer at 0x801A0000 (largest file
# 282364 bytes; the overlay's next fixed area is 0x801E8000) and its sections are taken from
# there.  The name is a 24-byte field at the start of section 7; the texts are section 8's
# u16 offset list (relative to the text start) and strings, which end the section.
MONSTER_LIMIT = 0x801E8000 - 0x801A0000

def build_monster(x, rows):
    sec = battle_mod.sections(x)
    parts = [bytearray(x[a:b]) for a, b in sec]
    name = [r for r in rows if r['kind'] == 'name'][0]
    if name.get('en') and not name.get('keep'):
        nb = enc.encode(name['en'])
        if len(nb) > battle_mod.NAME_BYTES - 1: raise ValueError('monster name too long: %r' % name['en'])
        parts[6][:battle_mod.NAME_BYTES] = nb + bytes(battle_mod.NAME_BYTES - len(nb))
    texts = sorted([r for r in rows if r['kind'] == 'text'], key=lambda r: r['id'])
    s8 = bytes(parts[7]); t = battle_mod.texts(s8)
    if t:
        b, c, strs = t
        assert len(strs) == len(texts)
        enc_ = [enc.encode(r['en']) if r.get('en') and not r.get('keep') else s for r, s in zip(texts, strs)]
        blob, where = pack_strings(enc_)
        new = bytearray(s8[:c])
        for k, e in enumerate(enc_): struct.pack_into('<H', new, b + 2 * k, where[e])
        new += blob; new += bytes(-len(new) % 4)
        parts[7] = new
    n = len(sec)
    offs = []; pos = sec[0][0]
    for q in parts: offs.append(pos); pos += len(q)
    out = bytearray(x[:sec[0][0]])
    struct.pack_into('<%dI' % n, out, 4, *offs)
    out += b''.join(bytes(q) for q in parts)
    if len(out) > MONSTER_LIMIT: raise ValueError('monster file %d bytes' % len(out))
    return bytes(out)

def apply_battle(b):
    rows = load('battle', 'monsters.json')
    byf = {}
    for r in rows: byf.setdefault(r['file'], []).append(r)
    n = 0
    for f, rs in sorted(byf.items()):
        x = b.D.get(*b.btab[f])
        nx = build_monster(x, rs)
        if nx != x: b.new[('b', f)] = nx; n += 1
    b.notes.append('battle: %d monster files' % n)

def apply(b):
    r22, exe = build_menu(b, b.D.root_file(menu.MENU_ROOT), b.exe)
    b.new[('r', menu.MENU_ROOT)] = r22
    b.exe = exe
    k = b.D.root_file(kernel.KERNEL_ROOT)
    nk = build_kernel(k)
    b.new[('r', kernel.KERNEL_ROOT)] = nk
    b.notes.append('kernel %d -> %d bytes (limit %d)' % (len(k), len(nk), KERNEL_LIMIT))
    apply_battle(b)
    import libra
    libra.apply(b)
    import insmisc
    insmisc.apply(b)
    import gfx
    gfx.apply(b)
