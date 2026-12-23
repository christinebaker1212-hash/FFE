"""Japanese character table of the Game Boy games (checked against the font graphics)."""
D={}
def s(a,t):
    for i,c in enumerate(t): D[a+i]=c
s(0x05,'ガギグゲゴザジズゼゾダヂヅデド'); s(0x19,'バビブボ'); s(0x26,'がぎぐげござじずぜぞだぢづでど')
s(0x3a,'ばびぶべぼ'); s(0x40,'パピプポぱぴぷぺぽ')
s(0x80,'アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフホマミムメモヤユヨラルレロワヲンッャュョィ')
s(0xb1,'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらリるれろわをんっゃゅょ')
s(0xe3,'ー゜゛?!。ァゥェ'); s(0xef,'♂円×．／ォ♀0123456789')
s(0x70,'「」『』・…ぁぇぉ'); D[0x7f]='　'
s(0x60,'ＡＢＣＤＥＦＧＨＩＶＳＬＭ：ぃぅ')      # bold letters; the second generation has a black tile, ▲ and a telephone at 60-62
