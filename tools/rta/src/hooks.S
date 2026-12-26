@ entry points for code patched into the game (see hooks.py)
    .syntax unified
    .cpu arm7tdmi
    .thumb
    .text
@ 0x08041c68: message box object, r0 = task, r1 = message
    .thumb_func
    .global msgbox_init
msgbox_init:
    push {r4, r5, r6, r7, lr}
    movs r7, r0
    movs r6, r1
    adds r0, r1, #2
    bl finish
    movs r0, #212
    lsls r0, r0, #1
    ldr r3, =0x0800f154|1
    bl r3_call
    movs r5, r0
    ldr r3, =0x08041c78|1
    .thumb_func
r3_call:
    bx r3
    .pool
