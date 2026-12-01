"""FF3's "Adjusted MP" option (owner, 2026-12-01: more forgiving per-level pools, still one pool per spell
level but past the NES's cap of 9): each level's max charges from the 3D remake's (DS / Steam) job
tables. Taken once (2026-12-01) from the Steam guide "Final Fantasy III Jobs' Stats Guide"
(steamcommunity.com/sharedfiles/filedetails/?id=264576217): its MP tables, rows at character levels 1,
10, 20, ..., 90, 99, columns spell levels 1-8. Stored here for good (no downloads when building).

The guide has tables for Red / White / Black Mage, Scholar, Evoker, Summoner, Magus, Sage and Devout
only; the Freelancer / Onion Knight, Knight, Hunter (Ranger), Magic Knight and Ninja have none, so those
jobs keep FF3's own charges under this option. Cells the guide plainly got wrong are left out and
filled by interpolation (NOTES). Between rows: linear interpolation, rounded half up. In the game a
level's max is the larger of this and FF3's own (src/mpx.s: more forgiving, never below the NES).
The DS jobs are matched to FF3's (NES) jobs: Evoker = Illusionist, Magus = Warlock, Devout = Guru."""

NOTES = [
    "Sage, level 80: the guide repeats the Magus row (24 23 20 16 28 26 16 7, below its own level-70 "
    "row): left out, interpolated between levels 70 and 90.",
    "Magus (and Devout, whose table is the same), level 90, spell level 6: 19 between 23 (level 70) "
    "and 32 (level 99): left out, interpolated.",
    "Black Mage's table equals White Mage's, Summoner's equals Evoker's and Devout's equals Magus's in "
    "the guide; kept as given (they may be copies in the guide).",
]
# (job, level, spell level 1-8 or None for the whole row): cells left out (see NOTES)
DROP = [('Sage', 80, None), ('Magus', 90, 6), ('Devout', 90, 6)]

ROWS = {
    'Red Mage': {
        1: (4, 0, 0, 0, 0, 0, 0, 0),
        10: (8, 1, 0, 0, 0, 0, 0, 0),
        20: (13, 5, 3, 2, 0, 0, 0, 0),
        30: (17, 8, 5, 4, 1, 0, 0, 0),
        40: (22, 11, 8, 6, 2, 0, 0, 0),
        50: (26, 15, 10, 8, 4, 0, 0, 0),
        60: (31, 18, 13, 10, 5, 0, 0, 0),
        70: (35, 21, 15, 11, 7, 0, 0, 0),
        80: (40, 25, 17, 13, 8, 0, 0, 0),
        90: (45, 28, 19, 15, 10, 0, 0, 0),
        99: (49, 31, 21, 16, 11, 0, 0, 0),
    },
    'White Mage': {
        1: (4, 0, 0, 0, 0, 0, 0, 0),
        10: (13, 2, 1, 0, 0, 0, 0, 0),
        20: (23, 7, 5, 3, 0, 0, 0, 0),
        30: (33, 12, 9, 7, 2, 1, 0, 0),
        40: (43, 17, 12, 10, 4, 3, 2, 0),
        50: (52, 22, 15, 14, 7, 5, 3, 0),
        60: (63, 27, 18, 18, 9, 8, 5, 0),
        70: (73, 32, 21, 21, 11, 10, 6, 0),
        80: (83, 37, 24, 25, 14, 12, 7, 0),
        90: (93, 42, 27, 29, 16, 14, 9, 0),
        99: (99, 47, 29, 32, 18, 16, 10, 0),
    },
    'Black Mage': {
        1: (4, 0, 0, 0, 0, 0, 0, 0),
        10: (13, 2, 1, 0, 0, 0, 0, 0),
        20: (23, 7, 5, 3, 0, 0, 0, 0),
        30: (33, 12, 9, 7, 2, 1, 0, 0),
        40: (43, 17, 12, 10, 4, 3, 2, 0),
        50: (52, 22, 15, 14, 7, 5, 3, 0),
        60: (63, 27, 18, 18, 9, 8, 5, 0),
        70: (73, 32, 21, 21, 11, 10, 6, 0),
        80: (83, 37, 24, 25, 14, 12, 7, 0),
        90: (93, 42, 27, 29, 16, 14, 9, 0),
        99: (99, 47, 29, 32, 18, 16, 10, 0),
    },
    'Scholar': {
        1: (1, 0, 0, 0, 0, 0, 0, 0),
        10: (5, 0, 0, 0, 0, 0, 0, 0),
        20: (10, 0, 0, 0, 0, 0, 0, 0),
        30: (15, 4, 0, 0, 0, 0, 0, 0),
        40: (20, 7, 3, 0, 0, 0, 0, 0),
        50: (25, 10, 5, 0, 0, 0, 0, 0),
        60: (29, 13, 7, 0, 0, 0, 0, 0),
        70: (34, 17, 9, 0, 0, 0, 0, 0),
        80: (39, 20, 12, 0, 0, 0, 0, 0),
        90: (44, 23, 14, 0, 0, 0, 0, 0),
        99: (48, 26, 15, 0, 0, 0, 0, 0),
    },
    'Evoker': {
        1: (1, 0, 0, 0, 0, 0, 0, 0),
        10: (10, 1, 1, 1, 1, 0, 0, 0),
        20: (20, 5, 5, 5, 5, 0, 0, 0),
        30: (30, 10, 10, 10, 10, 1, 0, 0),
        40: (40, 14, 14, 14, 14, 6, 3, 1),
        50: (50, 19, 19, 19, 19, 11, 7, 3),
        60: (60, 23, 23, 23, 23, 16, 11, 5),
        70: (70, 28, 28, 28, 28, 21, 15, 7),
        80: (80, 32, 32, 32, 32, 26, 19, 9),
        90: (90, 37, 37, 37, 37, 31, 23, 11),
        99: (90, 41, 41, 41, 41, 36, 27, 13),
    },
    'Summoner': {
        1: (1, 0, 0, 0, 0, 0, 0, 0),
        10: (10, 1, 1, 1, 1, 0, 0, 0),
        20: (20, 5, 5, 5, 5, 0, 0, 0),
        30: (30, 10, 10, 10, 10, 1, 0, 0),
        40: (40, 14, 14, 14, 14, 6, 3, 1),
        50: (50, 19, 19, 19, 19, 11, 7, 3),
        60: (60, 23, 23, 23, 23, 16, 11, 5),
        70: (70, 28, 28, 28, 28, 21, 15, 7),
        80: (80, 32, 32, 32, 32, 26, 19, 9),
        90: (90, 37, 37, 37, 37, 31, 23, 11),
        99: (90, 41, 41, 41, 41, 36, 27, 13),
    },
    'Magus': {
        1: (1, 1, 1, 1, 1, 1, 1, 1),
        10: (4, 3, 3, 3, 4, 4, 3, 2),
        20: (7, 6, 6, 4, 8, 7, 5, 2),
        30: (10, 9, 8, 6, 11, 10, 7, 3),
        40: (13, 12, 11, 8, 15, 13, 9, 4),
        50: (16, 15, 13, 10, 18, 16, 11, 5),
        60: (18, 17, 15, 12, 21, 19, 12, 5),
        70: (21, 20, 18, 14, 25, 23, 14, 6),
        80: (24, 23, 20, 16, 28, 26, 16, 7),
        90: (27, 26, 23, 17, 32, 19, 18, 7),
        99: (30, 28, 25, 19, 35, 32, 20, 8),
    },
    'Sage': {
        1: (1, 1, 1, 1, 1, 1, 1, 1),
        10: (5, 5, 4, 4, 3, 2, 2, 1),
        20: (10, 9, 8, 7, 5, 4, 3, 2),
        30: (15, 13, 11, 9, 8, 6, 4, 2),
        40: (20, 18, 15, 12, 10, 7, 5, 2),
        50: (25, 22, 19, 15, 12, 9, 6, 3),
        60: (30, 26, 22, 18, 14, 11, 7, 3),
        70: (35, 30, 26, 21, 17, 12, 8, 3),
        80: (24, 23, 20, 16, 28, 26, 16, 7),
        90: (40, 35, 29, 24, 19, 14, 9, 3),
        99: (49, 43, 36, 30, 23, 17, 10, 4),
    },
    'Devout': {
        1: (1, 1, 1, 1, 1, 1, 1, 1),
        10: (4, 3, 3, 3, 4, 4, 3, 2),
        20: (7, 6, 6, 4, 8, 7, 5, 2),
        30: (10, 9, 8, 6, 11, 10, 7, 3),
        40: (13, 12, 11, 8, 15, 13, 9, 4),
        50: (16, 15, 13, 10, 18, 16, 11, 5),
        60: (18, 17, 15, 12, 21, 19, 12, 5),
        70: (21, 20, 18, 14, 25, 23, 14, 6),
        80: (24, 23, 20, 16, 28, 26, 16, 7),
        90: (27, 26, 23, 17, 32, 19, 18, 7),
        99: (30, 28, 25, 19, 35, 32, 20, 8),
    },
}

# DS job -> this project's FF3 job id (tools/gb3n/menu.py job_names: 3 White Wizard, 4 Black Wizard,
# 5 Red Wizard, 9 Scholar, 15 Illusionist, 17 Warlock, 18 Guru, 19 Summoner, 20 Sage)
JOBS = {'White Mage': 3, 'Black Mage': 4, 'Red Mage': 5, 'Scholar': 9, 'Evoker': 15, 'Magus': 17,
        'Devout': 18, 'Summoner': 19, 'Sage': 20}


def table(job):
    """99 levels x 8 spell levels (character level 1 = index 0), interpolated"""
    rows = ROWS[job]
    out = []
    for sl in range(8):
        pts = sorted((lv, v[sl]) for lv, v in rows.items()
                     if (job, lv, None) not in DROP and (job, lv, sl + 1) not in DROP)
        col = []
        for lv in range(1, 100):
            lo = max(p for p in pts if p[0] <= lv)
            hi = min(p for p in pts if p[0] >= lv)
            if hi[0] == lo[0]:
                v = lo[1]
            else:
                v = int(lo[1] + (hi[1] - lo[1]) * (lv - lo[0]) / (hi[0] - lo[0]) + 0.5)
            col.append(min(v, 99))
        out.append(col)
    return [[out[sl][lv] for sl in range(8)] for lv in range(99)]


def blob():
    """MPD_BANK $4040: the table index of each FF3 job (32, $FF none), $4060: the tables (99 x 8 each)"""
    order = sorted(JOBS, key=lambda j: JOBS[j])
    idx = bytearray(b'\xFF' * 32)
    tabs = bytearray()
    for k, j in enumerate(order):
        idx[JOBS[j]] = k
        tabs += bytes(v for row in table(j) for v in row)
    return bytes(idx), bytes(tabs)


if __name__ == '__main__':
    for j in sorted(JOBS, key=lambda j: JOBS[j]):
        t = table(j)
        print(j, 'L1', t[0], 'L50', t[49], 'L99', t[98])
