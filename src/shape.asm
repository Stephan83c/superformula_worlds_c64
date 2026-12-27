// Superformula: r(phi) = ( |cos(m phi/4)|^n2 + |sin(m phi/4)|^n3 )^(-1/n1)
// Computed in logarithms (1/256 octave), 65 angles then mirrored. n1 = pk1/2, n2 = pk2/2, n3 = pk3/2, m = pm.
// From Demo_C64 (SUPERFORMULA). Result in Gl/Gh, largest value in gmaxl/gmaxh.

// 16 x 8 -> 24 bits: p2:p1:p0 = mh:ml * mn, with the quarter squares
mul168: lda mn
        sta a1+1
        sta a3+1
        sta a5+1
        sta a7+1
        eor #$ff
        sta a2+1
        sta a4+1
        sta a6+1
        sta a8+1
        ldy ml
        sec
a1:     lda sql1,y
a2:     sbc sql2,y
        sta p0
a3:     lda sqh1,y
a4:     sbc sqh2,y
        sta p1
        ldy mh
        sec
a5:     lda sql1,y
a6:     sbc sql2,y
        tax
a7:     lda sqh1,y
a8:     sbc sqh2,y
        sta p2
        txa
        clc
        adc p1
        sta p1
        bcc !+
        inc p2
!:      rts

compute: {
        lda #0
        sta kk
        sta phl
        sta phh
        sta gmaxl
        sta gmaxh
point:  // phase = m * 2k: bits 0-7 within the quarter wave, bit 8 = even or odd quarter
        ldy phl
        lda phh
        lsr
        bcs !odd+
        lda lcosl,y
        sta ml
        lda lcosh,y
        sta mh
        lda lsinl,y
        sta suml
        lda lsinh,y
        sta sumh
        jmp !m+
!odd:   lda lsinl,y
        sta ml
        lda lsinh,y
        sta mh
        lda lcosl,y
        sta suml
        lda lcosh,y
        sta sumh
!m:     lda pk2
        sta mn
        jsr mul168
        lsr p2                   // n2 = k2/2
        ror p1
        ror p0
        lda p0
        sta l1l
        lda p1
        sta l1h
        lda suml
        sta ml
        lda sumh
        sta mh
        lda pk3
        sta mn
        jsr mul168
        lsr p2
        ror p1
        ror p0
        // minimum of the two (negative logs), and their difference
        lda p0
        sec
        sbc l1l
        sta t0
        lda p1
        sbc l1h
        bcs !min1+
        // L2 smaller: difference = L1-L2
        lda l1l
        sec
        sbc p0
        sta t0
        lda l1h
        sbc p1
        sta t1
        lda p0
        sta l1l
        lda p1
        sta l1h
        jmp !corr+
!min1:  sta t1
!corr:  ldx #0
        lda t1
        cmp #8
        bcs !far+
        // difference/8 -> table of log2(1+2^-d)
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        ldy t0
        ldx corr,y
!far:   stx t2
        // sum = L1 + 256 - corr
        lda l1l
        sec
        sbc t2
        sta ml
        lda l1h
        sbc #0
        clc
        adc #1
        sta mh
        ldx pk1
        lda invk1,x
        sta mn
        jsr mul168
        lda p2
        cmp #$40
        bcc !+
        lda #$ff
        sta p1
        sta p2
        bne !r+
!:      asl p0
        rol p1
        rol p2
        asl p0
        rol p1
        rol p2
!r:     ldx kk
        lda p1
        sta Gl,x
        lda p2
        sta Gh,x
        txa                      // r(-phi) = r(phi): 65 points are enough
        eor #$7f
        tay
        iny
        bmi !+                   // k = 0: no mirror
        lda p1
        sta Gl,y
        lda p2
        sta Gh,y
!:      lda p2
        // log r = +G: (sum)^(-1/n1), and the log of the sum is negative
        cmp gmaxh
        bcc !+
        bne !max+
        lda p1
        cmp gmaxl
        bcc !+
!max:   lda p1
        sta gmaxl
        lda p2
        sta gmaxh
!:      lda pm                   // phase += 2m
        asl
        clc
        adc phl
        sta phl
        bcc !+
        inc phh
!:      inc kk
        lda kk
        cmp #65
        beq !+
        jmp point
!:      rts
}
