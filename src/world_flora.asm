// Flora of world.asm: which species, colours and shapes grow on this planet, and five more species.
// 5 species out of 10, 6 colour ramps out of 27, two versions of the main shapes.
.const NKINDS=10
.const NRAMPS=27
choose_flora: {
        ldx #0                   // 5 different species
!next:  stx t2
!again: lda #NKINDS
        jsr rand_mod
        ldx t2
!:      dex
        bmi !ok+
        cmp species,x
        beq !again-
        bne !-
!ok:    ldx t2
        sta species,x
        inx
        cpx #5
        bne !next-
        ldx #0                   // 6 different ramps, none of them that of the ground
!next:  stx t2
!again: lda #NRAMPS
        jsr rand_mod
        tay
        lda ramp_list,y
        cmp tr
        beq !again-
        cmp tr+1
        beq !again-
        ldx t2
!:      dex
        bmi !ok+
        cmp pool,x
        beq !again-
        bne !-
!ok:    ldx t2
        sta pool,x
        inx
        cpx #6
        bne !next-
        lda #8                   // two kinds of stems
        jsr rand_mod
        tay
        lda stem_list,y
        sta stems
        lda #8
        jsr rand_mod
        tay
        lda stem_list,y
        sta stems+1
        rts
}
// each plant: its colours in the pool, its stem, its version of the shapes
dress:  lda #6
        jsr rand_mod
        sta prot
        tay
        lda pool,y
        sta rkeep
        jsr rand
        and #1
        tay
        lda stems,y
        sta stemr
        jsr rand
        and #1
        sta variant
        rts
// colour A of the plant: 2 stem, 3 to 5 the others
ramp_t: cmp #2
        bne !+
        lda stemr
        sta rampn
        rts
!:      clc
        adc prot
        sec
        sbc #3
        cmp #6
        bcc !+
        sbc #6
!:      tay
        lda pool,y
        sta rampn
        rts
// shape A, or its second version
set_shape: ldx variant
        beq !+
        tax
        lda alt,x
!:      sta shp
        rts
alt:    .byte 0,1,8,3,9,11,6,10
ramp_list: .byte 0,1,2,3,4,5,6,7,8,9,10,11,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28
stem_list: .byte 4,7,8,2,18,24,10,20
species: .fill 5,0
pool:   .fill 6,0
stems:  .byte 0,0
stemr:  .byte 0
prot:   .byte 0
rkeep:  .byte 0
variant: .byte 0
f_x:    .byte 0
f_h:    .byte 0
f_a:    .byte 0

// point at angle A around hx,hy, ml = radius in wide pixels; C = 1 if off the screen
polar: {
        asl
        sta f_a
        tay
        lda cosb,y
        jsr smul
        clc
        adc hx
        sta cx
        ldy f_a
        asl ml
        lda sinb,y
        jsr smul
        lsr ml
        eor #$ff
        sec
        adc hy
        sta cy
        cmp #200
        bcs !+
        lda cx
        cmp #160
!:      rts
}
half_size: ldx size
        lda ex,x
        lsr
        sta ml
        rts

// a tuft of thin stems with upright buds
reeds:  lda bx
        sta f_x
        lda ht
        sta f_h
        jsr rand
        and #3
        clc
        adc #3
        sta cnt
!:      jsr rand
        and #15
        sec
        sbc #8
        clc
        adc f_x
        cmp #160
        bcs !skip+
        sta bx
        jsr rand
        and #15
        clc
        adc f_h
        sta ht
        lda #4
        jsr stem
        jsr ball_defaults
        lda #S_LEAF
        sta shp
        lda #96                  // upright
        sta srot
        lda cnt
        and #1
        clc
        adc #3
        jsr ramp_t
        lda size
        sec
        sbc #18
        jsr set_slog
        jsr draw_shape
!skip:  dec cnt
        bne !-
        lda f_x
        sta bx
        jmp refresh

// a small hood with fruits hanging below
lantern: lda #3
        jsr stem
        jsr ball_defaults
        lda #4
        sta cnt
!:      jsr half_size
        ldx cnt
        lda fruit_a-1,x
        jsr polar
        bcs !+
        lda size
        sec
        sbc #34
        jsr set_slog
        lda #S_POD
        jsr set_shape
        lda cnt
        and #1
        clc
        adc #4
        jsr ramp_t
        jsr draw_shape
!:      dec cnt
        bne !--
        jsr head
        lda #S_CAP
        jsr set_shape
        lda #1
        sta clip_
        lda #18
        sta sq
        lda #3
        jsr ramp_t
        jsr draw_shape
        jmp refresh
fruit_a: .byte 96,68,124,82

// thick ribbed column with two arms and a flower on top
cactus: jsr ball_defaults
        lda bx
        sta cx
        sta hx
        lda byy
        sta cy
        lda #S_POD
        jsr set_shape
        lda #2
        jsr ramp_t
        lda size
        sec
        sbc #20
        jsr set_slog
        lda #7
        jsr column
        lda cy
        sta hy
        lda slog                 // arms
        sec
        sbc #16
        jsr set_slog
        ldx size
        lda ex-16,x
        lsr
        sta f_x
        lda bx
        sec
        sbc f_x
        jsr arm
        lda bx
        clc
        adc f_x
        jsr arm
        lda hx
        sta cx
        lda hy
        sta cy
        lda size
        sec
        sbc #28
        jsr set_slog
        lda #S_PETAL
        jsr set_shape
        lda #M_PETAL
        sta mode
        lda #3
        jsr ramp_t
        jsr draw_shape
        jmp refresh
arm:    cmp #160
        bcs !+
        sta cx
        jsr rand
        and #7
        sta tmp
        ldx size
        lda ex-6,x
        clc
        adc tmp
        eor #$ff
        sec
        adc byy
        sta cy
        lda #4
        jmp column
!:      rts
// A balls, each half a radius above the other
column: sta cnt
!:      jsr draw_shape
        ldx slog
        lda ex,x
        lsr
        sta tmp
        lda cy
        sec
        sbc tmp
        bcc !+
        sta cy
        dec cnt
        bne !-
!:      rts

// rosette of long leaves on the ground
agave:  jsr ball_defaults
        lda #S_LEAF
        sta shp
        lda bx
        sta hx2
        lda byy
        sta hy2
        lda #7
        sta cnt
!:      lda size
        sec
        sbc #2
        sta slog
        lda cnt
        and #1
        clc
        adc #3
        jsr ramp_t
        ldx cnt
        lda agave_a-1,x
        sta tmp
        jsr rand
        and #3
        clc
        adc tmp
        jsr leaf_at
        dec cnt
        bne !-
        jmp refresh
agave_a: .byte 31,22,40,14,48,5,56

// a stem rolled up into a spiral of beads
fern:   lda #3
        jsr stem
        jsr ball_defaults
        ldx size                 // the spiral sits on top of the stem
        lda hy
        sec
        sbc ex,x
        bcs !+
        lda #0
!:      sta hy
        lda #16
        sta cnt
!:      ldx size
        lda ex,x
        lsr
        tay
        lda cnt
        asl
        asl
        asl
        asl
        bne !+
        lda #255
!:      jsr mulhi
        sta ml
        lda cnt                  // starts at the bottom, one turn and a half
        asl
        asl
        asl
        asl
        sec
        sbc cnt
        sbc cnt
        sbc cnt
        clc
        adc #16
        and #127
        jsr polar
        bcs !skip+
        lda cnt
        lsr
        and #1
        clc
        adc #3
        jsr ramp_t
        lda size
        sec
        sbc #64
        clc
        adc cnt
        adc cnt
        jsr set_slog
        lda #S_CIRCLE
        sta shp
        jsr draw_shape
!skip:  dec cnt
        bne !--
        jmp refresh
