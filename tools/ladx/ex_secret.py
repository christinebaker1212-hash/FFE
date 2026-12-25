"""The secret screens of the EX version (ex_secret.s): pages, letters, symbols.

The 64 symbols, their order and the cipher are those of the Oracle games, read from the user's ROMs."""
import font_ex, menus, signs
COLS, ROWS = 18, 12                      # the window: columns 1-18, rows 5-16 of the screen
EXTRA = {'#': '.#.#.|#####|.#.#.|.#.#.|#####|.#.#.|.....', '$': '..#..|.####|#.#..|.###.|..#.#|####.|..#..', '%': '##..#|##.#.|...#.|..#..|.#...|.#.##|#..##',
         '+': '.....|..#..|..#..|#####|..#..|..#..|.....', '=': '.....|.....|#####|.....|#####|.....|.....', '@': '.###.|#...#|#.###|#.#.#|#.###|#....|.###.'}
PAGES = [
    [(6, 'For which file?'), (15, 'The B Button goes back.')],
    [(8, 'Tell a secret'), (10, 'Hear a secret'), (12, 'Message speed'), (15, 'The B Button goes back.')],
    [(5.75, 'Enter every symbol of the'), (7.25, 'secret, 15 or 20 of them.'), (9.5, 'The A Button adds one,'), (11, 'the B Button takes one off.'), (13.25, 'Then press the START Button.')],
    [],
    [(5.25, 'For a ring appraiser abroad:')],
    [(6, 'This file has no secret yet.'), (8.5, 'Wake two of the Instruments'), (10, 'of the Sirens, then save.')],
    [(7, 'That is not a secret.'), (9.5, 'Check every symbol again.')],
    [(7, 'This file was already told'), (8.5, 'a secret from that land.')],
    [(6, 'A secret from Labrenne!'), (8.5, 'In return you got'), (10, 'a Secret Seashell!')],
    [(6, 'A secret from Holodrum!'), (8.5, 'In return you got'), (10, 'a Secret Seashell!')],
    [(6, 'A secret from Labrenne!'), (8.5, 'In return you got'), (10, '200 Rupees!')],
    [(6, 'A secret from Holodrum!'), (8.5, 'In return you got'), (10, '200 Rupees!')],
    [(6, 'A secret of rings!'), (8.5, 'Nobody on this island knows'), (10, 'what to do with it.')],
]
LEFT = {1: 24, 0: 0}                     # pages with a list start at a fixed column
NUMBERS = {0: ((8, 0xAB), (10, 0xAC), (12, 0xAD))}
# what the secret may hold: bit of the ring byte (+$80: equipment bit), row, column, words
LABELS = [(0x04, 11, 2, 'Octo Ring'), (0x08, 11, 10, 'Moblin Ring'), (0x10, 13, 2, 'Like Ring'), (0x40, 13, 10, 'Original Ring'), (0x81, 15, 2, 'Pegasus Boots'), (0x82, 15, 10, 'Magic Rod')]
KEY_Y = 83                               # screen line of the first row of the 64 symbols; 13 lines a row
def _put(px, x, y, s):
    for c in s:
        if c != ' ':
            for j, r in enumerate(font_ex.GLYPH[c]):
                for i, v in enumerate(r):
                    if v == '#': px[y + j][x + i] = 1
        x += font_ex.width(c)
    return x
def _w(s): return sum(map(font_ex.width, s)) - 1
def _bits(cell): return bytes(sum(v << (7 - i) for i, v in enumerate(r)) for r in cell)
def sym_tile(c):
    if c in EXTRA: g = EXTRA[c].split('|')
    else: g = menus.GLYPH[c]
    w = len(g[0]); x = (8 - w) // 2; rows = [[0] * 8 for _ in range(8)]
    for j, r in enumerate(g[:8]):
        for i, v in enumerate(r):
            if v == '#': rows[j][x + i] = 1
    return _bits(rows)
def source(jp, oracle, db):
    """assembler text of the data for ex_secret.s"""
    ages = oracle['ages']; o = lambda a: 3 * 0x4000 + a - 0x4000
    syms = ages[o(0x4B0A):o(0x4B4A)].decode('ascii'); keys = ages[o(0x4ADA):o(0x4ADA) + 48]
    assert syms.startswith('ABCDEFGHJKLMN') and len(set(syms)) == 64 and max(keys) < 64
    s = oracle['seasons']; assert s[o(0x4B0A):o(0x4B4A)].decode('ascii') == syms and s[o(0x4ADA):o(0x4ADA) + 48] == keys, 'the two games differ'
    out = 'SymTiles:\n' + db(b''.join(map(sym_tile, syms))) + '\nKeys:\n' + db(keys) + '\n'
    t = signs.draw(jp, 0x2F, ('Secret', 'words')); ids = {}; m = []
    for i in range(15): m.append(ids.setdefault(t[i * 16:i * 16 + 16], 0xB0 + len(ids)))
    out += 'SignTiles:\n' + db(b''.join(ids).ljust(15 * 16, b'\0')) + '\nSignMap:\n' + db(bytes(m)) + '\n'
    nt = bytearray([0x7E] * 256)
    for c, n in menus.TILE.items(): nt[ord(c)] = n
    out += 'NameTile:\n' + db(nt) + '\n'
    head = 'Pages:\n'; body = ''; line = None; labels = 'Labels:\n'
    for n, page in enumerate(PAGES):
        px = [[0] * (COLS * 8) for _ in range(ROWS * 8)]
        for row, s_ in page:
            w = _w(s_); x = LEFT.get(n) if n in LEFT and row != 15 else None
            x = x if x else (COLS * 8 - w) // 2; assert x >= 1 and x + w <= COLS * 8 - 1, (s_, w); _put(px, x, int((row - 5) * 8) - 1 if row > 5 else 0, s_)
        if n == 3:
            for k, c in enumerate(syms):
                for y, b in enumerate(sym_tile(c)):
                    for i in range(8): px[KEY_Y - 40 + 13 * (k // 16) + y][8 + 8 * (k % 16) + i] |= b >> (7 - i) & 1
        cells = {bytes(8): 0}; mp = bytearray(); at = bytearray([8] * (COLS * ROWS))
        for r in range(ROWS):
            for c in range(COLS): mp.append(cells.setdefault(_bits([px[r * 8 + y][c * 8:c * 8 + 8] for y in range(8)]), len(cells)))
        def cell(row, col, v, a=8): i = (row - 5) * COLS + col - 1; assert mp[i] in (0, v) or a == 8, (n, row, col); mp[i] = v; at[i] = a
        for row, v in NUMBERS.get(n, ()): cell(row, 5, v, 0)
        if n == 0:
            for row in (8, 10, 12): [cell(row, 8 + k, 0x7E, 0) for k in range(5)]
        if n == 1: [cell(6, 7 + k, 0x7E, 0) for k in range(5)]; cell(12, 15, 0x7E, 0)
        if n == 3:
            line = len(cells); cells[bytes(6) + b'\x7E\0'] = line
            for k in range(20): cell(6 + 2 * (k // 10), 4 + k % 10 + (k % 10 > 4), line)
        if n == 4:
            for bit, row, col, w_ in LABELS:
                t = [_bits(c) for c in menus.strip([(0, w_)], (menus.textw(w_) + 7) // 8)]; first = len(cells)
                for c, b in enumerate(t): cells[('label', bit, c, b)] = first + c
                a = 0x9800 + 32 * row + col; assert col + len(t) <= 19, w_
                labels += ' db $%02X, $%02X, $%02X, %d, %d\n' % (bit, a & 255, a >> 8, first, len(t))
        tl = [k if isinstance(k, bytes) else k[3] for k, v in sorted(cells.items(), key=lambda q: q[1])]
        assert len(tl) <= 0xB0, (n, len(tl)); assert [v for k, v in sorted(cells.items(), key=lambda q: q[1])] == list(range(len(tl)))
        head += ' db %d, 0\n dw PT%d, PA%d, PM%d, 0\n' % (len(tl), n, n, n)
        body += 'PT%d:\n%s\nPA%d:\n%s\nPM%d:\n%s\n' % (n, db(b''.join(tl)), n, db(at), n, db(mp))
    return out + labels + ' db 0\nLineTile: db %d\n' % line + head + body
def patches(put, L):
    lo8 = lambda n: bytes([L[n] & 255, L[n] >> 8])
    assert L['SecretHookEnd'] <= 0x267B
    put(1, 0x47D6, b'\xCD' + lo8('SecretHook'), b'\xCD\x32\x5E')
    # the arrow among three commands: call, then on to the sprite of the chosen file
    put(1, 0x493C, b'\xCD' + lo8('SecretArrow') + b'\x18\x28' + b'\0' * 40, bytes.fromhex('f0cce603280bcdab6c'))
    # A: Erase (mode 4), Copy (mode 5), or Secret (state $20 of this mode)
    put(1, 0x49F3, bytes.fromhex('fa00d0fe022806c604ea95dbafcb37ea96db18cc'), bytes.fromhex('afea96dbfa00d0a7'))
