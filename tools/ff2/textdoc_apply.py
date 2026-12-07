"""Writes the owner's corrections (tools/ff2/textdoc.py apply) into their sources: the script JSON, the native
port's @"..." strings and the Python texts. Each change is checked against the text it replaces first; nothing
is written unless every change finds its place."""
import ast, json, os, re
from textdoc import ROOT, GB2N, SCRIPT, py_literal


def _json(changes, todo):
    by = {}
    for rid, cur, new in changes:
        _, f, i = rid.split(':')
        by.setdefault(f, []).append((int(i), cur, new))
    for f, lst in by.items():
        path = os.path.join(SCRIPT, f + '.json')
        rows = json.load(open(path, encoding='utf-8'))
        idx = {e['id']: e for e in rows}
        for i, cur, new in lst:
            assert idx[i]['en'] == cur, 'json:%s:%d changed since the export' % (f, i)
            idx[i]['en'] = new
        todo[path] = json.dumps(rows, ensure_ascii=False, indent=1)


def _s(changes, todo):
    by = {}
    for rid, cur, new in changes:
        _, fn, label, n = rid.split(':')
        by.setdefault(fn, []).append((label, int(n), cur, new))
    for fn, lst in by.items():
        path = os.path.join(GB2N, 'src', fn)
        lines = open(path, encoding='utf-8').read().split('\n')
        want = {(l, n): (c, w) for l, n, c, w in lst}
        label, n, done = None, 0, set()
        for k, line in enumerate(lines):
            m = re.match(r'([A-Za-z_]\w*):', line)
            if m: label, n = m.group(1), 0
            def rep(mm):
                nonlocal n
                key = (label, n); n += 1
                if key in want:
                    cur, new = want[key]
                    assert mm.group(1) == cur, 's:%s:%s:%d changed since the export' % (fn, *key)
                    assert '"' not in new, 'a double quote cannot go in a menu string: %r' % new
                    done.add(key)
                    return '@"%s"' % new
                return mm.group(0)
            if label == 't_span': continue
            lines[k] = re.sub(r'@"([^"]*)"', rep, line)
        assert done == set(want), 'not found: %s' % (set(want) - done)
        todo[path] = '\n'.join(lines)


def _const_nodes(tree):
    return [n for n in ast.walk(tree) if isinstance(n, ast.Constant) and isinstance(n.value, str)]


def _py_node(tree, path, parts):
    """the string constant of a py:<module>:<name>[:<key>] row"""
    name = parts[2]
    if name == 'mm_words':
        tup = [n for n in ast.walk(tree) if isinstance(n, ast.Tuple) and len(n.elts) > 2
               and all(isinstance(e, ast.Constant) for e in n.elts)
               and [e.value for e in n.elts[:3]] == ['Items', 'Magic', 'Equip']]
        assert len(tup) == 1
        return tup[0].elts[int(parts[3])]
    if name == 'words':
        d = [n for n in ast.walk(tree) if isinstance(n, ast.Dict) and n.keys
             and isinstance(n.keys[0], ast.Constant) and n.keys[0].value == 's_hp']
        assert len(d) == 1
        return [v for k, v in zip(d[0].keys, d[0].values) if k.value == parts[3]][0]
    v = py_literal(path, name)
    if len(parts) == 3: return v
    if name == 'WHO': return [k for k in v.keys if k.value == parts[3]][0]
    if name == 'LABELS': return v.elts[int(parts[3])].elts[0]
    key = int(parts[3], 16) if name in ('PLACE', 'NARROW_WORDS') else int(parts[3])
    return [vv for k, vv in zip(v.keys, v.values) if ast.literal_eval(k) == key][0]


def _py(changes, todo):
    """string constants replaced in place (by byte offsets: col_offset counts UTF-8 bytes)"""
    by = {}
    for rid, cur, new in changes:
        kind = rid.split(':')[0]
        f = {'itemdesc': 'itemdesc.py', 'strategy': 'strategy_en.py'}.get(kind) or rid.split(':')[1] + '.py'
        by.setdefault(os.path.join(GB2N, f), []).append((rid, cur, new))
    for path, lst in by.items():
        src = todo.get(path) or open(path, encoding='utf-8').read()
        tree = ast.parse(src)
        spans = []
        for rid, cur, new in lst:
            parts = rid.split(':')
            if parts[0] == 'itemdesc' and parts[1] in ('SHIELD', 'BOW'):
                node = py_literal(path, parts[1])
            elif parts[0] == 'itemdesc':
                d = py_literal(path, 'DESC')
                node = [v for k, v in zip(d.keys, d.values) if ast.literal_eval(k) == int(parts[1], 16)][0]
                if isinstance(node, ast.BinOp): node = node.left
            elif parts[0] == 'strategy':
                node = [e.elts[2] for e in py_literal(path, 'ENTRIES').elts
                        if ast.literal_eval(e.elts[1]) == int(parts[1])][0]
            else:
                node = _py_node(tree, path, parts)
            # (the node found by the structure above comes from a fresh parse: find it in this tree)
            node = [n for n in _const_nodes(tree) if (n.lineno, n.col_offset) == (node.lineno, node.col_offset)][0]
            assert node.value == cur, '%s changed since the export' % rid
            spans.append((node, new))
        b = src.encode('utf-8')
        starts = [0]
        for line in b.split(b'\n'): starts.append(starts[-1] + len(line) + 1)
        for node, new in sorted(spans, key=lambda s: (s[0].lineno, s[0].col_offset), reverse=True):
            a = starts[node.lineno - 1] + node.col_offset
            e = starts[node.end_lineno - 1] + node.end_col_offset
            b = b[:a] + repr(new).encode('utf-8') + b[e:]
        todo[path] = b.decode('utf-8')
        ast.parse(todo[path])


def apply(rows):
    """rows: [(id, sheet, current, new, comment)] with new set"""
    groups = {'json': [], 's': [], 'py': []}
    for rid, sheet, cur, new, com in rows:
        k = rid.split(':')[0]
        groups['json' if k == 'json' else 's' if k == 's' else 'py'].append((rid, cur, new))
    todo = {}
    _json(groups['json'], todo)
    _s(groups['s'], todo)
    _py(groups['py'], todo)
    for path, text in todo.items():
        open(path, 'w', encoding='utf-8').write(text)
        print('wrote', os.path.relpath(path, ROOT))
