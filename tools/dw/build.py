"""Build the English Digimon World image.
usage: build.py ORIGINAL.bin OUT.bin [--jp JPDIR]
JPDIR holds the files extracted from the original (tools/dw/extract_iso.py)."""
import os, sys, argparse
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import disc, engine, build_scn, insert_exe, overlays, json, struct, labels, gfx, stdnames, vsfont, jiji, poop

ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
SCRIPT = os.path.join(ROOT, 'script', 'dw')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src'); ap.add_argument('out'); ap.add_argument('--jp', required=True)
    ap.add_argument('--no-movies', action='store_true', help='skip the STR movie rewrite')
    a = ap.parse_args()
    img = disc.Image(a.src)
    report = []
    exe = bytearray(img.read('/SLPS_017.97'))
    engine.patch_exe(exe)
    jiji.patch_exe(exe)
    E = insert_exe.Image('EXE', exe, engine.EXE_BASE, hdr=0x800, code_end=0x80118000, gp=insert_exe.GP)
    ovl = {}
    for name in overlays.OVL:
        d = bytearray(img.read('/' + name))
        ovl[name] = insert_exe.Image(name, d, overlays.base_of(d), gp=insert_exe.GP)
    pool = insert_exe.Pool(); pool.add(engine.STR_POOL, poop.POO_AT)
    rows = json.load(open(os.path.join(SCRIPT, 'exe.json')))
    lab, errs = labels.load(os.path.join(ROOT, 'translations', 'dw', 'labels.txt'))
    for e in errs: report.append(e)
    byaddr = {r['addr']: r for r in rows}
    for addr, text in lab.items():
        byaddr[addr]['en'] = text
    n = insert_exe.insert(E, rows, [o for k, o in ovl.items() if k != 'MOV_REL.BIN'], [(pool, E)], report)
    print('EXE strings relocated:', n, 'pool left:', sum(b - a for a, b in pool.free))
    engine.patch_btl(ovl['BTL_REL.BIN'].data)
    engine.patch_shop(ovl['SHOP_REL.BIN'].data)
    engine.patch_fish(ovl['FISH_REL.BIN'].data, ovl['FISH_REL.BIN'].base)
    for name in engine.SLOT_STOP:
        engine.patch_slots(name, ovl[name].data, ovl[name].base)
    # item_phrase reads the names in place (0x8013364c + 32 * id): none may be relocated
    for i, n in enumerate(engine.item_names()):
        o = engine.off(0x8013364c + 32 * i)
        assert exe[o:o + len(n) + 1] == n.encode('ascii') + b'\0', ('item name moved', i, n)
    for name in ('BTL_REL.BIN', 'STD_REL.BIN', 'VS_REL.BIN', 'TRN_REL.BIN'):
        engine.patch_strlen_ovl(name, ovl[name].data, ovl[name].base)
    for name in ('BTL_REL.BIN', 'STD_REL.BIN', 'VS_REL.BIN'):
        gfx.patch_finisher(ovl[name].data)
    shop = {r['addr']: r for r in json.load(open(os.path.join(SCRIPT, 'ovl', 'SHOP.json')))}
    assert shop['800882bc']['en'] == engine.ne_modes_text(), engine.ne_modes_text()
    for name, o in ovl.items():
        p = os.path.join(SCRIPT, 'ovl', name.split('_')[0] + '.json')
        if not os.path.exists(p):
            continue
        orows = json.load(open(p))
        n = insert_exe.insert(o, orows, [], [(insert_exe.Pool(), o), (pool, E)], report)
        if n: print(name, 'strings relocated:', n)
    print('pool left:', sum(b - a for a, b in pool.free))
    mh, dg = build_scn.build(a.jp, SCRIPT, report)
    poop.patch_exe(exe)                     # needs the section offset build_scn chose
    before = dict(img.files)
    print('graphics edited:', ', '.join(gfx.apply(img, exe, engine.off)))
    # tournament bracket / big opponent name: read the English EXE names
    nm = stdnames.names(exe, engine.off)
    std = ovl['STD_REL.BIN'].data
    o = stdnames.SPLIT - stdnames.STD_BASE
    assert std[o:o + 0x7d0] == img.read('/STD_REL.BIN')[o:o + 0x7d0]
    stdnames.patch_std(std, nm)
    engine.patch_royal_std(std)
    stdnames.patch_vs(ovl['VS_REL.BIN'].data); vsfont.patch(ovl['VS_REL.BIN'].data)
    for name, o in ovl.items():
        if bytes(o.data) != img.read('/' + name):
            assert len(o.data) == len(img.read('/' + name))
            img.replace('/' + name, bytes(o.data))
    img.replace('/SCN/MAPHEAD.SCN', mh)
    img.replace('/SCN/DG.SCN', dg)
    # the game opens files through a hard-coded (lba, size, name) table, not the
    # ISO directory: point it at the moved/resized files
    n = 0
    for path, (_, _, lba, size) in before.items():
        nl, ns = img.files[path][2], img.files[path][3]
        if (nl, ns) == (lba, size):
            continue
        hits = [o for o in range(0x800, len(exe) - 8, 4)
                if struct.unpack_from('<II', exe, o) == (lba, size)]
        assert len(hits) == 1, (path, hits)
        struct.pack_into('<II', exe, hits[0], nl, ns)
        n += 1
    print('file table entries updated:', n)
    img.replace('/SLPS_017.97', bytes(exe))
    if not a.no_movies:
        import fmv
        log = []
        cache = os.path.join(os.path.dirname(os.path.abspath(a.out)), 'fmv_cache')
        print('movies edited:', ', '.join(fmv.apply(img, cache_dir=cache, log=log)))
        for l in log: print('  ', l)
    img.save(a.out)
    cue = os.path.splitext(a.out)[0] + '.cue'
    open(cue, 'w').write('FILE "%s" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n' % os.path.basename(a.out))
    for r in report: print('WARN', r)
    print('wrote', a.out, cue)


if __name__ == '__main__':
    main()
