#!/usr/bin/env python3
"""Shorthand -> script JSON for the Quest text.   draft.py quest_town00 < lines

One row per line: `N|text`.  « = {spd:0}  » = {spd:4}  ▼ = {key}  ◇ = {clr}  {x} = {17:f100}  {o} = {17:0200}
_ = full-width space  / = new line kept as written.  @Name: opens a speech (« Name: " »), @Name! the same without ».
The closing quote is set at the end of the speech (before ▼◇ or ◇) unless a ¬ stands there.  → sets a signature at the right, ↔ centres a line.  Speech is wrapped to
the window with the original's hanging indent; every token of the Japanese row must come back in the same order."""
import sys, re
import quest as q, questtext as qt
from common import rows, save

IND = '\u3000' * 4


STD = ('{spd:0}', '{spd:4}', '{key}', '{clr}', '\n')


def auto(t, ja):
    """`N>text`: the control tokens before the first and after the last word are copied from the Japanese; & stands for
    the next run of other tokens in between; %% (last thing in the row) for the whole Yes/No question"""
    T = qt.TOK.findall(ja); a = 0; b = len(T)
    while a < b and (T[a] == '\n' or T[a][0] == '{' and not T[a].startswith('{spd')): a += 1
    while b > a and T[b - 1][0] in '{\n': b -= 1
    pre, suf = ''.join(T[:a]), ''.join(T[b:]); mid = T[a:b]
    if t.endswith('%%'):
        k = ja.index('{06:0100}'); k = re.search(r'(\{key\})?(\{18:0000\})?$', ja[:k]).start()
        q = ja[k:]; assert 'はい\nいいえ' in q, ja; suf = q.replace('はい', 'Yes').replace('いいえ', 'No'); t = t[:-2]; mid = qt.TOK.findall(ja[len(pre):k])
    runs = []; cur = ''
    for x in mid:
        if x[0] == '{' and x not in STD: cur += x
        elif x in STD[2:]: continue
        elif cur: runs.append(cur); cur = ''
    if cur: runs.append(cur)
    suf = suf.lstrip('\n') if suf.lstrip('\n').startswith('{key}') else suf
    for r in runs: assert '&' in t, ('missing &', runs, t); t = t.replace('&', r, 1)
    assert '&' not in t.replace('&&', ''), ('too many &', runs, t)
    for x, y in (('{spd:0}', '«'), ('{spd:4}', '»'), ('{key}', '▼'), ('{clr}', '◇'), ('{17:f100}', '{x}'), ('{17:0200}', '{o}'), ('\n', '/')): pre = pre.replace(x, y); suf = suf.replace(x, y)
    return pre + t + suf


def expand(t):
    t = t.replace('_', '\u3000')
    out = ''; open_ = False; i = 0
    while i < len(t):
        m = re.match(r'(_?)@([^:!]+)([:!])', t[i:])
        if m: out += '«' + '\u3000' * len(m[1]) + m[2] + ': "' + ('»' if m[3] == ':' else ''); open_ = True; i += m.end(); continue
        c = t[i]
        if c == '¬': open_ = False; i += 1; continue
        if open_ and (t.startswith('▼◇', i) or c == '◇' or re.match(r'▼(\{18:0000\}|\{10:0000\}|&)*◇|▼(\{18:0000\})?\{06|▼/?$|\{x\}|▼/\{06|\{18:0000\}\{10:0000\}◇', t[i:])): out += '"'; open_ = False
        out += c; i += 1
        if c == '/' and open_ and t[i:i + 1] not in '_/': out += IND
    if open_: out += '"'
    pad = lambda w: '\u3000' * max(0, int(w // 6))
    out = re.sub(r'→([^▼/◇{]*)', lambda m: '/' + pad(200 - q.width(m[1])) + m[1], out)
    out = re.sub(r'↔([^▼/◇{]*)', lambda m: pad((q.WIN_W - q.width(m[1])) / 2) + m[1], out)
    for a, b in (('«', '{spd:0}'), ('»', '{spd:4}'), ('▼', '{key}'), ('◇', '{clr}'), ('{x}', '{17:f100}'), ('{o}', '{17:0200}'), ('/', '\n')): out = out.replace(a, b)
    return out


def wrap(s, W=q.WIN_W, lines=q.WIN_LINES, indent=IND, rid=''):
    """greedy word wrap over the token stream; returns text and complaints"""
    out = []; x = 0; n = 1; big = 1; bad = []; word = []; ww = 0; ind = None; lead = 0; last = ''
    def flush():
        nonlocal x, n, word, ww, lead, ind
        if x and x + ww > W + 0.01:
            if '{19:0100}' in out: bad.append('%s: scroll line too wide: %s' % (rid, ''.join(out[-40:])))
            while out and out[-1] == ' ': out.pop()
            k = ind if ind is not None else lead; out.append('\n' + '\u3000' * k); x = 6 * k; n += 1
        if n > lines and ww and '{19:0100}' not in out and '{1C:' not in s: bad.append('%s: line %d: %s' % (rid, n, ''.join(word)))
        if x + ww > W + 0.01: bad.append('%s: too wide: %s' % (rid, ''.join(word)))
        out.extend(word); x += ww; word = []; ww = 0
    for t in qt.TOK.findall(s):
        if t[0] == '{':
            if t.startswith(('{clr', '{14:', '{09', '{06')): flush(); x = 0; n = 1; ind = None; lead = 0
            if t.startswith('{10:'): big = {'1820': 2, '1216': 1.5}.get(t[4:8], 1)
            word.append(t); continue
        if t == '\n':
            flush(); out.append('\n'); x = 0; n += 1; lead = 0
            continue
        for c in t:
            if c == '\u3000' and not ww and x == 6 * lead: out.extend(word); word = []; lead += 1; out.append(c); x += 6; last = c; continue
            if c == '"' and last == ' ' and ind is None and ''.join(out).rstrip().endswith(':'): ind = 4
            last = c
            if c == ' ': flush(); out.append(' '); x += q.SPACE * big
            else:
                word.append(c); ww += q.width(c) * big
                if c == '-' and len(word) > 1: flush()
    flush(); return ''.join(out), bad


def tokens(s): return [t for t in qt.TOK.findall(s) if t[0] == '{']


if __name__ == '__main__':
    name = sys.argv[1]; R = rows(name); bad = []; k = 0
    for l in sys.stdin:
        l = l.rstrip('\n')
        if not l.strip(): continue
        m = re.match(r'(\d+)([|>])(.*)', l); i = int(m[1]); t = m[3]; r = R[i]
        if m[2] == '>':
            try: t = auto(t, r['ja'])
            except AssertionError as x: bad.append('%s %d: %s' % (name, i, x)); continue
        e, b = wrap(expand(t), rid='%s %d' % (name, i)); bad += b
        a, c = tokens(r['ja']), tokens(e)
        f = lambda T: [t for t in T if not t.startswith('{spd') or 1]
        if f(a) != f(c): bad.append('%s %d: tokens\n   ja %s\n   en %s' % (name, i, ' '.join(a), ' '.join(c)))
        nl = lambda s: s.endswith('\n')
        if nl(r['ja']) != nl(e) or e.endswith('\n\n') and not r['ja'].endswith('\n\n'): bad.append('%s %d: newline at the end' % (name, i))
        r['en'] = e; k += 1
    pages = lambda s: re.split(r'\{clr\}|\{17:f100\}', s)
    for i in range(1, len(R)):          # text that carries on in the same window from the row before
        if R[i]['en'] and '{19:' not in R[i]['en'] and '{1C:' not in R[i]['en'] and not re.search(r'(\{clr\}|\{17:f100\})(\{[^}]*\}|\n)*$', R[i - 1]['en']) and '{17:0200}' not in R[i]['en'][:40] and pages(R[i - 1]['en'])[-1].count('\n') + pages(R[i]['en'])[0].count('\n') > 3 + pages(R[i]['en'])[0].endswith('\n'): bad.append('%s %d+%d: %s' % (name, i - 1, i, pages(R[i - 1]['en'])[-1] + '|' + pages(R[i]['en'])[0]))
    save(name, R); print(k, 'rows;', sum(not r['en'] for r in R), 'empty'); print('\n'.join(bad))
