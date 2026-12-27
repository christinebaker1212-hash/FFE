#!/usr/bin/env python3
"""Convert any video ffmpeg can read (.mp4, .mkv, .avi, .mov, .webm, ...) to .pkv
for the Pocket Video core.  Needs ffmpeg/ffprobe on PATH; no Python packages.

    python3 pkvconv.py movie.mp4                  -> movie.pkv
    python3 pkvconv.py folder/ -o /sd/Assets/...  -> every video in the folder

The .pkv layout is described in ../docs-format.md.
"""
import argparse, json, math, os, struct, subprocess, sys, tempfile
from fractions import Fraction

SECTOR = 512
CLK = 12_288_000            # the core's pixel clock and audio master clock
INDEX_SECTORS = 128         # room for 16384 seek points
VIDEO_EXT = {'.mp4', '.m4v', '.mkv', '.avi', '.mov', '.webm', '.wmv', '.flv', '.mpg',
             '.mpeg', '.ts', '.m2ts', '.mts', '.vob', '.3gp', '.ogv', '.gif', '.asf', '.divx'}

# Must match scaler_modes in dist/.../video.json: (width, height, aspect_w, aspect_h).
# Sizes are multiples of 16 with at most 76800 pixels (the core's frame memory).
MODES = [(320, 240, 4, 3), (368, 208, 16, 9), (416, 176, 239, 100),
         (272, 272, 1, 1), (208, 368, 9, 16), (240, 320, 3, 4)]


class ConvertError(Exception):
    pass


def probe(path):
    p = subprocess.run(['ffprobe', '-v', 'error', '-print_format', 'json', '-show_streams',
                        '-show_format', path], capture_output=True, text=True)
    if p.returncode:
        raise ConvertError(p.stderr.strip() or 'ffprobe could not read the file')
    info = json.loads(p.stdout)
    vids = [s for s in info['streams'] if s['codec_type'] == 'video'
            and not s.get('disposition', {}).get('attached_pic')]
    if not vids:
        raise ConvertError('no video stream')
    auds = [s for s in info['streams'] if s['codec_type'] == 'audio']
    return info, vids[0], auds


def ratio(text, default):
    try:
        a, b = text.replace(':', '/').split('/')
        return Fraction(int(a), int(b)) if int(a) > 0 and int(b) > 0 else default
    except (AttributeError, ValueError):
        return default


def display_aspect(v):
    dar = Fraction(v['width'], v['height']) * ratio(v.get('sample_aspect_ratio'), Fraction(1))
    for sd in v.get('side_data_list', []):
        if abs(int(sd.get('rotation', 0))) % 180 == 90:
            dar = 1 / dar
    return float(dar)


def pick_timing(fps, max_fps):
    """Return (fps, hold, refresh_clks). Each frame is shown for `hold` refreshes, and the
    refresh rate itself is matched to the video, so there is never any 3:2 judder."""
    while fps > max_fps * 1.02:
        fps /= 2
    if fps < 20:
        fps *= math.ceil(20 / fps)
    hold = next((n for n in (1, 2, 3) if 47.5 <= n * fps <= 60.5), None)
    if hold is None:                       # e.g. 22 fps: no whole multiple fits the display
        fps, hold = Fraction(30), 2
    clks = round(Fraction(CLK) / (fps * hold))
    return Fraction(CLK, clks * hold), hold, clks


def video_filter(v, mode, fps):
    w, h, aw, ah = mode
    dar, box = display_aspect(v), aw / ah
    cw, ch = w, h
    if abs(dar / box - 1) > 0.03:          # letterbox/pillarbox instead of stretching
        if dar > box:
            ch = max(2, round(h * box / dar / 2) * 2)
        else:
            cw = max(2, round(w * dar / box / 2) * 2)
    f = [f'fps={fps.numerator}/{fps.denominator}:start_time=0']
    matrix = v.get('color_space', 'unknown')
    src = '' if matrix not in ('unknown', 'unspecified', 'gbr') else \
        ('' if v.get('pix_fmt', '').startswith(('rgb', 'bgr', 'gbr', 'pal')) else
         f"in_color_matrix={'bt709' if v['height'] >= 720 else 'bt601'}:")
    if v.get('color_transfer') in ('smpte2084', 'arib-std-b67'):   # HDR -> SDR
        f += [f'scale={cw}:{ch}:flags=lanczos', 'zscale=t=linear:npl=100', 'format=gbrpf32le',
              'tonemap=hable', 'zscale=p=bt709:t=bt709:m=bt709:r=tv', 'format=yuv444p']
        src = 'in_color_matrix=bt709:'
    f += [f'scale={cw}:{ch}:flags=lanczos:{src}out_color_matrix=bt601:out_range=pc',
          'format=yuvj420p', 'setsar=1', f'pad={w}:{h}:(ow-iw)/2:(oh-ih)/2']
    return ','.join(f)


def read_exact(pipe, n):
    data = pipe.read(n)
    return data if data and len(data) == n else (data or b'')


def jpeg_frames(pipe):
    """Split ffmpeg's mpjpeg output, which states each frame's length."""
    while True:
        line = pipe.readline()
        if not line:
            return
        if line.lower().startswith(b'content-length:'):
            n = int(line.split(b':')[1])
            while pipe.readline().strip():
                pass
            data = read_exact(pipe, n)
            if len(data) != n:
                return
            yield data


def convert(src, dst, args):
    info, v, auds = probe(src)
    duration = float(info['format'].get('duration') or v.get('duration') or 0)
    if args.duration:
        duration = min(duration or args.duration, args.duration)
    dar = display_aspect(v)
    slot = min(range(len(MODES)), key=lambda i: abs(math.log(dar * MODES[i][3] / MODES[i][2])))
    w, h = MODES[slot][:2]
    src_fps = ratio(v.get('avg_frame_rate'), None) or ratio(v.get('r_frame_rate'), Fraction(30))
    if src_fps > 240:
        src_fps = Fraction(30)
    fps, hold, clks = pick_timing(src_fps, 60 if args.high_fps else 30)
    interval = max(1, math.ceil(fps * max(1, Fraction(math.ceil(duration)) / 16000)))
    if auds and args.audio >= len(auds):
        raise ConvertError(f'--audio {args.audio}: the file has {len(auds)} audio track(s)')

    base = ['ffmpeg', '-v', 'error', '-nostdin']
    trim = (['-ss', str(args.start)] if args.start else []) + \
           (['-t', str(args.duration)] if args.duration else [])
    vcmd = base + trim + ['-i', src, '-map', f"0:{v['index']}", '-vf', video_filter(v, MODES[slot], fps),
                          '-fps_mode', 'passthrough', '-c:v', 'mjpeg', '-qmin', '2', '-qmax', '31',
                          '-b:v', f'{args.video_kbps}k', '-maxrate', f'{args.video_kbps * 3 // 2}k',
                          '-bufsize', f'{args.video_kbps}k', '-f', 'mpjpeg', '-']
    acmd = base + trim + ['-i', src, '-map', f"0:{auds[args.audio]['index']}" if auds else '0:a',
                          '-af', 'aresample=48000:async=1:first_pts=0', '-ac', '2',
                          '-c:a', 'pcm_s16be', '-f', 's16be', '-']
    print(f"{os.path.basename(src)}: {v['codec_name']} {v['width']}x{v['height']} {float(src_fps):.3f} fps"
          f" -> {w}x{h} {float(fps):.3f} fps, {'audio ' + auds[args.audio]['codec_name'] if auds else 'silent'}")

    tmp = dst + '.part'
    procs = []
    errs = tempfile.TemporaryFile()
    try:
        vp = subprocess.Popen(vcmd, stdout=subprocess.PIPE, stderr=errs)
        procs.append(vp)
        ap = subprocess.Popen(acmd, stdout=subprocess.PIPE, stderr=errs) if auds else None
        if ap:
            procs.append(ap)
        with open(tmp, 'wb') as out:
            data_sector = 1 + INDEX_SECTORS
            out.write(bytes(data_sector * SECTOR))
            index, n, sector, samples = [], 0, data_sector, 0
            for jpg in jpeg_frames(vp.stdout):
                # Samples due by the end of this frame: refresh_clks/256 per refresh, exactly.
                due = (n + 1) * hold * clks // 256
                count, samples = due - samples, due
                pcm = read_exact(ap.stdout, count * 4) if ap else b''
                pcm = pcm.ljust(count * 4, b'\0')
                flag = n % interval == 0 and len(index) < INDEX_SECTORS * SECTOR // 4
                if flag:
                    index.append(sector)
                pkt = struct.pack('>4sIHHI', b'PKVF', n, count, flag, len(jpg)) + pcm + jpg
                pkt += bytes(-len(pkt) % SECTOR)
                out.write(pkt)
                sector += len(pkt) // SECTOR
                n += 1
                if n % 100 == 0 and sys.stderr.isatty():
                    pct = f'{100 * n / float(fps) / duration:5.1f}%' if duration else f'{n} frames'
                    print(f'\r  {pct}', end='', file=sys.stderr, flush=True)
            if ap:
                ap.stdout.close()          # audio may run longer than the picture
            if vp.wait() or not n:
                errs.seek(0)
                raise ConvertError(errs.read().decode(errors='replace').strip()[-800:] or 'no frames decoded')
            head = struct.pack('>4sHHBBHIIIIII', b'PKV1', w, h, slot, hold, 0, clks, n,
                               len(index), 1, data_sector, sector)
            out.seek(0)
            out.write(head.ljust(64, b'\0') + os.path.basename(src).encode()[:255])
            out.seek(SECTOR)
            out.write(struct.pack(f'>{len(index)}I', *index))
        os.replace(tmp, dst)
    finally:
        for p in procs:
            if p.poll() is None:
                p.kill()
            p.wait()
        if os.path.exists(tmp):
            os.remove(tmp)
    size, secs = sector * SECTOR, n / float(fps)
    print(f'\r  {dst}: {secs:.1f} s, {size / 1e6:.1f} MB, {size / secs / 1000:.0f} KB/s')
    return size / secs


def main():
    ap = argparse.ArgumentParser(description='Convert videos for the Pocket Video core.')
    ap.add_argument('inputs', nargs='+', help='video files or folders')
    ap.add_argument('-o', '--output', help='output .pkv file (one input) or folder')
    ap.add_argument('--video-kbps', type=int, default=3000, help='picture bitrate in kbit/s (default 3000)')
    ap.add_argument('--audio', type=int, default=0, metavar='N', help='audio track number, from 0')
    ap.add_argument('--high-fps', action='store_true', help='keep 50/60 fps instead of halving it')
    ap.add_argument('--start', type=float, metavar='SEC')
    ap.add_argument('--duration', type=float, metavar='SEC')
    args = ap.parse_args()
    files = []
    for i in args.inputs:
        if os.path.isdir(i):
            files += sorted(os.path.join(i, f) for f in os.listdir(i)
                            if os.path.splitext(f)[1].lower() in VIDEO_EXT)
        else:
            files.append(i)
    if not files:
        ap.error('no videos found')
    to_file = args.output and args.output.lower().endswith('.pkv')
    if to_file and len(files) > 1:
        ap.error('-o must be a folder when converting several videos')
    if args.output and not to_file:
        os.makedirs(args.output, exist_ok=True)
    failed, used = 0, set()
    for f in files:
        stem = os.path.splitext(os.path.basename(f))[0]
        folder = args.output if args.output and not to_file else os.path.dirname(f)
        dst = args.output if to_file else os.path.join(folder, stem + '.pkv')
        if dst in used:                    # a.mp4 and a.mkv in one batch
            dst = os.path.join(folder, os.path.basename(f) + '.pkv')
        used.add(dst)
        try:
            convert(f, dst, args)
        except (ConvertError, OSError) as e:
            failed += 1
            print(f'{f}: {e}', file=sys.stderr)
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
