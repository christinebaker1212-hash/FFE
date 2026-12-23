"""Disc 1 code patches: module -> [(address, original first word or None, asm)].
Modules: exe, 1..6 (CDDATA.PCK overlays)."""
NOP='\n nop'
P={'exe':[
 # --- text engine ---
 (0x8005cc80,' j rt_next\n nop'),
 (0x8005c8b0,' j rt_glyph\n move a0,a0'),
 (0x8005d204,' j rt_draw\n nop'),
 (0x8005ce24,' nop'),                               # ASCII space becomes a cached (proportional) character
 # menu items that show editable text reserve 2 codes per full-width character
 (0x80019198,' srl v0,v1,0x12\n andi v0,v0,0x1fe'),
 (0x80019310,' j rt_pool_enter\n nop'),
 (0x80019470,' jal rt_pool_done\n move a0,s2'+NOP*5),
 # map name caption: centre by pixel width
 # map title in sprite letters: one-byte characters are looked up as full-width ones
],
'1':[
 # message lines hold up to 33 codes: line stride 0x11 -> 0x22 codes
 *[(a,' sll %s,%s,2'%(r,r)) for a,r in((0x80180050,'s0'),(0x801807d8,'s0'),(0x80180a00,'s0'),
   (0x80181798,'a0'),(0x80181958,'a1'),(0x801819a8,'a0'),(0x80181a58,'a1'),(0x80181ab0,'a0'),(0x80182400,'a2'))],
 (0x80180080,' addiu a2,zero,0x44'),(0x801807ec,' addiu a2,zero,0x44'),(0x80180a14,' addiu a2,zero,0x44'),
 (0x801808b0,' addiu a1,a1,0x88'),(0x80180cac,' addiu a1,a1,0x88'),
 (0x80182dd4,' j rt_split\n nop'),
 # speaker plates
 (0x80181c00,' jal rt_name1\n nop\n move a0,v0'+NOP*3),
 (0x80181f4c,' jal rt_name2\n nop\n move a0,v0'+NOP*3),
 # staff roll centring
 (0x801985e8,' jal rt_strw'),
],
'3':[
 (0x8017d350,' jal kb_key\n move a0,s2\n j 0x8017d7e4\n lui s3,0x8018'),
 (0x8017dc58,' lw v0,0x14(s2)\n nop\n sll v0,v0,16\n sra v0,v0,26\n sll v0,v0,1\n addu v0,v0,s1\n lbu a1,1(v0)\n lbu a0,0(v0)\n jal kb_putc\n nop\n j 0x8017de00\n nop'),
 (0x8017d95c,' jal kb_del\n nop\n j 0x8017dad0\n nop'),
 (0x8017c7d0,' j kb_paste\n nop'),
 (0x8017ab50,' j kb_at\n nop'),
 (0x8017c598,' j kb_left\n nop'),
 (0x8017c664,' j kb_right\n nop'),
 (0x8017b744,' j kb_sellen\n nop'),
 (0x8017bca0,' j kb_copy\n nop'),
 (0x8017b8ac,' jal kb_selend\n sra a0,v1,16'+NOP*7),
 (0x8017bfc0,' jal kb_curfix'),
 (0x8017b068,' jal kb_trim'),
 (0x8017c478,' jal rt_draw_mono'),
 (0x8017cd54,' li v0,2\n sb v0,0x2568(v1)'),
],
'4':[
 (0x801b0000,' j rt_battle_box\n nop'),
 (0x801b0238,' j rt_battle_queue\n nop'),
 (0x801b3148,' jal rt_strw2'),
 (0x801ba2c8,' jal rt_strw'),
],
'5':[],'6':[]}
