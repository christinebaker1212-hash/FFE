"""Sonic Pocket Adventure's sounds, read from the owner's ROM at build time, for our own sound driver
(tools/spa/src/snd.s).

The NGPC game keeps its music and sound effects in "sound groups" (SoundGroupList): a group lists
the instruments it needs (4-byte records of SndDrv_InsData, the next records holding an
instrument's effect blocks) and its sequences; the main CPU copies one group at a time into the Z80's
RAM (LoadSoundGroup), each sequence with the group's own instrument map in place of the one stored
with it. Here every sound gets its instrument map resolved to global instrument numbers once, so the
Game Boy needs no groups: a sound is (header, priority, instrument map, track bit streams), the instrument map pointing at
composed instruments (a record and its effect blocks, 12 bytes).

Layout of a sound blob (our own):
  +0  channel count (1-4)
  +1  priority (the sequence's; bit 7: music)
  +2  per track: channel id (0-3), offset of its bit stream from the blob's start (2 bytes)
  then the instrument map (global instrument numbers), then the bit streams as in the ROM
  (offsets inside the streams, used by the loop / subroutine commands, are relative and kept).
"""
import struct

import sndseq

GROUP_LIST = 0x1E932B          # SoundGroupList (ROM offset; pointers are $200000-based)
INS_DATA = 0x1E8FA3            # SndDrv_InsData: 4-byte records
N_GROUPS = 35


def _p(b, o):
    return struct.unpack_from('<I', b, o)[0] - 0x200000


def sounds(rom):
    """{sound id: blob}, the composed instruments (12 bytes each: record, effect block 1, 2)"""
    b = rom.b
    out = {}
    comp = []
    prios = {}
    for g in range(N_GROUPS):
        go = _p(b, GROUP_LIST + 4 * g)
        if go < 0:
            continue
        o = go + 6                              # (3 words: Z80 RAM offsets of the tables)
        n_ins = b[o]
        o += 1
        lib = [struct.unpack_from('<H', b, o + 2 * k)[0] for k in range(n_ins)]
        o += 2 * n_ins
        while True:
            sp = struct.unpack_from('<I', b, o)[0]
            o += 4
            if sp == 0:
                break
            sp -= 0x200000
            lsize = b[o]
            glist = bytes(b[o + 1:o + 1 + lsize])
            o += 1 + lsize
            sid = struct.unpack_from('<H', b, sp)[0] & 0x1FF
            hdr = b[sp + 2]                    # the instrument list's offset in the sequence
            seq = sp + 3
            w = struct.unpack_from('<H', b, seq)[0]
            size, nch = w & 0x3FFF, (w >> 14) + 1
            assert hdr == 2 + 2 * nch, (g, hex(sid))
            prio = glist[0]
            imap = []
            for k in glist[1:]:                 # group slot -> composed instrument (its record
                gi = lib[k]                     #   and the effect blocks of the next slots)
                fl = b[INS_DATA + 4 * gi]
                need = (1 if fl & 0x80 else 0) + (1 if fl & 0x40 else 0)
                rec = b''.join(bytes(b[INS_DATA + 4 * lib[k + e]:INS_DATA + 4 * lib[k + e] + 4])
                               for e in range(1 + need))
                rec = rec.ljust(12, b'\0')
                if rec not in comp:
                    comp.append(rec)
                imap.append(comp.index(rec))
            data_start = seq + hdr + lsize          # (after the stored instrument list)
            data = bytes(b[data_start:seq + size])
            tracks = []
            for t in range(nch):
                tw = struct.unpack_from('<H', b, seq + 2 + 2 * t)[0]
                ch, rel = tw >> 14, tw & 0x3FFF
                pos = seq + 2 + 2 * t + 2 + rel      # (relative to the word after the header)
                tracks.append((ch, pos - data_start))
            head = 2 + 3 * nch + len(imap)
            blob = bytearray([nch, prio])
            for ch, off in tracks:
                blob += bytes([ch]) + struct.pack('<H', head + off)
            blob += bytes(imap) + data
            if sid in out:                      # (only the priority differs between groups)
                assert out[sid][2:] == bytes(blob)[2:], hex(sid)
            out[sid] = bytes(blob)
            prios.setdefault(sid, []).append(prio)
    for sid, pl in prios.items():               # (a sound in several groups: its usual priority)
        out[sid] = out[sid][:1] + bytes([max(set(pl), key=pl.count)]) + out[sid][2:]
    assert len(comp) < 256
    return out, b''.join(comp)


DRV = 0x1E85AE                 # SndDrvData: the Z80 driver as loaded (its data tables)
CMDDATA = 0x1E9323             # SndDrv_CmdData: the fade / tempo commands (size word, pairs)
N_IDS = 192                    # sound IDs $20-$DF in the table


def _att_vol(att):
    """the PSG's attenuation (2 dB steps, 15 off) as a Game Boy volume 0-15"""
    return 0 if att >= 15 else max(1, int(15 * 10 ** (-att / 10.0) + 0.5))


def _noise(rate, periodic):
    """NR43 for a PSG noise shift rate (Hz); periodic: the 7-bit mode, pitched as the PSG's 15-step
    loop (rate / 15 Hz)"""
    want = rate * 127 / 15.0 if periodic else rate
    best = None
    for sft in range(14):
        for r in range(8):
            f = 262144.0 / ((r or 0.5) * (1 << sft))
            d = abs((f / want) - 1) if want else 0
            if best is None or d < best[0]:
                best = (d, sft << 4 | (8 if periodic else 0) | r)
    return best[1]


def frq(a, c, flu):
    """the driver's sub_79B: a rate (bit 7: down) times c / 256 (16 bits)"""
    if (a * 2) & 0xFF == 0:
        return 0
    x = (-(a & 0x7F)) & 0xFF
    idx, o = x & 3, (x >> 2) & 7
    if o:
        o += 2
    else:
        o, idx = (idx - 1) & 0xFF, 0
    f = flu[idx] >> o if o < 16 else 0
    r = (f * c) >> 8
    return (-r) & 0xFFFF if a & 0x80 else r


def driver_banks(rom, bank0):
    """the driver's tables (syms for snd.s) and the sound blobs' banks from bank0 on"""
    b = rom.b
    snd, ins = sounds(rom)
    banks, tab, cur, nb = {}, bytearray(3 * N_IDS), bytearray(), bank0
    for sid in sorted(snd):
        blob, rel = sndseq.transcode(snd[sid])      # (the byte format our driver reads)
        if len(cur) + len(blob) > 0x4000 - 8:       # (snd_ev reads 5 bytes ahead)
            banks[nb] = cur
            nb, cur = nb + 1, bytearray()
        a = 0x4000 + len(cur)
        blob = bytearray(blob)
        for r in rel:                               # (subroutine addresses: in the bank)
            v = (blob[r] | blob[r + 1] << 8) + a
            blob[r:r + 2] = bytes([v & 255, v >> 8])
        if 0x20 <= sid < 0x20 + N_IDS:
            tab[3 * (sid - 0x20):3 * (sid - 0x20) + 3] = bytes([nb, a & 255, a >> 8])
        cur += blob
    banks[nb] = cur
    grps = bytearray(64 * N_GROUPS)
    first = bytearray(b'\xff' * 64)
    for g in range(N_GROUPS):
        go = _p(b, GROUP_LIST + 4 * g)
        if go < 0:
            continue
        o = go + 6
        o += 1 + 2 * b[o]
        k = 0
        while True:
            sp = struct.unpack_from('<I', b, o)[0]
            o += 4
            if sp == 0:
                break
            o += 1 + b[o]
            sid = struct.unpack_from('<H', b, sp - 0x200000)[0] & 0x1FF
            grps[64 * g + (sid >> 3)] |= 1 << (sid & 7)
            if k == 0 and 0x20 <= sid < 0x7F:     # (CalcSoundGroup: the group's first song)
                first[g] = sid
            k += 1
    pt = bytearray()
    for n in range(1024):
        x = int(round(2048 - 131072 * (n or 1024) / 96000.0))
        x = min(2047, max(0, x))
        pt += bytes([x & 255, x >> 8])
    nw = bytes(_noise(96000.0 / (n or 1024), False) for n in range(1024))
    np_ = bytes(_noise(96000.0 / (n or 1024), True) for n in range(1024))
    cmds = bytearray(b'\xff' * 64)
    nc = struct.unpack_from('<H', b, CMDDATA)[0]
    cmds[:nc] = b[CMDDATA + 2:CMDDATA + 2 + nc]
    flu = struct.unpack_from('<4H', b, DRV + 0x243)
    rec16 = bytearray()                             # instruments: + their effect blocks' first steps
    for k in range(len(ins) // 12):
        r = ins[12 * k:12 * k + 12]
        fl, o = r[0], 4
        st = []
        for bit in (0x80, 0x40):
            if fl & bit:
                st.append(frq(r[o + 2], r[o], flu))     # (sub_79B(v06, delta): sub_7D7)
                o += 4
            else:
                st.append(0)                            # (v06 = 0)
        rec16 += r + struct.pack('<HH', *st)
    adsr = b''.join(struct.pack('<H', frq(a, 0x3F, flu)) for a in range(256))
    syms = {'S_SFXT': bytes([b[DRV + 0xC0]]), 'S_FLU': bytes(b[DRV + 0x243:DRV + 0x24B]),
            'S_PSGF': bytes(b[DRV + 0x4E:DRV + 0x6E]),
            'S_CMDB': bytes(b[DRV + 0x381 + 3 * i] for i in range(8)), 'S_CMDS': bytes(cmds),
            'S_A2V': bytes(_att_vol(a) for a in range(16)), 'S_GFIRST': bytes(first),
            'S_TAB': bytes(tab), 'S_INS': bytes(rec16), 'S_ADSR': adsr, 'S_GRPS': bytes(grps), 'S_PT': bytes(pt),
            'S_NW': nw, 'S_NP': np_, 'SND_NIDS': N_IDS}
    return syms, banks


if __name__ == '__main__':
    import sys
    sys.path.insert(0, __file__.rsplit('/', 1)[0])
    from rom import Rom
    s, ins = sounds(Rom())
    print(len(s), 'sounds', sum(len(v) for v in s.values()), 'bytes;', len(ins) // 12, 'composed instruments')
    print(sorted(hex(k) for k in s))
