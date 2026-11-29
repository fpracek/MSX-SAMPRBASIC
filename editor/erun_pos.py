#!/usr/bin/env python3
"""Position after F5: the cursor comes back where it was. Editor F5 test: opens a BASIC source, F5 -> saves, compiles (QBC.COM), runs, returns
to the editor; then a source with a syntax error: return with a message and the cursor on the line.
All on emulated MSX-DOS 1 (openMSX NMS-8250), no help from the PC."""
import os
import shutil
import subprocess
import sys

import etest
from etest import Scenario, check, load, BUILD, SJASM, OPENMSX, MACHINE
import ecom

HERE = etest.HERE
ONMSX = os.path.join(HERE, '..', 'onmsx')
DISK = ecom.DISK
CRLF = chr(13) + chr(10)
BS = chr(92)


def main():
    ecom.prepare_disk()
    syms = ecom.assemble_com()
    r = subprocess.run([SJASM, '--sym=build/qbc.sym', 'qbc.asm'], cwd=ONMSX, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout, r.stderr)
        sys.exit(2)
    shutil.copy(os.path.join(ONMSX, 'build', 'qbc.com'), os.path.join(DISK, 'QBC.COM'))
    shutil.copy(os.path.join(ONMSX, 'build', 'rt.bin'), os.path.join(DISK, 'RT.BIN'))
    shutil.copy(os.path.join(HERE, 'ed.com'), os.path.join(DISK, 'SAMPRBAS.COM'))
    lines = ['PRINT %d' % i for i in range(1, 41)]
    open(os.path.join(DISK, 'POS.SPB'), 'wb').write((CRLF.join(lines) + CRLF).encode())
    sc = Scenario(syms)
    sc.t = 20.0
    sc.text('SAMPRBAS POS.SPB' + BS + 'r', 30.0)
    sc.tap(8, 0x40, 24, 0.4)                         # down x24 -> row 25
    sc.tap(8, 0x80, 3, 0.4)                          # right x3 -> column 3
    sc.dump('p0_moved')
    sc.tap(7, 0x02, 1, 0.5)                          # F5
    sc.t += 70.0
    sc.do('set ::nopatch 1', 0.1)
    sc.dump('p1_ran')
    sc.tap(8, 0x01, 1, 0.5)                          # the program ends and reloads the editor
    sc.t += 30.0
    sc.do('unset ::nopatch', 0.1)
    sc.dump('p2_back')
    sc.tap(8, 0x40, 2, 0.4)                          # down x2 -> row 27
    sc.tap(7, 0x02, 1, 0.5)                          # F5 (unchanged: relaunch of POS.COM)
    sc.t += 14.0
    sc.do('set ::nopatch 1', 0.1)
    sc.tap(8, 0x01, 1, 0.5)
    sc.t += 30.0
    sc.do('unset ::nopatch', 0.1)
    sc.dump('p3_back2')
    sc.t += 1.0

    tcl = os.path.join(BUILD, 'erun_pos.tcl')
    open(tcl, 'w').write(sc.script())
    for f in os.listdir(BUILD):
        if f.startswith('r') and f[1:2].isdigit() and f.endswith('.txt'):
            os.remove(os.path.join(BUILD, f))
    subprocess.run([OPENMSX, '-machine', MACHINE, '-diska', DISK, '-script', tcl], timeout=1500)

    print('--- p0 cursor moved')
    rows, vs, bl = load('p0_moved')
    check(vs['curline'] == 25 and vs['wantcol'] == 3, f"curline={vs['curline']} wantcol={vs['wantcol']}")
    print('--- p2 back from the run: the cursor is where it was')
    rows, vs, bl = load('p2_back')
    check(vs['curline'] == 25 and vs['wantcol'] == 3, f"curline={vs['curline']} wantcol={vs['wantcol']} topline={vs['topline']}")
    check(vs['topline'] > 1 and vs['topline'] <= 25, f"the row is visible: topline={vs['topline']}")
    print('--- p3 after a relaunch without compiling')
    rows, vs, bl = load('p3_back2')
    check(vs['curline'] == 27 and vs['wantcol'] == 3, f"curline={vs['curline']} wantcol={vs['wantcol']}")
    print('FALLITI: %d' % etest.FAILS)
    sys.exit(1 if etest.FAILS else 0)


if __name__ == '__main__':
    main()
