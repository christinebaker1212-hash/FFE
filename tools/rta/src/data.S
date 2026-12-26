    .section .rodata
    .syntax unified
    .balign 4
    .global STR_OFF, STR_DATA, FONT_ADV, FONT_ROW, NIB
STR_OFF:  .incbin "str_off.bin"
NIB:      .incbin "nib.bin"
FONT_ADV: .incbin "font_adv.bin"
FONT_ROW: .incbin "font_row.bin"
STR_DATA: .incbin "str_data.bin"
    .balign 4
