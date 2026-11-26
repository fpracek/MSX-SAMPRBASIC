; Library routines emitted into the program on first use (once per segment): MIN MAX MULDIV SIN UCASE$ LCASE$ LTRIM$ RTRIM$.
; Each blob is [length][code]; the code is position independent (only JR/DJNZ inside, absolute CALL/JP only to the runtime),
; it receives the arguments like a BASIC routine: all the arguments but the last on the stack, the last one in HL, result in HL.
; The compiler copies the bytes where it needs them (lib_call in qbc.asm); IX is never touched (frame of the SUB/FUNCTION).

; MIN(a, b): signed
lb_min:         db lb_min_e - lb_min_s
lb_min_s:
        pop bc                  ; return address
        pop de                  ; a  (HL = b)
        push hl
        push de
        ld a,h                  ; flipping the sign bits makes the unsigned comparison signed
        xor 80h
        ld h,a
        ld a,d
        xor 80h
        ld d,a
        or a
        sbc hl,de               ; carry = b < a
        pop de                  ; a
        pop hl                  ; b
        jr c,.r
        ex de,hl
.r:     push bc
        ret
lb_min_e:

; MAX(a, b): signed
lb_max:         db lb_max_e - lb_max_s
lb_max_s:
        pop bc
        pop de
        push hl
        push de
        ld a,h
        xor 80h
        ld h,a
        ld a,d
        xor 80h
        ld d,a
        or a
        sbc hl,de               ; carry = b < a
        pop de
        pop hl
        jr nc,.r
        ex de,hl
.r:     push bc
        ret
lb_max_e:

; MULDIV(a, b, c) = a * b / c with a 32-bit intermediate product (truncated toward zero; c = 0 gives 0)
lb_muldiv:      db lb_muldiv_e - lb_muldiv_s
lb_muldiv_s:
        pop iy                  ; return address
        pop de                  ; b
        pop bc                  ; a   (HL = c)
        ld a,h
        xor d
        xor b                   ; bit 7 = sign of the result
        push af
        bit 7,h
        jr z,.c
        xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
.c:     bit 7,d
        jr z,.b
        xor a
        sub e
        ld e,a
        sbc a,a
        sub d
        ld d,a
.b:     bit 7,b
        jr z,.a
        xor a
        sub c
        ld c,a
        sbc a,a
        sub b
        ld b,a
.a:     push hl                 ; |c|
        ld hl,0
        ld a,16
.m:     add hl,hl               ; DE:HL = |a| * |b|
        rl e
        rl d
        jr nc,.m2
        add hl,bc
        jr nc,.m2
        inc de
.m2:    dec a
        jr nz,.m
        pop bc                  ; |c|
        ld a,b
        or c
        jr z,.z
        ld a,16
.d:     add hl,hl               ; DE:HL / BC -> HL
        ex de,hl
        adc hl,hl
        jr c,.s
        or a
        sbc hl,bc
        jr nc,.q
        add hl,bc
        jr .n
.s:     or a
        sbc hl,bc
.q:     inc de
.n:     ex de,hl
        dec a
        jr nz,.d
        jr .r
.z:     ld hl,0
.r:     pop af
        bit 7,a
        jr z,.p
        xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
.p:     jp (iy)
lb_muldiv_e:

; SIN(angle): angle in 256ths of a turn (taken modulo 256), result 127 * sin: -127..127. COS(x) is SIN(x + 64): the compiler adds the 64.
lb_sin:         db lb_sin_e - lb_sin_s
lb_sin_s:
        ld a,l
        ld c,a
        and 3Fh
        bit 6,c
        jr z,.i
        ld b,a
        ld a,64
        sub b                   ; second and fourth quadrant: mirrored
.i:     ld e,a
        ld d,0
        call RT_GETPC           ; HL = address of the next instruction
.g:     add hl,de
        ld de,lb_sin_tab - .g
        add hl,de
        ld l,(hl)
        ld h,0
        bit 7,c
        ret z
        xor a
        sub l
        ld l,a
        sbc a,a
        ld h,a                  ; -value (value is 0-127)
        ret
lb_sin_tab:
        db 0,3,6,9,12,16,19,22,25,28,31,34,37,40,43,46,49,51,54,57,60,63,65,68,71,73,76,78,81,83,85,88,90
        db 92,94,96,98,100,102,104,106,107,109,111,112,113,115,116,117,118,120,121,122,122,123,124,125,125
        db 126,126,126,127,127,127,127
lb_sin_e:

; UCASE$(s$)
lb_ucase:       db lb_ucase_e - lb_ucase_s
lb_ucase_s:
        call RT_SDUP            ; temporary copy (the empty string comes back as it is)
        ld a,(hl)
        or a
        ret z
        push hl
        ld b,a
.l:     inc hl
        ld a,(hl)
        cp 'a'
        jr c,.n
        cp 'z'+1
        jr nc,.n
        sub 32
        ld (hl),a
.n:     djnz .l
        pop hl
        ret
lb_ucase_e:

; LCASE$(s$)
lb_lcase:       db lb_lcase_e - lb_lcase_s
lb_lcase_s:
        call RT_SDUP
        ld a,(hl)
        or a
        ret z
        push hl
        ld b,a
.l:     inc hl
        ld a,(hl)
        cp 'A'
        jr c,.n
        cp 'Z'+1
        jr nc,.n
        add a,32
        ld (hl),a
.n:     djnz .l
        pop hl
        ret
lb_lcase_e:

; LTRIM$(s$): without the leading spaces
lb_ltrim:       db lb_ltrim_e - lb_ltrim_s
lb_ltrim_s:
        ld a,(hl)
        or a
        ret z
        ld b,a                  ; length
        ld c,0                  ; leading spaces
        ld d,h
        ld e,l                  ; DE = string
.l:     inc hl
        ld a,(hl)
        cp ' '
        jr nz,.d
        inc c
        djnz .l
.d:     ld a,(de)
        sub c
        ld l,a
        ld h,0
        jp RT_RIGHT             ; the last (length - spaces) characters
lb_ltrim_e:

; RTRIM$(s$): without the trailing spaces
lb_rtrim:       db lb_rtrim_e - lb_rtrim_s
lb_rtrim_s:
        ld a,(hl)
        or a
        ret z
        ld c,a                  ; length
        ld d,h
        ld e,l                  ; DE = string
        ld b,0
        add hl,bc               ; HL = last character
.l:     ld a,(hl)
        cp ' '
        jr nz,.d
        dec hl
        dec c
        jr nz,.l
.d:     ld l,c
        ld h,0
        jp RT_LEFT              ; the first (length - spaces) characters
lb_rtrim_e:

; SQR(n): integer square root (a negative value gives 0)
lb_sqr:         db lb_sqr_e - lb_sqr_s
lb_sqr_s:
        bit 7,h
        jr z,.p
        ld hl,0
        ret
.p:     ex de,hl                ; DE = n
        ld hl,0                 ; root
        ld bc,4000h             ; the highest power of four
.s:     ld a,e
        sub c
        ld a,d
        sbc a,b                 ; carry: n < one
        jr nc,.l
        srl b
        rr c
        srl b
        rr c
        ld a,b
        or c
        jr nz,.s
        ret                     ; n = 0
.l:     push hl
        add hl,bc               ; root + one
        ld a,e
        sub l
        ld a,d
        sbc a,h                 ; carry: n < root + one
        jr c,.n
        ld a,e
        sub l
        ld e,a
        ld a,d
        sbc a,h
        ld d,a
        pop hl
        srl h
        rr l
        add hl,bc
        jr .z
.n:     pop hl
        srl h
        rr l
.z:     srl b
        rr c
        srl b
        rr c
        ld a,b
        or c
        jr nz,.l
        ret
lb_sqr_e:

; BIT(n, b): bit b (0-15, taken modulo 16) of n: 0 or 1
lb_bit:         db lb_bit_e - lb_bit_s
lb_bit_s:
        pop bc
        pop de
        ld a,l
        and 15
        jr z,.z
.l:     srl d
        rr e
        dec a
        jr nz,.l
.z:     ld a,e
        and 1
        ld l,a
        ld h,0
        push bc
        ret
lb_bit_e:

; ROL(n, k) / ROR(n, k): 16-bit rotation by k places (modulo 16)
lb_rol:         db lb_rol_e - lb_rol_s
lb_rol_s:
        pop bc
        pop de
        ld a,l
        and 15
        jr z,.d
.l:     sla e
        rl d
        jr nc,.n
        set 0,e
.n:     dec a
        jr nz,.l
.d:     ex de,hl
        push bc
        ret
lb_rol_e:

lb_ror:         db lb_ror_e - lb_ror_s
lb_ror_s:
        pop bc
        pop de
        ld a,l
        and 15
        jr z,.d
.l:     srl d
        rr e
        jr nc,.n
        set 7,d
.n:     dec a
        jr nz,.l
.d:     ex de,hl
        push bc
        ret
lb_ror_e:

; BIN$(n) / OCT$(n): text of the 16-bit value in base 2 / 8, without leading zeros
lb_bin:         db lb_bin_e - lb_bin_s
lb_bin_s:
        push hl
        ld c,0
.c:     inc c
        srl h
        rr l
        ld a,h
        or l
        jr nz,.c
        push bc
        ld e,c
        ld d,0
        ld hl,'0'
        call RT_STRING          ; HL = string of C zeros
        pop bc
        pop de                  ; value
        push hl
        ld b,0
        add hl,bc               ; last digit
.f:     ld a,e
        and 1
        add a,'0'
        ld (hl),a
        dec hl
        srl d
        rr e
        dec c
        jr nz,.f
        pop hl
        ret
lb_bin_e:

lb_oct:         db lb_oct_e - lb_oct_s
lb_oct_s:
        push hl
        ld c,0
.c:     inc c
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        ld a,h
        or l
        jr nz,.c
        push bc
        ld e,c
        ld d,0
        ld hl,'0'
        call RT_STRING
        pop bc
        pop de
        push hl
        ld b,0
        add hl,bc
.f:     ld a,e
        and 7
        add a,'0'
        ld (hl),a
        dec hl
        srl d
        rr e
        srl d
        rr e
        srl d
        rr e
        dec c
        jr nz,.f
        pop hl
        ret
lb_oct_e:

; INPUT$(n): waits for n keys (no echo) and returns them
lb_inpt:        db lb_inpt_e - lb_inpt_s
lb_inpt_s:
        ld a,h
        or a
        jr z,.o
        ld l,255
.o:     ld a,l
        or a
        jr nz,.k
        ld hl,RT_EMPTY
        ret
.k:     ld e,a
        ld d,0
        ld hl,' '
        call RT_STRING          ; n spaces
        push hl
        ld b,(hl)
        inc hl
.l:     push bc
        push hl
.w:     call RT_INKEY           ; "" until a key is pressed
        ld a,(hl)
        or a
        jr z,.w
        inc hl
        ld a,(hl)
        pop hl
        ld (hl),a
        inc hl
        pop bc
        djnz .l
        pop hl
        ret
lb_inpt_e:

; Events (ON STRIG / ON KEY / ON SPRITE): the records [next w][type][parameter][state][thunk w][linked] are in the data area;
; lb_evreg links one into the list (once), lb_evt is called by RT_POLL with DE = first record and calls the thunk of each event that has just happened.
lb_evreg:       db lb_evreg_e - lb_evreg_s
lb_evreg_s:
        ld (IEVR),de
        push hl
        ld bc,7
        add hl,bc
        ld a,(hl)
        or a
        jr nz,.d
        inc (hl)
        pop hl
        ld bc,(IEVT)
        ld (hl),c
        inc hl
        ld (hl),b
        dec hl
        ld (IEVT),hl
        ret
.d:     pop hl
        ret
lb_evreg_e:

lb_evt:         db lb_evt_e - lb_evt_s
lb_evt_s:
        ex de,hl
.rec:   ld e,(hl)
        inc hl
        ld d,(hl)               ; DE = next record
        inc hl
        push de
        ld a,(hl)               ; type: 1 STRIG, 2 SPRITE, 3 KEY
        inc hl
        ld c,(hl)               ; parameter
        inc hl
        push hl                 ; &state
        cp 2
        jr z,.sp
        jr nc,.ky
        ld l,c                  ; STRIG(device)
        ld h,0
        call RT_STRIG
        ld a,l
        jr .go
.sp:    ld hl,0F3E7h            ; STATFL: sprite collision flag of the VDP status
        ld a,(hl)
        and 20h
        res 5,(hl)
        jr .go
.ky:    ld a,c                  ; keyboard matrix: row * 16 + bit
        rrca
        rrca
        rrca
        rrca
        and 0Fh
        ld b,a
        ld a,c
        and 7
        ld c,a
        di
        in a,(0AAh)
        and 0F0h
        or b
        out (0AAh),a
        in a,(0A9h)
        ei
        ld b,c
        inc b
.sh:    rrca
        djnz .sh
        ld a,0
        jr c,.go                ; bit = 1: key released
        dec a
.go:    pop hl
        or a
        jr z,.up
        ld a,(hl)
        or a
        jr nz,.nx               ; it was already down
        ld (hl),1
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)               ; DE = thunk
        ld a,1
        ld (IBUSY),a
        call RT_GETPC           ; position independent call of the thunk: the return address is computed
.g:     ld bc,.k - .g
        add hl,bc
        push hl
        push de
        ret
.k:     xor a
        ld (IBUSY),a
        jr .nx
.up:    ld (hl),a
.nx:    pop hl
        ld a,h
        or l
        jr nz,.rec
        ret
lb_evt_e:
