"""Sonic Pocket Adventure -> Game Boy Color: build-time conversion of a level's two planes.

On the NGPC both scroll planes of a level follow one camera (spa.asm SomeLvlDraw2 sets plane 1 and
plane 2 to the same position), so the GBC draws them as one background: every 8x8 cell becomes the
merge of its plane-1 tile over its plane-2 tile (plane 1's colour 0 shows plane 2, plane 2's colour 0
the level's backdrop). A merged cell keeps at most 4 colours (the GBC's BG palettes have 4): cells
with more lose their least-used colours to their nearest kept ones. The level's cells then share 8
BG palettes of 4 colours, packed greedily by use; a cell whose colours no palette holds takes the
palette that draws it closest.
"""
from collections import Counter, defaultdict

from rom import Rom, rgb


def dist(a, b):
    ra, ga, ba = rgb(a)
    rb, gb, bb = rgb(b)
    return (ra - rb) ** 2 * 3 + (ga - gb) ** 2 * 4 + (ba - bb) ** 2 * 2


def merged_cell(tiles, n, p1, p2, bg, e1, e2):
    """8x8 colours (12-bit) of plane-1 entry e1 over plane-2 entry e2"""
    t1, t2 = e1 & 0x1FF, e2 & 0x1FF
    c1, c2 = (e1 >> 9) & 15, (e2 >> 9) & 15
    out = []
    for y in range(8):
        row = []
        for x in range(8):
            v = 0
            if t1 < n:
                sy = 7 - y if e1 & 0x4000 else y
                sx = 7 - x if e1 & 0x8000 else x
                v = tiles[t1][sy][sx]
            if v:
                row.append(p1[c1][v - 1] if c1 < len(p1) else 0)
                continue
            if t2 < n:
                sy = 7 - y if e2 & 0x4000 else y
                sx = 7 - x if e2 & 0x8000 else x
                v = tiles[t2][sy][sx]
            row.append((p2[c2][v - 1] if c2 < len(p2) else 0) if v else bg)
        out.append(row)
    return out


def reduce4(px, counts):
    """colours of a cell down to 4: the least used merged into their nearest kept colour"""
    cols = sorted(counts, key=lambda c: -counts[c])
    keep, drop = cols[:4], cols[4:]
    m = {c: c for c in keep}
    for c in drop:
        m[c] = min(keep, key=lambda k: dist(c, k))
    return [[m[c] for c in row] for row in px], keep


class Level:
    def __init__(self, rom, index):
        self.rom = rom
        self.lv = lv = rom.level(index)
        self.tiles, self.n = rom.level_tiles(lv)
        self.p1 = rom.level_pals(lv, 1)
        self.p2 = rom.level_pals(lv, 2)
        self.bg = rom.palette(lv['bg_pal'])[0]
        self.b1 = rom.block_ids(lv, 1)
        self.b2 = rom.block_ids(lv, 2)
        self._blk = {}
        self.cells = None                       # (e1, e2) -> merged 8x8 colours
        self.uses = Counter()

    def block(self, b):
        if b not in self._blk:
            self._blk[b] = self.rom.block(self.lv, b)
        return self._blk[b]

    def entry(self, cx, cy):
        """the plane-1 / plane-2 tile-map entries of cell (cx, cy)"""
        bx, by = cx >> 2, cy >> 2
        return (self.block(self.b1[by][bx])[cy & 3][cx & 3],
                self.block(self.b2[by][bx])[cy & 3][cx & 3])

    def merge(self):
        lv = self.lv
        for by in range(lv['size_y']):
            for bx in range(lv['size_x']):
                k1, k2 = self.block(self.b1[by][bx]), self.block(self.b2[by][bx])
                for ry in range(4):
                    for rx in range(4):
                        self.uses[(k1[ry][rx], k2[ry][rx])] += 1
        self.cells = {}
        self.colsets = {}
        for key in self.uses:
            px = merged_cell(self.tiles, self.n, self.p1, self.p2, self.bg, *key)
            cnt = Counter(c for row in px for c in row)
            if len(cnt) > 4:
                px, keep = reduce4(px, cnt)
            self.cells[key] = px
            self.colsets[key] = frozenset(c for row in px for c in row)
        return self

    def pack_palettes(self, npal=8):
        """8 palettes of 4 colours, by agglomerative clustering of the cells' colour sets: each
        cluster weighs its colours by pixels drawn (cells x uses); two clusters whose colours fit 4
        merge for free (the most shared colours first); then, while more than npal remain, the pair
        whose merge costs least (its 4 most-drawn colours kept, the others' pixels x distance to
        the nearest kept)"""
        cw = defaultdict(Counter)                  # colour set -> colour -> pixels drawn
        for key, px in self.cells.items():
            s = self.colsets[key]
            for row in px:
                for c in row:
                    cw[s][c] += self.uses[key]
        clusters = [Counter(v) for v in cw.values()]

        def cost(w):
            if len(w) <= 4:
                return 0
            keep = [c for c, _ in w.most_common(4)]
            return sum(n * min(dist(c, k) for k in keep) for c, n in w.items() if c not in keep)

        def free_pair():
            best = None
            for i in range(len(clusters)):
                for j in range(i + 1, len(clusters)):
                    u = set(clusters[i]) | set(clusters[j])
                    if len(u) <= 4:
                        sh = len(set(clusters[i]) & set(clusters[j]))
                        if best is None or sh > best[0]:
                            best = (sh, i, j)
            return best
        while True:
            fp = free_pair()
            if fp is None:
                break
            _, i, j = fp
            clusters[i] = clusters[i] + clusters[j]
            del clusters[j]
        while len(clusters) > npal:
            best = None
            for i in range(len(clusters)):
                for j in range(i + 1, len(clusters)):
                    c = cost(clusters[i] + clusters[j]) - cost(clusters[i]) - cost(clusters[j])
                    if best is None or c < best[0]:
                        best = (c, i, j)
            _, i, j = best
            clusters[i] = clusters[i] + clusters[j]
            del clusters[j]
        self.pals = [sorted(c for c, _ in w.most_common(4)) for w in clusters]
        self.cell_pal = {}
        for key, s in self.colsets.items():
            exact = [i for i, p in enumerate(self.pals) if s <= set(p)]
            if exact:
                self.cell_pal[key] = exact[0]
            else:                                   # (the palette drawing the cell's pixels closest)
                cnt = Counter(c for row in self.cells[key] for c in row)
                self.cell_pal[key] = min(range(len(self.pals)), key=lambda i: sum(
                    n * min(dist(c, k) for k in self.pals[i]) for c, n in cnt.items()))
        return self

    def gbc_cell(self, key):
        """the cell as the GBC shows it: each colour the nearest of its palette's"""
        pal = self.pals[self.cell_pal[key]]
        m = {}
        out = []
        for row in self.cells[key]:
            r = []
            for c in row:
                if c not in m:
                    m[c] = min(pal, key=lambda k: dist(c, k))
                r.append(m[c])
            out.append(r)
        return out

    def stats(self):
        exact = sum(1 for k, s in self.colsets.items() if s <= set(self.pals[self.cell_pal[k]]))
        return dict(cells=len(self.cells), palettes=len(self.pals), exact=exact,
                    remapped=len(self.cells) - exact)
