"""Code changes of the FF9 build.  Every routine is checked for R3000 load-delay mistakes (asm.check_load_delay)."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ff8'))
import asm as A

def apply(F, at):
    """Patch the files; new code goes to the resident area from address at.  Returns the first free address."""
    exe = F['exe']
    # typing speeds: the English has 2.17 glyphs for each Japanese one, so every setting types that much faster
    for k in range(8): v = exe.b[0x5E12C + k]; exe.b[0x5E12C + k] = min(255, round(v * 2.17))
    return at
