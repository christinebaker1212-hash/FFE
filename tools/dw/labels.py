"""Packed menu label rows (drawn once into a text-page row, then shown piecewise by
sprite slices that read fixed u ranges of the row).

translations/dw/labels.txt:
    @ADDR [xN]          row string address; xN: the row is drawn at pixel x N (default 0)
    U+W<  text          segment: slice reads u in [U, U+W); text left-aligned
    U+W^  text          centred
    U+W>  text          right-aligned
    # comment
A text starting with '~' is drawn tight (1 px less per letter, spaces kept: control 02 ... 1E), for
the few labels a few pixels wider than a fixed slot.
Segments may be empty (text omitted) to blank a Japanese label. Each English text must fit
its W (the slice width, after any slice patches in engine.py). The loader emits the row as
text with {X:n} pads, so every label starts exactly where its slice reads it.
"""
import os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
import textenc

SEG = re.compile(r'^(\d+)\+(\d+)([<^>])\s?(.*)$')


def width(t):
    if t.startswith('~'):
        body = t[1:]
        return width(body) - sum(len(u[1].replace(' ', '')) for u in textenc.split_units(body) if u[0] == 't')
    return sum(textenc.unit_w(u) for u in textenc.split_units(t)) if t else 0


def emit(t):
    return '{02}' + t[1:] + '{1E}' if t.startswith('~') else t


def parse(path):
    rows = {}; cur = None
    for n, ln in enumerate(open(path, encoding='utf-8').read().split('\n'), 1):
        if not ln.strip() or ln.startswith('#'):
            continue
        if ln.startswith('@'):
            f = ln[1:].split()
            x0 = int(f[1][1:]) if len(f) > 1 else 0
            cur = rows.setdefault(f[0].lower(), {'x0': x0, 'segs': []})
            continue
        m = SEG.match(ln)
        if not m or cur is None:
            raise ValueError('%s:%d: bad line %r' % (path, n, ln))
        cur['segs'].append((int(m.group(1)), int(m.group(2)), m.group(3), m.group(4).rstrip(), n))
    return rows


def compile_row(row, path='labels.txt'):
    out = ''; x = row['x0']; errs = []
    for u, w, al, text, n in sorted(row['segs']):
        tw = width(text)
        if tw > w:
            errs.append('%s:%d: %r is %dpx, slot %d' % (path, n, text, tw, w))
        if not text:
            continue
        start = u + (0 if al == '<' else (w - tw) // 2 if al == '^' else w - tw)
        if start < x:
            errs.append('%s:%d: %r starts at %d, overlaps previous (ends %d)' % (path, n, text, start, x))
        if start > x:
            out += '{X:%d}' % (start - row['x0'])
        out += emit(text); x = start + tw
    if x > 256:
        errs.append('%s: row ends at %dpx (> 256)' % (path, x))
    return out, errs


def load(path):
    rows = parse(path); res = {}; errs = []
    for a, r in rows.items():
        s, e = compile_row(r, os.path.basename(path)); res[a] = s; errs += e
    return res, errs
