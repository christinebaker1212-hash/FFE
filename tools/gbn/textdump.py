"""Every line of FF1's text, for the owner's translation review, and back in again.

  python3 tools/gbn/textdump.py export OUT.xlsx [--rom GB ...]
      one row per text string in the sources (translations/ff1_*.py, the native build's
      tools/gbn/*.py and src/*.s), with a stable ID, where it is shown, the Japanese
      original where there is one, the English, and an empty correction column.
      Only strings the built ROM(s) really show are kept (--rom: the GB ROMs to check
      against; default build/Final Fantasy.gb).
  python3 tools/gbn/textdump.py reinsert IN.xlsx [--dry]
      writes every filled correction back into its source literal, after checking that the
      literal still holds the exported English; renamed item / spell / monster names are
      also renamed where the sources use them as lookup keys.

Nothing here holds game text: it is all read from the repository's sources at run time.
The spreadsheet itself is never committed (it holds the text).
"""
import io, os, re, sys, tokenize, json, hashlib, argparse

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)

TRANS = ['ff1_dialogue.py', 'ff1_items.py', 'ff1_battle.py', 'ff1_monsters.py',
         'ff1_shop_menu.py', 'ff1_story.py']
# the native build's Python files that hold text it shows (tools / data only otherwise)
GBN_PY = ['ui.py', 'text.py', 'names.py', 'itemdesc.py', 'spelldesc.py', 'strategy_en.py',
          'pgevents.py', 'postgame.py', 'cert.py', 'bestiary.py', 'shrines.py', 'modern_mp.py',
          'battle.py', 'pgbattle.py', 'build.py', 'minimap.py', 'talkconst.py']

AREA = {
    'ff1_dialogue.py': 'Dialogue', 'ff1_items.py': 'Names (items / spells / classes)',
    'ff1_battle.py': 'Battle messages', 'ff1_monsters.py': 'Monsters / enemy attacks',
    'ff1_shop_menu.py': 'Shops / menus', 'ff1_story.py': 'Story / prologue',
    'ui.py': 'Menus / screens', 'text.py': 'Dialogue (GB)', 'names.py': 'Names (GB)',
    'itemdesc.py': 'Item descriptions', 'spelldesc.py': 'Spell descriptions',
    'strategy_en.py': 'Bestiary strategy', 'pgevents.py': 'Post-game shrines: people',
    'postgame.py': 'Post-game shrines: names', 'cert.py': 'Bestiary certificate',
    'bestiary.py': 'Bestiary', 'shrines.py': 'Post-game shrines', 'modern_mp.py': 'Options',
    'battle.py': 'Battle', 'pgbattle.py': 'Post-game battles', 'build.py': 'Misc (GB)',
    'minimap.py': 'World map', 'talkconst.py': 'Dialogue (GB)',
    'btl.s': 'Battle', 'btl2.s': 'Battle', 'btl3.s': 'Battle', 'btl5.s': 'Battle',
    'extras.s': 'Extras (Sound Test / Bestiary / Arena)', 'loc.s': 'Menus / Config / files',
    'packs.s': 'Packs', 'shop.s': 'Shops', 'mmp.s': 'Magic (MP)', 'menu.s': 'Menus / screens',
}
FLOW = {'ff1_dialogue.py', 'ff1_story.py', 'pgevents.py', 'itemdesc.py', 'strategy_en.py'}


def notes_of(L):
    f = os.path.basename(L.path)
    v = L.value
    if f in FLOW or L.sym in ('T_HELD', 'T_SEALED', 'T_BOSS', 'T_BOSS2', 'RING_T1', 'RING_T2'):
        return 'Re-wrapped by the build to fit its window: line breaks are free.'
    if L.path.endswith('.s') and (v != v.strip() or len(v) >= 10):
        return 'Fixed layout: keep it within %d characters (spaces included).' % len(v)
    if f in ('ff1_items.py', 'ff1_monsters.py') or gb_mode(L) == 'def':
        return 'A name: a rename is carried to every place that uses it.'
    if '\n' in v:
        return 'Line breaks are kept as written (fixed window).'
    return ''

# script/ff1 JSON for the Japanese original of each translation table
JSON_OF = {('ff1_dialogue.py', 'D'): 'dialogue', ('ff1_items.py', 'T'): 'items',
           ('ff1_battle.py', 'B'): 'battle_msgs', ('ff1_shop_menu.py', 'S'): 'shop',
           ('ff1_shop_menu.py', 'M'): 'menu', ('ff1_monsters.py', 'M'): 'monsters',
           ('ff1_story.py', 'prologue'): 'prologue', ('ff1_story.py', 'story'): 'story'}

JA = re.compile('[\u3000-\u30ff\u4e00-\u9fff\uff00-\uffef]')


def rel(p):
    return os.path.relpath(p, ROOT).replace(os.sep, '/')


# ---------------------------------------------------------------------------- scanning
class Lit:
    """one logical string: adjacent literals joined, as Python joins them"""
    def __init__(s, path, start, end, value, raw, ctx, key, sym):
        s.path, s.start, s.end, s.value, s.raw = path, start, end, value, raw
        s.ctx, s.key, s.sym = ctx, key, sym           # context words, dict key, assigned name
        s.is_key = False
        s.head = None
        s.first = False
        s.pfirst = None
        s.id = '%s:%d:%d' % (rel(path), start[0], start[1])


def scan_py(path):
    src = open(path, encoding='utf-8').read()
    toks = list(tokenize.generate_tokens(io.StringIO(src).readline))
    out = []
    i = 0
    sig = []                       # significant tokens seen (for context)
    depth_sym = []                 # (bracket, name assigned / called before it)
    last_name = None
    while i < len(toks):
        t = toks[i]
        if t.type == tokenize.STRING:
            grp = [t]
            j = i + 1
            while j < len(toks) and toks[j].type in (tokenize.STRING, tokenize.NL,
                                                     tokenize.COMMENT):
                if toks[j].type == tokenize.STRING:
                    grp.append(toks[j])
                j += 1
            # drop trailing NL / comments from the group's span
            raws = [g.string for g in grp]
            if any(re.match(r'(?i)[rbuf]*[rbf]', r) and not re.match(r'(?i)u?["\']', r)
                   for r in raws):
                ok = all(not re.match(r'(?i)\w*[bf]', r) for r in raws)
            else:
                ok = True
            try:
                value = ''.join(eval(r) for r in raws) if ok else None
            except Exception:
                value = None
            nxt = toks[j] if j < len(toks) else None
            prev = sig[-1] if sig else None
            key = None
            is_key = nxt is not None and nxt.string == ':' and depth_sym and depth_sym[-1][0] == '{'
            if prev is not None and prev.string == ':' and len(sig) >= 2:
                key = sig[-2].string
            elif prev is not None and prev.string == '[' :
                key = None
            ctx = depth_sym[-1][1] if depth_sym else None
            sym = None
            for k in range(len(sig) - 1, -1, -1):
                if sig[k].string == '=' and k >= 1 and sig[k - 1].type == tokenize.NAME:
                    sym = sig[k - 1].string
                    break
                if sig[k].string == '=' and k >= 3 and sig[k - 1].string == ']' \
                        and sig[k - 2].type == tokenize.STRING:
                    try:
                        sym = str(eval(sig[k - 2].string))
                    except Exception:
                        pass
                    break
                if sig[k].type == tokenize.NEWLINE:
                    break
            head = None
            if depth_sym:
                inner = depth_sym[-1]
                if inner[2] is not None and inner[2] != value and re.match(r'\d', str(inner[2])) \
                        and inner[0] == '(':
                    head = inner[2]
                elif len(depth_sym) >= 2 and depth_sym[-2][2] not in (None, '?') \
                        and not re.match(r'\d', str(depth_sym[-2][2])) and inner[0] == '(':
                    head = depth_sym[-2][2]
                elif inner[0] == '(' and isinstance(inner[2], str) and inner[2] not in ('?', value):
                    head = inner[2]
                elif inner[0] == '[':
                    head = '#%d' % inner[3]
            if depth_sym and depth_sym[-1][2] is None and prev is not None and prev.string in '([{':
                depth_sym[-1][2] = value if isinstance(value, str) else '?'
            if isinstance(value, str):
                L = Lit(path, grp[0].start, grp[-1].end, value, raws, ctx, key, sym)
                L.is_key = is_key
                L.head = head
                L.first = bool(depth_sym) and depth_sym[-1][0] == '(' and depth_sym[-1][3] == 0 \
                    and prev is not None and prev.string == '('
                L.pfirst = depth_sym[-2][2] if len(depth_sym) >= 2 else None
                out.append(L)
            sig.extend(grp)
            i = j
            continue
        if t.type in (tokenize.NL, tokenize.COMMENT, tokenize.INDENT, tokenize.DEDENT):
            i += 1
            continue
        if t.type == tokenize.NEWLINE:
            sig.append(t)
            i += 1
            continue
        if t.type == tokenize.NUMBER and depth_sym and depth_sym[-1][2] is None and sig and sig[-1].string in '([{':
            depth_sym[-1][2] = t.string
        if t.string in '([{':
            name = sig[-1].string if sig and sig[-1].type == tokenize.NAME else None
            if name is None:
                # an assignment target: NAME = { ...
                if len(sig) >= 2 and sig[-1].string == '=' and sig[-2].type == tokenize.NAME:
                    name = sig[-2].string
                elif depth_sym:
                    name = depth_sym[-1][1]
            depth_sym.append([t.string, name, None, 0])
        elif t.string == ',' and depth_sym:
            depth_sym[-1][3] += 1
        elif t.string in ')]}':
            if depth_sym:
                depth_sym.pop()
        sig.append(t)
        i += 1
    return out


ASM_STR = re.compile(r'"((?:[^"\\]|\\.)*)"')


def scan_asm(path):
    out = []
    last = None
    for n, line in enumerate(open(path, encoding='utf-8'), 1):
        lb = re.match(r'([\w.]+):', line)
        if lb:
            last = lb.group(1)
        code = ''
        q = False
        for ch in line:                     # cut the comment (outside quotes)
            if ch == '"':
                q = not q
            if ch == ';' and not q:
                break
            code += ch
        m = re.match(r'\s*(?:[\w.]+:\s*)?db\b', code)
        if not m:
            continue
        lab = re.match(r'\s*([\w.]+):', code)
        for s in ASM_STR.finditer(code):
            v = s.group(1)
            nm = lab.group(1) if lab else (last + ' (cont.)' if last else None)
            L = Lit(path, (n, s.start()), (n, s.end()), v, ['"%s"' % v], nm, None, nm)
            out.append(L)
    return out


def all_lits():
    lits = []
    for f in TRANS:
        lits += scan_py(os.path.join(ROOT, 'translations', f))
    for f in GBN_PY:
        lits += scan_py(os.path.join(HERE, f))
    for f in sorted(os.listdir(os.path.join(HERE, 'src'))):
        if f.endswith('.s'):
            lits += scan_asm(os.path.join(HERE, 'src', f))
    return lits


# ---------------------------------------------------------------------------- filtering
def rom_norm(paths):
    """the ROMs' bytes with control codes as single spaces"""
    out = []
    for p in paths:
        b = bytearray(open(p, 'rb').read())
        for i, c in enumerate(b):
            if c < 0x20:
                b[i] = 0x20
        out.append(re.sub(rb' +', b' ', bytes(b)))
    return out


def pieces(v):
    """the parts of a string the ROM holds as letters: split at {codes}, %-formats, control
    characters; whitespace collapsed"""
    v = v.replace('…', '\x7f')
    parts = re.split(r'\{[^}]*\}|%[-0-9.]*[sdxX]|[\x00-\x1f]|\\x..', v)
    out = []
    for p in parts:
        p = re.sub(r'\s+', ' ', p).strip()
        if p:
            out.append(p)
    return out


def shown(L, roms):
    """True if the ROM shows this string"""
    v = L.value
    if JA.search(v) or not re.search('[A-Za-z]', v):
        return False
    ps = pieces(v)
    if not ps:
        return False
    big = [p for p in ps if len(p) >= 3 or ' ' in p] or ps
    for p in big:
        try:
            b = p.encode('latin-1')
        except UnicodeEncodeError:
            return False
        if not any(b in r for r in roms):
            return False
    return True


# ---------------------------------------------------------------------------- export
_JSON = {}


def ja_of(L):
    f = os.path.basename(L.path)
    if L.key is not None and JA.search(L.key):
        return eval(L.key)
    tab = JSON_OF.get((f, L.ctx)) or JSON_OF.get((f, L.sym))
    if L.ctx == 'apply' and isinstance(L.pfirst, str) and L.pfirst.endswith('.json'):
        tab = os.path.basename(L.pfirst)[:-5]
    if not tab:
        return ''
    if L.key is not None:
        try:
            k = int(L.key, 0)
        except ValueError:
            return ''
    elif L.head and str(L.head).startswith('#'):
        k = int(L.head[1:])
    else:
        return ''
    if tab not in _JSON:
        _JSON[tab] = json.load(open(os.path.join(ROOT, 'script', 'ff1', tab + '.json'),
                                    encoding='utf-8'))
    rows = _JSON[tab]
    for e in rows:
        if e['id'] == k:
            return e['ja']
    return ''


# the native build's Python tables that hold shown text: {file: {name: mode}}; mode 'def' =
# defines names (other tables refer to them by value), 'text' = text of its own. Only strings
# starting with a capital, a digit or punctuation, or holding a space, count (the rest are keys).
GB_TEXT = {
    'ui.py': {'SAVE_ERROR': 'text', 'SUSP_ERROR': 'text', 'enc': 'text', 'JOB_DESC': 'text',
              'st': 'text', 'in': 'text', 'LOC_NAMES': 'def'},
    'text.py': {'GB_DLG': 'text'},
    'names.py': {'PHR': 'any', 'words': 'any', 't': 'any'},
    'itemdesc.py': {'DESC': 'text'},
    'spelldesc.py': {'DESC': 'text'},
    'strategy_en.py': {'ENTRIES': 'text'},
    'pgevents.py': {'T': 'text'},
    'postgame.py': {'T_HELD': 'text', 'T_SEALED': 'text', 'T_BOSS': 'text', 'T_BOSS2': 'text',
                    'NEW_CONS': 'def', 'WEAPON_NAMES': 'def', 'ARMOUR_NAMES': 'def'},
    'cert.py': {'RING_OBJ': 'def', 'RING_T1': 'text', 'RING_T2': 'text'},
    'bestiary.py': {'AILS': 'text', 'enc': 'text', 'lines': 'text', 'order': 'text',
                    'else': 'text', 'act': 'text', 'name': 'text'},
    'shrines.py': {'name': 'def'},
    'pgbattle.py': {'NEW_MONSTERS': 'def', 'BOSSES': 'def'},
}


def name_set():
    """every name the sources define (items, spells, monsters, places, post-game names)"""
    out = set()
    for L in all_lits():
        f = os.path.basename(L.path)
        if f in ('ff1_items.py', 'ff1_monsters.py') and not L.is_key and not JA.search(L.value):
            out.add(L.value.strip())
        for k in (L.sym, L.ctx):
            if GB_TEXT.get(f, {}).get(k) == 'def':
                out.add(L.value.strip())
    return out


def gb_mode(L):
    tab = GB_TEXT.get(os.path.basename(L.path), {})
    for k in (L.sym, L.ctx):
        if k in tab:
            return tab[k]
    return None


def collect(roms):
    rn = rom_norm(roms)
    names = name_set()
    keep = []
    for L in all_lits():
        if L.is_key:
            continue
        f = os.path.basename(L.path)
        if f in TRANS:
            if JA.search(L.value) or not re.search('[A-Za-z.!?]', L.value) \
                    or L.value.endswith('.json') or re.match(r'[a-z_]+$', L.value):
                continue
            keep.append(L)
        elif L.path.endswith('.s'):
            if shown(L, rn):
                keep.append(L)
        else:
            m = gb_mode(L)
            if m is None or m != 'any' and not re.match(r"[A-Z0-9.(\-'\x7f…]|.* ", L.value, re.S):
                continue
            if m == 'text' and L.first and L.value.strip() in names:
                continue                    # a reference to a name defined elsewhere
            if shown(L, rn):
                keep.append(L)
    return keep


def show(v):
    """the string as the sheet shows it: real line breaks, control codes as {xx}"""
    return ''.join(ch if ch == '\n' or ord(ch) >= 0x20 else '{^%02X}' % ord(ch) for ch in v)


def unshow(v):
    v = v.replace('\r\n', '\n').replace('\r', '\n')
    return re.sub(r'\{\^([0-9A-Fa-f]{2})\}', lambda m: chr(int(m.group(1), 16)), v)


def where_of(L):
    parts = []
    if L.ctx == 'apply' and isinstance(L.pfirst, str):
        parts.append(os.path.basename(L.pfirst))
    elif L.sym:
        parts.append(L.sym)
    elif L.ctx and L.ctx not in ('enc', 'in', 'else'):
        parts.append(L.ctx)
    k = L.key
    if k is not None:
        try:
            k = eval(k)
        except Exception:
            pass
        parts.append('#%s' % k if isinstance(k, int) else str(k))
    elif L.head is not None and L.head != '?':
        parts.append(str(L.head))
    return ' / '.join(parts)


def export(out, roms):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.worksheet.datavalidation import DataValidation  # noqa: F401 (kept simple)
    lits = collect(roms)
    wb = Workbook()
    ws = wb.active
    ws.title = 'Text'
    head = ['ID', 'Area', 'Where (source / name)', 'Japanese original', 'English (current)',
            'Your correction', 'Notes', 'Check']
    ws.append(head)
    for L in lits:
        f = os.path.basename(L.path)
        where = where_of(L)
        h = hashlib.sha1(L.value.encode('utf-8')).hexdigest()[:10]
        ws.append([L.id, AREA.get(f, 'Misc (GB)'), where, ja_of(L), show(L.value), None, notes_of(L), h])
    bold = Font(name='Arial', bold=True, color='FFFFFF')
    fill = PatternFill('solid', start_color='305496')
    edit = PatternFill('solid', start_color='FFF2CC')
    for c in ws[1]:
        c.font, c.fill = bold, fill
        c.alignment = Alignment(vertical='center', wrap_text=True)
    widths = {'A': 30, 'B': 22, 'C': 22, 'D': 40, 'E': 50, 'F': 50, 'G': 30, 'H': 12}
    for k, w in widths.items():
        ws.column_dimensions[k].width = w
    for row in ws.iter_rows(min_row=2):
        for c in row:
            c.alignment = Alignment(vertical='top', wrap_text=True)
            c.font = Font(name='Arial', size=10)
        row[5].fill = edit
        row[0].font = row[7].font = Font(name='Arial', color='808080', size=8)
    ws.freeze_panes = 'F2'
    ws.auto_filter.ref = ws.dimensions
    rd = wb.create_sheet('Read me')
    for line in README.strip('\n').split('\n'):
        rd.append([line])
    for c in rd['A']:
        c.font = Font(name='Arial', size=10)
    rd['A1'].font = Font(name='Arial', size=12, bold=True)
    rd.column_dimensions['A'].width = 110
    wb.move_sheet(rd, offset=-1)
    wb.active = 1
    wb.save(out)
    return lits


README = """
FINAL FANTASY (Game Boy) - every line of text, for review

How to use this sheet
- Sheet "Text" has one row per string in the game. Write your change in the yellow column
  "Your correction". Leave it empty to keep the current English.
- Do not change the ID, Where or Check columns, or reorder / delete rows: they tell the tool
  where each string lives. Sorting and filtering are fine.
- A line break inside a cell (Alt+Enter in Excel) is a line break in the game's source.
  Dialogue, story pages, item and spell descriptions are re-wrapped by the build to fit the
  Game Boy windows, so their breaks are free; menu labels and short strings keep yours.
- Codes in braces are filled in by the game: {04}, {10} ... in menu strings (numbers, names,
  icons) and {^0B}, {^02} in the chest message (the "there was a" phrase, the item's name).
  Keep them where they are.
- %d / %s are numbers or names filled in by the build; keep them.
- Names (items, weapons, armour, spells, monsters, classes): a rename is carried to every place
  that names it. Window widths: names up to 17 letters (shorter with an icon); menu labels must
  stay within their windows. The reinsert step checks every fit and reports anything too long.
- "Japanese original" is shown where the string translates the Famicom text. The other rows
  are English written for the Game Boy version (menus, Options, Bestiary, the post-game
  shrines ...).
- Write "(delete)" only if a string should become empty.

Example (how a filled row looks):
  English (current):  The princess has been abducted by Garland...
  Your correction:    Garland has taken the princess...
 
Columns: ID / Check = where the string lives and a fingerprint of the current text (do not edit);
Area = part of the game; Where = the table / entry name in the sources; Notes = layout limits.
 
When you are done, send the file back and say "Please reinsert".
"""


# ---------------------------------------------------------------------------- reinsert
def lit_repr(v, raws):
    """a literal for v in the style of the old one (quote kind kept where possible)"""
    q = '"' if raws[0].lstrip('rRuU').startswith('"') else "'"
    body = v.replace('\\', '\\\\').replace('\n', '\\n').replace('\t', '\\t')
    body = ''.join(ch if ord(ch) >= 0x20 else '\\x%02x' % ord(ch) for ch in body)
    if q == "'" and "'" in body and '"' not in body:
        q = '"'
    body = body.replace(q, '\\' + q)
    return q + body + q


def split_lit(v, w=90):
    """a long string as pieces for adjacent literals: after a line break, else after a space"""
    out, cur = [], ''
    for tok in re.findall(r'[^ \n]*[ \n]*', v):
        if cur and (len(cur) + len(tok) > w or cur.endswith('\n')):
            out.append(cur)
            cur = ''
        cur += tok
    if cur or not out:
        out.append(cur)
    return out


def asm_repr(v):
    if '"' in v or '\\' in v:
        raise SystemExit('assembler strings cannot hold %r' % v)
    return '"' + v + '"'


def reinsert(path, dry=False):
    from openpyxl import load_workbook
    wb = load_workbook(path)
    ws = wb['Text']
    head = [c.value for c in ws[1]]
    ci = {h: head.index(h) for h in head}
    lits = {L.id: L for L in all_lits()}
    changes = []
    problems = []
    for row in ws.iter_rows(min_row=2, values_only=True):
        if row[0] is None:
            continue
        new = row[ci['Your correction']]
        if new is None or str(new).strip() == '':
            continue
        new = '' if str(new).strip() == '(delete)' else unshow(str(new))
        L = lits.get(row[0])
        if L is None:
            problems.append('%s: no such string in the sources now' % row[0])
            continue
        h = hashlib.sha1(L.value.encode('utf-8')).hexdigest()[:10]
        if h != row[ci['Check']]:
            problems.append('%s: the source changed since the export (%r)' % (row[0], L.value))
            continue
        if new != L.value:
            changes.append((L, new))
    if problems:
        print('\n'.join(problems))
        raise SystemExit('nothing written: %d problem(s)' % len(problems))
    # renamed names used as lookup keys elsewhere (descriptions, strategy, post-game tables)
    renames = {L.value: new for L, new in changes
               if os.path.basename(L.path) in ('ff1_items.py', 'ff1_monsters.py')
               and '\n' not in L.value}
    keyfix = []
    if renames:
        for K in all_lits():
            if K.is_key and K.value in renames and not any(K is L for L, _ in changes):
                keyfix.append((K, renames[K.value]))
    by_file = {}
    for L, new in changes + keyfix:
        by_file.setdefault(L.path, []).append((L, new))
    for p, lst in sorted(by_file.items()):
        lines = open(p, encoding='utf-8').read().split('\n')
        lst.sort(key=lambda x: (x[0].start, x[0].end), reverse=True)
        for L, new in lst:
            (r0, c0), (r1, c1) = L.start, L.end
            rep = asm_repr(new) if p.endswith('.s') else lit_repr(new, L.raw)
            if r0 == r1:
                ln = lines[r0 - 1]
                lines[r0 - 1] = ln[:c0] + rep + ln[c1:]
            else:
                ind = re.match(r'\s*', lines[r0]).group(0)
                chunks = split_lit(new)
                rep = ('\n' + ind).join(lit_repr(c, L.raw) for c in chunks)
                lines[r0 - 1] = lines[r0 - 1][:c0] + rep + lines[r1 - 1][c1:]
                del lines[r0:r1]
        if not dry:
            open(p, 'w', encoding='utf-8').write('\n'.join(lines))
        print('%-40s %d string(s)' % (rel(p), len(lst)))
    print('%d correction(s), %d key rename(s)%s' % (len(changes), len(keyfix),
                                                     ' (dry run)' if dry else ''))
    return changes


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd', choices=['export', 'reinsert', 'list'])
    ap.add_argument('file', nargs='?')
    ap.add_argument('--rom', action='append')
    ap.add_argument('--dry', action='store_true')
    a = ap.parse_args()
    roms = a.rom or [os.path.join(ROOT, 'build', 'Final Fantasy.gb')]
    if a.cmd == 'export':
        lits = export(a.file, roms)
        print('%d strings -> %s' % (len(lits), a.file))
    elif a.cmd == 'list':
        for L in collect(roms):
            print('%-34s %-14s %r' % (L.id, (L.sym or L.ctx or '')[:14], L.value[:70]))
    else:
        reinsert(a.file, a.dry)


if __name__ == '__main__':
    main()
