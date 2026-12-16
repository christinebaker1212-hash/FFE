"""Sentence-final punctuation for English lines whose Japanese ends bare.

Japanese closes speech (「…」) and thoughts (（…）) without 。, and leaves a sentence bare at a line
break; English needs the full stop (or question mark).  This adds it where a spoken line or a
thought ends: before a closing quote or bracket at the end of a line, when the line is not
continued in lower case.  Choice lists, labels and menu help are left alone.

usage: punct.py [--write] [--show N]"""
import glob, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, '..', '..', 'script', 'ff8')
TOK = r'(?:\{[^}]*\})*'
AUX = r"(?:do|does|did|is|are|am|was|were|will|would|can|could|should|shall|have|has|had|might|wanna|" \
      r"aren't|isn't|doesn't|didn't|won't|wouldn't|can't|couldn't|shouldn't|haven't|hasn't|wasn't|weren't|ain't)"
SUBJ = r"(?:i|you|we|they|he|she|it|that|this|there|ya|anyone|anybody|someone|somebody|everyone|" \
       r"everything|anything|something|the|your|my|his|her|our|their|any|these|those|y'all)"
def strip_tokens(s): return re.sub(r'\{[^}]*\}', '', s)

def last_sentence(text):
    t = strip_tokens(text)
    t = re.split(r'(?<=[.!?])\s+|\.\.\.|…', t)[-1]
    return t.strip(' "(\n')

def mark_for(sentence):
    """'?' for a sentence shaped as a question, '.' otherwise (Japanese questions carry ？ already;
    a bare one is said flat, so only clear questions get the mark)."""
    t = sentence.strip()
    low = t.lower()
    if re.search(r",\s*(right|huh|eh|okay|ok|yeah|isn't it|aren't you|don't you|won't you|didn't you|right then)$", low):
        return '?'
    if 'i wonder' in low: return '.'
    words = re.findall(r"[A-Za-z']+", t)
    if not words: return '.'
    w0 = words[0].lower(); w1 = words[1] if len(words) > 1 else ''
    if w0 == 'do' and w1.lower() in ('your', 'my', 'his', 'her', 'our', 'their', 'the', 'it', 'that', 'this'):
        return '.'
    if re.fullmatch(AUX, w0) and w1 and (re.fullmatch(SUBJ, w1.lower()) or (w1[0].isupper() and w1 != 'I' and len(words) > 2)):
        return '?'
    if w0 == "don't" and w1.lower() in ('you', 'we', 'they', 'i', 'ya'):
        return '?'
    clause = ',' in t                     # "When this is over, we..." is a statement
    if w0 in ('who', 'where', 'when', 'why', 'which', 'whose') and not clause:
        return '?'
    if w0 == 'what' and w1.lower() not in ('a', 'an') and not clause:
        return '?'
    if w0 == 'how' and w1.lower() in ('do', 'does', 'did', 'is', 'are', 'was', 'were', 'can', 'could',
                                       'should', 'would', 'will', 'about', 'many', 'much', 'come',
                                       'long', 'far', "'s", "about", "old"):
        return '?'
    return '.'

def body_start(lines):
    """Index of the first line of the message body (after a speaker-name line)."""
    if len(lines) > 1:
        a = strip_tokens(lines[0]).strip()
        if a and not re.search(r'["()]', a) and not re.search(r'[.!?,~]$', a) and len(a) <= 32:
            return 1
    return 0

def fix(en, thoughts=True):
    """Return (new text, list of (position, mark, context))."""
    parts = re.split(r'(\n|\{01\})', en)       # page breaks end a line too
    lines, seps = parts[0::2], parts[1::2]
    start = body_start(lines)
    changes = []
    out = []
    for i, line in enumerate(lines):
        nxt = lines[i + 1] if i + 1 < len(lines) else None
        m = re.search(r'([A-Za-z0-9])(["\)])(' + TOK + r'\s*' + TOK + r')$', line)
        ok = False
        if m:
            closer = m.group(2)
            cont = nxt is not None and re.match(r'\s*' + TOK + r'\s*[a-z]', nxt)
            head = line[:m.start(1) + 1]
            if closer == '"':
                # the quote must open at the start of a line (speech), not mid-line (a quoted term)
                opening = None
                for j in range(i, start - 1, -1):
                    seg = strip_tokens(lines[j] if j < i else head)
                    k = seg.rfind('"')
                    if k >= 0: opening = (j, seg[:k]); break
                ok = (not cont and opening is not None and
                      re.fullmatch(r"\s*(?:[A-Z][\w .'&-]*:\s*)?", opening[1]) is not None)
                if ok and opening[0] == i and i > start:
                    inner = strip_tokens(head)[len(opening[1]) + 1:]
                    if len(inner.split()) < 2: ok = False      # a one-word choice like "4"
            elif thoughts:
                # a thought: the bracket opens at the start of the body, or continues one that did
                opening = None
                for j in range(i, -1, -1):
                    seg = strip_tokens(lines[j] if j < i else head)
                    k = seg.rfind('(')
                    if k >= 0: opening = (j, seg[:k], seg[k + 1:]); break
                ok = (not cont and opening is not None and opening[0] <= start + 0 and
                      re.fullmatch(r'\s*', opening[1]) is not None and ' ' in opening[2].strip() + (' ' if opening[0] < i else ''))
            if ok and not re.search(r'[a-z]', strip_tokens(lines[i])) and re.search(r'[A-Z]{3}', strip_tokens(lines[i])):
                ok = False                    # robot read-outs in capitals stay bare
            if ok:
                sent = last_sentence('\n'.join(lines[:i]) + '\n' + head)
                mk = mark_for(sent)
                line = line[:m.start(2)] + mk + line[m.start(2):]
                changes.append((mk, strip_tokens(line)[-60:]))
        out.append(line)
    res = out[0]
    for sep, l in zip(seps, out[1:]): res += sep + l
    return res, changes

SKIP_KINDS = {'name', 'desc', 'ascii', 'sjis'}

def main():
    write = '--write' in sys.argv
    show = int(sys.argv[sys.argv.index('--show') + 1]) if '--show' in sys.argv else 0
    total = 0; shown = 0
    for f in sorted(glob.glob(os.path.join(SCRIPT, '**', '*.json'), recursive=True)):
        try: d = json.load(open(f))
        except Exception: continue
        if not isinstance(d, list): continue
        dirty = False
        for e in d:
            if not isinstance(e, dict) or not isinstance(e.get('en'), str): continue
            if e.get('kind') in SKIP_KINDS: continue
            new, ch = fix(e['en'], thoughts='menu' not in os.path.relpath(f, SCRIPT).split(os.sep)[0])
            if ch:
                total += len(ch)
                for c in ch:
                    if shown < show: print(os.path.relpath(f, SCRIPT), e['id'], c); shown += 1
                if write: e['en'] = new; dirty = True
        if dirty:
            with open(f, 'w') as o:
                json.dump(d, o, ensure_ascii=False, indent=1); o.write('\n')
    print('changes:', total)

if __name__ == '__main__':
    main()
