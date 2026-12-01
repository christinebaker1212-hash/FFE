"""Sonic Pocket Adventure's sequences, transcoded at build time from the game's bit-packed format
(read from the owner's ROM by sound.py) into a byte format our driver reads quickly (snd.s).
Nothing changes in what plays: the same events in the same order with the same timing; this module
also checks that by running both formats side by side (check()).

The original's streams (Valley Bell's notes on the Z80 driver): an event is a note / command bit,
a delay token (1: the stream's last delay again; else 4 or 8 bits), then a note (a "same note" bit
or 7 bits, a "same volume" bit or 4 bits, a length token against the track's last length) or a
command (3 bits and its parameter bits: 0 instrument 5, 1 detune 7, 2 pan 4, 3 volume 4, 4 loop
start 5, 5 loop end / return 0, 6 tempo 8, 7 subroutine 11). A loop start drops the rest of its
byte (the loop body starts on a byte); a subroutine starts on a byte (the stream position after the
command plus its 11-bit offset); its loop end command returns.

Our format, an event:
  header: bit 7 command; bit 6 the delay token reused (else a delay byte follows);
          a note: bit 5 a note byte follows, bit 4 a volume byte, bit 3 the length reused (else a
          length byte); a command: bits 0-2 its number
  then:   [delay] and for a note [note] [volume] [length], for a command its parameter: one byte
          (instrument, detune as read, pan as read, volume, loop count, tempo), none (loop end),
          or the subroutine's address (2 bytes, little-endian, in the sound's ROM bank)
"""

CMD_BITS = [5, 7, 4, 4, 5, 0, 8, 11]


class Bits:
    def __init__(self, data, pos):
        self.d, self.pos, self.cache, self.left = data, pos, 0, 0

    def read(self, n):
        v = 0
        for _ in range(n):
            if not self.left:
                self.cache = self.d[self.pos]
                self.pos += 1
                self.left = 8
            v = v << 1 | (self.cache >> 7) & 1
            self.cache = (self.cache << 1) & 0xFF
            self.left -= 1
        return v

    def token(self):
        if self.read(1):
            return None                         # (reuse)
        return self.read(8 if self.read(1) else 4)


def decode(data, start, sub):
    """events of the segment from byte `start` (aligned) to its end: main (sub False): a loop end
    with no loop open; a subroutine: its first loop end (a return). -> (events, subroutine targets)"""
    b = Bits(data, start)
    ev, subs, loops = [], [], []
    while True:
        nc = b.read(1)
        dly = b.token()
        if nc:
            c = b.read(3)
            p = None
            if CMD_BITS[c] > 8:
                lo = b.read(8)
                p = b.read(CMD_BITS[c] - 8) << 8 | lo
            elif CMD_BITS[c]:
                p = b.read(CMD_BITS[c])
            e = ('c', dly, c, p)
            if c == 4:
                b.left = 0                      # (the loop body starts on a byte)
                loops.append(p)
            elif c == 7:
                e = ('c', dly, c, b.pos + p)    # (its target, a byte of the data)
                subs.append(b.pos + p)
            ev.append(e)
            if c == 5:
                if sub or not loops:
                    return ev, subs
                if loops.pop() == 0:            # (an endless loop: nothing after it is reached)
                    return ev, subs
        else:
            note = None if b.read(1) else b.read(7)
            vol = None if b.read(1) else b.read(4)
            ln = b.token()
            ev.append(('n', dly, note, vol, ln))


def encode(ev, addr_of):
    """bytes of a segment's events; addr_of(data byte) -> the subroutine's offset in the blob
    (patched later: relocations as offsets of 16-bit fields)"""
    out, rel = bytearray(), []
    for e in ev:
        if e[0] == 'n':
            _, dly, note, vol, ln = e
            h = (0x40 if dly is None else 0) | (0x20 if note is not None else 0) | \
                (0x10 if vol is not None else 0) | (0x08 if ln is None else 0)
            out.append(h)
            if dly is not None:
                out.append(dly)
            if note is not None:
                out.append(note)
            if vol is not None:
                out.append(vol)
            if ln is not None:
                out.append(ln)
        else:
            _, dly, c, p = e
            out.append(0x80 | (0x40 if dly is None else 0) | c)
            if dly is not None:
                out.append(dly)
            if c == 7:
                rel.append(len(out))
                a = addr_of(p)
                out += bytes([a & 255, a >> 8])
            elif CMD_BITS[c]:
                out.append(p)
    return out, rel


def transcode(blob):
    """a sound blob of sound.py (bit streams) -> (blob in the byte format, relocations)"""
    nch = blob[0]
    head = 2 + 3 * nch
    imap_end = None
    tracks = [(blob[2 + 3 * t], blob[3 + 3 * t] | blob[4 + 3 * t] << 8) for t in range(nch)]
    imap_end = min(off for _, off in tracks)
    imap = blob[head:imap_end]
    segs, order, todo = {}, [], [(off, False) for _, off in tracks]
    while todo:
        st, sub = todo.pop(0)
        if (st, sub) in segs:
            continue
        ev, subs = decode(blob, st, sub)
        segs[(st, sub)] = ev
        order.append((st, sub))
        todo += [(s, True) for s in subs]
    out = bytearray(head) + imap
    out[0], out[1] = blob[0], blob[1]
    where = {}
    # (two passes: sizes do not depend on the addresses)
    for pas in range(2):
        body, rels, cur = bytearray(), [], len(out)
        for key in order:
            where_pos = cur + len(body)
            if pas == 0:
                where[key] = where_pos
            seg, rel = encode(segs[key], lambda p: where.get((p, True), 0))
            rels += [where_pos + r for r in rel]
            body += seg
    res = bytearray(out) + body
    for t, (ch, off) in enumerate(tracks):
        a = where[(off, False)]
        res[2 + 3 * t:5 + 3 * t] = bytes([ch, a & 255, a >> 8])
    return bytes(res), rels


# ---- the check: both formats played side by side (sequencing only)
class _Trk:
    def __init__(self):
        self.rnl = self.rt = self.nl = 0
        self.ldly = [0, 0]
        self.sub = 0
        self.stk = []
        self.on = True


def _run_bits(blob, ticks):
    nch = blob[0]
    out = []
    trs = []
    for t in range(nch):
        tr = _Trk()
        tr.ch = blob[2 + 3 * t]
        tr.main = Bits(blob, blob[3 + 3 * t] | blob[4 + 3 * t] << 8)
        tr.subs = Bits(blob, 0)
        trs.append(tr)
    for tick in range(ticks):
        for tr in trs:
            if not tr.on:
                continue
            if tr.rnl:
                tr.rnl -= 1
                if not tr.rnl:
                    out.append((tick, tr.ch, 'rel'))
            st = tr.subs if tr.sub else tr.main
            while tr.rt == 0 and tr.on:
                st = tr.subs if tr.sub else tr.main
                nc = st.read(1)
                tok = st.token()
                i = 1 if tr.sub else 0
                if tok is None:
                    tok = tr.ldly[i]
                    if nc:
                        tok = 0
                        tr.ldly[i] = 0
                else:
                    tr.ldly[i] = tok
                tr.rt = tok
                if nc:
                    c = st.read(3)
                    p = None
                    if CMD_BITS[c] > 8:
                        lo = st.read(8)
                        p = st.read(CMD_BITS[c] - 8) << 8 | lo
                    elif CMD_BITS[c]:
                        p = st.read(CMD_BITS[c])
                    if c == 4:
                        tr.stk.append([p or 255, st.pos])
                        st.left = 0
                    elif c == 5:
                        if tr.sub:
                            st.cache = st.left = 0
                            tr.sub = 0
                            tr.rt = 0
                        elif not tr.stk:
                            tr.on = False
                            out.append((tick, tr.ch, 'stop'))
                        else:
                            e = tr.stk[-1]
                            if e[0] != 255:
                                e[0] -= 1
                                if not e[0]:
                                    tr.stk.pop()
                                    out.append((tick, tr.ch, 'c', c, None))
                                    continue
                            st.pos = e[1]
                            st.left = 0
                    elif c == 7:
                        tr.subs.pos = st.pos + p
                        tr.sub = 1
                        tr.rt = 0
                        p = None
                    out.append((tick, tr.ch, 'c', c, p))
                else:
                    note = None if st.read(1) else st.read(7)
                    vol = None if st.read(1) else st.read(4)
                    t = st.token()
                    if t is None:
                        t = tr.nl
                    else:
                        tr.nl = t
                    held = tr.rnl
                    tr.rnl = (tr.rnl + t) & 255
                    out.append((tick, tr.ch, 'n', note, vol, t, held))
            if tr.on:
                tr.rt = (tr.rt - 1) & 255
    return out


def _run_bytes(blob, ticks):
    nch = blob[0]
    out = []
    trs = []
    for t in range(nch):
        tr = _Trk()
        tr.ch = blob[2 + 3 * t]
        tr.pos = [blob[3 + 3 * t] | blob[4 + 3 * t] << 8, 0]
        trs.append(tr)
    for tick in range(ticks):
        for tr in trs:
            if not tr.on:
                continue
            if tr.rnl:
                tr.rnl -= 1
                if not tr.rnl:
                    out.append((tick, tr.ch, 'rel'))
            while tr.rt == 0 and tr.on:
                i = tr.sub
                p = tr.pos[i]
                h = blob[p]
                p += 1
                if h & 0x40:
                    tok = tr.ldly[i]
                    if h & 0x80:
                        tok = 0
                        tr.ldly[i] = 0
                else:
                    tok = blob[p]
                    p += 1
                    tr.ldly[i] = tok
                tr.rt = tok
                if h & 0x80:
                    c = h & 7
                    prm = None
                    if c == 7:
                        prm = blob[p] | blob[p + 1] << 8
                        p += 2
                    elif CMD_BITS[c]:
                        prm = blob[p]
                        p += 1
                    tr.pos[i] = p
                    if c == 4:
                        tr.stk.append([prm or 255, p])
                    elif c == 5:
                        if tr.sub:
                            tr.sub = 0
                            tr.rt = 0
                        elif not tr.stk:
                            tr.on = False
                            out.append((tick, tr.ch, 'stop'))
                        else:
                            e = tr.stk[-1]
                            if e[0] != 255:
                                e[0] -= 1
                                if not e[0]:
                                    tr.stk.pop()
                                    out.append((tick, tr.ch, 'c', c, None))
                                    continue
                            tr.pos[i] = e[1]
                    elif c == 7:
                        tr.pos[1] = prm
                        tr.sub = 1
                        tr.rt = 0
                        prm = None
                    out.append((tick, tr.ch, 'c', c, prm))
                else:
                    note = vol = None
                    if h & 0x20:
                        note = blob[p]
                        p += 1
                    if h & 0x10:
                        vol = blob[p]
                        p += 1
                    if h & 0x08:
                        t = tr.nl
                    else:
                        t = blob[p]
                        p += 1
                        tr.nl = t
                    tr.pos[i] = p
                    held = tr.rnl
                    tr.rnl = (tr.rnl + t) & 255
                    out.append((tick, tr.ch, 'n', note, vol, t, held))
            if tr.on:
                tr.rt = (tr.rt - 1) & 255
    return out


def check(blob, new, ticks=20000):
    a, b = _run_bits(blob, ticks), _run_bytes(new, ticks)
    if a != b:
        for i, (x, y) in enumerate(zip(a, b)):
            if x != y:
                return 'differs at event %d: %r vs %r' % (i, x, y)
        return 'lengths %d %d' % (len(a), len(b))
    return None
