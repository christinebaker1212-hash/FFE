"""FF3 native engine: the item descriptions (Select on an item: the Item screen, Equip, shops; idsc.s), laid out
at build time.

The words are itemdesc_en.py's; every claim an entry makes is checked against the user's ROM (the item records
30/9400, the items' spells 2E/91A0, FF3's item-select scripts 2C/8800) and the build stops on a mismatch. The
numbers come from the ROM: weapons Attack / Hit rate, armour Defense / Evasion rate / Magic defense, the stat
bonuses (+5 each, btleq.s beq_bonus), and who may equip it (data.py equip_masks, FF3's job names).

Layout: strategy.py's page format (flags, segments: row, x, attribute, codes, 0; $FF), the small font in lines of
144 pixels from row 3, at most 13 rows and the menus' pool less the header (the name and "n/m"). Data at
ITD_BANK0 $4000: an index of 256 x 3 bytes (bank, address; bank 0: none), an entry = page count + pages."""
import strategy as S
import text
import itemdesc_en as E
import menu

ITD_BANK0 = 150
ST_ROWS = ('Strength', 'Agility', 'Stamina', 'Intelligence', 'Spirit')     # byte 6 bits 7..3
IMM = {'death': 0x80, 'stone': 0x40, 'toad': 0x20, 'silence': 0x10, 'mini': 0x08, 'blind': 0x04, 'poison': 0x02}


def rec(rom, i):
    return rom.b(0x30, 0x9400 + 8 * i, 8)


def item_spell(rom, i):
    """the spell an item casts in battle (2E/91A0), a weapon's (byte 4); None: none"""
    if 0x98 <= i < 0xC8:
        x = rom.b(0x2E, 0x91A0 + i - 0x98, 1)[0]
    elif i < 0x57:
        x = rec(rom, i)[4]
    else:
        return None
    return None if x & 0x7F == 0x7F else S.attack_name(rom, x & 0x7F)


def weak_of(e):
    """btleq.s: a wearer's weak elements from the resisted ones (FF3's rule)"""
    return ((e >> 1) & 0x28 | (e << 1) & 0x50) & ~e & 0xFF


def bscript(rom, i):
    """FF3's item select: a script for item i on either world with an npc other than 1 (3F/EAF6)"""
    for off in (0, 0x30):
        lo, hi = rom.b(0x2C, 0x8800 + off + 2 * (i - 0x98), 2)
        if rom.b(0x2D, hi << 8 | lo, 1)[0] != 1:              # (2D: the table points at $A3xx)
            return True
    return False


def masks(rom):
    m = rom.equip_masks()
    return [m[3 * i] << 16 | m[3 * i + 1] << 8 | m[3 * i + 2] for i in range(256)]


def check(rom, i, claims, jm):
    r = rec(rom, i)
    wpn, arm = i < 0x57, 0x58 <= i < 0x98
    for c in [c.strip() for c in claims.split(';') if c.strip()]:
        k, _, v = c.partition(':')
        if k == 'el':
            good = wpn and r[0] & S.EL[v]
        elif k == 'noel':
            good = wpn and not r[0] & 0xFC
        elif k == 'drain':
            good = wpn and r[0] & 1
        elif k == 'st':
            st = r[3]
            good = wpn and (st & S.ST2[v] if st & 1 else st & S.ST1[v]) if v in (S.ST2 if st & 1 else S.ST1) else False
        elif k == 'cast':
            good = item_spell(rom, i) == v
        elif k == 'nocast':
            good = item_spell(rom, i) is None
        elif k == 'ammo':
            good = wpn and r[5] & 0x80
        elif k == 'backrow':
            good = wpn and (0x3F <= i <= 0x41 or r[7] & 0x7F == 0x11)
        elif k == 'res':
            good = arm and r[0] & S.EL[v]
        elif k == 'weak':
            good = arm and weak_of(r[0]) & S.EL[v]
        elif k == 'imm':
            good = arm and r[3] & IMM[v]
        elif k == 'immall':
            good = arm and r[3] & 0xFE == 0xFE
        elif k == 'noimm':
            good = arm and not r[3]
        elif k == 'bonus':
            good = (wpn or arm) and r[6] & 0xF8
        elif k == 'nobonus':
            good = (wpn or arm) and not r[6] & 0xF8
        elif k == 'noone':
            good = jm[i] == 0
        elif k == 'onejob':
            good = bin(jm[i]).count('1') == 1
        elif k == 'heal':
            good = {0xA6: 30, 0xA7: 120}.get(i) == int(v)
        elif k == 'bscript':
            good = 0x98 <= i < 0xB0 and bscript(rom, i)
        elif k == 'nobscript':
            good = 0x98 <= i < 0xB0 and not bscript(rom, i)
        else:
            raise AssertionError('itemdesc: item $%02X: unknown claim %r' % (i, c))
        assert good, 'itemdesc: item $%02X: %r is not true of the ROM (%s)' % (i, c, r.hex(' '))
    # (what the text says without a claim is held to the ROM too: no element named for a weapon that has none,
    #   no "back row" without the claim)
    t = [t for j, t, c in E.ENTRIES if j == i][0]
    if 'back row' in t: assert 'backrow' in claims, 'itemdesc: item $%02X: back row without its claim' % i


def jobs_text(jm, names):
    n = len(names)
    js = [names[j] for j in range(n) if jm >> j & 1]
    if not js:
        return None
    if len(js) == n:
        return 'Every job can equip it.'
    if len(js) == 1:
        return 'Only the %s can equip it.' % js[0]
    out = [names[j] for j in range(n) if not jm >> j & 1]
    if len(js) >= 15:
        return 'Every job but the %s.' % (out[0] if len(out) == 1 else ', '.join(out[:-1]) + ' and ' + out[-1])
    return 'For: %s.' % (', '.join(js[:-1]) + ' and ' + js[-1])


def stat_rows(rom, i):
    """[(label, value, colour)] from the ROM"""
    r = rec(rom, i)
    rows = []
    if i < 0x57:
        rows += [('Attack', '%d' % r[2], S.UP_WHITE), ('Hit rate', '%d%%' % r[1], S.UP_WHITE)]
    elif i < 0x98:
        rows += [('Defense', '%d' % r[2], S.UP_WHITE), ('Evasion rate', '%d%%' % r[1], S.UP_WHITE),
                 ('Magic defense', '%d' % r[4], S.UP_WHITE)]
    else:
        return rows
    for k, nm in enumerate(ST_ROWS):
        if r[6] & (0x80 >> k):
            rows.append((nm, '+5', S.UP_GREEN))
    return rows


def pages_of(rom, i, body, width, nm, jm, jobnames):
    """-> [[segments]] (row, x, attribute, codes)"""
    rows = []                           # (segments for one row, tiles, kind: 's' stat / 'b' blank / 't' text)
    for lab, val, col in stat_rows(rom, i):
        a, b = text.encode(lab), text.encode(val)
        rows.append(([(8, S.UP_LABEL, a), (152, col | S.RIGHT, b)], S.cells(a, width) + S.cells(b, width), 's'))
    paras = [(S.UP_WHITE, S.wrap(S.encode(body, nm, i), width))]
    if 0x01 <= i < 0x98:
        jt = jobs_text(jm[i], jobnames)
        if jt:
            paras.append((S.UP_LABEL, S.wrap(text.encode(jt), width)))
    for col, lines in paras:
        if rows:
            rows.append(([], 0, 'b'))
        for ln in lines:
            rows.append(([(8, col, ln)], S.cells(ln, width), 't'))
    budget = S.POOL - S.HEAD_TILES
    pages, cur, used = [], [], 0
    k = 0
    while k < len(rows):
        segs, t, kind = rows[k]
        if len(cur) < S.MAX_LINES and used + t <= budget:
            if not (kind == 'b' and not cur):
                cur.append(rows[k]); used += t
            k += 1
            continue
        # a new page: back to the last blank row if the page's tail is a paragraph's start (no lone line)
        cut = len(cur)
        for j in range(len(cur) - 1, 0, -1):
            if cur[j][2] == 'b':
                if len(cur) - j <= 2: cut = j
                break
        k -= len(cur) - cut
        pages.append(cur[:cut]); cur, used = [], 0
    if cur:
        pages.append(cur)
    out = []
    for pg in pages:
        while pg and pg[-1][2] == 'b': pg = pg[:-1]
        segs = []
        for r, (ss, t, kind) in enumerate(pg):
            for x, at, codes in ss:
                segs.append((3 + r, x, at, codes))
        out.append(segs)
    return out


def build(rom, width, bank0=ITD_BANK0):
    nm = S.names(rom)
    jm = masks(rom)
    jobnames = menu.job_names(rom)[0]
    assert len(jobnames) == 22
    seen, entries = set(), {}
    for i, body, claims in E.ENTRIES:
        assert i not in seen, 'itemdesc: item $%02X twice' % i
        seen.add(i)
        check(rom, i, claims, jm)
        pages = pages_of(rom, i, body, width, nm, jm, jobnames)
        assert 1 <= len(pages) <= 3, 'itemdesc: item $%02X: %d pages' % (i, len(pages))
        entries[i] = bytes([len(pages)]) + b''.join(S.page_bytes(0, sg) for sg in pages)
    missing = [i for i in range(1, 0xC8) if i not in entries and i not in (0x57, 0xA5)]
    assert not missing, 'itemdesc: no description for %s' % ', '.join('$%02X' % i for i in missing)
    banks = {bank0: bytearray(0x300)}
    idx = banks[bank0]
    bank, data = bank0, banks[bank0]
    for i in sorted(entries):
        e = entries[i]
        if len(data) + len(e) > 0x4000:
            bank += 1
            data = banks.setdefault(bank, bytearray())
        a = 0x4000 + len(data)
        data += e
        idx[3 * i:3 * i + 3] = bytes([bank, a & 255, a >> 8])
    for b in banks.values():
        b.extend(bytes(0x4000 - len(b)))
    return banks, {i: e[0] for i, e in entries.items()}


if __name__ == '__main__':
    import sys, os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from data import Rom
    import ui
    rom = Rom(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'build', 'ff3_en.nes'))
    banks, np_ = build(rom, ui.width)
    print('banks', sorted(banks), 'entries', len(np_), 'pages', sum(np_.values()),
          'multi', ['$%02X' % i for i, n in np_.items() if n > 1])
    nm = S.names(rom); jm = masks(rom); jn = menu.job_names(rom)[0]
    for a in sys.argv[1:]:
        i = int(a, 0)
        body = [b for j, b, c in E.ENTRIES if j == i][0]
        for k, pg in enumerate(pages_of(rom, i, body, ui.width, nm, jm, jn)):
            print('--- page', k + 1)
            for row, x, at, codes in pg:
                print('%2d %3d %02X %s' % (row, x, at, text.decode(codes)))
