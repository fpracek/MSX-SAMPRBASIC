; ---------------------------------------------------------------- VRAM viewer (M command)
; The program's VRAM (not the debugger's own text screen: the 960 bytes of the name table and the 512 of the glyphs
; that the debugger overwrote are shown from the saved copy), 16 rows of 8 bytes, navigable by address.
; Keys: UP/DOWN one row, LEFT/RIGHT one page (128 bytes), G address (hex), N P C A S = jump to the name / pattern /
; color / sprite attribute / sprite pattern table computed from the VDP registers the program had set, Q M ESC back.
D_MA    equ 112                 ; word + byte: address of the first row (bit 16 in the byte)
D_MI    equ 115                 ; word + byte: address being typed with G

dbg_hexn:                       ; A (0-15) -> hex digit at (DE), DE advances
        and 0Fh
        add a,'0'
        cp '9'+1
        jr c,.d
        add a,7
.d:     ld (de),a
        inc de
        ret

dbg_hex8:                       ; A -> 2 hex digits at (DE)
        push af
        rrca
        rrca
        rrca
        rrca
        call dbg_hexn
        pop af
        jr dbg_hexn

dbg_hexa:                       ; C:HL = 17-bit address -> 5 hex digits at (DE)
        ld a,c
        call dbg_hexn
        ld a,h
        call dbg_hex8
        ld a,l
        jr dbg_hex8

dbg_mmask:                      ; C:HL = address -> masked to the VRAM of the machine (16 KB MSX1, 128 KB MSX2)
        ld a,c
        and 1
        ld c,a
        ld a,(M2FLAG)
        or a
        ret nz
        ld c,0
        ld a,h
        and 3Fh
        ld h,a
        ret

dbg_vbyte:                      ; C:HL = address -> A = the program's VRAM byte; preserves BC, DE, HL
        push bc
        push de
        push hl
        ld a,c
        or a
        jr nz,.live
        ld a,h
        cp 3
        jr c,.nt                ; 0000h-02FFh: name table (saved)
        jr nz,.t2
        ld a,l
        cp 0C0h
        jr c,.nt                ; 0300h-03BFh
        jr .live
.t2:    cp 9
        jr c,.live
        cp 0Bh
        jr nc,.live
        ld de,960-0900h         ; 0900h-0AFFh: glyphs (saved after the name table)
        jr .sv
.nt:    ld de,0
.sv:    add hl,de
        ld de,(DBGP)
        add hl,de
        ld de,D_BUF
        add hl,de
        ld a,(hl)
        jr .out
.live:  ld a,h                  ; R#14 = bit 16-14, address bits 13-0
        rlca
        rlca
        and 3
        ld b,a
        ld a,c
        add a,a
        add a,a
        or b
        di
        out (VDPC),a
        ld a,8Eh
        out (VDPC),a
        ld a,l
        out (VDPC),a
        ld a,h
        and 3Fh
        out (VDPC),a
        ei
        ex (sp),hl              ; the VDP needs time to fetch the byte (as RDVRM in the BIOS)
        ex (sp),hl
        in a,(VDPD)
.out:   pop hl
        pop de
        pop bc
        ret

dbg_dash:                       ; A = row: line of dashes
        push af
        ld hl,(DBGP)
        ld de,D_LBUF
        add hl,de
        ld b,40
        ld a,'-'
.f:     ld (hl),a
        inc hl
        djnz .f
        pop af
        jp dbg_row

dbg_mreg8:                      ; HL = 8 registers, DE = text -> "hh hh ..."; HL and DE advance
        ld b,8
.r:     ld a,(hl)
        inc hl
        call dbg_hex8
        ld a,' '
        ld (de),a
        inc de
        djnz .r
        ret

dbg_mdraw:
        call dbg_lclr
        ld hl,t_mv
        call dbg_cat
        ld ix,(DBGP)
        ld c,(ix+D_MA+2)
        ld l,(ix+D_MA)
        ld h,(ix+D_MA+1)
        call dbg_hexa
        ld a,'-'
        ld (de),a
        inc de
        ld a,l
        add a,127
        ld l,a
        jr nc,.e
        inc h
        jr nz,.e
        inc c
.e:     call dbg_mmask
        call dbg_hexa
        xor a
        call dbg_row
        ld a,1
        call dbg_dash
        ld b,0
.row:   push bc
        call dbg_lclr
        pop bc
        push bc
        ld ix,(DBGP)
        ld a,b
        add a,a
        add a,a
        add a,a
        ld l,(ix+D_MA)
        ld h,(ix+D_MA+1)
        ld c,(ix+D_MA+2)
        add a,l
        ld l,a
        jr nc,.nc
        inc h
        jr nz,.nc
        inc c
.nc:    call dbg_mmask
        call dbg_hexa
        ld a,':'
        ld (de),a
        inc de
        inc de
        push hl
        push bc
        ld b,8
.hx:    call dbg_vbyte
        call dbg_hex8
        ld a,' '
        ld (de),a
        inc de
        inc l
        djnz .hx
        pop bc
        pop hl
        ld b,8
.as:    call dbg_vbyte
        cp 32
        jr c,.dot
        cp 96
        jr c,.ok
.dot:   ld a,'.'
.ok:    ld (de),a
        inc de
        inc l
        djnz .as
        pop bc
        push bc
        ld a,b
        add a,2
        call dbg_row
        pop bc
        inc b
        ld a,b
        cp 16
        jr nz,.row
        ld a,18
        call dbg_dash
        call dbg_lclr
        ld hl,t_mr1
        call dbg_cat
        ld ix,(DBGP)
        push ix
        pop hl
        ld bc,D_REGS
        add hl,bc
        call dbg_mreg8
        push hl
        ld a,19
        call dbg_row
        call dbg_lclr
        ld a,(M2FLAG)
        or a
        jr z,.m1
        ld hl,t_mr2
        call dbg_cat
        pop hl
        call dbg_mreg8
        jr .m2
.m1:    pop hl
.m2:    ld a,20
        call dbg_row
        call dbg_lclr
        ld a,21
        call dbg_row
        call dbg_lclr
        ld hl,t_mh1
        call dbg_cat
        ld a,22
        call dbg_row
        call dbg_lclr
        ld hl,t_mh2
        call dbg_cat
        ld a,23
        jp dbg_row

dbg_madd:                       ; DE = signed delta: first-row address += DE (IX = DBGP)
        ld l,(ix+D_MA)
        ld h,(ix+D_MA+1)
        ld a,(ix+D_MA+2)
        add hl,de
        bit 7,d
        jr z,.p
        jr c,.s                 ; negative delta, no borrow
        xor 1
        jr .s
.p:     jr nc,.s
        xor 1                   ; carry into bit 16
.s:     ld c,a
        call dbg_mmask
        ld (ix+D_MA),l
        ld (ix+D_MA+1),h
        ld (ix+D_MA+2),c
        ret

dbg_mshl:                       ; A << B -> C:HL
        ld l,a
        ld h,0
        ld c,0
        inc b
        jr .e
.l:     add hl,hl
        rl c
.e:     djnz .l
        ret

dbg_mtab:                       ; A = N P C A S -> C:HL = address of the table, from the registers the program had set
        ld ix,(DBGP)
        ld b,a
        ld a,(SCRREAL)
        ld d,a                  ; D = SCREEN mode
        ld a,b
        cp 'N'
        jr z,.nm
        cp 'P'
        jr z,.pt
        cp 'C'
        jr z,.cl
        cp 'A'
        jr z,.at
        ld a,(ix+D_REGS+6)      ; S: (R#6 and 7) << 11
        and 7
        ld b,11
        jr dbg_mshl
.nm:    ld a,d
        cp 5
        ld a,(ix+D_REGS+2)
        ld b,10
        jr nc,.n2
        and 0Fh                 ; screens 0-4: (R#2 and 0Fh) << 10
        jr dbg_mshl
.n2:    ld e,a
        ld a,d
        cp 7
        ld a,e
        jr nc,.n3
        and 60h                 ; screens 5, 6: (R#2 and 60h) << 10
        jr dbg_mshl
.n3:    and 20h                 ; screens 7 and up: (R#2 and 20h) << 11
        ld b,11
        jr dbg_mshl
.pt:    ld a,(ix+D_REGS+4)      ; (R#4 and 7) << 11 (screens 2 and 4: and 4)
        and 7
        ld e,a
        ld a,d
        cp 2
        jr z,.p2
        cp 4
        jr nz,.p3
.p2:    ld a,e
        and 4
        ld e,a
.p3:    ld a,e
        ld b,11
        jr dbg_mshl
.cl:    ld a,(ix+D_REGS+3)      ; screen 1: R#3 << 6, screens 2 and 4: (R#3 and 80h) << 6
        ld b,6
        dec d
        jr z,dbg_mshl
        and 80h
        jr dbg_mshl
.at:    ld a,d
        cp 4
        ld a,(ix+D_REGS+5)
        jr c,.a1
        and 0FCh
        jr .a2
.a1:    and 7Fh
.a2:    ld b,7
        call dbg_mshl
        ld a,(M2FLAG)
        or a
        ret z
        ld a,(ix+D_REGS+11)     ; R#11 bits 1-0 -> address bits 16-15
        and 3
        ld e,a
        and 1
        rrca
        or h
        ld h,a
        ld a,e
        rrca
        and 1
        or c
        ld c,a
        ret

dbg_mgoto:                      ; -> C:HL = address typed in hexadecimal
        ld ix,(DBGP)
        xor a
        ld (ix+D_MI),a
        ld (ix+D_MI+1),a
        ld (ix+D_MI+2),a
.show:  call dbg_lclr
        ld hl,t_mgo
        call dbg_cat
        ld ix,(DBGP)
        ld c,(ix+D_MI+2)
        ld l,(ix+D_MI)
        ld h,(ix+D_MI+1)
        call dbg_hexa
        ld a,21
        call dbg_row
.k:     call dbg_key
        cp 13
        jr z,.done
        cp 8
        jr z,.bs
        cp 127
        jr z,.bs
        cp '0'
        jr c,.k
        cp '9'+1
        jr c,.dg
        cp 'A'
        jr c,.k
        cp 'F'+1
        jr nc,.k
        sub 7
.dg:    sub '0'
        ld d,a
        ld ix,(DBGP)
        ld c,(ix+D_MI+2)
        ld l,(ix+D_MI)
        ld h,(ix+D_MI+1)
        ld b,4
.sh:    add hl,hl
        rl c
        djnz .sh
        ld a,l
        or d
        ld l,a
        ld a,c
        and 0Fh
        ld c,a
        jr .st
.bs:    ld ix,(DBGP)
        ld c,(ix+D_MI+2)
        ld l,(ix+D_MI)
        ld h,(ix+D_MI+1)
        ld b,4
.sr:    srl c
        rr h
        rr l
        djnz .sr
.st:    ld (ix+D_MI),l
        ld (ix+D_MI+1),h
        ld (ix+D_MI+2),c
        jp .show
.done:  ld ix,(DBGP)
        ld c,(ix+D_MI+2)
        ld l,(ix+D_MI)
        ld h,(ix+D_MI+1)
        ret

dbg_mview:
        call dbg_mdraw
.k:     call dbg_key
        ld ix,(DBGP)
        cp 'Q'
        ret z
        cp 'M'
        ret z
        cp 27
        ret z
        ld de,-8
        cp 30
        jr z,.mv
        ld de,8
        cp 31
        jr z,.mv
        ld de,-128
        cp 29
        jr z,.mv
        ld de,128
        cp 28
        jr z,.mv
        cp 'G'
        jr z,.go
        cp 'N'
        jr z,.t
        cp 'P'
        jr z,.t
        cp 'C'
        jr z,.t
        cp 'A'
        jr z,.t
        cp 'S'
        jr nz,.k
.t:     call dbg_mtab
        jr .set
.go:    call dbg_mgoto
.set:   call dbg_mmask
        ld ix,(DBGP)
        ld a,l
        and 0F8h
        ld (ix+D_MA),a
        ld (ix+D_MA+1),h
        ld (ix+D_MA+2),c
        jp dbg_mview
.mv:    call dbg_madd
        jp dbg_mview

t_mv:    db "VRAM ",0
t_mr1:   db "R0-7  ",0
t_mr2:   db "R8-15 ",0
t_mgo:   db "ADDRESS (HEX)? ",0
t_mh1:   db "UP/DN=ROW LT/RT=PAGE G=GOTO",0
t_mh2:   db "N=NAME P=PAT C=COL A=SPR S=SPT Q=BACK",0
