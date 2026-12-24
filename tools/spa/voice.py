"""The SEGA screen's voice (WAVE_OUT, DoDACStream: 8-bit unsigned samples at 8000 Hz to both DACs) for the wave
channel: blocks of 31 samples (a 32-sample wave whose first nibble is the last sample of the block before: a
channel started again holds it for a sample), each with its own volume (NR50, eighths): 4 bits a sample and up to
3 more in the quiet parts. A block: NR50's byte, then the 16 bytes of the wave. voice.s plays them."""
SEGA_SND = 0x3783E                                 # SegaSound: the length (4 bytes), the samples
N = 31


def blocks(rom):
    a = SEGA_SND
    n = int.from_bytes(rom.b[a:a + 4], 'little')
    assert 8000 < n < 16000, 'the SEGA voice: %d samples' % n
    s = rom.b[a + 4:a + 4 + n]
    x = [v - 128 for v in s]
    top = max(abs(v) for v in x)
    x = [v * 7.5 / top for v in x] + [0.0] * (-n % N)
    out, last = [], 0.0
    for k in range(0, len(x), N):
        blk = x[k:k + N]
        best = None
        for g in range(1, 9):
            q = [min(15, max(0, int(v * 8 / g + 7.5 + 0.5))) for v in blk]
            e = sum((v - (c - 7.5) * g / 8) ** 2 for v, c in zip(blk, q))
            if best is None or e < best[0] - 1e-9:
                best = (e, g, q)
        _, g, q = best
        q = [min(15, max(0, int(last * 8 / g + 7.5 + 0.5)))] + q
        last = blk[-1]
        out.append(bytes([0x11 * (g - 1)]) + bytes(q[2 * i] << 4 | q[2 * i + 1] for i in range(16)))
    return b''.join(out), len(out)
