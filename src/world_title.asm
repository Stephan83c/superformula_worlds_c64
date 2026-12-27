// Title page of world.asm, painted with the same routines as the planets
title: {
        lda #0                   // black picture
        tax
!:      .for (var p=0;p<63;p++) sta PIC+p*256,x
        inx
        beq *+5
        jmp !-
        jsr shapes
        lda #4                   // night colours
        jsr set_theme
        lda #$3b
        sta d011v
        jsr no_dirty
        lda #150
        jsr stars_to
        // giant planet rising behind the ground
        lda #0
        sta far_
        sta sq
        sta srot
        lda #S_CIRCLE
        sta shp
        lda #1
        sta clip_
        lda #M_BANDS
        sta mode
        lda #9
        sta rampn
        lda #80
        sta cx
        lda #188
        sta cy
        lda #202
        sta slog
        ldx #31
!:      jsr rand
        and #15
        sta bands,x
        dex
        bpl !-
        jsr draw_shape
        ldx #0
        jsr big_text
        ldx #1
        jsr big_text
        ldx #2
        jsr big_text
        ldx #3
        jsr big_text
        jsr all_dirty
        jsr refresh
        lda tr+1
        sta rampn
        lda #184
        sta base
        jsr profile
        lda #200
        jsr fill_layer
        jsr refresh
        lda #0
        sta cnt2
!:      ldy cnt2
        lda plant_x,y
        sta bx
        lda plant_s,y
        sta size
        lda plant_h,y
        sta ht
        lda #190
        sta byy
        jsr plant
        inc cnt2
        lda cnt2
        cmp #4
        bne !-
        lda #90
        jsr grass
        jsr credits
        lda #2
        jsr prompt
        lda #0
        sta painting
        rts
plant_x: .byte 40,122,18,144
plant_s: .byte 112,110,142,138
plant_h: .byte 12,16,52,40
}
// line of text X in the picture: a shadow, then the letters with a vertical gradient
big_text: {
        stx t_line
        lda #1
        sta t_pass
pass:   ldx t_line
        lda t_off,x
        sta t_pos
        lda t_x,x
        clc
        adc t_pass
        sta t_cx
char:   ldx t_pos
        lda t_text,x
        cmp #$ff
        bne !+
        jmp nextpass
!:      sta src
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
        ldx t_line
        lda t_y,x
        clc
        adc t_pass
        sta yp
        lda #0
        sta t_row
row:    ldx t_line
        lda t_h,x
        sta t_rep
line:   ldy yp
        jsr set_row
        ldy t_row
        lda (src),y
        sta t_bits
        ldx t_cx
        lda #8
        sta t_n
bit:    ldy t_line
        lda t_w,y
        sta t_rx
        asl t_bits
        bcs !dot+
        txa                      // empty: skip the width of a dot
        adc t_rx
        tax
        bne !nextbit+
!dot:   ldy t_row
        lda t_col,y
        ldy t_pass
        beq !+
        lda #6
!:      sta col
!:      cpx #160
        bcs !+
        lda col
        and #15
        pha
        jsr plot
        pla
        sta col
!:      inx
        dec t_rx
        bne !--
!nextbit: dec t_n
        bne bit
        inc yp
        dec t_rep
        bne line
        inc t_row
        lda t_row
        cmp #8
        bne row
        ldx t_line
        lda t_w,x
        asl
        asl
        asl
        clc
        adc t_cx
        sta t_cx
        inc t_pos
        jmp char
nextpass:
        dec t_pass
        bmi !+
        jmp pass
!:      rts
//            SUPERFORMULA, WORLDS, two small lines
t_x:    .byte 32,32,32,20
t_y:    .byte 12,32,74,86
t_w:    .byte 1,2,1,1            // size of a dot
t_h:    .byte 2,4,1,1
t_col:  .byte 1,1,3,3,14,14,4,4
t_off:  .byte 0,13,20,33
t_text: .text "SUPERFORMULA"
        .byte $ff
        .text "WORLDS"
        .byte $ff
        .text "ONE FORMULA,"
        .byte $ff
        .text "ENDLESS PLANETS"
        .byte $ff
t_line: .byte 0
t_pass: .byte 0
t_pos:  .byte 0
t_cx:   .byte 0
t_row:  .byte 0
t_rep:  .byte 0
t_bits: .byte 0
t_n:    .byte 0
t_rx:   .byte 0
}
