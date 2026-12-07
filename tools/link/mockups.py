"""Mock-ups of the Link Battle screens (docs/link-battle.md), drawn at Game Boy resolution.

    python3 tools/link/mockups.py [OUTDIR]        (default docs/link-battle/mockups)

Every screen is 160 x 144 (20 x 18 tiles) and is drawn twice: Game Boy Color colours and the
plain Game Boy's four shades. Text uses the project's own font (tools/latin_font.py) on the
8 x 8 grid. The character figures are PLACEHOLDERS drawn here: the real build takes each game's
own field and battle sprites from the user's ROMs. Sprites are counted per scanline and the
script stops if a line would carry more than the hardware's 10.
"""
import os, sys
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import latin_font as LF

W, H, SCALE = 160, 144, 3

# ---- colours ---------------------------------------------------------------------------
DMG = [(224, 248, 208), (136, 192, 112), (52, 104, 86), (8, 24, 32)]
S0, S1, S2, S3 = DMG

PAL = {
    'cgb': {
        'win':   [(20, 36, 92), (6, 8, 30), (150, 170, 230), (248, 248, 248)],
        'hi':    (248, 216, 88),        # headings, values being changed
        'dim':   (120, 136, 190),       # empty rows, help line
        'bad':   (240, 96, 80),
        'good':  (112, 224, 136),
        'stage': [(28, 30, 52), (54, 60, 96), (70, 78, 120), (104, 116, 168)],
        'outline': (12, 12, 20), 'skin': (248, 208, 168),
    },
    'dmg': {
        'win':   [S0, S3, S2, S3],
        'hi':    S3, 'dim': S2, 'bad': S3, 'good': S3,
        'stage': [S1, S1, S0, S2],
        'outline': S3, 'skin': S0,
    },
}
# CGB body colours of the placeholder figures (the real ones are each sprite's own palette)
BODY = {
    'red': (208, 52, 52), 'green': (60, 156, 72), 'orange': (228, 136, 40),
    'white': (236, 236, 236), 'blue': (60, 80, 200), 'crimson': (196, 40, 104),
    'teal': (40, 160, 168), 'purple': (136, 72, 192), 'brown': (150, 96, 50),
    'grey': (150, 150, 160), 'gold': (216, 176, 56), 'navy': (40, 56, 120), 'pink': (232, 120, 176),
}

# ---- placeholder figures (0 transparent, 1 outline, 2 body, 3 skin/light) ----------------
FRONT = [
    ".....111111.....", "....12222221....", "...1222222221...", "...1223333221...",
    "...1231331321...", "...1233333321...", "....11333311....", "...1122222211...",
    "..123122221321..", "..133122221331..", "..111222222111..", "...1222222221...",
    "...1221111221...", "...1221..1221...", "...1111..1111...", "................"]
HAT = [".......11.......", "......1221......", ".....122221.....", "..111222222111.."]
HOOD = ["....11111111....", "...1222222221...", "..122222222221..", "..122333333221.."]
BACK = FRONT[:3] + ["...1222222221..."] * 3 + ["....11222211...."] + FRONT[7:]
SIDE = [  # 16 x 24, facing left (as the party faces in the three games' battles)
    "......11111.....", ".....1222221....", "....122222221...", "....133322221...",
    "...1313322221...", "...1333332221...", "....133332221...", ".....1111111....",
    "....1222222221..", "...12222222221..", "..1331222222221.", "..1331222222221.",
    "...11222222221..", "....122222221...", "....122222221...", "....122111221...",
    "....12211.1221..", "....1221..1221..", "...12221..12221.", "...11111..11111.",
    "................", "................", "................", "................"]
SIDE_ACT = [  # stepping forward, arm out
    "......11111.....", ".....1222221....", "....122222221...", "....133322221...",
    "...1313322221...", "...1333332221...", "....133332221...", ".11..1111111....",
    "1331222222221...", "1331222222222111", ".111222222221...", "....12222222111.",
    "....122222221...", "....122222221...", "....122222221...", "...1221111221...",
    "..1221....1221..", ".1221......1221.", "12221......12221", "11111......11111",
    "................", "................", "................", "................"]
HEAD = [  # 8 x 8 turn-order icon
    "..1111..", ".122221.", "12333321", "13133131", "13333331", ".133331.", "..1111..", "........"]


def figure(kind, head):
    rows = {'front': FRONT, 'back': BACK, 'side': SIDE, 'act': SIDE_ACT}[kind][:]
    if kind == 'front' and head == 'hat':
        rows = HAT + ["...1233333321...", "...1231331321...", "....11333311...."] + FRONT[7:]
    elif kind == 'front' and head == 'hood':
        rows = HOOD + ["..123133131321..".replace('..1', '..1'), "...1233333321...", "....11333311...."] + FRONT[7:]
    elif kind == 'back' and head == 'hat':
        rows = HAT + ["...1222222221..."] * 2 + ["....11222211...."] + FRONT[7:]
    elif kind == 'back' and head == 'hood':
        rows = HOOD[:3] + ["..122222222221.."] + ["...1222222221..."] * 2 + ["....11222211...."] + FRONT[7:]
    return [r[:16].ljust(16, '.') for r in rows]


# ---- example parties (names from the translation; classes / jobs are the games' own) ----
def M(name, cls, colour, head='hair', lv=0, hp=0, fp=0, st='', src=None):
    return dict(name=name, cls=cls, col=colour, head=head, lv=lv, hp=hp, fp=fp, st=st, src=src)

# FF1 classes 0-11 (Warrior .. Black Wizard), FF3 jobs 0-21 (Onion Knight .. Ninja), FF2 ids as the save
# record's character id (0 Firion, 1 Maria, 2 Guy, then the guests: to be confirmed on the contact sheet)

FF1_PARTY = [M('Kirin', 'Knight', 'red', 'hair', 50, 4310, 0, src=(1, 6, 0)),
             M('Sora', 'Ninja', 'green', 'hood', 50, 3880, 60, src=(1, 7, 0)),
             M('Tetsu', 'Super Monk', 'orange', 'hair', 50, 4980, 0, src=(1, 8, 0)),
             M('Yuki', 'White Wizard', 'white', 'hat', 50, 2940, 220, src=(1, 10, 0))]
FF2_PARTY = [M('Firion', 'Firion', 'navy', 'hair', 0, 6120, 90, src=(2, 0, 0)),
             M('Maria', 'Maria', 'purple', 'hair', 0, 4870, 410, src=(2, 1, 0)),
             M('Guy', 'Guy', 'brown', 'hair', 0, 7400, 40, src=(2, 2, 0)),
             M('Minwu', 'Minwu (guest)', 'white', 'hood', 0, 4100, 520, src=(2, 3, 0))]
FF3_PARTY = [M('Luneth', 'Dragon Knight', 'blue', 'hair', 62, 5210, 40, src=(3, 11, 0)),
             M('Arc', 'Sage', 'crimson', 'hat', 62, 3460, 380, src=(3, 20, 1)),
             M('Refia', 'Ninja', 'teal', 'hood', 62, 4790, 30, src=(3, 21, 2)),
             M('Ingus', 'Viking', 'gold', 'hair', 62, 6300, 0, src=(3, 12, 3))]

# poses inside each game's set (index into its pose table) and the tile order of a pose:
# checked by eye on tools/link/sprites.py's contact sheets
POSE = {1: dict(stand=0, attack=2, cast=4, hurt=6, order='rows'),
        2: dict(stand=0, attack=2, cast=4, hurt=6, order='rows'),
        3: dict(stand=0, attack=3, cast=4, hurt=6, order='rows')}
ROMS = None          # tools/link/sprites.Roms when the user's ROMs are in roms/


# ---- the screen ----------------------------------------------------------------------------
class Screen:
    def __init__(self, mode):
        self.mode = mode
        self.p = PAL[mode]
        self.img = Image.new('RGB', (W, H), self.p['stage'][0])
        self.objs = []          # (x, y, w, h) of sprite figures, for the per-line count

    def px(self, x, y, c):
        if 0 <= x < W and 0 <= y < H:
            self.img.putpixel((x, y), c)

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c)

    # BG: a backdrop of our own (no game's battle background): floor bands and lane marks
    def stage(self, top=0, rows=18):
        st = self.p['stage']
        for y in range(top * 8, (top + rows) * 8):
            band = (y // 8) % 2
            for x in range(W):
                c = st[1] if band else st[2]
                if self.mode == 'dmg':
                    c = S1 if (x % 8 == 4 and y % 8 == 4) else S0      # a plain field, dotted
                self.px(x, y, c)
        for x in range(0, W, 2):                 # the centre line between the two parties
            self.px(x, 56 if rows > 10 else top * 8 + rows * 4, st[3])

    def win(self, tx, ty, tw, th, fill=None):
        f, dark, light, _ = self.p['win']
        x0, y0, x1, y1 = tx * 8, ty * 8, (tx + tw) * 8 - 1, (ty + th) * 8 - 1
        self.rect(x0, y0, tw * 8, th * 8, fill or f)
        for x in range(x0 + 2, x1 - 1):
            self.px(x, y0 + 1, light); self.px(x, y1 - 1, light)
            self.px(x, y0, dark); self.px(x, y1, dark)
        for y in range(y0 + 2, y1 - 1):
            self.px(x0 + 1, y, light); self.px(x1 - 1, y, light)
            self.px(x0, y, dark); self.px(x1, y, dark)
        for cx, cy in ((x0 + 1, y0 + 1), (x1 - 1, y0 + 1), (x0 + 1, y1 - 1), (x1 - 1, y1 - 1)):
            self.px(cx, cy, dark)

    EXTRA = {
        '>': ["#......", "##.....", "###....", "####...", "###....", "##.....", "#......"],
        '<': ["...#...", "..##...", ".###...", "####...", ".###...", "..##...", "...#..."],
        '}': ["#......", "##.....", "###....", "####...", "###....", "##.....", "#......"],
        '_': [".......", ".......", ".......", ".......", ".......", ".......", "######."],
        '*': [".......", "...#...", "#.###.#", ".#####.", "..###..", ".##.##.", "#.....#"],
        '=': [".......", ".......", "######.", ".......", "######.", ".......", "......."],
        '|': ["...#...", "...#...", "...#...", "...#...", "...#...", "...#...", "...#..."],
        # placeholder item / magic icons (the real build uses FF3's icons, as the FF1 port does)
        '$': ["......#", ".....#.", "....#..", "#..#...", ".##....", ".##....", "#..#..."],   # sword
        '@': [".#####.", "#.....#", "#.###.#", "#.###.#", ".#.#.#.", "..#.#..", "...#..."],   # shield
        '^': ["..###..", ".#####.", "#######", "#.....#", "#.....#", ".......", "......."],   # helm
        '&': ["#.###.#", "#######", ".#####.", ".#####.", ".#####.", ".#...#.", "......."],   # armour
        '%': ["..#.#..", ".#.#.#.", ".#####.", ".#####.", "..###..", "..###..", "......."],   # gloves
        '~': ["...#...", "..#.#..", ".#...#.", "..#.#..", "...#...", "..###..", "..#.#.."],   # magic
        '{': ["..##...", "..##...", ".####..", "#....#.", "#....#.", "#....#.", ".####.."],   # potion
    }

    def text(self, tx, ty, s, c=None, dx=0, dy=0):
        if tx * 8 + dx + len(s) * 8 > W + 1 and s.strip():
            raise SystemExit('text past the right edge: %r' % s)
        c = c or self.p['win'][3]
        x, y = tx * 8 + dx, ty * 8 + dy
        for ch in s:
            g = self.EXTRA.get(ch) or LF.G.get(ch)
            if g:
                off = 1 if ch in LF.DESC else 0
                for r, row in enumerate(g):
                    for k, b in enumerate(row):
                        if b == '#':
                            self.px(x + k, y + r + off, c)
            x += 8

    def otext(self, x, y, s, c, oc):
        """Text with an outline at pixel x, y (damage numbers over the stage)."""
        for ddx, ddy in ((-1, 0), (1, 0), (0, -1), (0, 1), (1, 1)):
            self.text(0, 0, s, oc, max(0, x + ddx), y + ddy)
        self.text(0, 0, s, c, x, y)

    def sprite(self, rows, x, y, body, flip=False, count=True):
        cols = {'1': self.p['outline'], '3': self.p['skin']}
        if self.mode == 'cgb':
            cols['2'] = BODY[body]
        else:
            cols['2'] = S2 if body != 'rival' else S1
        for r, row in enumerate(rows):
            for k, b in enumerate(row[::-1] if flip else row):
                if b in cols:
                    self.px(x + k, y + r, cols[b])
        if count:
            self.objs.append((x, y, len(rows[0]), len(rows)))

    def fig(self, m, kind, x, y, rival=False, flip=False):
        body = m['col'] if self.mode == 'cgb' else ('rival' if rival else m['col'])
        self.sprite(figure(kind, m['head']), x, y, body, flip)

    def pic(self, m, x, y, pose='stand', flip=False, rival=False):
        """member m's battle picture (16 x 24): the game's own sprite from the ROM, else the stand-in"""
        if ROMS is not None and m.get('src'):
            g, i, mem = m['src']
            P = POSE[g]
            im = ROMS.picture(g, i, P[pose], member=mem, order=P['order'], flip=flip)
            px = [(xx, yy, im.getpixel((xx, yy))) for yy in range(24) for xx in range(16)]
            shade = {}
            if self.mode == 'dmg':
                # an OBJ palette: the set's three colours by brightness -> white, dark grey, black
                lum = lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
                cols = sorted({c[:3] for _, _, c in px if c[3]}, key=lum, reverse=True)
                shade = dict(zip(cols, [S1, S2, S3][3 - len(cols):] if len(cols) <= 3 else [S0, S1, S2, S3]))
            for xx, yy, c in px:
                if c[3]:
                    self.px(x + xx, y + yy, shade.get(c[:3], c[:3]))
            self.objs.append((x, y, 16, 24))
            return
        kind = 'act' if pose == 'attack' else 'side'
        body = m['col'] if self.mode == 'cgb' else ('rival' if rival else m['col'])
        self.sprite(figure(kind, m['head']), x, y, body, flip=flip)

    def head(self, m, x, y, rival=False, count=False):
        body = m['col'] if self.mode == 'cgb' else ('rival' if rival else m['col'])
        self.sprite(HEAD, x, y, body, count=count)

    def bar(self, x, y, w, frac, c):
        self.rect(x, y, w, 3, self.p['outline'])
        self.rect(x + 1, y + 1, max(0, int((w - 2) * frac)), 1, c)

    def check_lines(self, name):
        for y in range(H):
            n = sum(w // 8 for (ox, oy, w, h) in self.objs if oy <= y < oy + h)
            if n > 10:
                raise SystemExit('%s: line %d carries %d sprites (hardware limit 10)' % (name, y, n))

    def save(self, path):
        self.img.resize((W * SCALE, H * SCALE), Image.NEAREST).save(path)


# ---- the screens -------------------------------------------------------------------------
SCREENS = []

def screen(sid, title, note):
    def deco(fn):
        SCREENS.append((sid, title, note, fn))
        return fn
    return deco


def head_line(s, left, page='', count='', game=''):
    s.text(1, 0, left, s.p['hi'])
    if page:
        s.text(8, 0, page, s.p['hi'])
    if count:
        s.text(17, 0, count, s.p['dim'])
    if game:
        s.text(17, 0, game, s.p['dim'])


@screen('m01', 'Title menu: Link Battle before any save',
        "One row added to each game's own title menu (FF1 shown; FF2 and FF3 the same). It is there on a "
        "blank cartridge, before New Game: Continue is greyed, Link Battle is not. Everything else on the "
        "title stays as already approved.")
def m01(s):
    s.rect(0, 0, W, H, s.p['stage'][0])
    s.text(3, 3, 'FINAL FANTASY', s.p['hi'])
    s.text(3, 5, "(the game's own", s.p['dim']); s.text(3, 6, ' title picture)', s.p['dim'])
    s.win(3, 10, 15, 6)
    s.text(5, 11, 'Continue', s.p['dim'])
    s.text(5, 12, 'Start Over')
    s.text(5, 13, 'Link Battle', s.p['hi'])
    s.text(5, 14, 'Message Speed')
    s.text(4, 13, '>')


@screen('m02', 'Choose a party',
        "Your three save files (this cartridge's game only) and three custom parties. The lower window "
        "previews the highlighted one. On a blank cartridge only the custom slots can be picked, and an "
        "empty custom slot opens the editor.")
def m02(s):
    head_line(s, 'LINK BATTLE', game='FF1')
    s.win(0, 1, 20, 8)
    rows = [('File 1', 'Lv50 12:41', 1), ('File 2', 'Lv12  2:07', 1), ('File 3', 'empty', 0),
            ('Custom A', 'Lv50', 1), ('Custom B', 'empty', 0), ('Custom C', 'empty', 0)]
    for i, (a, b, ok) in enumerate(rows):
        c = None if ok else s.p['dim']
        s.text(2, 2 + i, a, c); s.text(19 - len(b), 2 + i, b, c)
    s.text(1, 2, '>')
    s.win(0, 9, 20, 9)
    for i, m in enumerate(FF1_PARTY):
        cx, cy = 1 + (i % 2) * 9, 10 + (i // 2) * 3
        s.pic(m, cx * 8 - 4, cy * 8 - 4)
        s.text(cx + 2, cy, m['name']); s.text(cx + 2, cy + 1, 'Lv%d' % m['lv'], s.p['dim'])
    s.text(1, 16, 'Played 12:41', s.p['dim'])


@screen('m03', 'Custom party: the four members (FF2: the guest slot)',
        "Own game only. FF2's fourth row picks a guest (Minwu, Josef, Gordon, Leila, Richard) or Leon, as the "
        "fourth member is in FF2. A opens a member; START checks the party and saves it to the slot.")
def m03(s):
    head_line(s, 'CUSTOM A', game='FF2')
    s.win(0, 1, 20, 13)
    for i, m in enumerate(FF2_PARTY):
        y = 2 + i * 3
        s.pic(m, 16, y * 8 - 4)
        s.text(5, y, m['name'])
        if i == 3:
            s.text(5, y + 1, 'Guest', s.p['dim']); s.text(11, y + 1, '<Minwu>', s.p['hi'])
        else:
            s.text(5, y + 1, 'HP %d' % m['hp'], s.p['dim'])
    s.text(1, 2, '>')
    s.win(0, 14, 20, 4)
    s.text(1, 15, 'A: edit  B: back', s.p['dim']); s.text(1, 16, 'START: save party', s.p['dim'])


def editor_foot(s):
    s.win(0, 14, 20, 4)
    s.text(1, 15, 'SELECT: next page', s.p['dim']); s.text(1, 16, 'START: typical', s.p['dim'])


@screen('m04', 'Member editor, page 1: basics (FF1)',
        "Class (all 12, the promoted ones included), name (6 letters), level 1-50, max HP and the five "
        "stats, each set by hand within FF1's own caps. START fills the typical values for the level from "
        "FF1's own growth tables; then anything can be changed. The green line is what the battle will use.")
def m04(s):
    head_line(s, 'Kirin', '1 Basic', '1/4')
    s.win(0, 1, 20, 13)
    s.text(2, 2, 'Class', s.p['dim']); s.text(2, 3, '< Knight >', s.p['hi'])
    s.text(1, 3, '>')
    rows = [('Name', 'Kirin_'), ('Level', '50'), ('Max HP', '999'), ('Str', '72'), ('Agi', '41'),
            ('Int', '19'), ('Vit', '64'), ('Luck', '33')]
    for i, (a, b) in enumerate(rows):
        s.text(2, 4 + i, a, s.p['dim']); s.text(9, 4 + i, b)
    s.pic(FF1_PARTY[0], 128, 60)
    s.text(1, 12, 'Battle Lv99 HP4310', s.p['good'])
    editor_foot(s)


@screen('m05', 'Member editor, page 2: equipment (FF1)',
        "Only what this class may equip in FF1 is offered (FF1's own tables). Equipment that casts a spell "
        "when used in battle shows the spell and becomes an entry under Item in the battle. Names in full; "
        "the icons will be FF3's, as in the FF1 port (drawn here as placeholders).")
def m05(s):
    head_line(s, 'Kirin', '2 Equip', '2/4')
    s.win(0, 1, 20, 9)
    rows = [('$', 'Excalibur', ''), ('@', 'Aegis Shield', ''), ('^', 'Helm of Healing', 'Use: Heal'),
            ('&', 'Dragon Mail', ''), ('%', "Giant's Gauntlets", '')]
    y = 2
    for k, (ic, name, use) in enumerate(rows):
        s.text(1, y, ic, s.p['dim']); s.text(2, y, name, s.p['hi'] if k == 0 else None)
        if use:
            y += 1; s.text(3, y, use, s.p['dim'])
        y += 1
    s.win(0, 10, 20, 8)
    s.text(1, 11, 'Excalibur', s.p['hi'])
    s.text(1, 12, 'Attack 45  Hit 35'); s.text(1, 13, 'Knight only', s.p['dim'])
    s.text(1, 16, 'Battle: Power 188', s.p['good'])


@screen('m06', 'Member editor, page 3: magic (FF1)',
        "FF1's eight spell levels: the left column (level, charges) picks a level and sets its charges (1-9, set by hand); the "
        "right window lists that level's spells this class may learn, three of four as in FF1, names in full. "
        "In battle the charges become MP, one pool for all three games (spec, section 6).")
def m06(s):
    head_line(s, 'Yuki', '3 Magic', '3/4')
    s.win(0, 1, 5, 13)
    for i, c in enumerate([9, 9, 9, 8, 7, 5, 3, 2]):
        s.text(1, 2 + i, '%d %d' % (i + 1, c), s.p['hi'] if i == 6 else None)
    s.win(5, 1, 15, 13)
    s.text(6, 2, 'Level 7', s.p['hi']); s.text(15, 2, '3/4', s.p['dim'])
    for i, (n, on) in enumerate([('Curaga', 1), ('Gadia', 0), ('Magic Barrier', 1), ('Raheala', 1)]):
        s.text(6, 4 + i, n, None if on else s.p['dim'])
    s.text(6, 9, 'grey: not', s.p['dim']); s.text(6, 10, 'learned', s.p['dim'])
    s.text(6, 12, 'Battle MP 220', s.p['good'])
    s.win(0, 14, 20, 4)
    s.text(1, 15, 'A: learn / forget', s.p['dim']); s.text(1, 16, 'left/right charges', s.p['dim'])


@screen('m07', 'Member editor: weapon skills and battle items (FF2)',
        "FF2 has no levels: its pages are max HP / MP and the stats, the eight weapon skills (1-16), the "
        "spells each with its own level (1-16), and the two battle-item slots each member carries in FF2.")
def m07(s):
    head_line(s, 'Firion', '3 Skills', '3/5')
    s.win(0, 1, 20, 10)
    sk = [('Unarmed', 1), ('Shield', 9), ('Knife', 2), ('Staff', 1), ('Spear', 4), ('Sword', 16),
          ('Axe', 1), ('Bow', 3)]
    for i, (n, l) in enumerate(sk):
        s.text(2, 2 + i, n, s.p['dim']); s.text(10, 2 + i, '%2d' % l, s.p['hi'] if l == 16 else None)
        s.rect(13 * 8 + 2, (2 + i) * 8 + 2, l * 3, 3, s.p['win'][2])
    s.text(1, 7, '>')
    s.win(0, 11, 20, 7)
    s.text(1, 12, 'Battle items', s.p['hi'])
    s.text(1, 13, '{ Elixir'); s.text(1, 14, '~ Book of Holy')
    s.text(1, 15, 'Spells: Fire 12', s.p['dim']); s.text(1, 16, 'Cure 9  Haste 6', s.p['dim'])


@screen('m08', 'Member editor, page 1: job (FF3)',
        "All 22 jobs from the start, job level 1-99, level 1-99, the stats by hand within FF3's caps. The "
        "job's own command (Jump here) is this member's Special command in the battle.")
def m08(s):
    head_line(s, 'Luneth', '1 Job', '1/4')
    s.win(0, 1, 20, 13)
    s.text(2, 2, 'Job', s.p['dim']); s.text(2, 3, '< Dragon Knight >', s.p['hi'])
    s.text(1, 3, '>')
    rows = [('Job Lv', '99'), ('Level', '62'), ('Max HP', '5210'), ('Str', '78'), ('Agi', '51'),
            ('Sta', '70'), ('Int', '22'), ('Spr', '30')]
    for i, (a, b) in enumerate(rows):
        s.text(2, 4 + i, a, s.p['dim']); s.text(9, 4 + i, b)
    s.pic(FF3_PARTY[0], 128, 60)
    s.text(1, 12, 'Special: Jump', s.p['good'])
    editor_foot(s)


@screen('m09', 'Connecting',
        "No host / guest choice: both cartridges listen and the first to hear the other drives the clock. "
        "The same on Game Boy, Pocket, Color and Advance; the cable has to fit both sockets.")
def m09(s):
    head_line(s, 'LINK BATTLE')
    s.win(0, 2, 20, 9)
    s.text(1, 3, 'Connect the Game'); s.text(1, 4, 'Link cable and'); s.text(1, 5, 'choose Link Battle')
    s.text(1, 6, 'on the other one.')
    s.text(1, 8, 'Searching . . .', s.p['hi'])
    s.win(0, 11, 20, 7)
    s.text(1, 12, 'Party: Custom A', s.p['dim'])
    for i, m in enumerate(FF1_PARTY):
        s.pic(m, 16 + i * 36, 13 * 8 - 2)
    s.text(1, 16, 'B: back', s.p['dim'])


@screen('m10', 'Versus: both parties and the rule',
        "The rival on the left, you on the right, as in the battle. The rival's game and level are shown and "
        "the version check has already passed. The rule (level cap, round limit) is the leading cartridge's, "
        "shown to both before either accepts.")
def m10(s):
    s.stage(0, 18)
    s.win(0, 0, 10, 4); s.win(10, 0, 10, 4)
    s.text(1, 1, 'RIVAL', s.p['hi']); s.text(1, 2, 'FF3 Lv62')
    s.text(11, 1, 'YOU', s.p['hi']); s.text(11, 2, 'FF1 Lv50')
    for i, m in enumerate(FF3_PARTY):
        s.pic(m, 20 + (i % 2) * 12, 34 + i * 18, flip=True, rival=True)
    s.otext(72, 62, 'VS', s.p['hi'], s.p['outline'])
    for i, m in enumerate(FF1_PARTY):
        s.pic(m, 124 - (i % 2) * 12, 34 + i * 18)
    s.win(0, 14, 20, 4)
    s.text(1, 15, 'Rule: Lv99, 30 rds', s.p['dim'])
    s.text(1, 16, 'A: ready  B: leave')


# ---- the battle: true side view, FF4-style turns without the ATB --------------------------------
# rival on the left facing right (mirrored), you on the right; rows staggered (front nearer the middle);
# figures at y 2, 25, 48, 71 (one line shared at most); the window rows 12-17: commands | names and HP
ROWY = [2, 25, 48, 71]

def side_stage(s, rival, own, rival_rows=(0, 1, 0, 1), own_rows=(0, 1, 0, 1), act=None, act_side='o',
               poses=None, hurt=()):
    s.stage(0, 12)
    poses = poses or {}
    for i, m in enumerate(rival):
        x = 34 - 14 * rival_rows[i] + (16 if act_side == 'r' and act == i else 0)
        pose = poses.get(('r', i), 'hurt' if ('r', i) in hurt else 'stand')
        s.pic(m, x, ROWY[i], pose=pose, flip=True, rival=True)
    for i, m in enumerate(own):
        x = 110 + 14 * own_rows[i] - (16 if act_side == 'o' and act == i else 0)
        pose = poses.get(('o', i), 'hurt' if ('o', i) in hurt else 'stand')
        s.pic(m, x, ROWY[i], pose=pose)


def side_window(s, own, cmds=None, active=None, note=None):
    if cmds is not None:
        s.win(0, 12, 8, 6)
        for k, c in enumerate(cmds):
            s.text(2, 13 + k, c)
        s.text(1, 13, '>')
        s.win(7, 12, 13, 6)
        x0 = 8
    else:
        s.win(0, 12, 20, 6)
        x0 = 2
    if note:
        s.text(1, 13, note[0], s.p['hi']); s.text(1, 14, note[1], s.p['dim'])
        return
    for i, m in enumerate(own):
        hi = s.p['hi'] if i == active else None
        s.text(x0, 13 + i, m['name'], hi)
        s.text(x0 + 7, 13 + i, '%4d' % m['hp'], hi)
        if cmds is None:
            s.text(x0 + 12, 13 + i, 'MP%4d' % m['fp'], s.p['dim'])


def number(s, x, y, v):
    s.otext(x, y, str(v), s.p['win'][3], s.p['outline'])


@screen('m11', 'Battle: your turn (seen from FF3, rival FF1)',
        "The true side view: the rival's party on the left in their own battle sprites, facing right; yours on "
        "the right. FF4's flow without the ATB: when Luneth's turn comes he steps forward and his commands "
        "open (Fight, his job's Jump, Magic, Item; left for Defend / Row). The hand picks a target.")
def m11(s):
    side_stage(s, FF1_PARTY, FF3_PARTY, act=0)
    s.text(0, 0, '}', s.p['hi'], dx=56, dy=ROWY[1] + 8)
    side_window(s, FF3_PARTY, cmds=['Fight', 'Jump', 'Magic', 'Item'], active=0)


@screen('m12', 'Battle: Fight (seen from FF1, rival FF3)',
        "Kirin steps forward and swings (the attack pose; in the build the weapon's own sprite too), the "
        "target recoils in its hurt pose and the number bounces over it, as in FF4.")
def m12(s):
    side_stage(s, FF3_PARTY, FF1_PARTY, act=0, poses={('o', 0): 'attack'}, hurt=[('r', 1)])
    for k in range(5):
        s.rect(26 + k * 3, ROWY[1] + 2 + k * 4, 3, 1, s.p['hi'])
    number(s, 18, ROWY[1] - 6, 2140)
    side_window(s, FF1_PARTY)


@screen('m13', 'Battle: Magic with a cast time (FF2, rival FF3)',
        "Maria casts: the casting pose, the spell's name and level where the commands were, the effect over every target, the "
        "numbers. Spells with a cast time are chosen on the caster's turn and go off later in the round, "
        "FF4's way. Effects are one shared animation per spell family, recoloured.")
def m13(s):
    side_stage(s, FF3_PARTY, FF2_PARTY, act=1, poses={('o', 1): 'cast'}, hurt=[('r', 0), ('r', 2)])
    for t, x0 in ((0, 34), (2, 34)):                   # stand-in flame: the build uses the shared fire tiles
        for k in range(12):
            s.rect(x0 + (k * 5) % 14, ROWY[t] + 20 - (k * 7) % 18, 2, 3, s.p['bad'])
    number(s, 2, ROWY[0] + 8, 1880)
    number(s, 2, ROWY[2] + 8, 1745)
    side_window(s, FF2_PARTY, cmds=[], active=1)
    s.win(0, 12, 8, 6)
    s.text(1, 13, 'Fire', s.p['hi']); s.text(1, 14, 'Lv 12', s.p['dim'])


@screen('m14', "Battle: the rival's turn (FF2 side)",
        "While the rival chooses, your window says so and their member stands forward. Only the chosen "
        "command crosses the cable, then both cartridges show the same action.")
def m14(s):
    side_stage(s, FF3_PARTY, FF2_PARTY, act=2, act_side='r')
    side_window(s, FF2_PARTY, cmds=[], active=None)
    s.win(0, 12, 8, 6)
    s.text(1, 13, 'Rival', s.p['hi']); s.text(1, 14, 'picks', s.p['dim']); s.text(1, 15, 'a move', s.p['dim'])


@screen('m15', 'Result',
        "Win, loss or draw (at the round limit the side with the larger share of its HP left wins). Each "
        "cartridge keeps a record per rival game. Nothing is gained or lost in the save files.")
def m15(s):
    s.stage(0, 18)
    s.win(2, 1, 16, 3)
    s.text(6, 2, 'VICTORY', s.p['hi'])
    for i, m in enumerate(FF1_PARTY):
        s.pic(m, 24 + i * 32, 34, pose='cast')            # the games' own cheer: arms up
    s.win(0, 8, 20, 10)
    s.text(1, 9, 'Rounds      7'); s.text(1, 10, 'Damage   18420'); s.text(1, 11, 'Best: Kirin', s.p['good'])
    s.text(1, 13, 'Record vs FF3', s.p['dim']); s.text(1, 14, ' 3 won  1 lost', s.p['dim'])
    s.text(1, 16, 'A: again B: leave')


@screen('m16', 'Errors: versions differ / link lost',
        "Before any battle both cartridges compare the Link Battle module's version. If they differ nobody "
        "plays a battle that could go out of step. A lost link ends the battle as no contest.")
def m16(s):
    s.win(0, 0, 20, 9)
    s.text(1, 1, 'Versions differ', s.p['bad'])
    s.text(1, 3, 'This one:  1.04'); s.text(1, 4, 'The other: 1.03')
    s.text(1, 6, 'Build both from'); s.text(1, 7, 'the same version.')
    s.win(0, 9, 20, 9)
    s.text(1, 10, 'Link lost', s.p['bad'])
    s.text(1, 12, 'The battle ends'); s.text(1, 13, 'as no contest.')
    s.text(1, 14, 'Nothing is saved.')
    s.text(1, 16, 'A: OK', s.p['dim'])


PAGE = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Link Battle mock-ups</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Silkscreen&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>
/* VOICE: a design review sheet, plain and exact: screens first, words short.
   IDEA: a cartridge's instruction-booklet spread, each screen numbered for a yes / no.
   PICTURE: the Game Boy screens themselves, at whole-pixel scale, Color beside plain Game Boy.
   COLOUR and TYPE: console charcoal ground, booklet off-white cards, one accent (the A-button red); Silkscreen for ids, Inter for text.
   LAYOUT: title band, the four battle screens large, then every screen in order, questions last. */
:root{color-scheme:light dark;--bg:light-dark(#e9e7e1,#16171c);--card:light-dark(#fbfaf6,#22242b);--ink:light-dark(#17181c,#ecebe6);--mute:light-dark(#5d5f66,#a3a5ad);--red:#c8364e;--line:light-dark(#d6d3ca,#33363f)}
:root[data-theme=light]{color-scheme:light}:root[data-theme=dark]{color-scheme:dark}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 Inter,system-ui,sans-serif;overflow-x:clip}
.band{padding:clamp(28px,4vw,56px) max(5vw,16px)}
.wrap{max-width:1240px;margin:0 auto}
h1{font:400 clamp(30px,5vw,48px)/1.05 Silkscreen,monospace;margin:0 0 12px;text-wrap:balance}
h2{font:600 24px/1.2 Inter,sans-serif;margin:0 0 6px}
.lead{max-width:68ch;color:var(--mute);margin:0}
.top{background:#1d1f26;color:#ecebe6}.top .lead{color:#b9bbc3}
.top b{color:#fff}
img{image-rendering:pixelated;image-rendering:crisp-edges;display:block;width:100%;height:auto;border-radius:4px}
.lay{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:20px;margin-top:24px}
.lay figure{margin:0}.lay figcaption{margin-top:8px;font-size:15px;color:#b9bbc3}
.lay .id{color:#fff}
.id{font:400 15px Silkscreen,monospace;color:var(--red)}
.grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:24px}
.card{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:18px}
.card h3{font:600 17px/1.3 Inter,sans-serif;margin:4px 0 12px}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:10px}
.pair small{display:block;font-size:13px;color:var(--mute);margin-top:4px}
.card p{margin:12px 0 0;font-size:15px;color:var(--mute)}
.note{font-size:14px;color:var(--mute);margin-top:14px}
table{border-collapse:collapse;width:100%;font-size:15px}
td,th{border-bottom:1px solid var(--line);padding:10px 8px;text-align:left;vertical-align:top}
th{font-weight:600}td:first-child{font:400 14px Silkscreen,monospace;color:var(--red);white-space:nowrap}
@media(max-width:900px){.lay{grid-template-columns:1fr 1fr}.grid{grid-template-columns:1fr}}
@media(max-width:600px){table{font-size:13px}.stack thead{display:none}.stack tr{display:grid;padding-block:10px}.stack td{display:flow-root;border:0;padding:3px 0;padding-inline-start:8em;text-align:start}.stack td::before{content:attr(data-l);float:inline-start;width:7.5em;margin-inline-start:-8em;white-space:normal}.stack td:empty{display:none}}
</style></head><body>
<section class="band top"><div class="wrap">
<h1>Link Battle: mock-ups</h1>
<p class="lead">Cross-game battles between the FF1, FF2 and FF3 Game Boy cartridges: the true side view, FF4-style turns without the ATB. Each screen is 160&times;144, drawn with the project&rsquo;s own font, in <b>Game Boy Color</b> colours and on the <b>plain Game Boy</b>. __FIGS__ Reply by number (for example &ldquo;m11 yes, m13 change&rdquo;). The full design is in <code>docs/link-battle.md</code>.</p>
<div class="lay">__LAYOUTS__</div>
</div></section>
<section class="band"><div class="wrap">
<h2>Every screen, in the order you meet them</h2>
<p class="lead" style="margin-bottom:22px">Left: Game Boy Color. Right: plain Game Boy.</p>
<div class="grid">__CARDS__</div>
</div></section>
<section class="band"><div class="wrap">
<h2>Questions for you</h2>
<p class="lead" style="margin-bottom:16px">From section 13 of the spec, with my recommendation.</p>
<table class="stack"><thead><tr><th>#</th><th>Question</th><th>Recommendation</th></tr></thead><tbody>__QUESTIONS__</tbody></table>
<p class="note">Sample names and numbers on the screens (Kirin, Luneth&rsquo;s party, 2140 damage) are examples, not game data.</p>
</div></section>
</body></html>
"""

QUESTIONS = [
    ('Q2', "One universal window look, or each player's own game's frame and font?", 'Universal'),
    ('Q3', 'Instant death and petrification in a duel: capped chance, off, or as in the games?', 'Capped at 25%, against Will'),
    ('Q4', "Give FF1 and FF2 members a Special command, as every FF4 character has one, so FF3's job commands aren't a free edge?", 'Yes; drafts for your approval'),
    ('Q5', 'Default rule: level cap 99, 30 rounds?', 'Yes'),
    ('Q6', "Link battles use the original games' data, so one game thread's rebalancing doesn't reach them until brought in on purpose", 'Yes: it is what keeps parity'),
    ('Q7', 'Time limit per choice (off / 15 s / 30 s)?', 'Off by default, set in the rule'),
    ('Q8', 'When building starts in the games: copy the module into the three game branches and add an ownership rule to their CLAUDE.md', 'Yes, at that stage'),
    ('Q9', "If 32 common free ROM banks can't be found: all three to 8 MB ROMs?", 'Yes'),
]


def write_index(out):
    import html
    e = html.escape
    by = {sid: (title, note) for sid, title, note, fn in SCREENS}
    lay = []
    for sid, label in (('m11', 'Your turn'), ('m12', 'Fight'), ('m13', 'Magic'), ('m14', "Rival's turn")):
        lay.append('<figure><img src="%s_cgb.png" alt="%s" width="480" height="432"><figcaption><span class="id">%s</span> %s</figcaption></figure>'
                   % (sid, e(label), sid, e(label)))
    cards = []
    for sid, title, note, fn in SCREENS:
        cards.append('<article class="card" id="%s"><span class="id">%s</span><h3>%s</h3><div class="pair">'
                     '<div><img src="%s_cgb.png" alt="%s, Game Boy Color" width="480" height="432" loading="lazy"><small>Game Boy Color</small></div>'
                     '<div><img src="%s_dmg.png" alt="%s, plain Game Boy" width="480" height="432" loading="lazy"><small>Game Boy</small></div>'
                     '</div><p>%s</p></article>' % (sid, sid, e(title), sid, e(title), sid, e(title), e(note)))
    qs = ''.join('<tr><td>%s</td><td>%s</td><td>%s</td></tr>' % (q, e(t), e(r)) for q, t, r in QUESTIONS)
    figs = ("Every figure is its game&rsquo;s own battle sprite, read from your ROMs." if ROMS is not None else
            "The figures are stand-ins: with your ROMs in place every figure is its game&rsquo;s own battle sprite.")
    page = PAGE.replace('__FIGS__', figs).replace('__LAYOUTS__', ''.join(lay)).replace('__CARDS__', ''.join(cards)).replace('__QUESTIONS__', qs)
    open(os.path.join(out, 'index.html'), 'w').write(page)


def main():
    global ROMS
    import sprites
    R = sprites.Roms(os.environ.get('ROMDIR', 'roms'))
    ROMS = R if R.ok else None
    default = 'build/link-mockups' if ROMS else 'docs/link-battle/mockups'
    out = sys.argv[1] if len(sys.argv) > 1 else default
    os.makedirs(out, exist_ok=True)
    for sid, title, note, fn in SCREENS:
        for mode in ('cgb', 'dmg'):
            s = Screen(mode)
            fn(s)
            s.check_lines(sid)
            s.save(os.path.join(out, '%s_%s.png' % (sid, mode)))
    write_index(out)
    print(len(SCREENS), 'screens ->', out)


if __name__ == '__main__':
    main()
