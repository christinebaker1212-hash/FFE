"""Pictures of disc 1 with Japanese lettering, redrawn in English.
 member 0    title logo: "MAKER" for ツクール (logo.txt: '#' letter, 'y' yellow outline, 'r' red rim, '.' clear)
 member 634  monster frames 2, 3 and 4: 警告1, 警告2, 制裁 -> WARNING 1, WARNING 2, PUNISHMENT, upright, letter below letter"""
import os
H=os.path.dirname(os.path.abspath(__file__))
def logo(d):
    """8-bit picture inside the 448x256 (16-bit) screen image; the logo is at byte column 384, 240x40"""
    d=bytearray(d); at=lambda x,y: 20+y*896+384+x
    L=open(os.path.join(H,'logo.txt')).read().split('\n'); assert len(L[0])==104
    for y in range(40):
        fill=d[at(8,min(35,max(2,y)))]
        for x,c in enumerate(L[y].ljust(104 if y<11 else 112,'.')):
            d[at(88+x,y)]={'#':fill,'y':88,'r':0,'.':114}[c]
    return bytes(d)
G={'A':'..###../.##.##./##...##/#######/##...##/##...##','E':'#######/##...../#####../##...../##...../#######',
'G':'.#####./##...../##..###/##...##/##...##/.#####.','H':'##...##/##...##/#######/##...##/##...##/##...##',
'I':'.#####./...#.../...#.../...#.../...#.../.#####.','M':'##...##/###.###/#######/##.#.##/##...##/##...##',
'N':'##...##/###..##/####.##/##.####/##..###/##...##','P':'######./##...##/##...##/######./##...../##.....',
'R':'######./##...##/##...##/######./##..##./##...##','S':'.######/##...../.#####./.....##/.....##/######.',
'T':'#######/#..#..#/...#.../...#.../...#.../..###..','U':'##...##/##...##/##...##/##...##/##...##/.#####.',
'W':'##...##/##...##/##.#.##/#######/###.###/##...##','1':'...##../..###../...##../...##../...##../..####.',
'2':'.#####./##...##/....##./..###../.##..../#######'}
def warning(d):
    d=bytearray(d); at=lambda f,x,y: 2080+y*512+f*64+x
    for f,s,x0 in((2,'WARNING1',40),(3,'WARNING2',40),(4,'PUNISHMENT',40)):
        for y in range(60):                                    # frame 7 shows the same glass without lettering
            for x in range(28,64):
                if 17<=d[at(f,x,y)]<=23: d[at(f,x,y)]=d[at(7,x,y)]
        for dx,dy,c in((-2,1,22),(-1,1,22),(0,0,17)):
            for k,ch in enumerate(s):
                for y,r in enumerate(G[ch].split('/')):
                    for x,q in enumerate(r):
                        if q=='#': d[at(f,x0+x+dx,3+k*7+(2 if ch.isdigit() else 0)+y+dy)]=c
    return bytes(d)
EDIT={0:logo,634:warning}
