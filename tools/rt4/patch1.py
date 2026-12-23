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
 (0x80019198,' srl v0,v1,0x12\n andi v0,v0,0x1fe\n j rt_cap\n nop'),
 (0x80019310,' j rt_pool_enter\n nop'),
 (0x80019470,' jal rt_pool_done\n move a0,s2'+NOP*5),
 (0x80017b50,' j rt_itoa\n nop'),                    # numbers in one-byte digits
 # game title in sprite letters, subtitle centred by its pixel width
 (0x80034f7c,' j rt_title\n nop'),
 (0x800352d0,' jal rt_strw2'),
 # string routines that also read long default words (see rt_res)
 (0x80039974,' j rt_strcat\n nop'),(0x80039a94,' j rt_strcpy\n nop'),(0x80039ae4,' j rt_strlen\n nop'),
 (0x8005cd74,' j rt_compile\n nop'),(0x8005da0c,' j rt_ncodes\n nop'),
 # save titles: fields padded with one-byte spaces
 *[(a,' addiu v1,zero,0x20') for a in(0x80025250,0x80025254,0x800252d4,0x800252d8,0x80035b88,0x80035b8c,0x80035c0c,0x80035c10)],
 # memory card utility: wider message box, room for longer texts (code buffers), free block count in one-byte digits
 (0x80020978,' addiu a1,zero,0x2c'),(0x800209c0,' addiu a1,zero,0xa8'),
 (0x80017008,' j rt_caphook\n nop'),                # button captions as text
 (0x800225d0,' addiu s1,s1,0x220'),(0x800209e4,' addiu a1,zero,0x130'),(0x8002265c,' addiu a2,zero,0x220'),
 (0x80022b54,' addiu a0,a0,-0x6ef8'),(0x80022b5c,' addiu a2,zero,0x110'),
 (0x80022240,' addiu v1,v1,0x30\n nop'),(0x8002224c,' nop\n j 0x80022264\n sb v1,13(v0)'),
 (0x8002225c,' addiu v0,zero,0x20\n sb v0,13(v1)'),
 (0x8002229c,' addiu v1,v1,0x30\n nop'),(0x800222a8,' nop\n sb v1,14(v0)'),
 # data names in save titles
 (0x800555d8,' j rt_svname\n nop'),(0x80052e48,' jal rt_svname\n move a0,s3\n j 0x80052ebc\n move s0,v0'),(0x80052eb0,' nop'),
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
 (0x801804dc,' move a0,v1\n move a1,t2\n jal rt_inn\n addiu a2,sp,0x10\n j 0x80180508\n nop'),      # price of the inn
 (0x80183c90,' jal rt_pwcmp'),                        # password event: half- and full-width letters are the same
 # attack of the right and left hand: 18 bytes for each label
 (0x8017ad04,' addiu s1,s1,-0x3b60'),(0x8017ad24,' addiu s2,s1,0x12'),
 # staff roll centring
 (0x801985e8,' jal rt_strw'),
],
'3':[
 (0x8017eab8,' addiu a2,t0,0x6c'),                # Preview caption behind the longer heading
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
 # lists of learned magic, learned special moves and obtained items
 (0x801a4b60,' jal rt_list_add'),(0x801a4b68,' j 0x801a4bb0\n nop'),
 (0x801a4d48,' jal rt_list_add'),(0x801a4d50,' j 0x801a4d98\n nop'),
 (0x801a5a20,' jal rt_list_add'),(0x801a5a28,' j 0x801a5a68\n nop'),
 (0x801a4890,' jal rt_cat_el'),(0x801a498c,' jal rt_cat_el'),                  # "Fire, Water, Wind"
 (0x801a551c,' jal rt_cat_nt'),(0x801a552c,' nop'),(0x801a558c,' jal rt_cat_nt'),(0x801a559c,' nop'),  # "100 Experience obtained!"
 (0x801a5b60,' jal rt_cat_sp'),                                               # "100 Gold obtained!"
],
'5':[],
'6':[
 (0x80195220,' addiu v1,zero,0xb8'),(0x801a0e98,' addiu a0,zero,0xbe'),   # sample box of the window settings: 16 px to the right
 (0x80194da4,' addiu a2,a3,0x98'),                # Preview caption behind the longer heading
 # default names of new magic / special moves: strcpy instead of a fixed-size copy
 *[(a,' j rt_defname\n nop') for a in(0x8018a2ac,0x8018a2ec,0x8018a334,0x8018a388,0x8018a3c8)],
 # default words of a new project; keyboard on a long default word
 (0x80194994,' jal rt_setterm'),(0x801949e4,' jal rt_setterm'),(0x8019586c,' j rt_kbopen'),
 (0x8019550c,' j rt_norm1\n nop'),(0x80195934,' j rt_norm2\n nop'),
 # actions of monsters: eight 21-byte buffers -> 32 bytes each
 (0x80193fac,' sll v1,a0,5\n nop\n nop'),
]}
