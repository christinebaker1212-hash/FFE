"""Mock-ups of the FF2 native menus (owner review before building, as tools/gb/mockup.py for FF1).
FF2's portraits and window frame come from the user's NES ROM; letters from our Latin font; the
window gradient and hand as FF1's native menus. Party values are invented sample data.
Output goes to the path given (scratch only: it contains ROM graphics, never commit it).

usage: python3 tools/gb2n/mockup.py NES_ROM OUTDIR"""
import os, sys, json
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import latin_font as LF

HDR, BANK = 16, 0x4000
OUT = (0, 8, 32)                          # outside the windows (FF1 native)
GREY, WHITE = (80, 80, 80), (232, 232, 232)
YEL = (248, 208, 72)                      # titles
DIM = (120, 136, 184)                     # labels
GRAD = [(0, 40, 136), (0, 16, 56)]        # window gradient top -> bottom (FF1 native)
BAR_ON, BAR_ON2, BAR_OFF = (88, 216, 248), (248, 248, 160), (0, 16, 48)
UP = (120, 232, 120)


# narrow digits for numbers (4 px wide, 7 rows; our own)
NUM = {
    '0': ['.##.', '#..#', '#..#', '#..#', '#..#', '#..#', '.##.'],
    '1': ['.#..', '##..', '.#..', '.#..', '.#..', '.#..', '###.'],
    '2': ['.##.', '#..#', '...#', '..#.', '.#..', '#...', '####'],
    '3': ['###.', '...#', '...#', '.##.', '...#', '...#', '###.'],
    '4': ['..#.', '.##.', '#.#.', '#.#.', '####', '..#.', '..#.'],
    '5': ['####', '#...', '###.', '...#', '...#', '#..#', '.##.'],
    '6': ['.##.', '#...', '#...', '###.', '#..#', '#..#', '.##.'],
    '7': ['####', '...#', '..#.', '..#.', '.#..', '.#..', '.#..'],
    '8': ['.##.', '#..#', '#..#', '.##.', '#..#', '#..#', '.##.'],
    '9': ['.##.', '#..#', '#..#', '.###', '...#', '...#', '.##.'],
    '/': ['...#', '...#', '..#.', '.#..', '.#..', '#...', '#...'],
    ':': ['.', '#', '.', '.', '.', '#', '.'],
    '%': ['#..#', '#..#', '..#.', '.#..', '.#..', '#..#', '#..#'],
    'x': ['....', '....', '#..#', '.##.', '.##.', '#..#', '#..#'],
}


class Rom:
    def __init__(self, path):
        self.d = open(path, 'rb').read()

    def bank(self, n):
        return self.d[HDR + n * BANK:HDR + (n + 1) * BANK]


def tile_px(d):
    return [[((d[r] >> (7 - c)) & 1) | (((d[8 + r] >> (7 - c)) & 1) << 1) for c in range(8)] for r in range(8)]


def portrait(rom, i):
    b9, fix = rom.bank(9), rom.bank(31)
    o = fix[0x276A + i] * 16
    px = [[0] * 24 for _ in range(32)]
    for t in range(12):
        tp = tile_px(b9[o + 16 * t:o + 16 * t + 16])
        for r in range(8):
            for c in range(8):
                px[(t // 3) * 8 + r][(t % 3) * 8 + c] = tp[r][c]
    return px


class Screen:
    def __init__(self, rom):
        self.rom = rom
        self.im = Image.new('RGB', (160, 144), OUT)
        put = self.im.putpixel
        self.im.putpixel = lambda xy, c: put(xy, c) if 0 <= xy[0] < 160 and 0 <= xy[1] < 144 else None
        b9 = rom.bank(9)
        self.frame = {t: tile_px(b9[0x0320 + 16 * t:0x0320 + 16 * t + 16]) for t in range(0xF7, 0xFF)}

    def win(self, x, y, w, h, top=None, bot=None):
        X, Y, W, H = 8 * x, 8 * y, 8 * w, 8 * h
        top = GRAD[0] if top is None else top
        bot = GRAD[1] if bot is None else bot
        for yy in range(H):
            f = yy / max(1, H - 1)
            c = tuple(int(top[k] + (bot[k] - top[k]) * f) for k in range(3))
            for xx in range(W):
                self.im.putpixel((X + xx, Y + yy), c)
        def put(t, tx, ty):
            p = self.frame[t]
            for r in range(8):
                for c in range(8):
                    v = p[r][c]
                    if v == 0: self.im.putpixel((8 * tx + c, 8 * ty + r), OUT)
                    elif v == 1: self.im.putpixel((8 * tx + c, 8 * ty + r), GREY)
                    elif v == 3: self.im.putpixel((8 * tx + c, 8 * ty + r), WHITE)
        for i in range(w):
            put(0xF8, x + i, y); put(0xFD, x + i, y + h - 1)
        for j in range(h):
            put(0xFA, x, y + j); put(0xFB, x + w - 1, y + j)
        put(0xF7, x, y); put(0xF9, x + w - 1, y); put(0xFC, x, y + h - 1); put(0xFE, x + w - 1, y + h - 1)

    def glyph(self, ch, X, Y, col, table=None):
        g = (table or LF.G).get(ch)
        if g is None: return 4
        dy = 1 if ch in LF.DESC and ch not in NUM else 0
        w = 0
        for r, row in enumerate(g):
            for c, v in enumerate(row):
                if v == '#':
                    self.im.putpixel((X + c, Y + r + dy), col); w = max(w, c + 1)
        return w

    def text(self, s, x, y, col=WHITE):
        """tile-aligned text (one letter a tile, as FF1's menus)"""
        for k, ch in enumerate(s):
            if ch != ' ': self.glyph(ch, 8 * x + 8 * k, 8 * y, col)

    def ptext(self, s, X, Y, col=WHITE, cond=True, right=False):
        """proportional text at pixel X (condensed letters, 1-px gaps); right: X is the right edge"""
        tab = dict(LF.COND if cond else LF.G)
        tab.update(NUM)
        def width(ch):
            g = tab.get(ch) or LF.G.get(ch)
            if ch == ' ': return 3
            return max((max((c for c, v in enumerate(row) if v == '#'), default=-1) + 1) for row in g) if g else 4
        if right: X -= sum(width(ch) + 1 for ch in s) - 1
        for ch in s:
            if ch == ' ': X += 3; continue
            self.glyph(ch, X, Y, col, tab if ch in tab else LF.G)
            X += width(ch) + 1
        return X

    def portrait(self, i, X, Y, cols=(None, GREY, None, WHITE)):
        px = portrait(self.rom, i)
        for r in range(32):
            for c in range(24):
                v = px[r][c]
                if v == 0: self.im.putpixel((X + c, Y + r), (0, 0, 0))
                elif v == 2: self.im.putpixel((X + c, Y + r), (8, 16, 144) if cols[2] is None else cols[2])
                else: self.im.putpixel((X + c, Y + r), cols[v])

    def bar(self, X, Y, w, frac, on=BAR_ON):
        d = ImageDraw.Draw(self.im)
        d.rectangle((X, Y, X + w - 1, Y + 3), fill=BAR_OFF)
        n = int(round((w - 2) * frac))
        if n: d.rectangle((X + 1, Y + 1, X + n, Y + 2), fill=on)

    def hand(self, X, Y):
        H = ["..####..", ".#....##", "#..#....", "#.##.###", "#....#..", ".#....##", "..#####.", "........"]
        HAND = ["...###..........", "..#...#.........", "..#...#######...", "..#.........#...",
                "###...#######...", "#.#.........#...", "#.#....#####....", "#.#........#....",
                ".##....####.....", "..#.......#.....", "...#######......"]
        for r, row in enumerate(HAND):
            for c, v in enumerate(row):
                if v == '#': self.im.putpixel((X + c, Y + r), (0, 0, 0))
        fill = [(r, c) for r, row in enumerate(HAND) for c, v in enumerate(row) if v == '.' and 0 < c < 12
                and '#' in row[:c] and '#' in row[c:]]
        for r, c in fill: self.im.putpixel((X + c, Y + r), WHITE)

    def save(self, path, scale=3):
        self.im.resize((160 * scale, 144 * scale), Image.NEAREST).save(path)


PARTY = [dict(id=0, name='Firion', hp=(486, 512), mp=(38, 52), st='',
              stats=dict(Str=24, Agi=18, Sta=21, Int=9, Spr=11, Mag=14), up={'Str', 'Sta'},
              skills=[('Sword', 6, 72), ('Shield', 4, 31), ('Bow', 2, 55), ('Fist', 1, 10)], ev=(3, 40), mev=(2, 15),
              spells=[('Fire', 4, 63, 4), ('Cure', 3, 20, 3), ('Blink', 2, 88, 2)]),
         dict(id=1, name='Maria', hp=(301, 330), mp=(91, 96), st='Venom',
              stats=dict(Str=12, Agi=20, Sta=13, Int=22, Spr=17, Mag=19), up={'Int'},
              skills=[('Bow', 5, 40), ('Staff', 3, 66)], ev=(4, 12), mev=(3, 70),
              spells=[('Cure', 5, 12, 5), ('Life', 2, 41, 6), ('Holy', 1, 80, 9), ('Basuna', 3, 5, 3)]),
         dict(id=2, name='Guy', hp=(744, 790), mp=(12, 20), st='',
              stats=dict(Str=31, Agi=11, Sta=29, Int=6, Spr=8, Mag=7), up={'Str', 'Sta', 'Agi'},
              skills=[('Axe', 7, 18), ('Fist', 3, 90)], ev=(1, 60), mev=(1, 0),
              spells=[('Change', 1, 30, 1)]),
         dict(id=3, name='Minwu', hp=(398, 398), mp=(140, 162), st='',
              stats=dict(Str=10, Agi=14, Sta=12, Int=18, Spr=28, Mag=26), up=set(),
              skills=[('Staff', 4, 50)], ev=(2, 20), mev=(5, 33),
              spells=[('Cure', 6, 45, 6), ('Basuna', 4, 10, 4), ('Wall', 3, 70, 6), ('Life', 3, 2, 6)])]


def main_menu(rom, out):
    s = Screen(rom)
    s.win(0, 0, 12, 18)
    for k, m in enumerate(PARTY):
        y = 8 + 32 * k
        s.portrait(m['id'], 8, y)
        s.ptext(m['name'], 36, y + 1, WHITE, cond=False)
        s.ptext('HP', 36, y + 10, DIM); s.ptext('%d/%d' % m['hp'], 88, y + 10, WHITE, right=True)
        s.ptext('MP', 36, y + 18, DIM); s.ptext('%d/%d' % m['mp'], 88, y + 18, WHITE, right=True)
        if m['st']: s.ptext(m['st'], 36, y + 25, (232, 136, 200))
        else: s.bar(36, y + 27, 52, m['hp'][0] / m['hp'][1], (120, 232, 120))
    s.win(12, 0, 8, 11)
    for i, c in enumerate(['Items', 'Magic', 'Equip', 'Status', 'Words', 'Order', 'Config', 'Save', 'Extras']):
        s.ptext(c, 108, 8 + 8 * i + (1 if i else 1), WHITE, cond=False)
    s.hand(94, 39)
    s.win(12, 11, 8, 7)
    s.ptext('Altair', 104, 96, YEL)
    s.ptext('Time', 104, 105, DIM); s.ptext('12:34', 150, 105, WHITE, right=True)
    s.ptext('Gil', 104, 114, DIM); s.ptext('124580', 150, 114, WHITE, right=True)
    s.ptext('Words', 104, 123, DIM); s.ptext('9/16', 150, 123, WHITE, right=True)
    s.save(os.path.join(out, 'ff2n_menu_main.png'))


def status(rom, out, page):
    m = PARTY[0]
    s = Screen(rom)
    s.win(0, 0, 20, 6)
    s.portrait(m['id'], 8, 8)
    s.ptext(m['name'], 36, 9, WHITE, cond=False)
    s.ptext('HP', 36, 18, DIM); s.ptext('%d/%d' % m['hp'], 88, 18, WHITE, right=True)
    s.ptext('MP', 36, 27, DIM); s.ptext('%d/%d' % m['mp'], 88, 27, WHITE, right=True)
    s.ptext('Front row', 150, 18, DIM, right=True)
    s.ptext('Right-handed', 150, 27, DIM, right=True)
    s.ptext('Status' if page == 0 else 'Skills', 150, 9, YEL, right=True)
    s.ptext('< %d/2 >' % (page + 1), 150, 36, DIM, right=True)
    if page == 0:
        s.win(0, 6, 10, 12)
        s.ptext('Growth', 8, 54, YEL)
        for i, (k, v) in enumerate(m['stats'].items()):
            y = 64 + 9 * i
            long = dict(Str='Strength', Agi='Agility', Sta='Stamina', Int='Intellect', Spr='Spirit', Mag='Magic')[k]
            s.ptext(long, 8, y, WHITE)
            s.ptext(str(v), 58, y, WHITE, right=True)
            if k in m['up']: s.ptext('+1', 62, y, UP)
        s.ptext('+ rose in the', 8, 121, DIM)
        s.ptext('last battle', 8, 129, DIM)
        s.win(10, 6, 10, 12)
        s.ptext('Battle', 88, 54, YEL)
        for i, (k, v) in enumerate([('Attack', '4x 86'), ('Hit', '92%'), ('Defense', '41'), ('Evade', '3x 40%'),
                                    ('M.Evade', '2x 15%'), ('Weight', 'light')]):
            y = 64 + 9 * i
            s.ptext(k, 88, y, WHITE); s.ptext(v, 150, y, WHITE, right=True)
    else:
        s.win(0, 6, 20, 12)
        s.ptext('Weapon / evade', 8, 54, YEL); s.ptext('next level', 150, 54, DIM, right=True)
        rows = m['skills'] + [('Evade', m['ev'][0], m['ev'][1]), ('M.Evade', m['mev'][0], m['mev'][1])]
        for i, (k, lv, ex) in enumerate(rows):
            y = 64 + 10 * i
            s.ptext(k, 8, y, WHITE)
            s.ptext('Lv', 52, y, DIM); s.ptext(str(lv), 74, y, WHITE, right=True)
            s.bar(80, y + 2, 52, ex / 100, BAR_ON2 if ex >= 80 else BAR_ON)
            s.ptext('%d%%' % ex, 150, y, WHITE, right=True)
    s.save(os.path.join(out, 'ff2n_menu_status%d.png' % (page + 1)))


def magic(rom, out):
    m = PARTY[1]
    s = Screen(rom)
    s.win(0, 0, 20, 6)
    s.portrait(m['id'], 8, 8)
    s.ptext(m['name'], 36, 9, WHITE, cond=False)
    s.ptext('MP', 36, 18, DIM); s.ptext('%d/%d' % m['mp'], 100, 18, WHITE, right=True)
    s.ptext('Use  Swap  Forget', 36, 30, WHITE)
    s.hand(20, 27) if False else None
    s.win(0, 6, 20, 12)
    s.ptext('Spell', 16, 54, YEL); s.ptext('Lv', 74, 54, YEL); s.ptext('MP', 150, 54, YEL, right=True)
    for i, (nm, lv, ex, mp) in enumerate(m['spells']):
        y = 64 + 10 * i
        s.ptext(nm, 16, y, WHITE, cond=False)
        s.ptext(str(lv), 80, y, WHITE, right=True)
        s.bar(86, y + 2, 40, ex / 100, BAR_ON2 if ex >= 80 else BAR_ON)
        s.ptext(str(mp), 150, y, WHITE, right=True)
    s.hand(0, 61)
    s.ptext('Cure  L5', 16, 112, YEL)
    s.ptext('Restores HP. Each', 16, 121, WHITE)
    s.ptext('level heals more.', 16, 129, WHITE)
    s.save(os.path.join(out, 'ff2n_menu_magic.png'))


def words(rom, out):
    s = Screen(rom)
    names = json.load(open(os.path.join(HERE, '..', '..', 'script', 'ff2', 'names.json')))
    kw = [e['en'] for e in names if 0xF1 <= e['id'] <= 0xFF][:9]
    s.win(0, 0, 20, 10)
    s.ptext('Words', 8, 9, YEL); s.ptext('9 / 16', 150, 9, DIM, right=True)
    for i, w in enumerate(kw):
        x = 18 + 72 * (i % 2); y = 20 + 10 * (i // 2)
        s.ptext(w, x, y, WHITE)
    s.hand(4 + 72 * 0, 17 + 10 * 1)
    s.win(0, 10, 20, 8)
    s.ptext(kw[2], 8, 88, YEL)
    s.ptext('From', 8, 98, DIM); s.ptext('Hilda, at Altair', 40, 98, WHITE)
    s.ptext('Ask', 8, 107, DIM); s.ptext('rebel soldiers; Gordon', 40, 107, WHITE)
    s.ptext('', 8, 116, DIM); s.ptext('at Kashuon', 40, 116, WHITE)
    s.ptext('Asked 3 people so far', 8, 127, DIM)
    s.save(os.path.join(out, 'ff2n_menu_words.png'))


def extras(rom, out):
    s = Screen(rom)
    s.win(0, 0, 20, 4)
    s.ptext('Extras', 8, 12, YEL)
    s.win(0, 4, 20, 14)
    for i, (nm, note) in enumerate([('Sound Test', '52 songs'), ('Bestiary', '64 / 128 met'), ('Arena', 'any save file'),
                                    ('Window colour', 'gradient'), ('Cursor memory', 'On')]):
        y = 44 + 14 * i
        s.ptext(nm, 20, y, WHITE, cond=False); s.ptext(note, 150, y, DIM, right=True)
    s.hand(2, 41)
    s.save(os.path.join(out, 'ff2n_menu_extras.png'))


def main():
    rom = Rom(sys.argv[1]); out = sys.argv[2]
    os.makedirs(out, exist_ok=True)
    main_menu(rom, out); status(rom, out, 0); status(rom, out, 1); magic(rom, out); words(rom, out); extras(rom, out)
    print('wrote mock-ups to', out)


if __name__ == '__main__':
    main()
