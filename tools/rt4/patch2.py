"""Disc 2 code patches: [(address, asm)]; symbols come from engine2.c."""
import struct,strings,json,os
TITLE='''lui s0,0x801e
 lui s1,0x801e
 lw v0,0x732c(s1)
 addiu s0,s0,0x56f4
 lw a1,0(v0)
 lui a2,0x801e
 addiu a2,a2,0x5130
 jal rt2_title
 move a0,s0
 j 0x%x
 nop'''
P=[
# text drawing (13-pixel font): proportional letters
(0x8008d428,'lbu a0,0(s1)\n jal rt2_half\n move a1,s0\n move s0,v0'),
(0x8008e1e8,'j rt2_measure\n nop'),
(0x8008cf20,'j rt2_text_in\n nop'),
# "Copy to <pose> from <pose>."
(0x80046e14,'jal rt2_copyto'),
(0x80047084,'jal rt2_copyto'),
# half-width letters stay half-width
(0x8006fb40,'j rt2_copy\n nop'),
# save title: write (two places), read, show
(0x80058c38,TITLE%0x80058ca0),
(0x80058690,TITLE.replace('s1','t0')%0x800586f8),       # s1 is not saved by this caller
(0x8005a9cc,'''jal rt2_name
 addiu a0,s6,4
 j 0x8005a9e4
 nop
 nop
 nop'''),
(0x8005a9fc,'move a1,v0'),
(0x80058990,'addiu a1,sp,0x84\n jal rt2_which\n nop'),
# "Memory Card Slot 1:" digit and colon are written into the text
(0x8005c980,'sb v0,0x11(s0)\n sb v1,0x12(s0)'),
(0x8005c9bc,'sb v0,0x12(a3)\n sb v1,0x13(a3)'),
# "There is no data to copy / on the Memory Card."
(0x80056b18,'lui v0,%hi(rt2_onthe)\n jr ra\n addiu v0,v0,%lo(rt2_onthe)'),
]
# 8x16 letters: draw all 16 rows, the 16th holds the tails of g j p q y
P.append((0x80079ec8,'slti v0,t1,0x10'))
# after a save or a load each editor takes its data name out of the title: find(find(title+4,"　")+2,"　")+2
for a in(0x80052914,0x80052990,0x80052c10,0x80052c88,0x80052d08,0x80052f38,0x80053074,0x800533cc,0x80053674,0x800536c4,0x80053714,0x80053764):
    P+=[(a,'jal rt2_name'),(a+12,'addiu v0,v0,-2')]

for a in(0x8001e770,0x80022f60,0x80022fd0,0x80027b98,0x80027c04,0x80027ebc,0x80027f28,0x8002ad24,0x8002adb0,0x8002b180,0x8002b294): P.append((a,'jal rt2_pose'))
for a in(0x8001e79c,0x80022ff0,0x80027c24,0x80027f48,0x8002ad50,0x8002add0,0x8002b1ac,0x8002b2b4): P.append((a,'jal rt2_poseadd'))
for i in range(16): P.append((0x800a4de8+4*i,'.word rt2_blocks_%d'%i))
# pattern name in the monster window
P.append((0x8004570c,'jal rt2_sheet'))
# message scripts: lists of {routine, argument, list of value callbacks}. A line's column is the value of a two-instruction
# callback, so every English line can be centred where the Japanese one was.
SCRIPTS=[(0x800a336c,0x800a43e0),(0x800a4e28,0x800a58a8),(0x800a623c,0x800a641c)]
LOCATE,PRINT=0x80090084,0x8008fb74
# the same with the column set in line: li a1,column -> string
INLINE={0x80056ed0:0x800192e4,0x80057924:0x800192e4,0x80057944:0x800190a0,0x800591c0:0x80019f1c,0x80059f24:0x8001a150,0x8005a00c:0x8001a16c,0x8005bf54:0x8001aba8}
COUNT=(18,9)           # "４ブロック必要です" -> "4 blocks."
DYN={0x80057560:(26,24),0x8005a1b0:(0,0)}   # text made at run time
SLOT=(24,20)           # "(メモリーカード差込口１)" -> "(Memory Card Slot 1)"
def leaf(m,f):
    """value of a callback that returns a constant"""
    a,b=m.u32(f),m.u32(f+4)
    if a==0x03e00008 and b>>16==0x2402: return b&0xffff
    if a==0x03e00008 and b==0x00001021: return 0
    if a>>16==0x3c02 and m.u32(f+4)==0x03e00008 and m.u32(f+8)>>16==0x2442: v=m.u32(f+8)&0xffff; return ((a&0xffff)<<16)+v-65536*(v>>15)
def cols(b): return len(b.split(b'\n')[0])
def columns(m,T,width=34):
    """m = untouched module, T = {address: (ja bytes, en bytes)} -> [(address, bytes)]"""
    out={}
    def shift(x,o,n): return max(0,min(x+(o-n)//2 if o>=n else x-(n-o+1)//2,width-n))
    for lo,hi in SCRIPTS:
        a=lo; cur=None
        while a<hi+12:
            h,arg,l=m.u32(a),m.u32(a+4),m.u32(a+8)
            if not(0x8008f000<=h<0x80091000 and arg<256 and (l==0 or 0x80010000<=l<0x8001c800)): a+=4; continue
            if h in(LOCATE,0x8008ffd4) or a+12>=hi:
                if cur and cur[3] and not cur[4]:
                    x=shift(cur[1],cur[2],cur[3]); out[cur[0]]=(cur[1],x,cur[3])
                cur=None
            if h==LOCATE: f=m.u32(l); cur=[f,leaf(m,f),0,0,False]
            if h==LOCATE and m.u32(a+12)==0x8008f2c8 and m.u32(a+24)==0x8008fd50:      # goes on to the shared last line
                cur[2:4]=cols(T[0x80019fc4][0]),cols(T[0x80019fc4][1])
            if h==PRINT and cur:
                v=leaf(m,m.u32(l))
                if v in T:
                    ja,en=T[v]
                    if b'~o' in ja or v==0x80018c58 and m.u32(l)==0x80056b18: en=b'on the Memory Card.' if b'~o' not in ja else en; cur[4]|=b'~o' in ja
                    if v==0x80019f38: cur[2]+=COUNT[0]; cur[3]+=COUNT[1]; 
                    else: cur[2]+=cols(ja); cur[3]+=cols(en)
                    cur[4]|=b'\n' in en                    # further lines start in column 0
                elif m.u32(l) in DYN: cur[2]+=DYN[m.u32(l)][0]; cur[3]+=DYN[m.u32(l)][1]
                elif v is not None: cur[4]=True
                elif cur[1] and m.u32(m.u32(l))!=0: cur[2]+=SLOT[0]; cur[3]+=SLOT[1]
            a+=12
    R=[(f+4,struct.pack('<I',0x24020000|x)) for f,(o,x,n) in out.items() if x!=o]
    for a,s in INLINE.items():
        w=m.u32(a); assert w>>16==0x2405,hex(a); x=shift(w&0xffff,cols(T[s][0]),cols(T[s][1])); R.append((a,struct.pack('<I',0x24050000|x)))
    R.append((0x8005b478,struct.pack('<I',0x24050001)))     # "Please wait / a moment", full-width letters, 24 columns
    R.append((0x800591e0,struct.pack('<I',0x24050000|shift(8,*COUNT))))
    if __import__('os').environ.get('RT4_COLS'):
        for f,(o,x,n) in sorted(out.items()): print('%x col %d -> %d width %d centre %.1f'%(f,o,x,n,x+n/2))
    return R,out
