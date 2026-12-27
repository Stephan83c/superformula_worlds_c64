// Texts of world.asm: sprites in the top border (name of the planet) and in the bottom one
// (prompt); both borders are opened by the IRQ, the picture is left untouched.
.const FONT=$c000         // copy of the character ROM, 64 characters
.const SPRN=$5800         // name: 4 sprites, prompt: 8 sprites
.const SPRP=$5a00

copy_font: lda #$33              // character ROM visible (interrupts are off)
        sta $01
        ldx #0
!:      lda $d000,x
        sta FONT,x
        lda $d100,x
        sta FONT+256,x
        inx
        bne !-
        lda #$35
        sta $01
        rts

irq_init: lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nmi                // RESTORE key
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #0
        sta irqn
        sta $d01b
        sta $d01c
        lda #$0b
        sta d011v
        sta $d011
        lda #5
        sta $d012
        lda #1
        sta $d01a
        asl $d019
        cli
        rts
irq:    pha
        txa
        pha
        tya
        pha
        ldx irqn                 // every handler sets the next line, THEN clears $D019
        beq irq_top
        dex
        bne !+
        jmp irq_mid
!:
        lda d011v                // line 248: 24 rows, the border never closes
        and #$f7
        sta $d011
        lda #0
        sta irqn
        lda #5
        sta $d012
        lda #$ff
        sta $d019
irq_end: pla
        tay
        pla
        tax
        pla
nmi:    rti

irq_top: lda d011v               // line 5: name of the planet, double size
        sta $d011
        lda #120
        sta $d012
        lda #$ff
        sta $d019
        inc irqn
        lda credits_on
        beq !+
        jmp irq_credits
!:      lda name_on
        sta $d015
        lda #$ff
        sta $d01d
        lda is_pal               // less room above the picture at 60 Hz: normal height
        beq !+
        lda #$ff
!:      sta $d017
        lda #0
        sta $d010
        ldy #28
        lda is_pal
        bne !+
        ldy #38
!:      ldx #3
!:      lda #(SPRN-$4000)/64
        sta t_ptr
        txa
        clc
        adc t_ptr
        sta SCR+$3f8,x
        lda name_c
        sta $d027,x
        dex
        bpl !-
        lda name_x
        .for (var i=0;i<4;i++) {
        sta $d000+2*i
        sty $d001+2*i
        clc
        adc #48
        }
        jmp irq_end

// title page: the credits instead of a name, 24 characters on two lines
irq_credits: lda #0
        sta $d01d
        sta $d017
        lda #$80
        sta $d010
        ldy #28
        lda is_pal
        bne !+
        ldy #38
!:      ldx #14                  // light blue
        .for (var i=0;i<8;i++) {
        lda #<(88+24*i)
        sta $d000+2*i
        sty $d001+2*i
        lda #(SPRN-$4000)/64+i
        sta SCR+$3f8+i
        stx $d027+i
        }
        lda #$ff
        sta $d015
        jmp irq_end

irq_mid: lda #248                // line 120: prompt, then music
        sta $d012
        lda #$ff
        sta $d019
        inc irqn
        lda #0
        sta $d01d
        sta $d017
        lda #$80
        sta $d010
        inc blink
        lda blink
        lsr
        lsr
        lsr
        and #7
        tax
        lda prompt_c,x
        ldx painting
        beq !+
        lda #12                  // steady grey while painting
!:      ldx #7
!:      sta $d027,x
        dex
        bpl !-
        ldy #254
        lda is_pal
        bne !+
        ldy #250
!:      .for (var i=0;i<8;i++) {
        lda #<(88+24*i)
        sta $d000+2*i
        sty $d001+2*i
        lda #(SPRP-$4000)/64+i
        sta SCR+$3f8+i
        }
        lda #$ff
        sta $d015
        jsr mus_play
        jmp irq_end
prompt_c: .byte 15,1,1,1,15,12,12,12
irqn:   .byte 0
d011v:  .byte $0b
name_on: .byte 0
credits_on: .byte 0
t_down: .byte 0           // offset of the text in the sprites: 30 = second line
name_x: .byte 0
name_c: .byte 1
t_ptr:  .byte 0
blink:  .byte 0
painting: .byte 1

// character A at position t2 (0..23) of the sprites of page t3
put_char: {
        sta src
        lda #0
        sta src+1
        asl src
        asl src
        asl src
        rol src+1
        lda src+1
        clc
        adc #>FONT
        sta src+1
        // sprite = position / 3
        lda t2
        ldx #0
!:      cmp #3
        bcc !+
        sbc #3
        inx
        bne !-
!:      sta t0                   // byte 0..2 in the row
        txa
        lsr
        lsr
        clc
        adc t3
        sta dst+1
        txa
        and #3
        lsr
        ror
        ror
        ora t0
        clc
        adc t_down
        sta dst
        ldy #0
!:      lda (src),y
        ldx #0
        sta (dst,x)
        lda dst
        clc
        adc #3                   // rows are 3 bytes apart
        sta dst
        iny
        cpy #8
        bne !-
        inc t2
        rts
}
clear_sprites: lda #0
        tax
!:      sta SPRN,x
        sta SPRN+256,x
        sta SPRP,x
        sta SPRP+256,x
        inx
        bne !-
        rts
// credits of the title page
credits: lda #>SPRN
        sta t3
        lda #0
        sta t1
!line:  lda #0
        sta t2
!:      ldx t1
        lda credit_t,x
        jsr put_char
        inc t1
        lda t2
        cmp #24
        bne !-
        lda #30
        sta t_down
        lda t1
        cmp #48
        bne !line-
        lda #0
        sta t_down
        lda #1
        sta credits_on
        rts
credit_t: .text "      STEPHAN 2026      "
        .text "  WITH THE HELP OF AI   "
// prompt number A (0 painting, 1 press space, 2 title)
prompt: tax
        lda #>SPRP
        sta t3
        lda #0
        sta t2
        lda prompt_o,x
        sta t1
!:      ldx t1
        lda prompts,x
        jsr put_char
        inc t1
        lda t2
        cmp #24
        bne !-
        rts
prompt_o: .byte 0,24,48
prompts: .text "  EXPLORING NEW WORLD   "
        .text "PRESS SPACE - NEW PLANET"
        .text "PRESS SPACE TO TAKE OFF "

// name: 2 or 3 syllables, sometimes a last consonant, sometimes a number (12 characters at most)
make_name: {
        lda #0
        sta name_on
        jsr clear_sprites
        lda #0
        sta nlen
        jsr rand
        and #1
        clc
        adc #2
        sta cnt
!syl:   jsr rand
        and #15
        asl
        tax
        lda onset,x
        jsr add
        lda onset+1,x
        beq !+
        jsr add
!:      jsr rand
        and #7
        tax
        lda vowel,x
        jsr add
        dec cnt
        bne !syl-
        jsr rand
        and #15
        tax
        lda coda,x
        beq !+
        jsr add
!:      jsr rand
        and #7
        cmp #6
        bcs !done+               // no number
        cmp #3
        bcs !roman+
        lda #' '
        jsr add
        lda #9
        jsr rand_mod
        clc
        adc #'1'
        jsr add
        jmp !done+
!roman: ldy nlen
        cpy #10
        bcs !done+
        tay
        ldx roman_o-3,y
        lda #' '
        jsr add
!:      lda roman,x
        beq !done+
        jsr add
        inx
        bne !-
!done:  lda #0
        sta t1
        sta t2
        lda #>SPRN
        sta t3
!:      ldx t1
        lda name,x
        jsr put_char
        inc t1
        lda t1
        cmp nlen
        bne !-
        // centred; one sprite for 3 characters
        lda nlen
        asl
        asl
        asl
        eor #$ff
        sec
        adc #184
        sta name_x
        lda nlen
        clc
        adc #2
        ldx #0
!:      cmp #3
        bcc !+
        sbc #3
        inx
        bne !-
!:        lda masks-1,x
        ldy theme
        ldx name_col,y
        stx name_c
        sta name_on
        rts
add:    ldy nlen
        sta name,y
        inc nlen
        rts
onset:  .byte 'V',0,'Z',0,'T','H','K','R','L',0,'M',0,'R',0,'D','R'
        .byte 'X',0,'S',0,'Y',0,'T',0,'B','R','N',0,'P','H','E','L'
vowel:  .text "AEIOUAEO"
coda:   .byte 0,0,0,0,0,0,0,0,'N','S','R','X','L','N','S','R'
roman_o: .byte 0,3,6
roman:  .text "II"
        .byte 0
        .text "IV"
        .byte 0
        .text "IX"
        .byte 0
masks:  .byte 1,3,7,15
name_col: .byte 3,7,13,7,14,10
name:   .fill 14,0
nlen:   .byte 0
}
