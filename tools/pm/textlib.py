"""Text decoding for the Japanese Game Boy games.

A *stream* is what the text-command processor reads: a list of commands, most of
them `00 characters... terminator`.  A *string* is what PlaceString prints: only
characters and a `50` terminator.  Both decode to one Japanese text (`ja`) with
readable tokens, plus the raw parameters of the commands (`args`), so that the same
text in two versions of the game has the same `ja`.

Tokens
  /          next line        (4F, or 4E <NEXT> in lists)
  \\          next line after scrolling with a button press (55 <CONT>)
  |          new page after a button press (51 <PARA>)
  ^          scroll without a button press (4C)
  <DONE> <PROMPT> <DEX>      how the text ends (57, 58, 5F); nothing = 50
  <PLAYER> ...               inserted names (one byte codes)
  {RAM} {NUM} {BCD} ...      text commands with parameters, numbered {RAM2} from the
                             second one of a kind in the same stream
"""
import os,sys
sys.path.insert(0,os.path.dirname(__file__))
from charmap import D
COMMON={0x4b:'<4B>',0x4c:'^',0x4e:'/',0x4f:'/',0x51:'|',0x52:'<PLAYER>',0x53:'<RIVAL>',0x54:'ポケモン',0x55:'\\',
        0x56:'……',0x59:'<TARGET>',0x5a:'<USER>',0x5b:'パソコン',0x5c:'わざマシン',0x5d:'トレーナー',0x5e:'ロケットだん'}
BLUE=dict(COMMON); BLUE[0x4a]='が　'        # Blue and Yellow
GEN2=dict(COMMON); GEN2.update({0x60:'■',0x61:'▲',0x62:'☎',0x4a:'が　',0x24:'は　',0x25:'の　',0x1f:'を　',0x1d:'に　',0x1e:'って',0x35:'ばん　どうろ',
        0x36:'わたし',0x37:'ここは　',0x38:'<RED>',0x39:'<GREEN>',0x22:'た!',0x23:'こうげき',0x3f:'<ENEMY>',0x49:'<MOM>'})
CRYS=dict(GEN2); CRYS[0x14]='<PLAYERKUN>'
END={0x50:'',0x57:'<DONE>',0x58:'<PROMPT>',0x5f:'<DEX>'}
# command -> (name, number of parameter bytes)
CMD1={1:('RAM',2),2:('BCD',3),3:('MOVE',2),4:('BOX',4),5:('LOW',0),6:('BUTTON',0),7:('SCROLL',0),9:('NUM',3),0xa:('PAUSE',0),
      0xb:('SFX0B',0),0xc:('DOTS',1),0xd:('WAIT',0),0xe:('SFX0E',0),0xf:('SFX0F',0),0x10:('SFX10',0),0x11:('SFX11',0),
      0x12:('SFX12',0),0x13:('SFX13',0),0x14:('SFX14',0),0x15:('SFX15',0),0x16:('SFX16',0)}
CMD2={k:v for k,v in CMD1.items() if k<0x14}; CMD2[0x14]=('BUF',1); CMD2[0x15]=('DAY',0)
GAMES={'red':'aka.gb','green':'midori.gb','blue':'ao.gb','yellow':'pikachu.gb','gold':'kin.gbc','silver':'gin.gbc','crystal':'crystal.gbc'}
def codes(game): return CRYS if game=='crystal' else GEN2 if game in('gold','silver') else BLUE if game in('blue','yellow') else COMMON
def cmds(game): return CMD2 if game in('gold','silver','crystal') else CMD1
def chars(d,o,C,extra=()):
    """decode characters up to a terminator -> (text, end code, offset after, count of kana) or None"""
    s=[];k=0
    while o<len(d):
        b=d[o]; o+=1
        if b in END: return ''.join(s)+END[b],b,o,k
        if b in C: s.append(C[b])
        elif b in D: s.append(D[b]); k+=b!=0x7f
        else: return None
    return None
def stream(d,o,game):
    """decode a command stream -> dict(ja,args,end,len,kana) or None"""
    C=codes(game); M=cmds(game); s='';args={};cnt={};k=0;st=o
    while o<len(d):
        b=d[o]; o+=1
        if b==0:
            r=chars(d,o,C)
            if r is None: return None
            s+=r[0]; o=r[2]; k+=r[3]
            if r[1]!=0x50: return dict(ja=s,args=args,end=r[1],len=o-st,kana=k)
        elif b==0x50: return dict(ja=s,args=args,end=0x50,len=o-st,kana=k)
        elif b==8: return dict(ja=s+'{ASM}',args=args,end=8,len=o-1-st,kana=k)
        elif b in M:
            n,l=M[b]; cnt[n]=cnt.get(n,0)+1; t=n+(str(cnt[n]) if cnt[n]>1 else '')
            if n in('RAM','NUM','BCD') and not (d[o+1]>=0xc0 and (d[o+1]<0xe0 or d[o+1]==0xff)): return None
            if n=='MOVE' and not 0xc3<=d[o+1]<=0xc6: return None
            if n=='BOX' : return None
            if l: args[t]=d[o:o+l].hex()
            s+='{'+t+'}'; o+=l
        else: return None
    return None
