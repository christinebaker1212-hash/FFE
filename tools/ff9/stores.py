"""Text stores of the FF9 executable and code overlays (see docs/ff9-text-engine.md).

GROUPS: name -> list of physical copies.  Kinds:
  ('block', file, address, n)                       u32 n, n x {u16 offset, u16 lines<<12|width}
  ('tab', file, base, rec file, first field address, stride, n, lw)
        u16 offsets in records; lw = distance from the offset field to a lines<<12|width field, or None
file: 'exe', overlay id, or 'm10001' (directory 1 file id 10001, the battle ability table).  All copies of a group hold the same Japanese (checked)."""
ADDR = {i: 0x800A9800 for i in (0, 10, 11, 12, 13, 20, 21)}
def base_of(f): return 0 if f == 'm10001' else 0x80010000 if f == 'exe' else ADDR.get(f, 0x801EDF00)

def abil(f, base): return ('tab', f, base, f, base - 0xC00 + 14, 16, 192, None)
ITEM = 0x80068F1C; KEY = 0x8006AE18; SUP = 0x8006CBCC
GROUPS = {
 'names':    [('block', 'exe', 0x80010DB4, 12)],
 'menu':     [('block', 'exe', 0x80011054, 18)],
 'card':     [('block', 'exe', 0x80012050, 100)],
 'item':     [('tab', 'exe', 0x8006A11C, 'exe', ITEM, 18, 256, None)],
 'keyitem':  [('tab', 'exe', 0x8006A8F8, 'exe', KEY, 8, 255, None)],
 'keyhelp':  [('tab', 55, 0x801F54F4, 'exe', KEY + 2, 8, 255, 2)],
 'keylong':  [('tab', 55, 0x801F6220, 'exe', KEY + 6, 8, 255, None)],
 'itemhelp': [('tab', 55, 0x801F3144, 'exe', ITEM + 2, 18, 256, None), ('tab', 60, 0x801F86E8, 'exe', ITEM + 2, 18, 256, None),
              ('tab', 51, 0x801F79C8, 'exe', ITEM + 2, 18, 256, None)],
 'itembtl':  [('tab', 11, 0x800FD1CC, 11, 0x800FE598, 2, 256, None)],
 'abil':     [abil(101, 0x801F48EC), abil(56, 0x801F0760), abil(51, 0x801F3FB4), abil(51, 0x801F72AC), ('tab', 11, 0x800FB764, 'm10001', 0xBB36, 16, 192, None)],
 'abilhelp': [('tab', 51, 0x801F4414, 51, 0x801F571C, 4, 192, 2), ('tab', 11, 0x800FBBC4, 11, 0x800FCECC, 4, 192, 2)],
 'support':  [('tab', 51, 0x801F5A1C, 'exe', SUP + 2, 8, 64, None), ('tab', 51, 0x801F770C, 'exe', SUP + 2, 8, 64, None),
              ('tab', 56, 0x801F0BC0, 'exe', SUP + 2, 8, 64, None), ('tab', 101, 0x801F4D4C, 'exe', SUP + 2, 8, 64, None)],
 'suphelp':  [('tab', 51, 0x801F5C50, 'exe', SUP + 4, 8, 64, 2)],
 'cmd':      [('tab', 51, 0x801F64B4, 51, 0x801F6274, 12, 48, None), ('tab', 56, 0x801EE144, 56, 0x801EDF04, 12, 48, None),
              ('tab', 11, 0x800FE9D8, 11, 0x800FE798, 12, 48, None)],
 'cmdhelp':  [('tab', 11, 0x800FEACC, 11, 0x800FE79A, 12, 48, 2)],
 'savedisc': [('block', 10, 0x800A9940, 5)],
 'debug':    [('block', 10, 0x800AA054, 14), ('block', 12, 0x800AAE70, 14)],
 'btltarget':[('block', 11, 0x800AABAC, 28)],
 'btlmsg':   [('block', 11, 0x800F9500, 40)],
 'btlscan':  [('block', 11, 0x800F9734, 15)],
 'btlsummon':[('block', 11, 0x800F98A8, 8)],
 'cardgame': [('block', 13, 0x800A9AB8, 53)],
 'poem':     [('block', 21, 0x800A98EC, 6)],
 'choco':    [('block', 50, 0x801EDFC8, 81)],
 'abilmenu': [('block', 51, 0x801EDF40, 16)],
 'equip':    [('block', 51, 0x801EE69C, 8)],
 'config':   [('block', 52, 0x801EE0C0, 24)],
 'cardmenu': [('block', 54, 0x801EDF70, 39)],
 'itemmenu': [('block', 55, 0x801EDF10, 12)],
 'status':   [('block', 56, 0x801EE300, 2)],
 'save':     [('block', 57, 0x801EDF2C, 58)],
 'nameent':  [('block', 58, 0x801EDF2C, 18)],
 'party':    [('block', 59, 0x801EDF1C, 12)],
 'shop1':    [('block', 60, 0x801F3CA4, 21)], 'shop2': [('block', 60, 0x801F3DC4, 4)],
 'shop3':    [('block', 60, 0x801F3E2C, 5)],  'shop4': [('block', 60, 0x801F3EA4, 4)],
 'result':   [('block', 101, 0x801EDF38, 12)],
}
