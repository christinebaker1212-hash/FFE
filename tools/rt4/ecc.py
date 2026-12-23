"""EDC/ECC for MODE2 sectors (CD-ROM XA forms 1 and 2)."""
import struct
_f=[0]*256; _b=[0]*256; _e=[0]*256
for i in range(256):
    j=(i<<1)^(0x11d if i&0x80 else 0); _f[i]=j&255; _b[i^(j&255)]=i
    e=i
    for _ in range(8): e=(e>>1)^(0xD8018001 if e&1 else 0)
    _e[i]=e
def edc(d):
    e=0; T=_e
    for x in d: e=(e>>8)^T[(e^x)&255]
    return struct.pack('<I',e)
def _pq(src,major,minor,mult,inc):
    size=major*minor; a_=bytearray(major); b_=bytearray(major)
    for m in range(major):
        i=(m>>1)*mult+(m&1); a=b=0
        for _ in range(minor):
            t=src[i]; i+=inc
            if i>=size: i-=size
            a^=t; b^=t; a=_f[a]
        a=_b[_f[a]^b]; a_[m]=a; b_[m]=a^b
    return bytes(a_+b_)
def fix(sec):
    """recompute EDC (and ECC for form 1) of a raw 2352-byte MODE2 sector, in place"""
    if sec[18]&0x20:
        sec[2348:2352]=edc(sec[16:2348]); return sec
    sec[2072:2076]=edc(sec[16:2072])
    h=bytes(sec[12:16]); sec[12:16]=b'\0\0\0\0'
    sec[2076:2248]=_pq(sec[12:2076],86,24,2,86)
    sec[2248:2352]=_pq(sec[12:2248],52,43,86,88)
    sec[12:16]=h; return sec
def ok(sec):
    s=bytearray(sec); fix(s)
    if sec[18]&0x20 and sec[2348:2352]==b'\0\0\0\0': return True   # form 2 EDC is optional
    return s==sec
