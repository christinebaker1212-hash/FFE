"""Assemble small MIPS patches at fixed addresses, link the resident engine, and check R3000 load delays."""
import os,re,struct,subprocess,tempfile
P='mipsel-linux-gnu-'
CF='-O2 -march=r3000 -mabi=32 -msoft-float -mno-abicalls -fno-pic -G0 -ffreestanding -fno-builtin -mno-check-zero-division -fno-toplevel-reorder'.split()
def sh(*a):
    r=subprocess.run(a,capture_output=True,text=True)
    if r.returncode: raise SystemExit(" ".join(a)+"\n"+r.stderr)
    return r.stdout
def title_met():
    """left edge and advance of the 100 cells of the three title fonts"""
    return TITLE_MET
TITLE_MET=b''
_by=lambda n,b: '.globl %s\n.align 2\n%s:\n'%(n,n)+''.join('.byte %s\n'%','.join(map(str,b[i:i+16])) for i in range(0,len(b),16))
def engine2(base,data,extra=b''):
    """disc 2: compile engine2.c + {label: bytes} at base -> (blob, symbols)"""
    here=os.path.dirname(os.path.abspath(__file__)); t=tempfile.mkdtemp(); f=lambda n: os.path.join(t,n)
    sh(P+'gcc',*CF,'-Wall','-c',os.path.join(here,'engine2.c'),'-o',f('e.o'))
    open(f('d.s'),'w').write('''.set noreorder
.set noat
.text
.globl rt2_text_in
rt2_text_in:
 addiu $sp,$sp,-0x28
 sw $ra,0x24($sp)
 sw $a0,0x10($sp)
 sw $a1,0x14($sp)
 sw $a2,0x18($sp)
 jal rt2_begin
 nop
 lw $ra,0x24($sp)
 lw $a0,0x10($sp)
 lw $a1,0x14($sp)
 lw $a2,0x18($sp)
 move $a3,$v0
 addiu $sp,$sp,0x28
 lui $v0,0x800b
 j 0x8008cf28
 lw $v0,-0xf14($v0)
.data
'''+''.join(_by(k,v) for k,v in data.items())+_by('pool',extra)+'.align 2\n')
    sh(P+'as','-march=r3000','-mabi=32','-no-pad-sections',f('d.s'),'-o',f('d.o'))
    return _link(base,f)
def engine(base,font_cells,font_adv,extra=b''):
    """compile engine.c + data at base -> (blob, symbols). extra = resident string pool, label `pool`"""
    here=os.path.dirname(os.path.abspath(__file__)); t=tempfile.mkdtemp(); f=lambda n: os.path.join(t,n)
    sh(P+'gcc',*CF,'-c',os.path.join(here,'engine.c'),'-o',f('e.o'))
    by=lambda n,b: '.globl %s\n.align 2\n%s:\n'%(n,n)+''.join('.byte %s\n'%','.join(map(str,b[i:i+16])) for i in range(0,len(b),16))
    open(f('d.s'),'w').write('''.set noreorder
.set noat
.text
.globl rt_glyph_orig
rt_glyph_orig:
 addiu $sp,$sp,-0x20
 j 0x8005c8b8
 move $a1,$zero
.globl rt_pool_enter
rt_pool_enter:
 move $a1,$s3
 jal rt_pool_start
 move $a0,$s2
 move $a2,$v0
 lw $v0,4($s3)
 nop
 beq $v0,$zero,1f
 nop
 j 0x80019320
 nop
1: j 0x800193c4
 nop
.globl rt_defname
rt_defname:
 lui $a0,0x801b
 addiu $a0,$a0,-0x31e8
 jal 0x80039a94
 move $a1,$t4
 lui $v0,0x801b
 j 0x8018a400
 lui $v1,0x801b
.globl rt_cap
rt_cap:
 slti $v1,$v0,34
 beq $v1,$zero,1f
 nop
 li $v0,34
1: j 0x80019298
 addu $s0,$v0,$s2
.globl rt_compile
rt_compile:
 addiu $sp,$sp,-0x20
 sw $ra,0x1c($sp)
 jal rt_res
 sw $a1,0x18($sp)
 lw $ra,0x1c($sp)
 lw $a1,0x18($sp)
 move $a0,$v0
 addiu $sp,$sp,0x20-0x38
 j 0x8005cd7c
 sw $s0,0x10($sp)
.globl rt_ncodes
rt_ncodes:
 addiu $sp,$sp,-0x18
 sw $ra,0x14($sp)
 jal rt_res
 nop
 move $a0,$v0
 j 0x8005da14
 nop
.globl rt_kbopen
rt_kbopen:
 lw $a0,0($a1)
 jal rt_term_open
 nop
 j 0x80195924
 li $v0,7
.globl rt_norm1
rt_norm1:
 addiu $sp,$sp,-0x18
 sw $ra,0x10($sp)
 sw $a0,0x18($sp)
 jal rt_term_norm
 sw $a1,0x1c($sp)
 lw $a0,0x18($sp)
 lw $a1,0x1c($sp)
 j 0x80195514
 nop
.globl rt_norm2
rt_norm2:
 addiu $sp,$sp,-0x18
 sw $s0,0x10($sp)
 sw $ra,0x14($sp)
 sw $a0,0x18($sp)
 jal rt_term_norm
 sw $a1,0x1c($sp)
 lw $a0,0x18($sp)
 lw $a1,0x1c($sp)
 j 0x80195940
 nop
.globl rt_caphook
rt_caphook:
 sll $v0,$s0,16
 andi $a3,$s5,0xffff
 or $a3,$a3,$v0
 move $a0,$s7
 move $a1,$s6
 jal rt_caption
 move $a2,$s3
 lui $v1,0x8000
 bne $v0,$v1,1f
 sll $s0,$s0,2
 lui $v0,0x8009
 lw $v0,0x6620($v0)
 j 0x80017010
 nop
1: j 0x80017090
 move $s3,$v0
.data
'''+by('title_met',title_met())+by('font_cells',font_cells)+by('font_adv',bytes(font_adv))+by('pool',extra)+'.align 2\n')
    sh(P+'as','-march=r3000','-mabi=32','-no-pad-sections',f('d.s'),'-o',f('d.o'))
    return _link(base,f)
def _link(base,f):
    open(f('l.ld'),'w').write('SECTIONS{ . = 0x%x; .all : { *(.text*) _code_end = . ; *(.rodata*) *(.data*) } _bss = . ; .bss : { *(.bss*) *(COMMON) } _end = . ; /DISCARD/ : { *(.reginfo) *(.MIPS*) *(.pdr) *(.comment) *(.gnu*) *(.note*) } }'%base)
    sh(P+'ld','-T',f('l.ld'),f('e.o'),f('d.o'),'-o',f('e.elf'))
    sh(P+'objcopy','-O','binary','-j','.all',f('e.elf'),f('e.bin'))
    sym={l.split()[2]:int(l.split()[0],16) for l in sh(P+'nm',f('e.elf')).splitlines() if len(l.split())==3}
    return open(f('e.bin'),'rb').read(),{k:v&0xffffffff for k,v in sym.items()}
def assemble(patches,sym):
    """[(addr,text)] -> [(addr,bytes)]"""
    t=tempfile.mkdtemp(); f=lambda n: os.path.join(t,n)
    s='.set noreorder\n.set noat\n.set nomacro\n'
    for k,v in sym.items():
        if re.fullmatch(r'\w+',k): s+='.set %s,0x%x\n'%(k,v)
    ld='SECTIONS{\n'
    for i,(a,x) in enumerate(patches):
        x=re.sub(r'(?<![\w$])(zero|v[01]|a[0-3]|t[0-9]|s[0-8]|k[01]|gp|sp|fp|ra|at)(?!\w)',r'$\1',x)
        s+='.section .p%d,"ax"\n%s\n'%(i,x); ld+=' .p%d 0x%x : SUBALIGN(1) { *(.p%d) }\n'%(i,a,i)
    open(f('p.s'),'w').write(s); open(f('p.ld'),'w').write(ld+' /DISCARD/ : { *(*) } }\n')
    sh(P+'as','-march=r3000','-mabi=32','-no-pad-sections',f('p.s'),'-o',f('p.o')); sh(P+'ld','-T',f('p.ld'),f('p.o'),'-o',f('p.elf'))
    out=[]
    for i,(a,x) in enumerate(patches):
        sh(P+'objcopy','-O','binary','-j','.p%d'%i,f('p.elf'),f('o')); out.append((a,open(f('o'),'rb').read()))
    return out
def rw(w):
    """(registers read, register loaded with delay or 0)"""
    op=w>>26; rs=w>>21&31; rt=w>>16&31; fn=w&63
    if op==0:
        if fn in(0,2,3): return {rt},0
        if fn in(8,9,17,19): return {rs},0
        if fn in(16,18,12,13): return set(),0
        return {rs,rt},0
    if op in(2,3,15): return set(),0
    if op in(4,5): return {rs,rt},0
    if op in(1,6,7,8,9,10,11,12,13,14): return {rs},0
    if op in(32,33,35,36,37): return {rs},rt
    if op in(34,38): return {rs},0        # lwl/lwr merge forwards
    if op in(40,41,43,42,46): return {rs,rt},0
    if op==16: return ({rt},0) if rs==4 else (set(),rt if rs==0 else 0)
    if op==18: return ({rt},0) if rs in(4,6) else (set(),rt if rs in(0,2) else 0)
    return {rs,rt},0
def check_load_delay(get,start,end):
    """get(addr)->word or None. Report loads whose next executed instruction reads the loaded register."""
    bad=[]
    for a in range(start,end,4):
        w=get(a)
        if w is None: continue
        r=rw(w)[1]
        if not r: continue
        prev=get(a-4); nxt=[a+4]
        if prev is not None:
            op=prev>>26; fn=prev&63
            tgt=None
            if op in(2,3): tgt=[(prev&0x3ffffff)<<2|0x80000000]
            elif op in(1,4,5,6,7):
                im=prev&0xffff; im-=65536*(im>>15); tgt=[a+im*4,a+4]
            elif op==0 and fn in(8,9): tgt=[]
            if tgt is not None: nxt=tgt
        for n in nxt:
            x=get(n)
            if x is not None and r in rw(x)[0]: bad.append((a,n,r))
    return bad
def isbr(w):
    op=w>>26; return op in(1,2,3,4,5,6,7) or op==0 and w&63 in(8,9)
def target(a,w):
    op=w>>26
    if op in(2,3): return (w&0x3ffffff)<<2|0x80000000
    if op in(1,4,5,6,7):
        im=w&0xffff; return a+4+4*(im-65536*(im>>15))
def check_sites(old,base,words,patches):
    """a patch may not put a jump into a delay slot, and nothing in the original module may branch into its middle.
    old(addr)->original word; patches [(addr,len,new words)]"""
    bad=[]; T={}; gone={x for a,n,_ in patches for x in range(a,a+n,4)}        # branches that are themselves replaced do not count
    for i in range(words):
        a=base+i*4; t=target(a,old(a))
        if t is not None and a not in gone: T.setdefault(t,[]).append(a)
    for a,n,new in patches:
        if isbr(old(a-4)) and isbr(new[0]): bad.append(('delay slot',hex(a)))
        for x in range(a+4,a+n,4):
            f=[y for y in T.get(x,[]) if not a<=y<a+n]
            if f and not (new[0]>>26==2 and x>a+4): bad.append(('entered at',hex(x),hex(f[0])))
    return bad
