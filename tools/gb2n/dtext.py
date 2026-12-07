"""FF2 native dialogue text, laid out at build time (docs/ff2-native.md): the English script
(script/ff2: dialogue_a = FF2's text 1, dialogue_b = text 2, events, system) in FF2's letter codes,
wrapped to the dialogue window's width in the menus' proportional letters (gfx.py's widths) and cut
into pages of DLG_LINES lines (a paragraph that fits on the next page is not split across two).

Runtime format (src/dlg.s):
  $80-$FF / $6E-$7B  letters and icons (FF2's codes = the font's)
  $00 end   $01 next line   $0C next page
  $10-$13   member 0-3's name (the save page)      $07  the guest's name ($6276)
  $02       the treasure's item name (00/8C00)     $03  the treasure's gil
  $04       an amount (a price, the inn's cost)    $05  the party's gil
  $16 k x   a keyword (id $F0 + k) at pixel x of this line (Learn's hand)
Names ({18:xx}) are written out here; the members' names are filled in at run time (6 letters
counted at their widest)."""
import os, sys, re, json
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)

GIFT_MSG = 90                # a system message of our own (an id FF2 leaves empty)
GIFT_TEXT = ("Every monster in the world, met and recorded? Remarkable! "
             "Please, take this {02}. It suits a scholar of the wilds.")
# the chest messages (owner, 2026-12-07): the verb and article follow the item (grammar.py; code $06 =
# "was a" / "was an" / "were" / "was" + the item's name); the NES patch keeps FF2's own wording
# ("Inside the chest, there" is wider than a line: "there" starts the second; a name too wide to follow
# it goes on the third: {06} = the verb, article and (fitting) name with its "!", {08} = the name and "!"
# when it did not fit, else nothing)
CHEST_TEXT = {1: ' Inside the chest,\n there {06}\n {08}',
              2: ' Inside the chest,\n there was {03} Gil!',
              76: ' Inside the chest,\n there {06}\n {08}\n Suddenly, monsters appeared!'}
DLG_W = 140                 # text pixels on a line
DLG_LINES = 5
NAME_W = 54                 # a member's name counted at its widest: six of the widest letters
TOKEN = re.compile(r'\{([0-9A-F]{2})(?::([0-9A-F]{2}))?\}|\[([0-9A-F]{2})\]')
SPEAKER = re.compile(r'^(\{1[0-3]:..\}|\{18:..\}|\{07\}|[A-Z][\w\'-]*(?: [A-Z][\w\'-]*)?): "')


class Layout:
    def __init__(self, rom, enc, widths):
        self.enc = enc
        self.w = widths                       # code -> pixel width (with its gap)
        self.names = {e['id']: e['en'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'names.json')))}

    def letters(self, s):
        """plain English (with [XX] codes) -> FF2 codes"""
        out = bytearray(); i = 0
        while i < len(s):
            m = TOKEN.match(s, i)
            if m and m.group(3):
                out.append(int(m.group(3), 16)); i = m.end(); continue
            if m: i = m.end(); continue
            out.append(self.enc.get(s[i], 0xFF)); i += 1
        return bytes(out)

    def tokens(self, s):
        """English -> a list of (bytes, width, kind): kind 'w' word piece, 's' space, 'n' newline"""
        out = []
        i = 0
        while i < len(s):
            m = TOKEN.match(s, i)
            if m:
                c, p = m.group(1), m.group(2)
                if m.group(3):
                    b = bytes([int(m.group(3), 16)]); out.append((b, self.width(b), 'w'))
                elif c == '18':
                    nm = self.names.get(int(p, 16), '')
                    for k, part in enumerate(nm.split(' ')):      # (a name never wraps: 'S')
                        if k: out.append((b'\xff', self.width(b'\xff'), 'S'))
                        b = self.letters(part); out.append((b, self.width(b), 'w'))
                elif c == '16':
                    out.append((b'', 0, 'k'))          # (the keyword's id: the next name)
                elif c in ('10', '11', '12', '13'):
                    if p == '02': out.append((bytes([int(c, 16)]), NAME_W, 'w'))
                elif c == '07':
                    out.append((b'\x07', NAME_W, 'w'))
                elif c == '02':
                    out.append((b'\x02', 80, 'w'))
                elif c == '06':                 # (was / were, the article, the name if it fits)
                    out.append((b'\x06', 100, 'w'))
                elif c == '08':                 # (the name, when it did not)
                    out.append((b'\x08', DLG_W, 'w'))
                elif c == '03':
                    out.append((b'\x03', 30, 'w'))
                elif c == '04':
                    out.append((b'\x04', 30, 'w'))
                elif c == '05':
                    out.append((b'\x05', 40, 'w'))
                i = m.end(); continue
            ch = s[i]
            if ch == '\n': out.append((b'', 0, 'n'))
            elif ch == ' ': out.append((b'\xff', self.width(b'\xff'), 's'))
            else:
                b = bytes([self.enc.get(ch, 0xFF)]); out.append((b, self.width(b), 'w'))
            i += 1
        return out

    def width(self, b):
        return sum(self.w.get(c, 6) for c in b)

    def paragraphs(self, text):
        paras = []
        for line in text.split('\n'):
            if paras and line and paras[-1] and not SPEAKER.match(line) and not line.startswith((' ', '"')) \
                    and not paras[-1].startswith(' '):
                paras[-1] += ' ' + line
            else: paras.append(line)
        return paras

    def flow(self, para):
        """a paragraph -> lines (lists of tokens) no wider than DLG_W; the keyword markers kept with
        the word after them"""
        toks = self.tokens(para.strip(' '))
        words, cur = [], []
        for t in toks:                          # words: runs of 'w' / 'k' between spaces
            if t[2] == 's':
                if cur: words.append(cur); cur = []
            else: cur.append(t)
        if cur: words.append(cur)
        sp = self.width(b'\xff')
        wws = [sum(t[1] for t in wd) for wd in words]
        lines, line, lw = [], [], 0
        prev_end = True                         # (the word before ends a sentence)
        for i, wd in enumerate(words):
            ww = wws[i]
            if line and lw + sp + ww > DLG_W:
                lines.append(line); line, lw = [], 0
            elif line and prev_end and i + 1 < len(words) and lw + sp + ww + sp + wws[i + 1] > DLG_W:
                lines.append(line); line, lw = [], 0   # (no line ends on a new sentence's first word)
            if line:
                line.append((b'\xff', sp, 's')); lw += sp
            line += wd; lw += ww
            prev_end = self.ends([t for t in wd if t[2] == 'w'])
        lines.append(line)
        if len(lines) > 1 and self.nwords(lines[-1]) == 1 and self.nwords(lines[-2]) > 2:
            a = self.split_last(lines[-2])           # (no lone last word: the word before it joins)
            nl = a[1] + [(b'\xff', sp, 's')] + lines[-1]
            if sum(t[1] for t in nl) <= DLG_W:
                lines[-2], lines[-1] = a[0], nl
        return lines

    def nwords(self, line):
        return sum(1 for k, t in enumerate(line) if t[2] in 'wk' and (k == 0 or line[k - 1][2] == 's'))

    def split_last(self, line):
        """a line -> (all but its last word, its last word) (the space between dropped)"""
        k = max(i for i, t in enumerate(line) if t[2] == 's')
        return line[:k], line[k + 1:]

    def pages(self, text):
        """text -> pages (lists of lines)"""
        paras = self.paragraphs(text)
        pages, page = [], []
        for p in paras:
            if not p.strip():                   # a blank line inside a page (one at most; it
                if page and page[-1]:           #   counts as a line: where it would fill the
                    if len(page) + 1 >= DLG_LINES:  # page, the page ends there)
                        pages.append(page); page = []
                    else: page.append([])
                continue
            ls = self.flow(p)
            if page and len(page) + len(ls) > DLG_LINES and len(ls) <= DLG_LINES:
                while page and not page[-1]: page.pop()
                pages.append(page); page = []
            while len(page) + len(ls) > DLG_LINES:  # (too long for the page: it ends where a
                head, rest = self.split(p, DLG_LINES - len(page), not page)  # sentence or
                if head is None:                                             # clause does)
                    if page:
                        pages.append(page); page = []; continue
                    break
                page += self.flow(head); pages.append(page); page = []
                p = rest; ls = self.flow(p)
            for l in ls:
                if len(page) == DLG_LINES:
                    pages.append(page); page = []
                if not l and not page: continue
                page.append(l)
        while page and not page[-1]: page.pop()
        if page: pages.append(page)
        if len(pages) > 1 and len(pages[-1]) < 3 and len(pages[-2]) == DLG_LINES \
                and not self.ends(pages[-2][-1]):
            move = min(2, 3 - len(pages[-1]))       # (no page of one or two lines after a full one)
            pages[-1] = pages[-2][-move:] + pages[-1]
            pages[-2] = pages[-2][:-move]
        return pages

    SENT = re.compile(r'(?:[.!?]+|\.\.\.)["\'\)]*(?= )')
    CLAUSE = re.compile(r'[,;:]["\'\)]*(?= )|(?<=[a-z]) -(?= )')

    def split(self, p, room, words=False):
        """the longest head of paragraph p ending a sentence (else a clause; with words, else a word)
        that flows into at most room lines (and at least 2, or the whole room when it is short) ->
        (head, rest), or (None, None)"""
        pats = [self.SENT, self.CLAUSE] + ([re.compile(r'\S(?= )')] if words else [])
        for pat in pats:
            best = None
            for m in pat.finditer(p):
                head, rest = p[:m.end()], p[m.end():].lstrip(' ')
                if not rest: break
                n = len(self.flow(head))
                if n > room: break
                if n >= min(2, room): best = (head, rest)
            if best: return best
        return None, None

    def ends(self, line):
        """a line whose last word ends a sentence"""
        b = b''.join(t[0] for t in line if t[2] == 'w')
        tail = bytes(c for c in b[-3:])
        ends = {self.enc.get(c) for c in '.!?'}
        q = {self.enc.get(c) for c in '"\')'}
        while tail and tail[-1] in q: tail = tail[:-1]
        return bool(tail) and tail[-1] in ends

    def encode(self, text, kwids):
        """text -> runtime bytes; kwids: the keyword ids in order (from {16:..}{18:id})"""
        out = bytearray()
        ki = iter(kwids)
        for pn, page in enumerate(self.pages(text)):
            if pn: out.append(0x0C)
            for ln, line in enumerate(page):
                if ln: out.append(0x01)
                x = 0
                for b, w, kind in line:
                    if kind == 'k':
                        k = next(ki, None)
                        if k is not None and k >= 0xF0: out += bytes([0x16, k - 0xF0, x])
                        continue
                    out += b; x += w
        return bytes(out) + b'\x00'


def kw_ids(text):
    return [int(m.group(1), 16) for m in re.finditer(r'\{16:..\}\{18:([0-9A-F]{2})\}', text)]


def build(rom, enc, widths):
    """{'a': [bytes x 256], 'b': ..., 'ev': ..., 'sys': ...}"""
    L = Layout(rom, enc, widths)
    out = {}
    for key, f in (('a', 'dialogue_a'), ('b', 'dialogue_b'), ('ev', 'events'), ('sys', 'system')):
        d = json.load(open(os.path.join(ROOT, 'script', 'ff2', f + '.json')))
        tab = [b'\x00'] * 256
        for e in d:
            t = e['en']
            if key == 'sys':                    # (FF2's in-text Yes / No: the native windows ask)
                t = '\n'.join(l for l in t.split('\n') if not re.match(r'^\{16:..\}Yes\{16:..\}No$', l))
                fares = re.findall(r'\{16:..\}([A-Za-z][A-Za-z \']*?)\s+(\d+)\s*(?=\n|$)', t)
                if len(fares) >= 2:             # (the ferry: its question, then a place and fare a line;
                    q = ' '.join(x.strip() for x in re.sub(r'\{16:..\}[^\n]*', '', t).split('\n') if x.strip())
                    t = q + '\n' + '\n'.join(' %s: %s Gil' % (pl.strip(), f) for pl, f in fares)
                                                #   FF2 aligned them with spaces in its fixed letters)
            if t.startswith(' '): t = t[1:].replace('\n ', '\n')
            if key == 'sys' and e['id'] in CHEST_TEXT:     # (its lines kept apart: each starts with a space)
                assert '{02}' in t or '{03}' in t, 'chest message %d moved' % e['id']
                t = CHEST_TEXT[e['id']][1:]
            tab[e['id']] = L.encode(t, kw_ids(t)) if t else b'\x00'
        if key == 'sys':                        # (the Bestiary's gift: Altair's greeter, best.s rb_talk)
            assert tab[GIFT_MSG] == b'\x00'
            tab[GIFT_MSG] = L.encode(GIFT_TEXT, [])
        out[key] = tab
    return out


def place(tables, alloc):
    """the strings into banks: returns {key: [(bank, addr)] x 256}"""
    idx = {}
    for key, tab in tables.items():
        idx[key] = [alloc(s) for s in tab]
    return idx
