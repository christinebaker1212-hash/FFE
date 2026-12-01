"""Check every FF2 message the dialogue window shows (dtext.py's layout on the user's ROM): words wider
than a line, letters the font lacks (they would print as spaces), control codes the layout drops,
names it cannot find, pages over DLG_LINES, odd spacing. Prints one line per problem.

usage: python3 tools/gb2n/dtextcheck.py [build/ff2_en.nes]"""
import os, sys, re, json
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import build, dtext, gfx
from maps import Rom

HANDLED = {'02', '03', '04', '05', '07', '10', '11', '12', '13', '16', '18'}


def main():
    rom = Rom(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'build', 'ff2_en.nes'))
    enc = build.encoder()
    g = gfx.glyphs(rom, enc)
    widths = {c: (8 if g[9 * c + 8] & 0x80 else g[9 * c + 8]) + 1 for c in range(256)}
    L = dtext.Layout(rom, enc, widths)
    probs = 0
    stats = {}
    for key, f in (('a', 'dialogue_a'), ('b', 'dialogue_b'), ('ev', 'events'), ('sys', 'system')):
        for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', f + '.json'))):
            t = e['en']
            if not t: continue
            tag = '%s %02X' % (key, e['id'])
            def bad(msg):
                nonlocal probs
                probs += 1
                print(tag, msg, '|', t.replace('\n', '/')[:90])
            raw = TOKENLESS(t)
            miss = sorted(set(ch for ch in raw if ch not in enc and ch not in '\n '))
            if miss: bad('letters not in the font: %r' % ''.join(miss))
            for m in re.finditer(r'\{([0-9A-F]{2})(?::([0-9A-F]{2}))?\}', t):
                c, p = m.group(1), m.group(2)
                if c not in HANDLED: bad('dropped code {%s%s}' % (c, ':' + p if p else ''))
                if c == '18' and int(p, 16) not in L.names: bad('unknown name {18:%s}' % p)
                if c in ('10', '11', '12', '13') and p != '02': bad('member code {%s:%s} dropped' % (c, p))
            if re.search(r'[぀-ヿ一-鿿]', t): bad('Japanese left')
            tt = t[1:].replace('\n ', '\n') if t.startswith(' ') else t
            if re.search(r'\S  +\S', tt): bad('double space')
            for para in L.paragraphs(tt):
                for line in L.flow(para) if para.strip() else []:
                    w = sum(x[1] for x in line)
                    if w > dtext.DLG_W: bad('line %d px wide: %r' % (w, bytes(b for x in line for b in x[0])[:24]))
            pg = L.pages(tt)
            for p in pg:
                if len(p) > dtext.DLG_LINES: bad('page of %d lines' % len(p))
            stats[len(pg)] = stats.get(len(pg), 0) + 1
    print('problems:', probs, ' pages per message:', dict(sorted(stats.items())))


def TOKENLESS(t):
    return re.sub(r'\{[0-9A-F]{2}(?::[0-9A-F]{2})?\}|\[[0-9A-F]{2}\]', '', t)


if __name__ == '__main__':
    main()
