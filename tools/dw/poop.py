"""Once-only poop remarks: each recurring character comments the first time you talk to
them while one of the partner's poops lies right in front of them (docs/dw-poop-lines.md).

How a conversation starts (EXE):
  0x800ae7c4  jal 0x800f0740(section, tag, 1): talking to an NPC. Its slot is gp - 0x6e9c
              (2..9); the runtime record 0x8016c938 + (slot - 2) * 0x68 holds the entity
              (+4; position +0x78 x, +0x80 z) and the tag / speaker id (+0x65); the species
              is the NPC definition 0x80146e3c + (slot - 2) * 0xc4 (+0, s16).
  0x800ae9b0  jal 0x800f0740(section, tile code, 0): CIRCLE on a trigger tile 0x50..0x6d.
              Shop counters work this way (the shopkeeper behind the counter speaks as
              `1b 05` etc.), as does Punimon's rest bed in Jijimon's house (section 163,
              tile 0x52). 0x800f5660(id) returns the active NPC slot with that speaker id.
0x800f0740 loads the section and points the script pc (gp - 0x6cc4; section base
gp - 0x6cc8) at the tag without running anything, so the pc can be moved afterwards.

Hooks (POO_AT, taken from the end of the string pool):
  poo_npc / poo_tile  replace the two calls: start the script as before, then poo_try moves
      the pc to the character's remark block if poo_find agrees: the species is in SPECIES,
      its flag (FLAG0 + index) is clear, the current section has a block for it, and a poop
      of the current map (table 0x801427f0: 100 x map, tile x, tile z, height; world
      x = (tx - 50) * 100 + 50, z = (50 - tz) * 100 - 50) lies within RANGE of it (of the
      player for counters: the shopkeeper stands about four tiles behind the counter).
  poo_drop  wraps the poop placement 0x800a8e34 (on waking 0x800a8ca0, in the field
      0x800eb0b4): in Jijimon's house, once Punimon's bed has been used on this map
      visit, a new poop is marked pending.
  poo_tick  wraps the sleepiness check in the per-minute partner checks (0x800abb80, field
      state only): a pending poop next to Punimon starts Punimon's remark by itself (the
      partner relieving itself in front of Punimon after resting) when no script runs.
Remark block, appended to each section in SECTIONS:
  [prefix]  1c 00 FLAG  1b SS  1a 00 16 00 <text> 06 00  16 00 RET  fe 00  <text>
The hooks write SS (the speaker) and RET (where the original script resumes, or the block's
own `fe 00` when started by poo_tick) into the loaded copy of the section. The bed block's
prefix is the bed's own first ops (Punimon pops up) and the bed's test that Punimon is home
(flags 0xe7 / 0xf5 / 0xe9 / 0xf7 clear); the bed script then resumes after those ops.
Flags 720..799 are not used by any script (DG.SCN / MAPHEAD.SCN set 0..713) or by code.
"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engine, textenc, jiji
from asm import assemble

POO_AT = jiji.CODE_AT - 0x800              # taken from the end of the string pool
POO_END = jiji.CODE_AT
NPC_CALL = 0x800ae7c4                      # jal 0x800f0740 (talk to an NPC)
TILE_CALL = 0x800ae9b0                     # jal 0x800f0740 (CIRCLE on a trigger tile)
DROP_CALLS = (0x800a8ca0, 0x800eb0b4)      # jal 0x800a8e34 (place a poop)
TICK_CALL = 0x800abb80                     # jal 0x800ab5b8 (sleepiness check)
FLAG0 = 720
RANGE = 250                                # world units around the speaker (a tile is 100)
PUNIMON = 15
BED_SEC, BED_TAG = 163, 0x52
BED_SETUP = bytes.fromhex('4dfd000c 67000500 5a000000')   # the bed script's first ops
BED_HOME = bytes.fromhex('1900 0100e700 8100f500 8100e900 8100f700 1800')  # + else, 19 00
PUNI_X, PUNI_Z = 1000, -350                # Punimon beside the bed (map 218)
P = '{01:0A}{06:00}{01:01}'                # partner name

# species id, name, remark (approved lines)
LINES = [
    (117, 'Jijimon', '"Hm? What\'s that...? Ah! Good grief! Not on my floor!"'),
    (30, 'Tokomon', '"Ah! Something smells funny... Ah, um... I\'ll go get a broom!"'),
    (1, 'Botamon', '"Pee-yew, shu! That\'s stinky, shu!"'),
    (15, 'Punimon', '"U-um...that kind of stinks, you know..."'),
    (142, 'Angemon', '"Even the holiest light cannot purify... that."'),
    (138, 'Monzaemon', '"Oh my, oh my! That\'s not very lovely at all!"'),
    (131, 'Airdramon', '"...I have guarded this town through many storms. This is insulting."'),
    (43, 'Yuramon', '"Fresh rumor, desu! Someone left a stinky present right here, desu!"'),
    (159, 'Sukamon', '"Ooh! Now that\'s a fine-looking one, it is! You\'ve got real talent, you do!"'),
    (160, 'Andromon', '"Warning. Foreign object detected. Olfactory receptors deactivated."'),
    (168, 'Cockatrimon', '"Wh-what is THAT next to my masterpiece?! Is this some kind of statement?!"'),
    (129, 'Greymon', '"Hmph! I\'ve faced a hundred foes, but that thing is the toughest yet!"'),
    (178, 'Greymon', '"Hmph! I\'ve faced a hundred foes, but that thing is the toughest yet!"'),
    (44, 'Tanemon', '"Oh, um... If that\'s fertilizer for the Meat Farm, thank you... I think?"'),
    (164, 'Palmon', '"Ugh! I was trying to photosynthesize! Now all I can smell is THAT!"'),
    (147, 'Vegiemon', '"Heh, the crops might like it, but I sure don\'t!"'),
    (146, 'Whamon', '"Hahaha! I\'ve smelled many things at sea, but that beats them all!"'),
    (157, 'Bakemon', '"Bake?! Ba-BAKE! Baaaake!!"'),
    (155, 'Shellmon', '"Extra, extra! Stinky scandal in town! ...Hmm, maybe that\'s not front-page news."'),
    (128, 'Betamon', '"Teheehee... Um, that isn\'t something I can sell in my shop, you know?"'),
    (152, 'Kunemon', '"Mmm, I\'ll eat most things that grow around here, but I\'m not touching that."'),
    (16, 'Tsunomon', '"Hey! We just fixed this town up! Don\'t go messing it up like that!"'),
    (140, 'Elecmon', '"Let\'s build a bright town... not a smelly one!"'),
    (172, 'Megadramon', '"I am the strongest... but even I cannot stand that stench..."'),
    (154, 'Ogremon', '"Oi! Somebody\'s been makin\' a mess! ...What? Don\'t look at ME!"'),
    (3, 'Agumon', '"Whoa! I hold on to items for free, but I\'m NOT holding on to that!"'),
    (29, 'Poyomon', '"Is that... something Digimon do after they evolve? I\'ll ask Grandpa..."'),
    (171, 'Nanimon', '"Hey, hey! Watch where yer Digimon goes! Have some manners!"'),
    (156, 'Centarumon', '"Hm. A healthy Digimon makes healthy droppings..."'),
    (167, 'Coelamon', '"Well now, I suppose that stool is in good enough shape..."'),
    (133, 'Meramon', '"Don\'t think that\'ll smell good if I burn it, heh heh..."'),
    (132, 'Tyrannomon', '"Hahaha! Hey, hey! Not in my restaurant! You\'ll ruin everyone\'s appetite!"'),
    (144, 'Garurumon', '"...I may have hidden talents, but I\'m not touching that."'),
    (145, 'Yukidarumon', '"Yo! That\'s no way to treat a restaurant! Want me to freeze it?"'),
    (150, 'Vademon', '"......Earthling custom? ...Oh-kay."'),
    (174, 'Digitamamon', '"Hmph. In my restaurant, the only thing a Digimon should leave behind is a compliment."'),
    (161, 'Giromon', '"Gigigi! Gihihi! Now THAT\'S explosive!!"'),
    (151, 'Patamon', '"Heyyy, I can\'t sell this! Nobody\'s gonna buy it! ...Right?"'),
    (163, 'Piyomon', '"Eek! Something stinky is right by the counter, piyo!"'),
    (153, 'Unimon', '"If I may be so bold... that is most unbecoming of a fine establishment."'),
    (165, 'Monochromon', '"Grr... My nose is far too good for this job right now."'),
    (173, 'Piccolomon', '"Ohh, senor! You leavin\' me a gift?"'),
    (135, 'Numemon', '"Hekoheko... Now that\'s a nice one. Kinda makes me wanna throw it, heko."'),
    (170, 'Mojyamon', '"Ohh, now I done seen a lot of things, but that ain\'t somethin\' I\'d sell."'),
    (137, 'Mamemon', '"Ohhh, don\'t leave that heeere! Even my super useful items can\'t fix that!"'),
    (130, 'Devimon', '"Kukuku... Defiling my shop? Even I wouldn\'t stoop so low."'),
    (175, 'Igamon', '"That isn\'t one of the 128 kinds of items, chi. Please don\'t leave it here, chi."'),
    (143, 'Birdramon', '"I\'ll carry anything... anything except that. Heh heh..."'),
    (166, 'Leomon', '"A true warrior cleans up after himself. ...And after his partner."'),
    (179, 'MetalGreymon', '"Heh heh... A new title for you: \'%s the Pooper\'! ...Just kidding."' % P),
    (158, 'Drimogemon', '"Yo! I dig up treasure, ya know, but that ain\'t treasure!"'),
    (139, 'Gabumon', '"Um...I kind of wish I hadn\'t found that."'),
    (176, 'Penmon', '"Whoa! Slippery AND smelly!"'),
    (149, 'MetalMamemon', '"Analysis complete: disgusting. Remove it."'),
    (118, 'Market Shopkeeper', '"Oh dear, oh dear... that is not merchandise, aru."'),
    (2, 'Koromon', '"Training is important, but so is cleaning up after yourself!"'),
    (141, 'Kabuterimon', '"Bzzt! Even bugs have their limits!"'),
    (169, 'Kuwagamon', '"Grr... My pincers aren\'t for picking THAT up!"'),
]
SPECIES = [s for s, _, _ in LINES]
assert len(set(SPECIES)) == len(SPECIES) and FLAG0 + len(SPECIES) <= 800

# who each section's maps can hold (MAP NPC lists; shop and restaurant jobs vary by recruit)
SECTIONS = {
    104: [2, 141, 169],                                    # TRAI00 Green Gym
    119: [118],                                            # GIAS06B card market
    147: [43, 159, 160, 168, 129, 131, 44, 164, 147, 146],  # TWNA02-13 plaza
    148: [157, 155, 128, 152, 16, 140, 172, 154],          # TWNB01-24 upper town
    149: [117, 30, 44, 43],                                # TWNA01
    150: [117, 142, 30],                                   # ROOM10
    151: [1, 138, 131, 117],                               # ROOM11
    152: [143, 166],                                       # ROOM12 transport
    153: [178, 131, 179],                                  # ROOM13 / ROOM19 Arena
    154: [158, 139],                                       # ROOM14 treasure hunt
    156: [3, 29, 171],                                     # ROOM02 storage
    158: [156, 167],                                       # ROOM04 clinic
    159: [133, 132, 144, 145, 150, 174],                   # ROOM05A restaurant
    160: [133, 132, 144, 145, 150, 174, 161],              # ROOM05B restaurant + jukebox
    161: [151, 163, 153, 165, 173, 15],                    # ROOM06 item shop
    162: [135, 170, 137, 130, 175],                        # ROOM07 special shop
    163: [117, 30, 1, 131, 15],                            # ROOM08 Jijimon's house (15: bed)
    209: [176, 149],                                       # ROOM20
}
# trigger tiles where a character speaks: (section, tile, speaker id, resume skip);
# speaker 0 is Punimon at the bed
COUNTERS = [
    (119, 0x51, 5, 0), (119, 0x52, 6, 0), (152, 0x51, 5, 0), (153, 0x54, 7, 0),
    (154, 0x51, 5, 0), (156, 0x51, 5, 0), (159, 0x51, 5, 0), (160, 0x51, 5, 0),
    (161, 0x51, 5, 0), (161, 0x52, 6, 0), (BED_SEC, BED_TAG, 0, len(BED_SETUP)),
]
SPK_AT, RET_AT, END_AT, TXT_AT = 5, 16, 18, 20   # offsets in a block's core

ENTRY = ['poo_npc', 'poo_tile', 'poo_drop', 'poo_tick']   # jump table at POO_AT

SRC = r'''
    b poo_npc
    nop
    b poo_tile
    nop
    b poo_drop
    nop
    b poo_tick
    nop

poo_npc:
    addiu $sp, $sp, -32
    sw $ra, 24($sp)
    jal 0x800f0740
    nop
    lb $a0, -0x6e9c($gp)            # slot
    nop
    addiu $t0, $a0, -2
    sll $t1, $t0, 6                 # record 0x8016c938 + (slot - 2) * 0x68
    sll $t2, $t0, 5
    addu $t1, $t1, $t2
    sll $t2, $t0, 3
    addu $t1, $t1, $t2
    lui $at, 0x8017
    addu $at, $at, $t1
    lbu $a1, -0x3663($at)           # +0x65: speaker id
    move $a2, $zero
    bal poo_try
    move $a3, $zero
    lw $ra, 24($sp)
    addiu $sp, $sp, 32
    jr $ra
    nop

poo_tile:
    addiu $sp, $sp, -40
    sw $ra, 32($sp)
    sw $s0, 28($sp)
    sw $s1, 24($sp)
    sw $s2, 20($sp)
    move $s0, $a0
    jal 0x800f0740
    move $s1, $a1
    addiu $at, $zero, {BED_SEC}     # Punimon's bed: remember this map visit
    bne $s0, $at, ptl_tab
    addiu $at, $zero, {BED_TAG}
    bne $s1, $at, ptl_tab
    nop
    lbu $t0, -0x6d90($gp)
    lui $at, {MARK_HI}
    sb $t0, {MARK_LO}($at)
ptl_tab:
    lui $s2, {CTR_HI}
    addiu $s2, $s2, {CTR_LO}
ptl_loop:
    lbu $t1, 0($s2)
    lbu $t2, 1($s2)
    beqz $t1, ptl_out
    nop
    bne $t1, $s0, ptl_next
    nop
    bne $t2, $s1, ptl_next
    nop
    lbu $a0, 2($s2)                 # speaker id
    nop
    bnez $a0, ptl_npc
    nop
    addiu $a1, $zero, 0xff          # Punimon at the bed: no NPC, name in the text
    b ptl_call
    move $a0, $zero
ptl_npc:
    jal 0x800f5660                  # active slot with that speaker id
    nop
    andi $a0, $v0, 0xff
    addiu $at, $zero, 0xff
    beq $a0, $at, ptl_out           # nobody behind the counter
    nop
ptl_have:
    ori $a0, $a0, 0x100             # behind a counter: measure from the player
    lbu $a1, 2($s2)
ptl_call:
    lbu $a2, 3($s2)
    bal poo_try
    move $a3, $zero
    b ptl_out
    nop
ptl_next:
    b ptl_loop
    addiu $s2, $s2, 4
ptl_out:
    lw $ra, 32($sp)
    lw $s0, 28($sp)
    lw $s1, 24($sp)
    lw $s2, 20($sp)
    addiu $sp, $sp, 40
    jr $ra
    nop

# poo_try(a0 slot or 0 = Punimon at the bed, a1 speaker, a2 resume skip, a3 1 = started
# by poo_tick): after 0x800f0740, move the pc to the remark if poo_find has one
poo_try:
    addiu $sp, $sp, -40
    sw $ra, 32($sp)
    sw $s1, 24($sp)
    sw $s2, 20($sp)
    sw $s3, 16($sp)
    move $s1, $a1
    move $s2, $a2
    bal poo_find
    move $s3, $a3
    beqz $v0, pt_out
    nop
    lw $t0, -0x6cc8($gp)            # section base
    lhu $t1, 4($v0)                 # block offset
    lbu $t2, 2($v0)                 # prefix length
    addu $t3, $t0, $t1              # block
    addu $t4, $t3, $t2              # its core
    sb $s1, {SPK_AT}($t4)
    bnez $s3, pt_auto
    nop
    lw $t5, -0x6cc4($gp)            # the tag's start
    nop
    subu $t5, $t5, $t0
    addu $t5, $t5, $s2
    b pt_set
    move $t6, $t3
pt_auto:
    subu $t5, $t4, $t0
    addiu $t5, $t5, {END_AT}        # end after the remark
    addiu $t6, $t3, {AUTO_SKIP}     # Punimon is already out
pt_set:
    sb $t5, {RET_AT}($t4)
    srl $t5, $t5, 8
    sb $t5, {RET_AT1}($t4)
    sw $t6, -0x6cc4($gp)
pt_out:
    lw $ra, 32($sp)
    lw $s1, 24($sp)
    lw $s2, 20($sp)
    lw $s3, 16($sp)
    addiu $sp, $sp, 40
    jr $ra
    nop

# poo_find(a0 slot or 0, + 0x100 to measure from the player) -> v0 = the BLK entry of the
# remark to show, or 0
poo_find:
    andi $t9, $a0, 0x100            # 0x100: measure from the player (counters)
    andi $a0, $a0, 0xff
    beqz $a0, pf_puni
    addiu $t0, $a0, -2
    sll $t1, $t0, 7                 # definition 0x80146e3c + (slot - 2) * 0xc4
    sll $t2, $t0, 6
    addu $t1, $t1, $t2
    sll $t2, $t0, 2
    addu $t1, $t1, $t2
    lui $at, 0x8014
    addu $at, $at, $t1
    lh $t3, 0x6e3c($at)             # species
    bnez $t9, pf_player
    sll $t1, $t0, 6                 # record 0x8016c938 + (slot - 2) * 0x68
    sll $t2, $t0, 5
    addu $t1, $t1, $t2
    sll $t2, $t0, 3
    addu $t1, $t1, $t2
    lui $at, 0x8017
    addu $at, $at, $t1
    lw $t4, -0x36c4($at)            # +4: entity
    nop
    lw $t5, 0x78($t4)               # x
    lw $t6, 0x80($t4)               # z
    b pf_have
    nop
pf_player:
    lui $at, 0x8014
    lw $t4, -0x282c($at)            # player record
    nop
    lw $t4, 4($t4)
    nop
    lw $t5, 0x78($t4)
    lw $t6, 0x80($t4)
    b pf_have
    nop
pf_puni:
    addiu $t3, $zero, {PUNIMON}
    addiu $t5, $zero, {PUNI_X}
    addiu $t6, $zero, {PUNI_Z}
pf_have:
    lui $t0, {SPEC_HI}
    addiu $t0, $t0, {SPEC_LO}
    move $t7, $zero
pf_k:
    lbu $t1, 0($t0)
    addiu $t0, $t0, 1
    beq $t1, $t3, pf_flag
    addiu $at, $zero, 0xff
    beq $t1, $at, pf_none
    nop
    b pf_k
    addiu $t7, $t7, 1
pf_flag:
    addiu $t1, $t7, {FLAG0}         # flag FLAG0 + k still clear?
    srl $t2, $t1, 3
    andi $t1, $t1, 7
    addiu $t8, $zero, 1
    sllv $t8, $t8, $t1
    lw $t0, -0x6ce8($gp)
    nop
    addu $t0, $t0, $t2
    lbu $t0, 0xf5($t0)
    nop
    and $t0, $t0, $t8
    bnez $t0, pf_none
    nop
    lhu $t8, -0x6cd2($gp)           # a block in this section?
    lui $t0, {BLK_HI}
    addiu $t0, $t0, {BLK_LO}
pf_b:
    lbu $t1, 0($t0)
    lbu $t2, 1($t0)
    beqz $t1, pf_none
    nop
    bne $t1, $t8, pf_bn
    nop
    beq $t2, $t7, pf_poop
    nop
pf_bn:
    b pf_b
    addiu $t0, $t0, 8
pf_poop:
    move $v0, $t0
    lbu $t7, -0x6d90($gp)           # current map
    lui $t0, 0x8014
    addiu $t0, $t0, 0x27f0          # poop table
    addiu $t8, $zero, 100
pf_p:
    lbu $t1, 0($t0)
    lbu $t2, 1($t0)
    bne $t1, $t7, pf_pn
    lbu $t3, 2($t0)
    addiu $t2, $t2, -50             # |(tx - 50) * 100 + 50 - x|
    sll $t1, $t2, 6
    sll $t4, $t2, 5
    addu $t1, $t1, $t4
    sll $t4, $t2, 2
    addu $t1, $t1, $t4
    addiu $t1, $t1, 50
    subu $t1, $t1, $t5
    bgez $t1, pf_ax
    nop
    subu $t1, $zero, $t1
pf_ax:
    slti $at, $t1, {RANGE1}
    beqz $at, pf_pn
    addiu $t2, $zero, 50            # |(50 - tz) * 100 - 50 - z|
    subu $t2, $t2, $t3
    sll $t1, $t2, 6
    sll $t4, $t2, 5
    addu $t1, $t1, $t4
    sll $t4, $t2, 2
    addu $t1, $t1, $t4
    addiu $t1, $t1, -50
    subu $t1, $t1, $t6
    bgez $t1, pf_az
    nop
    subu $t1, $zero, $t1
pf_az:
    slti $at, $t1, {RANGE1}
    bnez $at, pf_yes
    nop
pf_pn:
    addiu $t8, $t8, -1
    bnez $t8, pf_p
    addiu $t0, $t0, 4
pf_none:
    move $v0, $zero
pf_yes:
    jr $ra
    nop

poo_drop:
    addiu $sp, $sp, -24
    sw $ra, 16($sp)
    jal 0x800a8e34
    nop
    lhu $t0, -0x6cd2($gp)
    addiu $at, $zero, {BED_SEC}
    bne $t0, $at, pd_out
    lui $at, {MARK_HI}
    lbu $t0, {MARK_LO}($at)
    lbu $t1, -0x6d90($gp)
    nop
    bne $t0, $t1, pd_out
    addiu $t0, $zero, 1
    lui $at, {PEND_HI}
    sb $t0, {PEND_LO}($at)
pd_out:
    lw $ra, 16($sp)
    addiu $sp, $sp, 24
    jr $ra
    nop

poo_tick:
    addiu $sp, $sp, -24
    sw $ra, 16($sp)
    jal 0x800ab5b8
    nop
    lui $at, {PEND_HI}
    lbu $t0, {PEND_LO}($at)
    nop
    beqz $t0, pk_out
    nop
    lw $t0, -0x6cac($gp)            # 1: no script is running
    addiu $at, $zero, 1
    bne $t0, $at, pk_out
    nop
    lb $t0, -0x6ea7($gp)            # partner busy
    nop
    bnez $t0, pk_out
    nop
    lui $at, {PEND_HI}
    sb $zero, {PEND_LO}($at)
    lhu $t0, -0x6cd2($gp)
    addiu $at, $zero, {BED_SEC}
    bne $t0, $at, pk_out
    nop
    bal poo_find
    move $a0, $zero
    beqz $v0, pk_out
    nop
    addiu $a0, $zero, {BED_SEC}
    addiu $a1, $zero, {BED_TAG}
    jal 0x800f0740
    move $a2, $zero
    move $a0, $zero
    addiu $a1, $zero, 0xff
    move $a2, $zero
    bal poo_try
    addiu $a3, $zero, 1
pk_out:
    lw $ra, 16($sp)
    addiu $sp, $sp, 24
    jr $ra
    nop
'''

_blocks = []                                 # (section, k, prefix length, offset)


def _syms(data_at):
    s = dict(BED_SEC=BED_SEC, BED_TAG=BED_TAG, SPK_AT=SPK_AT, END_AT=END_AT,
             RET_AT=RET_AT, RET_AT1=RET_AT + 1, AUTO_SKIP=len(BED_SETUP),
             PUNIMON=PUNIMON, PUNI_X=PUNI_X, PUNI_Z=PUNI_Z, FLAG0=FLAG0, RANGE1=RANGE + 1)
    d = data(0)
    for k, off in d[1].items():
        jiji.hilo(s, k, data_at + off)
    return s


def data(_):
    """Data after the code: PEND, MARK (map of the visit Punimon's bed was used on),
    SPEC (species, 0xff), CTR (4 bytes each, 0), BLK (8 bytes each, 0)."""
    out = bytearray(4)
    offs = {'PEND': 0, 'MARK': 1, 'SPEC': 4}
    out += bytes(SPECIES) + b'\xff'
    out += bytes(-len(out) % 4)
    offs['CTR'] = len(out)
    for sec, tile, spk, skip in COUNTERS:
        out += bytes((sec, tile, spk, skip))
    out += bytes(4)
    offs['BLK'] = len(out)
    for sec, k, pre, off in _blocks:
        out += struct.pack('<BBBBHH', sec, k, pre, 0, off, 0)
    out += bytes(8)
    return bytes(out), offs


def code():
    s0 = _syms(POO_AT)
    n = len(assemble(SRC, POO_AT, s0))
    at = POO_AT + n
    s = _syms(at)
    c = assemble(SRC, POO_AT, s)
    assert len(c) == n
    return c, at


def remark(species):
    name, text = [(n, t) for s, n, t in LINES if s == species][0]
    w = textenc.wrap(text, 252)
    assert w.count('\n') < 3, (name, w)
    if species == PUNIMON:
        w = '{01:07}Punimon{01:01}\n' + w        # the bed's speaker line, as in its script
    return w


def patch_section(i, body, report):
    """Append the remark blocks of section i (see the module docstring)."""
    if i not in SECTIONS:
        return body
    body = bytearray(body)
    hdr = struct.unpack_from('<H', body, 0)[0]
    pairs = struct.unpack_from('<%dH' % ((hdr - 2) // 2), body, 2)
    tags = dict(zip(pairs[0::2], pairs[1::2]))
    for sp in SECTIONS[i]:
        k = SPECIES.index(sp)
        w = remark(sp)
        for pr in textenc.check_lines(w, 252):
            report.append('poop %d/%d: %s' % (i, sp, pr))
        msg = textenc.encode_msg(w)
        msg += bytes(len(msg) & 1)
        at = (len(body) + 3) & ~3
        pre = b''
        if i == BED_SEC and sp == PUNIMON:
            t = tags[BED_TAG]
            assert body[t:t + len(BED_SETUP)] == BED_SETUP, body[t:t + 16].hex()
            core = at + len(BED_SETUP) + len(BED_HOME) + 4
            pre = BED_SETUP + BED_HOME + struct.pack('<H', core + RET_AT - 2) + b'\x19\x00'
        core = at + len(pre)
        blk = (struct.pack('<BBH', 0x1c, 0, FLAG0 + k) + b'\x1b\x00'
               + struct.pack('<BBBBhh', 0x1a, 0, 0x16, 0, core + TXT_AT - (core + 8), 6)
               + b'\x16\x00\x00\x00' + b'\xfe\x00')
        assert len(blk) == TXT_AT and blk[RET_AT - 2] == 0x16 and blk[END_AT] == 0xfe
        body[len(body):] = bytes(at - len(body)) + pre + blk + msg
        _blocks.append((i, k, len(pre), at))
        assert len(body) < 0x10000
    return bytes(body)


def patch_exe(exe):
    import hazards
    assert _blocks, 'patch_section first'
    c, at = code()
    d, _ = data(0)
    bad = hazards.check(c, POO_AT)
    assert not bad, [hex(x) for x in bad]
    assert at + len(d) <= POO_END, hex(at + len(d) - POO_END)
    o = engine.off(POO_AT)
    n = at + len(d) - POO_AT
    assert exe[o:o + n] == bytes(n), 'poop region not free'
    exe[o:o + len(c)] = c
    exe[o + len(c):o + n] = d
    labels = {nm: POO_AT + 8 * i for i, nm in enumerate(ENTRY)}
    sites = [(NPC_CALL, 0x800f0740, 'poo_npc'), (TILE_CALL, 0x800f0740, 'poo_tile'),
             (TICK_CALL, 0x800ab5b8, 'poo_tick')] + [(a, 0x800a8e34, 'poo_drop') for a in DROP_CALLS]
    for site, old, fn in sites:
        k = engine.off(site)
        assert struct.unpack_from('<I', exe, k)[0] == 0x0c000000 | (old & 0x3ffffff) >> 2, hex(site)
        struct.pack_into('<I', exe, k, 0x0c000000 | (labels[fn] & 0x3ffffff) >> 2)
