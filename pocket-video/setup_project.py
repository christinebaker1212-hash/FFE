#!/usr/bin/env python3
"""Make a Quartus project from Analogue's core template with the player wired in.

    git clone https://github.com/open-fpga/core-template
    python3 setup_project.py core-template          -> project/ap_core.qpf

The template is Analogue's code under its own licence, so it is not kept in this repo.
"""
import os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'project')


def cut(text, start, end, new=''):
    """Replace from the line starting with `start` up to the line starting with `end`."""
    a = re.search('^' + re.escape(start), text, re.M)
    b = a and re.compile('^' + re.escape(end), re.M).search(text, a.end())
    if not b:
        sys.exit(f'the template has changed: cannot find "{start}" ... "{end}"')
    return text[:a.start()] + new + text[b.start():]


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if os.path.exists(OUT):
        sys.exit(f'{OUT} already exists; move or delete it first')
    shutil.copytree(os.path.join(sys.argv[1], 'src', 'fpga'), OUT, ignore=shutil.ignore_patterns('output_files'))

    path = os.path.join(OUT, 'core', 'core_top.v')
    top = open(path, encoding='utf-8').read()
    top = re.sub(r'output(\s+)reg(\s+\[31:0\]\s+bridge_rd_data)', r'output\1wire\2', top)
    top = cut(top, 'assign sram_a = ', 'assign dbg_tx')                     # idle SRAM pins
    top = cut(top, '// for bridge write data', '    wire    clk_core_12288;')  # example logic
    wiring = open(os.path.join(HERE, 'rtl', 'core_top_wiring.vh'), encoding='utf-8').read()
    end = top.rindex('endmodule')
    open(path, 'w', encoding='utf-8').write(top[:end] + wiring + '\n' + top[end:])

    path = os.path.join(OUT, 'ap_core.qsf')
    qsf = open(path, encoding='utf-8').read()
    rtl = sorted(f for f in os.listdir(os.path.join(HERE, 'rtl')) if f.endswith('.sv'))
    lines = ''.join(f'set_global_assignment -name SYSTEMVERILOG_FILE ../rtl/{f}\n' for f in rtl)
    old = 'set_global_assignment -name VERILOG_FILE core/core_bridge_cmd.v\n'
    if old not in qsf:
        sys.exit('the template has changed: core_bridge_cmd.v is not in ap_core.qsf')
    qsf = qsf.replace(old, lines)
    qsf = re.sub(r'.*(ENABLE_SIGNALTAP|USE_SIGNALTAP_FILE|SIGNALTAP_FILE).*\n', '', qsf)
    open(path, 'w', encoding='utf-8').write(qsf)
    print(f'{OUT}/ap_core.qpf is ready to compile')


if __name__ == '__main__':
    main()
