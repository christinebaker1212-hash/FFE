"""English letters: font, character codes, and the dictionary compression of the texts."""
import os,sys,re,json,collections
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(H,'../..')
sys.path[:0]=[H,os.path.join(R,'tools')]
import latin_font as LF
CODE={' ':0x7f,'?':0xe6,'!':0xe7,'.':0xe8,'/':0xf3,'♂':0xef,'♀':0xf5,'×':0xf1,'¥':0xf0,'▶':0xed}
for i in range(26): CODE[chr(65+i)]=0x80+i; CODE[chr(97+i)]=0x9a+i
for i in range(10): CODE[str(i)]=0xf6+i
for i,c in enumerate("é,'\"-:;()&+%*"): CODE[c]=0xb4+i
CHAR={v:k for k,v in CODE.items()}
def _narrow():
    import lettering; return lettering.NARROW
NARROW=_narrow()
def width(ch):
    """columns of pixels of a letter with the space behind it"""
    return len(NARROW[ch][0])+1 if ch in NARROW else 8
def narrowfont():
    """the letters 7f-ff: eight rows each, the width with the space in the lowest bits of the first (1: a sign that keeps its tile)"""
    out=b''
    for c in range(0x7f,0x100):
        ch='.' if c==0xf2 else CHAR.get(c); g=NARROW.get(ch)          # f2: the decimal point
        if not g: out+=bytes([1])+bytes(7); continue
        b=[sum(v<<7-x for x,v in enumerate(r)) for r in g]; b[0]|=len(g[0])+1; assert len(b)==8 and len(g[0])<=5; out+=bytes(b)
    return out
# letters with a tail use row 7 for it, so that rows 8 pixels apart do not touch more than needed
TAIL={
 'g':[".......",".......",".#####.","#....#.","#....#.",".#####.",".....#.",".####.."],
 'j':["....#..",".......","...##..","....#..","....#..","....#..","#...#..",".###..."],
 'p':[".......",".......","#####..","#....#.","#....#.","#####..","#......","#......"],
 'q':[".......",".......",".#####.","#....#.","#....#.",".#####.",".....#.",".....#."],
 'y':[".......",".......","#....#.","#....#.","#....#.",".#####.",".....#.",".####.."],
 ',':[".......",".......",".......",".......",".......","..##...","..##...","..#...."],
 ';':[".......",".......","..##...","..##...",".......","..##...","..##...","..#...."],
 'é':["...##..","..#....",".####..","#....#.","######.","#......",".####..","......."],
 '¥':["#.....#",".#...#.","..#.#..","#######","...#...","#######","...#...","......."],
 '"':[".#..#..",".#..#..",".#..#..",".......",".......",".......",".......","......."],
 "'":["...#...","...#...","...#...",".......",".......",".......",".......","......."],
 '*':[".......",".#.#.#.","..###..",".#####.","..###..",".#.#.#.",".......","......."],
}
def glyph(ch):
    return TAIL[ch] if ch in TAIL else list(LF.G[ch])+['.......']
def tile1(ch):
    """a letter in a tile of its own: where the game puts one letter into each column"""
    g=NARROW[ch]; x=(8-len(g[0]))//2; return bytes(sum(v<<7-x-i for i,v in enumerate(r)) for r in g)
def font(old):
    """1bpp tiles 80-ff: our letters, the original digits and signs, blanks for the kana"""
    out=bytearray(old)
    for i in range(0x80,0x100):
        ch=CHAR.get(i)
        if ch and i<0xe0: out[(i-0x80)*8:(i-0x80)*8+8]=tile1(ch)
        elif ch in('?','!','.','/','¥') or ch and ch in '0123456789': out[(i-0x80)*8:(i-0x80)*8+8]=tile1(ch)
        elif i<0xe3: out[(i-0x80)*8:(i-0x80)*8+8]=bytes(8)
    return bytes(out)
def plain(s):
    return bytes(CODE[c] for c in s)
# ---- dictionary: codes 23-7e and c2-e5 stand for groups of letters ----
FREE=[c for c in list(range(0x24,0x7f))+list(range(0xc1,0xe6)) if c!=0x50]       # (23 = nothing, also in a string that the engine prints)
DICT=os.path.join(R,'translations/pokemon/dictionary.txt')
def runs(texts):
    for t in texts:
        for w in re.findall(r"[^ \x01-\x1f-]+[ -]?|[ -]",t): yield w
def make(texts,n):
    """greedy choice of the n groups that save most (a space or hyphen may only be the last letter)"""
    W=collections.Counter(runs(texts)); W={tuple(w):c for w,c in W.items()}; out=[]
    while len(out)<n:
        C=collections.Counter()
        for w,c in W.items():
            L=len(w)
            for i in range(L):
                for j in range(i+2,min(L,i+9)+1): C[w[i:j]]+=c
        g,_=max(C.items(),key=lambda kv:(kv[1]*(len(kv[0])-1),kv[0]))
        s=''.join(g); out.append(s); N={}
        for w,c in W.items():
            r=[];i=0;L=len(g)
            while i<len(w):
                if w[i:i+L]==g: r.append(s); i+=L
                else: r.append(w[i]); i+=1
            N[tuple(r)]=N.get(tuple(r),0)+c
        W=N
    return list(dict.fromkeys(out))
def load():
    return [l for l in open(DICT).read().split('\n') if l]
class Coder:
    def __init__(s,groups):
        s.groups=groups[:len(FREE)]; s.code=dict(CODE)
        for c,g in zip(FREE,s.groups): s.code[g]=c
        s.max=max(map(len,s.groups)) if groups else 1; s.memo={}
    def word(s,t):
        if t in s.memo: return s.memo[t]
        n=len(t); best=[(0,b'')]+[None]*n
        for i in range(n):
            if best[i] is None: continue
            for j in range(i+1,min(n,i+s.max)+1):
                c=s.code.get(t[i:j])
                if c is not None and (best[j] is None or best[j][0]>best[i][0]+1): best[j]=(best[i][0]+1,best[i][1]+bytes([c]))
        assert best[n] is not None,repr(t)
        s.memo[t]=best[n][1]; return best[n][1]
    def text(s,t): return b''.join(s.word(w) for w in runs([t]))
    def tables(s,org):
        """LENTAB, EXPLO, EXPHI (256 bytes each, org page aligned) and the groups after them"""
        lo=bytearray(256);hi=bytearray(256);ln=bytearray(256);data=bytearray(); o=org+768
        for c,ch in CHAR.items(): ln[c]=width(ch)
        ln[0x7f]=0x80; ln[CODE['-']]=0x80|width('-')
        for g in s.groups:
            c=s.code[g]; a=o+len(data); lo[c]=a&255; hi[c]=a>>8; data+=plain(g)+b'\x50'
            w=sum(map(width,g)); assert w<128
            ln[c]=0x80|(w-width(' ')) if g[-1]==' ' else 0x80|w if g[-1]=='-' else w
        a=o+len(data); lo[0x23]=a&255; hi[0x23]=a>>8; data+=b'\x50'; ln[0x23]=0
        return bytes(ln+lo+hi+data)
