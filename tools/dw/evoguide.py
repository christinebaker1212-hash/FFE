"""Write the evolution tables of docs/dw-player-guide.md from the English EXE's own data.

usage: python3 tools/dw/evoguide.py EXE  (the built SLPS_017.97, e.g. extracted from en.bin)
Prints the Markdown tables; the guide's prose around them is written by hand.

Data (docs/dw-engine-notes.md, "Unused Digimon" and "Evolution rules"):
  Digimon records 0x8013b344 (52 bytes: name[20], level +29)
  evolution paths  engine.EVO_PATH (11 bytes per id: from[5], to[6], 0xff = none)
  requirements     0x801383dc (28 bytes: bonus Digimon, HP/10, MP/10, Offense, Defense,
                   Speed, Brains, care mistakes, weight, discipline, happiness, battles,
                   moves, flags: 0x10 care mistakes "at most", 0x01 battles "at most")
"""
import os, struct, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engine

STATS = ('HP', 'MP', 'Offense', 'Defense', 'Speed', 'Brains')
STAGE = {3: 'Growth', 4: 'Mature', 5: 'Perfect'}


class Data:
    def __init__(self, exe):
        self.exe = exe

    def at(self, a):
        return a - 0x80090000

    def name(self, i):
        o = self.at(0x8013b344) + 52 * i
        return self.exe[o:o + 20].split(b'\0')[0].decode('latin1')

    def level(self, i):
        return self.exe[self.at(0x8013b344) + 52 * i + 29]

    def path(self, i):
        o = self.at(engine.EVO_PATH) + 11 * (i - 1)
        r = self.exe[o:o + 11]
        return [x for x in r[:5] if x != 255], [x for x in r[5:] if x != 255 and x <= 65]

    def req(self, i):
        r = struct.unpack_from('<13h2B', self.exe, self.at(0x801383dc) + 28 * i)
        return dict(bonus=r[0], stats=r[1:7], care=r[7], weight=r[8], disc=r[9],
                    happy=r[10], battles=r[11], moves=r[12], flags=r[13])


def stat_text(d, q):
    if q['stats'][0] == -1 and all(s == -1 for s in q['stats']):
        return '-'
    out = []
    for n, v in zip(STATS, q['stats']):
        if v != -1:
            out.append('%s %d' % (n, v * 10 if n in ('HP', 'MP') else v))
    return ', '.join(out)


def top_stats(q):
    return ' or '.join(n for n, v in zip(STATS, q['stats']) if v == 1)


def care_text(q):
    if q['care'] == -1:
        return '-'
    return ('at most %d' if q['flags'] & 0x10 else '%d or more') % q['care']


def bonus_text(d, q, frm=None):
    out = []
    if q['bonus'] != -1 and q['bonus'] != frm:
        out.append('from %s' % d.name(q['bonus']))
    if q['disc'] != -1:
        out.append('Discipline %d+' % q['disc'])
    if q['happy'] != -1:
        out.append('Happiness %d+' % q['happy'])
    if q['battles'] > 0 or (q['battles'] == 0 and q['flags'] & 1):
        out.append(('at most %d battles' if q['flags'] & 1 else '%d+ battles') % q['battles'])
    if q['moves'] > 0:
        out.append('%d+ moves' % q['moves'])
    return ' / '.join(out) or '-'


def tables(d):
    lines = []
    # Infant II -> Growth: the scored stat is the partner's highest one.
    lines += ['### Infant II to Growth', '',
              '| Infant II | Becomes | if its highest stat is |', '|---|---|---|']
    for i in range(1, 66):
        if d.level(i) != 2:
            continue
        for t in d.path(i)[1]:
            lines.append('| %s | %s | %s |' % (d.name(i), d.name(t), top_stats(d.req(t))))
    lines.append('')
    for lv, title in ((4, 'Growth to Mature'), (5, 'Mature to Perfect')):
        lines += ['### %s' % title, '',
                  '| Becomes | From | Stats (all of these) | Care mistakes | Weight | Bonus (any one) |',
                  '|---|---|---|---|---|---|']
        for t in range(1, 63):
            if d.level(t) != lv:
                continue
            q = d.req(t)
            frm = [d.name(i) for i in range(1, 66) if t in d.path(i)[1]]
            if q['weight'] == -1 or not frm:
                continue
            lines.append('| %s | %s | %s | %s | %d-%d | %s |' % (
                d.name(t), ', '.join(frm), stat_text(d, q), care_text(q),
                q['weight'] - 5, q['weight'] + 5, bonus_text(d, q)))
        lines.append('')
    return '\n'.join(lines)


if __name__ == '__main__':
    print(tables(Data(open(sys.argv[1], 'rb').read())))
