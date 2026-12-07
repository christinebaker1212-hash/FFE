"""FF2's text for the owner's translation review (owner, 2026-12-07): every line of the game's English in
one editable spreadsheet, and the way back in.

  python3 tools/ff2/textdoc.py export OUT.xlsx      the review sheet (goes to the owner; never committed:
                                                    it holds the Japanese script from the repo's JSON)
  python3 tools/ff2/textdoc.py check IN.xlsx        list the corrections found and any problems, change nothing
  python3 tools/ff2/textdoc.py apply IN.xlsx        write the corrections into their sources

Sources, each row keyed by a stable ID:
  json:<file>:<id>            script/ff2/<file>.json (the NES patch and both Game Boy builds read these;
                              translations/ff2_*.py are only the first drafts, already older than the JSON)
  s:<file>:<label>:<n>        the n-th @"..." string after <label> in tools/gb2n/src/<file> (Game Boy menus)
  itemdesc:<id> / itemdesc:SHIELD|BOW     tools/gb2n/itemdesc.py (SELECT descriptions)
  strategy:<monster id>       tools/gb2n/strategy_en.py (Bestiary Strategy pages)
  py:<module>:<name>[:<key>]  short native-port texts kept in Python (dtext, kwmem, build, btldata)

A correction is the 'Your correction' cell; an edited 'Current English' cell counts too."""
import ast, json, os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
GB2N = os.path.join(ROOT, 'tools', 'gb2n')
SCRIPT = os.path.join(ROOT, 'script', 'ff2')
TOKEN = re.compile(r'\{[0-9A-F]{2}(?::[0-9A-F]{2})?\}|\[[0-9A-F]{2}\]')
ICON = {'6E': 'fist', '6F': 'shield', '70': 'knife', '71': 'staff', '72': 'spear', '73': 'sword', '74': 'axe',
        '75': 'bow', '3B': 'blank'}
MEMBER = {'10': 'Firion', '11': 'Maria', '12': 'Guy', '13': 'Leon'}
COLS = ('ID', 'Where / what', 'Japanese', 'Current English', 'Readable preview', 'Your correction',
        'Your comment', 'Notes')
WIDTHS = (22, 26, 40, 52, 44, 52, 30, 40)


def jload(f):
    return json.load(open(os.path.join(SCRIPT, f + '.json'), encoding='utf-8'))


NAMES = {e['id']: e['en'] for e in jload('names')}


def preview(t):
    """codes shown as what the player sees ('' when the text has none)"""
    if not TOKEN.search(t): return ''
    def rep(m):
        s = m.group(0)
        if s[0] == '[':
            return '<%s icon>' % ICON.get(s[1:3], s[1:3])
        c, p = s[1:3], s[4:6]
        if c == '18': return NAMES.get(int(p, 16), '?')
        if c == '16' and p: return ''
        if c in MEMBER and p == '02': return '<%s>' % MEMBER[c]
        if c in MEMBER: return '<%s: value %s>' % (MEMBER[c], p) if c != '10' else '<value %s>' % p
        return {'07': '<guest>', '02': '<item>', '03': '<gil>', '04': '<amount>', '05': '<party gil>',
                '06': '<speed>', '0F': '<value>'}.get(c, '<%s>' % s[1:-1])
    t = re.sub(r'\{16:..\}(\{18:..\})', lambda m: '[' + rep(re.match(r'.*', m.group(1))) + ']', t)
    t = re.sub(r'\{1[4-7]:..\}', ' ', t)
    return TOKEN.sub(rep, t)


# ---------------------------------------------------------------- sources -> rows
def name_kind(i):
    for lo, hi, k in ((1, 0x0F, 'Key item'), (0x10, 0x2F, 'Item'), (0x30, 0x6F, 'Weapon / shield'),
                      (0x70, 0x97, 'Armor'), (0x98, 0xBF, 'Spell book'), (0xC0, 0xE7, 'Spell'),
                      (0xE8, 0xEF, 'Name used in dialogue'), (0xF0, 0xFF, 'Keyword (Ask / Learn)')):
        if lo <= i <= hi: return k
    return 'Name'


SYS_NOTE = {**{i: 'Menu layout of the NES game (codes place the text); the Game Boy draws its own menus'
               for i in (29, 30, 32, 33, 34, 35, 36, 37, 38, 39, 65, 66, 69, 70, 74)},
            1: 'NES only: the Game Boy uses its own chest message (sheet GB texts, py:dtext:CHEST_TEXT)',
            2: 'NES only: the Game Boy uses its own chest message (py:dtext:CHEST_TEXT)',
            76: 'NES only: the Game Boy uses its own chest message (py:dtext:CHEST_TEXT)',
            73: 'The prologue; the Game Boy shows a paragraph a page (blank line = new page)',
            75: 'Title menu: the words before the two spaces are the Game Boy title\'s "New Game"',
            70: 'Name-entry letter grid (letters only, not words)'}


def json_rows():
    sheets = {}
    def add(sheet, f, e, where, note=''):
        if not e['en'].strip() and not e['ja'].strip(' 　'): return
        sheets.setdefault(sheet, []).append(('json:%s:%d' % (f, e['id']), where, e['ja'], e['en'], note))
    gen = 'Line breaks: the NES patch uses them as written; the Game Boy re-wraps dialogue (5 lines a page)'
    for f, lab in (('dialogue_a', 'Dialogue, text 1'), ('dialogue_b', 'Dialogue, text 2'), ('events', 'Event scenes')):
        for e in jload(f): add('Dialogue', f, e, '%s #%d' % (lab, e['id']), gen)
    for e in jload('system'):
        add('System & shops', 'system', e, 'System text #%d ($%02X)' % (e['id'], e['id']),
            SYS_NOTE.get(e['id'], 'A leading space on a line is part of the layout'))
    for e in jload('names'):
        add('Names', 'names', e, '%s $%02X' % (name_kind(e['id']), e['id']),
            'Icon codes [6E]-[75] draw the weapon-kind icon' if '[' in e['en'] else '')
    for e in jload('monsters'): add('Names', 'monsters', e, 'Monster #%d' % e['id'])
    for e in jload('battle_magic'): add('Names', 'battle_magic', e, 'Battle spell / attack name #%d' % e['id'])
    for e in jload('guest_names'): add('Names', 'guest_names', e, 'Guest member #%d' % e['id'])
    for e in jload('battle_msgs'):
        add('Battle', 'battle_msgs', e, 'Battle message #%d' % e['id'],
            'Joined to a name or number before it (keep the leading space)' if e['en'][:1] == ' ' else '')
    for e in jload('ending'):
        add('Ending', 'ending', e, 'Ending #%d' % e['id'], 'Blank line = new page on the Game Boy')
    return sheets


def s_strings():
    """[(id, file, label, n, text)] for every @"..." in the native port's sources"""
    out = []
    src = os.path.join(GB2N, 'src')
    for fn in sorted(os.listdir(src)):
        if not fn.endswith('.s'): continue
        label, n = None, 0
        for line in open(os.path.join(src, fn), encoding='utf-8'):
            m = re.match(r'([A-Za-z_]\w*):', line)
            if m: label, n = m.group(1), 0
            for t in re.findall(r'@"([^"]*)"', line):
                if (label, t) in S_SKIP: continue
                out.append(('s:%s:%s:%d' % (fn, label, n), fn, label, n, t))
                n += 1
    return out


S_SKIP = {('t_span', 'MMMMMMMMMM')}      # (a width measure, never shown)
S_WHERE = {'best.s': 'Extras / Bestiary / Arena / Certificate', 'cfg.s': 'Config', 'dlg.s': 'Chest message pieces',
           'equip.s': 'Equip', 'items.s': 'Items', 'magic.s': 'Magic', 'menu.s': 'Main menu', 'order.s': 'Order',
           'save.s': 'Save / Suspend', 'shop.s': 'Shops', 'status.s': 'Status', 'title.s': 'Title / New Game',
           'ui.s': 'Shared', 'words.s': 'Words (keyword memory)'}


def py_literal(path, name):
    tree = ast.parse(open(path, encoding='utf-8').read())
    for node in tree.body:
        if isinstance(node, ast.Assign) and any(getattr(t, 'id', None) == name for t in node.targets):
            return node.value
    raise KeyError(name)


def itemdesc_items():
    """{key: text} with the shared suffixes as their own rows"""
    path = os.path.join(GB2N, 'itemdesc.py')
    out = {'SHIELD': ast.literal_eval(py_literal(path, 'SHIELD')), 'BOW': ast.literal_eval(py_literal(path, 'BOW'))}
    d = py_literal(path, 'DESC')
    for k, v in zip(d.keys, d.values):
        key = ast.literal_eval(k)
        if isinstance(v, ast.BinOp):
            out[key] = (ast.literal_eval(v.left), v.right.id)
        else:
            out[key] = (ast.literal_eval(v), None)
    return out


def strategy_items():
    path = os.path.join(GB2N, 'strategy_en.py')
    return [ast.literal_eval(e) for e in py_literal(path, 'ENTRIES').elts]


def py_items():
    """[(id, where, text, note)] for the short texts kept in Python"""
    dt = os.path.join(GB2N, 'dtext.py')
    out = [('py:dtext:GIFT_TEXT', 'Collector\'s gift (Altair, Bestiary complete)',
            ast.literal_eval(py_literal(dt, 'GIFT_TEXT')), '{02} = the item\'s name (the Ribbon)')]
    ch = ast.literal_eval(py_literal(dt, 'CHEST_TEXT'))
    for k, v in ch.items():
        out.append(('py:dtext:CHEST_TEXT:%d' % k, 'Chest message (Game Boy)', v,
                    '{06} = was a / was an / were / was + the item; {08} = the item when it goes on the next line; '
                    '{03} = gil amount. Keep the leading spaces'))
    km = os.path.join(GB2N, 'kwmem.py')
    for k in ast.literal_eval(py_literal(km, 'WHO')):
        out.append(('py:kwmem:WHO:%s' % k, 'Words screen: "Told by"', k, 'Under 24 letters'))
    out.append(('py:kwmem:TOWNSPERSON', 'Words screen: "Told by"', ast.literal_eval(py_literal(km, 'TOWNSPERSON')), ''))
    for k, v in ast.literal_eval(py_literal(km, 'PLACE')).items():
        out.append(('py:kwmem:PLACE:%02X' % k, 'Words screen: "Where"', v, 'Under 24 letters'))
    bp = os.path.join(GB2N, 'build.py')
    for k, v in ast.literal_eval(py_literal(bp, 'NARROW_WORDS')).items():
        out.append(('py:build:NARROW_WORDS:%02X' % k, 'Battle party lines: ailment (short form)', v,
                    'Drawn in narrow letters beside HP: at most about 7 letters'))
    src = open(bp, encoding='utf-8').read()
    m = re.search(r"words = (\{'s_hp'.*?\})", src)
    for k, v in ast.literal_eval(m.group(1)).items():
        out.append(('py:build:words:%s' % k, 'Menu labels', v, 'Very short'))
    m = re.search(r"for v in (\('Items', 'Magic'.*?\)):", src)
    for i, v in enumerate(ast.literal_eval(m.group(1))):
        out.append(('py:build:mm_words:%d' % i, 'Main menu command', v, 'Fits the command window (about 6 letters)'))
    bt = os.path.join(GB2N, 'btldata.py')
    for i, (w, nt) in enumerate(ast.literal_eval(py_literal(bt, 'LABELS'))):
        out.append(('py:btldata:LABELS:%d' % i, 'Battle pop-up label', w,
                    'Hand-drawn letters (only C R I T A L H S ! exist now; new letters would be drawn)'))
    return out


def all_rows():
    """{sheet: [(id, where, ja, en, note)]} in sheet order"""
    sheets = json_rows()
    rows = []
    for sid, fn, label, n, t in s_strings():
        rows.append((sid, '%s (%s)' % (S_WHERE.get(fn, fn), label), '', t,
                     'Fixed place on screen: keep about the same length (I check the fit)'))
    rows += [(i, w, '', t, n) for i, w, t, n in py_items()]
    sheets['GB texts'] = rows
    rows = []
    for k, v in sorted(itemdesc_items().items(), key=lambda kv: (isinstance(kv[0], str), kv[0])):
        if isinstance(k, str):
            rows.append(('itemdesc:%s' % k, 'Added to the end of every %s description' % k.lower(), '', v, 'Keep the leading space'))
        else:
            t, suf = v
            nm = re.sub(r'\[..\]', '', NAMES.get(k, ''))
            rows.append(('itemdesc:%02X' % k, 'SELECT description: %s' % nm, '', t,
                         'One window page: about 5 lines of 140 pixels' + (' (+ the %s sentence)' % suf if suf else '')))
    sheets['GB item descriptions'] = rows
    mon = {e['id']: e['en'] for e in jload('monsters')}
    sheets['GB Bestiary notes'] = [
        ('strategy:%d' % mid, 'Bestiary Strategy: %s' % mon.get(mid, mid), '', text,
         '{Name} = an item / spell with its icon (must be a real name). Facts are checked against the ROM: ' + claims)
        for page, mid, text, claims in strategy_items()]
    order = ['Dialogue', 'System & shops', 'Battle', 'Names', 'Ending', 'GB texts', 'GB item descriptions', 'GB Bestiary notes']
    return {k: sheets[k] for k in order}


README = [
    ('FINAL FANTASY II: translation review', 'title'),
    ('Every line of English in Final Fantasy II (the NES patch and the Game Boy port), one row a line or text box.', ''),
    ('', ''),
    ('HOW TO CORRECT', 'head'),
    ('1. Type your corrected English in the "Your correction" column. Leave it empty where the line is fine.', ''),
    ('   (Editing "Current English" directly works too: I compare every cell with the current text.)', ''),
    ('2. Put questions or remarks for me in "Your comment" (a comment alone changes nothing).', ''),
    ('3. Do not change the ID column, and do not add, delete or re-sort rows by hand (filtering is fine).', ''),
    ('4. Send the file back. When you write "Please reinsert", I put the corrections in, rebuild, and run a', ''),
    ('   regression test across the game (text fit, every dialogue page, menus, battles, chests, story events,', ''),
    ('   Lot Check on Color / Game Boy / Super Game Boy, and the NES patch build). I report anything that does not fit.', ''),
    ('', ''),
    ('LINE BREAKS AND SPACES', 'head'),
    ('A line break inside a cell (Alt+Enter in Excel, Ctrl+Enter in LibreOffice) is a line break in the game.', ''),
    ('System texts often start lines with a space: that is the window margin of the original layout; keep it.', ''),
    ('Dialogue: the NES uses your line breaks as written; the Game Boy re-wraps each paragraph to its window', ''),
    ('(5 lines a page), so on the Game Boy only paragraph breaks and quoted speaker lines matter.', ''),
    ('', ''),
    ('CODES (keep them exactly; "Readable preview" shows what the player sees)', 'head'),
    ('{18:xx}       a name from the Names sheet, ID json:names:<xx as a number> (e.g. {18:2F} = Finn)', ''),
    ('{16:xx}{18:yy} a keyword the player can Learn, shown highlighted (the name {18:yy})', ''),
    ('{10:02} {11:02} {12:02} {13:02}   the 1st / 2nd / 3rd / 4th member\'s name (Firion, Maria, Guy, Leon by default)', ''),
    ('{07}          the guest member\'s name', ''),
    ('{02} {03} {04} {05}   item name / gil found / an amount / the party\'s gil', ''),
    ('{06} {08}     Game Boy chest messages: "was a / was an / were / was" + the item, chosen per item', ''),
    ('{14:xx} {15:xx} {16:xx} {17:xx}   in menus: move to column xx (NES layout)', ''),
    ('{10:xx} {1A:xx} {1B:xx}   in NES menu layouts: a number or list entry is drawn here', ''),
    ('[6E] .. [75]  weapon-kind icons (fist, shield, knife, staff, spear, sword, axe, bow); [3B] a blank cell', ''),
    ('{Name}        (Bestiary notes only) an item or spell drawn with its icon; it must be a real item / spell name', ''),
    ('', ''),
    ('SHEETS', 'head'),
    ('Dialogue                 townspeople, story characters, event scenes', ''),
    ('System & shops           shops, inns, chests, item use, saving, the prologue, title menu (and the NES menu layouts)', ''),
    ('Battle                   battle commands and messages', ''),
    ('Names                    items, weapons, armor, spells, keywords, monsters, battle attacks, guest members', ''),
    ('Ending                   the epilogue', ''),
    ('GB texts                 the Game Boy port\'s own menus (Config, Status, Extras, Bestiary, shops, saving ...)', ''),
    ('GB item descriptions     the Game Boy\'s SELECT descriptions of items', ''),
    ('GB Bestiary notes        the Game Boy Bestiary\'s Strategy pages', ''),
    ('"GB" sheets are text written for the Game Boy port (no Japanese original); the others are the Famicom game\'s.', ''),
    ('Not in this file: the staff credits and the splash card, which the build reads from your own ROM as they are.', ''),
]


def export(out):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    wb = Workbook()
    ws = wb.active
    ws.title = 'Read me'
    ws.column_dimensions['A'].width = 120
    for r, (t, st) in enumerate(README, 1):
        c = ws.cell(row=r, column=1, value=t)
        if st == 'title': c.font = Font(bold=True, size=14)
        elif st == 'head': c.font = Font(bold=True)
        elif t[:1] in '{[' : c.font = Font(name='Consolas')
    head_fill = PatternFill('solid', fgColor='1F3A68')
    edit_fill = PatternFill('solid', fgColor='FFF7D6')
    total = 0
    for name, rows in all_rows().items():
        ws = wb.create_sheet(name)
        ws.append(COLS)
        for c in ws[1]:
            c.font = Font(bold=True, color='FFFFFF'); c.fill = head_fill
            c.alignment = Alignment(vertical='center', wrap_text=True)
        for i, w in enumerate(WIDTHS):
            ws.column_dimensions[chr(65 + i)].width = w
        for rid, where, ja, en, note in rows:
            ws.append([rid, where, ja, en, preview(en), None, None, note])
            total += 1
        for row in ws.iter_rows(min_row=2):
            for c in row:
                c.alignment = Alignment(vertical='top', wrap_text=True)
                c.number_format = '@'
            row[5].fill = edit_fill; row[6].fill = edit_fill
            row[0].font = Font(name='Consolas', size=9, color='666666')
        ws.freeze_panes = 'D2'
        ws.auto_filter.ref = ws.dimensions
    wb.save(out)
    return total


# ---------------------------------------------------------------- the way back
def read_corrections(path):
    """[(id, sheet, current, new, comment)] for every row with a change, plus comments alone"""
    from openpyxl import load_workbook
    wb = load_workbook(path)
    known = {r[0]: r for rows in all_rows().values() for r in rows}
    out, problems = [], []
    for ws in wb.worksheets[1:]:
        hdr = [c.value for c in ws[1]]
        try:
            ci = {k: hdr.index(k) for k in ('ID', 'Current English', 'Your correction', 'Your comment')}
        except ValueError:
            problems.append('sheet %s: column headings changed' % ws.title); continue
        for row in ws.iter_rows(min_row=2, values_only=True):
            rid = row[ci['ID']]
            if not rid: continue
            if rid not in known:
                problems.append('unknown ID %s (sheet %s)' % (rid, ws.title)); continue
            cur = known[rid][3]
            def norm(v): return None if v is None else str(v).replace('\r\n', '\n').replace('\r', '\n')
            fix, edited, com = norm(row[ci['Your correction']]), norm(row[ci['Current English']]), norm(row[ci['Your comment']])
            new = fix if fix not in (None, '') else (edited if edited is not None and edited != cur else None)
            if new is not None and new != cur or com:
                out.append((rid, ws.title, cur, new if new != cur else None, com))
    return out, problems


def code_problems(cur, new):
    a, b = sorted(TOKEN.findall(cur)), sorted(TOKEN.findall(new))
    return [] if a == b else ['codes changed: %s -> %s' % (' '.join(a) or '-', ' '.join(b) or '-')]


def main():
    if len(sys.argv) < 3: sys.exit(__doc__)
    cmd, path = sys.argv[1], sys.argv[2]
    if cmd == 'export':
        print('%d rows -> %s' % (export(path), path))
    elif cmd in ('check', 'apply'):
        rows, problems = read_corrections(path)
        for rid, sheet, cur, new, com in rows:
            print('%s [%s]' % (rid, sheet))
            if new is not None:
                print('  was: %r\n  new: %r' % (cur, new))
                for p in code_problems(cur, new): print('  !! ' + p)
            if com: print('  comment: %r' % com)
        for p in problems: print('!! ' + p)
        print('%d changed, %d comments' % (sum(1 for r in rows if r[3] is not None), sum(1 for r in rows if r[4])))
        if cmd == 'apply':
            import textdoc_apply
            textdoc_apply.apply([r for r in rows if r[3] is not None])
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
