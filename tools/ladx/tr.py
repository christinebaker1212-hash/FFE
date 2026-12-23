"""Enter translations.  usage: tr.py < FILE

One entry per line: `ID text`; ` // ` = page, ` | ` = line break that is meant (dropped only when the page
would need a fourth line; other lines are wrapped to fit), `^` / `>` at the start of a line = centred / right-aligned, `[a/b]` at the end = the two answers of a choice. Writes `en` in dialogue.json after the
width / line / page checks; nothing is written for an entry that fails."""
import sys, os, json, re
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
import textenc as X
P = os.path.join(H, '../../script/ladx/dialogue.json')
def convert(t, ja):
    ask = None; m = re.search(r'\s*\[([^\]/]*)/([^\]]*)\]\s*$', t)
    if m: ask = '{1}%s{2}%s' % (m[1].strip(), m[2].strip()); t = t[:m.start()] + ' | \0'
    if t.startswith(' // '): t = t[4:]
    pages = []
    for p in t.split('//'):
        lines = []
        for q in p.strip(' ').split('|'):
            q = q.strip(' ') if '~' not in q else q.strip(' ').replace('~', ' ')
            if q[:1] in '^>' and q:
                t = q[1:].strip(); x = 128 - X.linew(t); q = '{X:%d}%s' % (x // 2 if q[0] == '^' else x, t)
            lines += [ask] if q == '\0' else X.fit(q)
        if len(lines) > 3 and not ask and '^' not in p and '>' not in p:   # no room for the break: run on
            lines = X.fit(re.sub(r' *\| *', ' ', p.strip(' |')))
        if lines[-1:] == [ask] and lines[0] == '' and len(lines) == 2: lines = [ask]
        pages.append('\n'.join(lines))
    if len(pages) > 1 and pages[-1] == '': pages.pop()
    tail = '{PAGE}' if re.search(r'\{PAGE\}\{(END|ASK)\}$', ja) else ''
    return '{PAGE}'.join(pages) + tail + ja[-5:]
def main(src):
    rows = json.load(open(P)); d = {e['id']: e for e in rows}; bad = ok = 0
    for l in src:
        l = l.rstrip('\n')
        if not l.strip() or l[0] == '#': continue
        i, t = l.split(' ', 1); e = d[i]
        if 'same_as' in e: print(i, 'is the same as', e['same_as']); bad += 1; continue
        try:
            en = convert(t, e['ja']); X.encode(en, e['ja']); e['en'] = en; ok += 1
            for tok in ('{NAME}',) + tuple(re.findall(r'\{ICON:..\}', e['ja'])):
                if e['ja'].count(tok) != en.count(tok): print(i, 'note:', tok, e['ja'].count(tok), 'in ja,', en.count(tok), 'in en')
        except (ValueError, AssertionError) as x: print(i, 'ERROR', x); bad += 1
    json.dump(rows, open(P, 'w'), ensure_ascii=False, indent=1)
    print(ok, 'written,', bad, 'rejected; left:', sum(1 for e in rows if 'same_as' not in e and not e['en']))
if __name__ == '__main__': main(sys.stdin)
