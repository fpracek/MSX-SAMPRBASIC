; ON INTERVAL n CALL sub (polled at loop ends and in SLEEP, JIFFY based: works everywhere)
; ON INTERVAL n ISR sub  (called from the H.TIMI hook: cartridges and BIN only)
; INTERVAL ON / INTERVAL OFF
; State (RTRAM): IEN enabled, IBUSY handler running, IMODE 0 = polled / 1 = interrupt, IPER period (frames),
; INEXT next JIFFY (polled) or frame countdown (interrupt), ITHK address of the thunk compiled by ON INTERVAL, IHK hook installed, IOLD saved hook

rt_onint:                   ; HL = period in frames, DE = thunk
        ld a,h
        or l
        jr nz,.k
        inc hl
.k:     ld (IPER),hl
        ld (ITHK),de
        xor a
        ld (IMODE),a
        ret

rt_onisr:                   ; HL = period in frames, DE = thunk
        call rt_onint
        ld a,1
        ld (IMODE),a
        ld a,(IHK)
        or a
        ret nz
        di
        ld hl,0FD9Fh            ; H.TIMI: 5 bytes
        ld de,IOLD
        ld bc,5
        ldir
        ld a,0C3h
        ld (0FD9Fh),a
        ld hl,rt_isr
        ld (0FDA0h),hl
        ld a,1
        ld (IHK),a
        ei
        ret

rt_inten:                   ; A = 1 (INTERVAL ON) or 0 (INTERVAL OFF)
        ld (IEN),a
        or a
        ret z
        ld hl,(IPER)
        ld a,(IMODE)
        or a
        jr nz,.s
        ld de,(JIFFY)
        add hl,de
.s:     ld (INEXT),hl
        ret

rt_intoff:                  ; end of the program: interrupt hook restored, handler disabled
        xor a
        ld (IEN),a
        ld a,(IHK)
        or a
        ret z
        di
        ld hl,IOLD
        ld de,0FD9Fh
        ld bc,5
        ldir
        xor a
        ld (IHK),a
        ei
        ret

rt_getpc:                   ; HL = address after the call that got here, then goes on there
        pop hl
        jp (hl)

rt_poll:                    ; called at loop ends: runs the event routine and the handler of ON INTERVAL when their time has come (all registers kept)
        push af
        ld a,(IEVR+1)
        or a
        jr z,.ne
        ld a,(IBUSY)
        or a
        jr nz,.ne
        push hl
        push de
        push bc
        push ix
        ld de,(IEVT)
        ld hl,(IEVR)
        call .jp
        pop ix
        pop bc
        pop de
        pop hl
.ne:    ld a,(IEN)
        or a
        jr z,.o
        ld a,(IMODE)
        or a
        jr nz,.o
        ld a,(IBUSY)
        or a
        jr nz,.o
        push hl
        push de
        ld hl,(JIFFY)
        ld de,(INEXT)
        or a
        sbc hl,de
        jp m,.no                ; not yet (signed difference: JIFFY wraps every 18 minutes)
        ld hl,(INEXT)
        ld de,(IPER)
        add hl,de
        ld (INEXT),hl
        ld de,(JIFFY)
        or a
        sbc hl,de               ; still late after one period: do not catch up, restart from now
        jp m,.rs
        ld a,h
        or l
        jr nz,.go
.rs:    ld hl,(JIFFY)
        ld de,(IPER)
        add hl,de
        ld (INEXT),hl
.go:    push bc
        push ix
        ld a,1
        ld (IBUSY),a
        ld hl,(ITHK)
        call .jp
        xor a
        ld (IBUSY),a
        pop ix
        pop bc
.no:    pop de
        pop hl
.o:     pop af
        ret
.jp:    jp (hl)

rt_isr:                     ; H.TIMI hook (interrupts are disabled)
        push af
        push bc
        push de
        push hl
        push ix
        push iy
        ex af,af'
        push af
        exx
        push bc
        push de
        push hl
        ld a,(IMODE)
        cp 1
        jr nz,.o
        ld a,(IEN)
        or a
        jr z,.o
        ld a,(IBUSY)
        or a
        jr nz,.o
        ld hl,(INEXT)
        dec hl
        ld (INEXT),hl
        ld a,h
        or l
        jr nz,.o
        ld hl,(IPER)
        ld (INEXT),hl
        ld a,1
        ld (IBUSY),a
        ld hl,(ITHK)
        call .jp
        xor a
        ld (IBUSY),a
.o:     pop hl
        pop de
        pop bc
        exx
        pop af
        ex af,af'
        pop iy
        pop ix
        pop hl
        pop de
        pop bc
        pop af
        jp IOLD                 ; the saved hook (a RET or a chain to another handler)
.jp:    jp (hl)
