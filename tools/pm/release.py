"""Build every game in both versions, make the patches, apply each one to the untouched original again and compare.
  python3 tools/pm/release.py ROM_DIR OUT_DIR     (prints the table for patches/README.md)"""
import sys,os,hashlib,subprocess
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(H,'../..'); sys.path.insert(0,H)
import textlib as T, build as B
rom,out=sys.argv[1:3]; sha=lambda f:hashlib.sha1(open(f,'rb').read()).hexdigest(); bps=os.path.join(R,'tools/bps.py')
NAME=dict(red='Red (Aka) Rev 1',green='Green (Midori) Rev 1',blue='Blue (Ao)',yellow='Pikachu (Yellow) Rev 3',gold='Gold (Kin) Rev 1',silver='Silver (Gin) Rev 1',crystal='Crystal')
for g in ('red','green','blue','yellow','gold','silver','crystal'):
    src=os.path.join(rom,T.GAMES[g]); assert sha(src)==B.SHA[g]
    for v,n in(('ja','en'),('loc','en_localized')):
        subprocess.run([sys.executable,os.path.join(H,'build.py'),g,v,rom,out],check=True,stdout=subprocess.DEVNULL)
        res=os.path.join(out,'%s-%s.%s'%(g,v,T.GAMES[g].split('.')[1])); p=os.path.join(R,'patches/pokemon_%s_%s.bps'%(g,n)); t=os.path.join(out,'check.bin')
        subprocess.run([sys.executable,bps,'make',src,res,p],check=True,stdout=subprocess.DEVNULL)
        subprocess.run([sys.executable,bps,'apply',src,p,t],check=True,stdout=subprocess.DEVNULL)
        assert open(t,'rb').read()==open(res,'rb').read(); os.remove(t)
        print('| `%s` | %s `%s` | `%s` |'%(os.path.basename(p),NAME[g],B.SHA[g],sha(res)),flush=True)
