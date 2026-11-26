; LIBX.OVL / LIBXR.OVL / LIBXB.OVL: library routines of the compiler (MIN MAX MULDIV SIN UCASE$ ... events), loaded on demand from the tools folder.
; One file for each target because the routines call the runtime at fixed addresses: LIBX.OVL (.COM), LIBXR.OVL (cartridges, -DROMMODE), LIBXB.OVL (BIN, -DBINMODE).
; Format: 17 words with the offset of each routine from the start of the file, then the routines [length][code] (see libx.asm).
        INCLUDE "rtabi.inc"
ovl_start:
        dw lb_min - ovl_start, lb_max - ovl_start, lb_muldiv - ovl_start, lb_sin - ovl_start
        dw lb_ucase - ovl_start, lb_lcase - ovl_start, lb_ltrim - ovl_start, lb_rtrim - ovl_start
        dw lb_sqr - ovl_start, lb_bit - ovl_start, lb_rol - ovl_start, lb_ror - ovl_start
        dw lb_bin - ovl_start, lb_oct - ovl_start, lb_inpt - ovl_start, lb_evt - ovl_start, lb_evreg - ovl_start
        INCLUDE "libx.asm"
