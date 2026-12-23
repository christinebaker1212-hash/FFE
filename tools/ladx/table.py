"""Character table of the Japanese dialogue engine (read off the font, bank 0F:5000 through the
code-to-tile map at 1C:4641 and the diacritic map at 1C:4741)."""
T={}
def put(a,s):
    for i,c in enumerate(s): T[a+i]=c
put(0x00,'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん')
put(0x2E,'がぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽゃゅょっ')
put(0x50,'アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン')
put(0x7E,'ガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポャュョッ')
put(0xA0,'！？ー　・、。「」')
put(0xB0,'０１２３４５６７８９ァィゥェォ')
T[0xBF]='Ｒ'; put(0xD0,'ＡＢＣＤＥＦ')
T[0xC0]='{NAME}'
for i,n in {0xF0:'UP',0xF1:'DOWN',0xF2:'LEFT',0xF3:'RIGHT'}.items(): T[i]='{%s}'%n
for i in range(0xD6,0xF0): T[i]='{ICON:%02X}'%i
T[0xFD]='{SP}'; T[0xFE]='{ASK}'; T[0xFF]='{END}'
