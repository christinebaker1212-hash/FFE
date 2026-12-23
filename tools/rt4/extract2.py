"""Extract disc 2 program text to script/rt4/disc2.json: python3 -I tools/rt4/extract2.py SOURCE.bin
Existing translations are kept while their Japanese is unchanged."""
import os,sys
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import extract1,build2
TEXT=(0x80010000,0x8001c800)
# character tables, not text: full-width -> half-width conversion bounds, keyboard pages, glyph look-ups, ASCII -> full-width table
SKIP=[(0x80012700,0x80012730),(0x80019924,0x80019925),(0x80019a0c,0x80019c94),(0x8001ad18,0x8001ad30),(0x8001b08c,0x8001b0c0),(0x8001bae0,0x8001bba0),(0x80018ba0,0x80018ba6),(0x8001a88c,0x8001a88d),(0x8001894c,0x8001894d),(0x800126d8,0x800126d9),(0x80019ee0,0x80019f08)]
if __name__=='__main__':
    d,m,F=build2.load(sys.argv[1])
    extract1.SKIP['exe']=SKIP; extract1.TABLES=()
    R=extract1.rows(m,*TEXT)
    extract1.save('disc2',R)
