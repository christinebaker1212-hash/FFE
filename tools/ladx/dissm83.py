"""SM83 (Game Boy) disassembler for the LADX ROM.
usage: dis.py ROM BANK:ADDR [COUNT|BANK:END]      (addresses in hex)"""
import sys
R=['b','c','d','e','h','l','[hl]','a']; RR=['bc','de','hl','sp']; RP=['bc','de','hl','af']
CC=['nz','z','nc','c']; ALU=['add','adc','sub','sbc','and','xor','or','cp']
def off(bank,a): return a if a<0x4000 else bank*0x4000+a-0x4000
def dis1(d,o,a):
    """(length, text, target or None)"""
    b=d[o]; n=d[o+1] if o+1<len(d) else 0; w=n|(d[o+2]<<8 if o+2<len(d) else 0)
    r=lambda: (a+2+(n-256 if n>127 else n))&0xffff
    if b==0xCB:
        op=n>>6; t=R[n&7]
        if op==0: return 2,'%s %s'%(['rlc','rrc','rl','rr','sla','sra','swap','srl'][n>>3&7],t),None
        return 2,'%s %d,%s'%(['','bit','res','set'][op],n>>3&7,t),None
    if 0x40<=b<0x80: return (1,'halt',None) if b==0x76 else (1,'ld %s,%s'%(R[b>>3&7],R[b&7]),None)
    if 0x80<=b<0xC0: return 1,'%s %s'%(ALU[b>>3&7],R[b&7]),None
    if b<0x40:
        l=b&15; h=b>>4
        if l==1: return 3,'ld %s,$%04X'%(RR[h],w),None
        if l==2: return 1,'ld [%s],a'%['bc','de','hl+','hl-'][h],None
        if l==10: return 1,'ld a,[%s]'%['bc','de','hl+','hl-'][h],None
        if l==3: return 1,'inc '+RR[h],None
        if l==11: return 1,'dec '+RR[h],None
        if l==9: return 1,'add hl,'+RR[h],None
        if b&7==4: return 1,'inc '+R[b>>3],None
        if b&7==5: return 1,'dec '+R[b>>3],None
        if b&7==6: return 2,'ld %s,$%02X'%(R[b>>3],n),None
        if b&7==7: return 1,['rlca','rrca','rla','rra','daa','cpl','scf','ccf'][b>>3],None
        if b==0: return 1,'nop',None
        if b==8: return 3,'ld [$%04X],sp'%w,None
        if b==0x10: return 2,'stop',None
        if b==0x18: return 2,'jr $%04X'%r(),r()
        return 2,'jr %s,$%04X'%(CC[b>>3&3],r()),r()
    if b&7==6: return 2,'%s $%02X'%(ALU[b>>3&7],n),None
    if b&7==7: return 1,'rst $%02X'%(b&0x38),b&0x38
    if b&15==1: return 1,'pop '+RP[b>>4&3],None
    if b&15==5: return 1,'push '+RP[b>>4&3],None
    if b<0xE0:
        if b&7==0: return 1,'ret '+CC[b>>3&3],None
        if b&7==2: return 3,'jp %s,$%04X'%(CC[b>>3&3],w),w
        if b&7==4: return 3,'call %s,$%04X'%(CC[b>>3&3],w),w
    m={0xC3:(3,'jp $%04X'%w,w),0xCD:(3,'call $%04X'%w,w),0xC9:(1,'ret',None),0xD9:(1,'reti',None),
       0xE0:(2,'ldh [$FF%02X],a'%n,None),0xF0:(2,'ldh a,[$FF%02X]'%n,None),0xE2:(1,'ldh [c],a',None),0xF2:(1,'ldh a,[c]',None),
       0xE8:(2,'add sp,$%02X'%n,None),0xE9:(1,'jp hl',None),0xEA:(3,'ld [$%04X],a'%w,None),0xFA:(3,'ld a,[$%04X]'%w,None),
       0xF8:(2,'ld hl,sp+$%02X'%n,None),0xF9:(1,'ld sp,hl',None),0xF3:(1,'di',None),0xFB:(1,'ei',None)}
    return m.get(b,(1,'db $%02X'%b,None))
def listing(d,bank,a,end=None,count=60):
    out=[]
    while (a<end if end else count>0):
        o=off(bank,a); n,t,_=dis1(d,o,a)
        out.append('%02X:%04X  %-9s %s'%(bank if a>=0x4000 else 0,a,d[o:o+n].hex(),t)); a+=n; count-=1
        if t in('ret','jp hl','reti') or t.startswith(('jp $','jr $')): out.append('')
    return '\n'.join(out)
if __name__=='__main__':
    d=open(sys.argv[1],'rb').read(); bank,a=(int(x,16) for x in sys.argv[2].split(':'))
    c=sys.argv[3] if len(sys.argv)>3 else '60'
    print(listing(d,bank,a,int(c.split(':')[1],16)) if ':' in c else listing(d,bank,a,count=int(c)))
