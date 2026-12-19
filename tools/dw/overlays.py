"""Overlay files: load addresses and code/data views."""
import struct, os
OVL = ['BTL_REL.BIN', 'DGET_REL.BIN', 'DOO2_REL.BIN', 'DOOA_REL.BIN', 'EAB_REL.BIN', 'ENDI_REL.BIN',
       'EVL_REL.BIN', 'FISH_REL.BIN', 'KAR_REL.BIN', 'MOV_REL.BIN', 'MURD_REL.BIN', 'SHOP_REL.BIN',
       'STD_REL.BIN', 'TRN_REL.BIN', 'TRN2_REL.BIN', 'VS_REL.BIN']

def base_of(data):
    """Address of file offset 0 once loaded."""
    if data[:4] == b'MWo1':
        return struct.unpack_from('<I', data, 8)[0]
    return 0x80052ae0          # BTL/STD/VS: TIM then code, loaded whole at 0x80052ae0
