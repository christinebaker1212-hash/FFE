#!/usr/bin/env python3
"""End-to-end tests: make videos in many formats, convert them, play them on the simulated
core, and compare what reaches the screen and the DAC with an independent decode.
Needs ffmpeg, numpy, verilator. Usage: python3 test.py [name ...]"""
import os, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.path.join(HERE, 'work')
SIM = os.path.join(HERE, 'build', 'Vpkv_player')
CONV = os.path.join(HERE, '..', 'convert', 'pkvconv.py')
RIGHT, UP, DOWN, LEFT, A, B = 8, 1, 2, 4, 16, 32


def sh(*cmd, ok=True, **kw):
    p = subprocess.run([str(c) for c in cmd], capture_output=True, **kw)
    if ok and p.returncode:
        raise AssertionError(f"{' '.join(map(str, cmd))[:300]}\n{(p.stdout + p.stderr).decode(errors='replace')[-1500:]}")
    return p


class Pkv:
    def __init__(self, path):
        d = self.data = open(path, 'rb').read()
        (m, self.w, self.h, self.slot, self.hold, _, self.clks, self.n, self.entries,
         isec, dsec, total) = struct.unpack_from('>4sHHBBHIIIIII', d)
        assert m == b'PKV1' and total * 512 == len(d), 'header'
        self.index = struct.unpack_from(f'>{self.entries}I', d, isec * 512)
        self.jpg, self.pcm, self.at, pos = [], [], [], dsec * 512
        for i in range(self.n):
            m, no, ns, fl, jl = struct.unpack_from('>4sIHHI', d, pos)
            assert m == b'PKVF' and no == i, f'packet {i}'
            if fl & 1:
                assert pos // 512 in self.index, 'index'
            self.at.append(pos)
            self.pcm.append(np.frombuffer(d, '>i2', ns * 2, pos + 16).reshape(-1, 2).astype(np.int16))
            self.jpg.append(d[pos + 16 + ns * 4: pos + 16 + ns * 4 + jl])
            pos = (pos + 16 + ns * 4 + jl + 511) // 512 * 512
        assert pos == len(d), 'length'
        self.index_frames = [i for i, p in enumerate(self.at) if p // 512 in self.index]

    def rgb(self, count):
        """Reference pictures: ffmpeg's JPEG decoder, then plain JFIF YCbCr -> RGB."""
        count = min(count, self.n); w, h = self.w, self.h
        raw = sh('ffmpeg', '-v', 'error', '-f', 'mjpeg', '-i', '-', '-frames:v', count, '-f', 'rawvideo',
                 '-pix_fmt', 'yuvj420p', '-', input=b''.join(self.jpg[:count])).stdout
        out = []
        for i in range(count):
            f = np.frombuffer(raw, np.uint8, w * h * 3 // 2, i * w * h * 3 // 2).astype(float)
            y = f[:w * h].reshape(h, w)
            u, v = (f[w * h + k * w * h // 4:][:w * h // 4].reshape(h // 2, w // 2).repeat(2, 0).repeat(2, 1) - 128
                    for k in (0, 1))
            out.append(np.stack([y + 1.402 * v, y - .344136 * u - .714136 * v, y + 1.772 * u], 2).round().clip(0, 255))
        return out


def screens(path):
    d, pos, out = open(path, 'rb').read(), 0, []
    while pos + 16 <= len(d):
        w, h, slot, us = struct.unpack_from('<4I', d, pos)
        out.append((us, slot, np.frombuffer(d, np.uint8, w * h * 3, pos + 16).reshape(h, w, 3)))
        pos += 16 + w * h * 3
    return out


def simulate(pkv, name, ms, *extra, expect=0):
    p = sh(SIM, '-f', pkv, '-o', os.path.join(WORK, name), '-ms', ms, *extra, ok=False)
    text = p.stdout.decode()
    assert p.returncode == expect, text + p.stderr.decode()
    return screens(os.path.join(WORK, name + '.frames')), \
        np.fromfile(os.path.join(WORK, name + '.pcm'), np.int16).reshape(-1, 2), text


def identify(scr, ref, mask_osd=False):
    """Which source frame is each refresh showing? -1 is black. Fails on a wrong picture."""
    ids, worst, last = [], 0, 0
    for us, slot, pic in scr:
        if not pic.any():
            ids.append(-1); continue
        assert pic.shape == ref[0].shape, f'size {pic.shape}'
        a, area = pic.astype(float), np.s_[40:-24, :] if mask_osd else np.s_[:, :]
        order = [last, last + 1] + list(range(len(ref)))
        best = None
        for i in order:
            if i >= len(ref):
                continue
            e = np.abs(a[area] - ref[i][area])
            if best is None or e.mean() < best[0]:
                best = (e.mean(), i, e.max())
            if e.mean() < 0.6 and i in order[:2]:
                break
        assert best[0] < 1.0 and best[2] <= 8, f'refresh at {us/1000:.1f} ms matches nothing (mean {best[0]:.2f}, max {best[2]:.0f})'
        last = best[1]; ids.append(last); worst = max(worst, best[2])
    return ids, worst


def runs(ids):
    out = []
    for i in ids:
        if out and out[-1][0] == i:
            out[-1][1] += 1
        else:
            out.append([i, 1])
    return out


def heard(pcm, want, minimum):
    """The played samples, silence before aside, must be exactly `want` (a prefix of it)."""
    nz = np.flatnonzero(want.any(1))
    first = np.flatnonzero(pcm.any(1))
    assert len(first), 'silence'
    start = first[0] - nz[0]
    got = pcm[max(start, 0):]
    n = min(len(got), len(want)); bad = np.flatnonzero((got[:n] != want[:n]).any(1))
    n = bad[0] if len(bad) else n
    assert n >= minimum, f'audio differs from sample {n} (wanted {minimum})'
    return start, n


def make(name, size='640x360', rate='24000/1001', dur=2, v=('libx264', '-pix_fmt', 'yuv420p'), a=('aac',), ext='mp4', vf=None, sound=True):
    path = os.path.join(WORK, f'{name}.{ext}')
    cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f'testsrc2=s={size}:r={rate}:d={dur}']
    if sound:
        cmd += ['-f', 'lavfi', '-i', f'aevalsrc=0.4*sin(2*PI*440*t)+0.1*sin(5000*t*t)|0.5*sin(2*PI*990*t):s=44100:d={dur}']
    if vf:
        cmd += ['-vf', vf]
    cmd += ['-c:v', *v] + (['-c:a', *a, '-ac', '2'] if sound else []) + [path]
    sh(*cmd)
    return path


def conv(src, name, *args):
    dst = os.path.join(WORK, name + '.pkv')
    sh(sys.executable, CONV, src, '-o', dst, *args)
    return dst, Pkv(dst)


def play_check(name, src, *args, ms=330, slot=None, hz=None, hold=2, sound=True, sim=()):
    path, p = conv(src, name, *args)
    scr, pcm, text = simulate(path, name, ms, *sim)
    ids, worst = identify(scr, p.rgb(int(ms / 1000 * 61) + 3))
    r = [x for x in runs(ids) if x[0] >= 0]
    assert [x[0] for x in r] == list(range(len(r))), f'order {r}'
    assert len(r) >= (ms - 130) / 1000 * CLK / (p.clks * p.hold), f'only {len(r)} frames shown'
    assert all(c == p.hold for _, c in r[:-1]) and p.hold == hold, f'uneven {r}'
    if slot is not None:
        assert p.slot == slot and all(s[1] == slot for s in scr if s[2].any()), 'scaler slot'
    rate = CLK / p.clks
    if hz:
        assert abs(rate - hz) < .01, f'{rate} Hz'
    note = ''
    if sound:
        want = np.concatenate(p.pcm)
        shown = next(s[0] for s, i in zip(scr, ids) if i == 0)
        start, n = heard(pcm, want, int((ms - shown / 1000 - 20) * 48))
        lag = start / 48 - shown / 1000                 # sound start relative to picture start
        assert abs(lag) < 3, f'A/V offset {lag:.1f} ms'
        note = f', {n} samples exact, A/V {lag:+.1f} ms'
    return f'{p.w}x{p.h} slot {p.slot} {rate:.3f} Hz, {len(r)} frames, max error {worst:.0f}/255{note}'


CLK = 12_288_000


# ---------------------------------------------------------------- formats
def t_mp4_h264():      return play_check('mp4_h264', make('mp4_h264', '1280x720'), slot=1, hz=47.952)
def t_mkv_hevc():      return play_check('mkv_hevc', make('mkv_hevc', rate=25, v=('libx265', '-x265-params', 'log-level=error'), a=('ac3',), ext='mkv'), slot=1, hz=50)
def t_avi_xvid_4x3():  return play_check('avi_xvid', make('avi_xvid', '640x480', 30, v=('mpeg4',), a=('libmp3lame',), ext='avi'), slot=0, hz=60)
def t_webm_vp9():      return play_check('webm_vp9', make('webm_vp9', '640x268', 24, v=('libvpx-vp9', '-deadline', 'realtime'), a=('libopus',), ext='webm'), slot=2, hz=48)
def t_mpg_silent():    return play_check('mpg', make('mpg', '352x288', 25, v=('mpeg2video',), ext='mpg', sound=False), sound=False)
def t_portrait():      return play_check('portrait', make('portrait', '360x640', '30000/1001', ext='mov'), slot=4, hz=59.94)
def t_square():        return play_check('square', make('square', '480x480', 24), slot=3, hz=48)
def t_60_to_30():      return play_check('f60', make('f60', rate=60), hz=60)
def t_high_fps():      return play_check('hfps', make('hfps_src', rate=60), '--high-fps', hz=60, hold=1)


def t_low_fps():
    """12 fps is stored as 24 fps with every picture twice."""
    path, p = conv(make('lowfps', rate=12), 'lowfps')
    scr, _, _ = simulate(path, 'lowfps', 400)
    ids, _ = identify(scr, p.rgb(16))
    r = [x for x in runs([i // 2 if i >= 0 else i for i in ids]) if x[0] >= 0]
    assert [x[0] for x in r] == list(range(len(r))) and all(c == 4 for _, c in r[:-1]) and len(r) >= 3, r
    return f'{len(r)} pictures, 4 refreshes each'



def t_hdr():
    src = make('hdr', '1280x720', 24, v=('libx265', '-pix_fmt', 'yuv420p10le', '-x265-params',
               'log-level=error:colorprim=bt2020:transfer=smpte2084:colormatrix=bt2020nc'), ext='mkv')
    return play_check('hdr', src, slot=1)


def t_restart_markers():
    """JPEGs with restart intervals, as multi-threaded encoders write them."""
    src = make('rst', rate=24)
    path, p = conv(src, 'rst')
    raw = sh('ffmpeg', '-v', 'error', '-i', src, '-vf', f'scale={p.w}:{p.h}:out_range=pc,format=yuvj420p', '-c:v', 'mjpeg',
             '-slices', 4, '-huffman', 'default', '-q:v', 3, '-f', 'image2pipe', '-').stdout
    jpgs = [b'\xff\xd8' + j for j in raw.split(b'\xff\xd8\xff')[1:]]
    jpgs = [b'\xff\xd8\xff' + j[2:] for j in jpgs]
    assert b'\xff\xdd' in jpgs[0], 'no restart interval in the test data'
    out, sec, index = bytearray(p.data[:129 * 512]), 129, []
    for i, (j, pcm) in enumerate(zip(jpgs, p.pcm)):
        if i % 24 == 0: index.append(sec)
        k = struct.pack('>4sIHHI', b'PKVF', i, len(pcm), i % 24 == 0, len(j)) + pcm.astype('>i2').tobytes() + j
        k += bytes(-len(k) % 512); out += k; sec += len(k) // 512
    n = min(len(jpgs), len(p.pcm))
    struct.pack_into('>II', out, 16, n, len(index)); struct.pack_into('>I', out, 32, sec)
    out[512:512 + 4 * len(index)] = struct.pack(f'>{len(index)}I', *index)
    open(path, 'wb').write(out)
    q = Pkv(path)
    scr, _, _ = simulate(path, 'rst', 250)
    ids, worst = identify(scr, q.rgb(10))
    assert max(ids) >= 3
    return f'{max(ids) + 1} frames, max error {worst:.0f}/255'


def t_noise_bitrate():
    """Worst case: noise at a high bitrate must still decode in time."""
    src = make('noise', '640x480', 30, vf='noise=alls=60:allf=t', v=('libx264', '-pix_fmt', 'yuv420p', '-crf', '10'))
    return play_check('noise', src, '--video-kbps', 9000, slot=0, sim=('-rate', 4000))


# ---------------------------------------------------------------- playback behaviour
_long = None
def long_video():
    p = os.path.join(WORK, 'long.pkv')
    return p, Pkv(p)


def t_seek():
    path, p = long_video()
    scr, pcm, _ = simulate(path, 'seek', 620, '-key', f'200:{RIGHT:x}:20', '-key', f'400:{LEFT:x}:20')
    ids, _ = identify(scr, p.rgb(p.n), mask_osd=True)
    r = [x[0] for x in runs(ids) if x[0] >= 0]
    jumps = [(a, b) for a, b in zip(r, r[1:]) if b != a + 1]
    assert len(jumps) == 2 and jumps[0][1] == p.index_frames[10] and jumps[1][1] == 0, jumps
    want = np.concatenate(p.pcm[jumps[0][1]:jumps[0][1] + 3])      # sound follows the jump
    i = next(k for k in range(len(pcm)) if (pcm[k:k + 200] == want[1:201]).all())
    assert (pcm[i:i + len(want) - 1] == want[1:]).all()
    at = next(s[0] for s, k in zip(scr, ids) if k == jumps[0][1])
    assert abs(i / 48 - at / 1000) < 3, 'A/V offset after seek'
    pic = next(q[2] for q, k in zip(scr, ids) if k == jumps[0][1] + 1)
    bar = (pic[p.h - 13, 16:p.w - 16] == 255).all(1).sum()
    assert abs(bar - 10 * (p.w - 32) // p.entries) <= 1, f'progress bar {bar}'
    return f'jumps {jumps}, first picture {at / 1000 - 200:.0f} ms after the press, sound in step'


def t_pause():
    path, p = long_video()
    scr, pcm, _ = simulate(path, 'pause', 600, '-key', f'200:{A:x}:20', '-key', f'450:{A:x}:20')
    ids, _ = identify(scr, p.rgb(20), mask_osd=True)
    r = [x for x in runs(ids) if x[0] >= 0]
    assert [x[0] for x in r] == list(range(len(r))) and max(c for _, c in r) >= 11, r
    held = pcm[int(240 * 48):int(430 * 48)]
    assert (held == held[0]).all(), 'sound while paused'
    b = scr[ids.index(max(r, key=lambda x: x[1])[0]) + 5][2]
    assert (b[14:26, 15:18] == 255).all(), 'no pause symbol'
    want, got = np.concatenate(p.pcm[:12]), pcm                    # nothing lost across the pause
    keep = np.r_[True, (got[1:] != got[:-1]).any(1)]
    w = want[np.r_[True, (want[1:] != want[:-1]).any(1)]]
    g = got[keep]; g = g[1:] if not g[0].any() else g; w = w[1:] if not w[0].any() else w
    n = min(len(g), len(w)); assert n > 10000 and (g[:n] == w[:n]).all(), 'samples lost at pause'
    return f'held {max(c for _, c in r)} refreshes, resumed without losing a sample'


def t_paused_seek():
    path, p = long_video()
    scr, pcm, _ = simulate(path, 'pseek', 450, '-key', f'150:{A:x}:20', '-key', f'250:{RIGHT:x}:20')
    ids, _ = identify(scr, p.rgb(p.n), mask_osd=True)
    assert ids[-1] == p.index_frames[10] and runs(ids)[-1][1] >= 4, runs(ids)
    assert (pcm[300 * 48:] == pcm[300 * 48]).all()
    return 'new picture appears, stays paused'


def t_sd_stall():
    """A 300 ms SD hiccup must be invisible at the default bitrate."""
    path, p = long_video()
    scr, pcm, _ = simulate(path, 'stall', 1000, '-stall', 300, '-rate', 2000)
    ids, _ = identify(scr, p.rgb(40))
    r = [x for x in runs(ids) if x[0] >= 0]
    assert all(c == 2 for _, c in r[:-1]), r
    return f'{len(r)} frames, none late'


def t_slow_card():
    """Below the needed speed playback slows down, but stays in order and in sync."""
    path, p = long_video()
    scr, pcm, _ = simulate(path, 'slow', 700, '-rate', 330)
    ids, _ = identify(scr, p.rgb(40))
    r = [x for x in runs(ids) if x[0] >= 0]
    assert [x[0] for x in r] == list(range(len(r))) and any(c > 2 for _, c in r), r
    return f'{len(r)} frames, slowed but complete'


def t_end():
    path, p = conv(make('short', dur=0.25, rate=24), 'short')
    scr, _, _ = simulate(path, 'short', 700, '-key', f'560:{A:x}:20')
    ids, _ = identify(scr, p.rgb(p.n), mask_osd=True)
    r = [x[0] for x in runs(ids) if x[0] >= 0]
    assert r[:p.n] == list(range(p.n)) and r[p.n:p.n + 2] == [0, 1], r
    return 'stops on the last frame, A plays again'


def t_new_file():
    path, p = long_video(); path2, q = conv(make('second', '480x480', 25), 'second')
    scr, _, _ = simulate(path, 'newfile', 450, '-reload', 200, path2)
    i = next(k for k, s in enumerate(scr) if s[2].shape == (q.h, q.w, 3))
    ids, _ = identify(scr[i:], q.rgb(20))
    assert ids[0] == 0 and max(ids) >= 3 and scr[i][1] == q.slot
    return 'switches size and format'


def t_damaged():
    """Garbage in one second of video: skip to the next second and carry on."""
    path, p = conv(make('dmg', dur=3, rate=24), 'dmg')
    d = bytearray(p.data)
    rng = np.random.default_rng(1)
    a, b = p.at[3], p.at[6]
    d[a:b] = rng.integers(0, 256, b - a, np.uint8).tobytes()
    open(path, 'wb').write(d)
    scr, _, _ = simulate(path, 'dmg', 500)
    good = [s for s in scr]
    ids, _ = identify(good, p.rgb(p.n))
    r = [x[0] for x in runs(ids) if x[0] >= 0]
    assert r[:4] == [0, 1, 2, p.index_frames[1]], r
    d = bytearray(p.data)                                          # damage inside pictures only
    for f in range(2, 10):
        s = p.at[f] + 16 + len(p.pcm[f]) * 4 + 700
        d[s:s + 2000] = rng.integers(0, 256, 2000, np.uint8).tobytes()
    open(path, 'wb').write(d)
    scr, pcm, _ = simulate(path, 'dmg', 600)
    ids = []
    ref = p.rgb(p.n)
    tail = [np.abs(s[2].astype(float) - ref[k]).mean() < 1 for s in scr[-3:] for k in range(9, 16)] if scr[-1][2].any() else []
    assert any(tail), 'did not recover after damaged pictures'
    heard(pcm, np.concatenate(p.pcm), 400 * 48)                    # sound unaffected
    return 'skips ahead over lost data; bad pictures do not stop playback'


def t_definition_files():
    """The converter's sizes and the core's scaler modes are the same list."""
    sys.path.insert(0, os.path.dirname(CONV))
    import json, pkvconv
    p = os.path.join(HERE, '..', 'dist', 'Cores', 'homebrew.PocketVideo', 'video.json')
    m = [(x['width'], x['height'], x['aspect_w'], x['aspect_h']) for x in json.load(open(p))['video']['scaler_modes']]
    assert m == pkvconv.MODES and all(w * h <= 76800 and w % 16 == h % 16 == 0 for w, h, _, _ in m)
    return f'{len(m)} scaler modes'


def t_not_a_video():
    path = os.path.join(WORK, 'junk.pkv'); open(path, 'wb').write(os.urandom(70000))
    scr, _, _ = simulate(path, 'junk', 120)
    assert (scr[-1][2] == (0x60, 0, 0)).all()
    return 'dark red screen'


def t_over_4gb():
    """Positions past 4 GB: move the data there with a sparse file."""
    path, p = long_video(); far = 9 << 20                          # sectors = 4.5 GB
    big = os.path.join(WORK, 'big.pkv')
    with open(big, 'wb') as f:
        h = bytearray(p.data[:512]); dsec, total = struct.unpack_from('>II', h, 28)
        struct.pack_into('>II', h, 28, dsec + far, total + far); f.write(h)
        f.write(struct.pack(f'>{p.entries}I', *(i + far for i in p.index)))
        f.seek((dsec + far) * 512); f.write(p.data[dsec * 512:])
    try:
        scr, _, _ = simulate(big, 'big', 200)
    finally:
        os.remove(big)
    ids, _ = identify(scr, p.rgb(10))
    assert max(ids) >= 2
    return '48-bit offsets work'


def main():
    os.makedirs(WORK, exist_ok=True)
    tests = {k[2:]: v for k, v in globals().items() if k.startswith('t_')}
    pick = sys.argv[1:] or list(tests)
    conv(make('long', '426x240', 24, dur=14), 'long')
    failed = 0
    def one(n):
        try: return n, tests[n](), None
        except Exception as e: return n, None, f'{type(e).__name__}: {e}'
    with ThreadPoolExecutor(os.cpu_count()) as ex:
        for n, note, err in ex.map(one, pick):
            failed += err is not None
            print(f"{'FAIL' if err else 'ok  '} {n}: {err or note}", flush=True)
    print(f'{len(pick) - failed}/{len(pick)} passed')
    return failed != 0


if __name__ == '__main__':
    sys.exit(main())
