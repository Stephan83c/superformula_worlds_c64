// Relief of world.asm: simplified Uber Noise, after the technique Hello Games presented for
// No Man's Sky. 5 octaves of 2D value noise, folded into ridges (or canyons), details stronger
// on the heights, terraces. Mountains: one range, 14 slices of a height map, drawn from front to back.
.label sql1=$e000         // quarter squares, built at start
.label sqh1=$e200
.label sql2=$e400
.label sqh2=$e600
.label perm=$e800         // random values of the lattice
.label ymin=$e900         // highest line already drawn in each column
.label hin=$ea00          // high and low nibble of a byte
.label lon=$eb00
.label octv=$ec00         // 5 pages: value of each octave, folded and scaled
.label weight=$f100       // weight of the next octave
.const SLICES=14

noise_init: {             // f(i) = i*i/4: f(i+1) = f(i) + (i+1)/2
        lda #0
        sta t0
        sta t1
        sta t2                   // i
        sta t3
        lda #<sql1
        sta src
        lda #>sql1
        sta src+1
        lda #<sqh1
        sta dst
        lda #>sqh1
        sta dst+1
        ldy #0
!:      lda t0
        sta (src),y
        lda t1
        sta (dst),y
        inc t2
        bne !+
        inc t3
!:      lda t3
        lsr
        lda t2
        ror
        clc
        adc t0
        sta t0
        bcc !+
        inc t1
!:      iny
        bne !---
        inc src+1
        inc dst+1
        lda t3
        cmp #2
        bne !---
        ldx #0                   // nibbles, histogram and codes of the conversion
!:      txa
        and #15
        sta lon,x
        txa
        lsr
        lsr
        lsr
        lsr
        sta hin,x
        inx
        bne !-
        ldx #15
        lda #0
!:      sta hist,x
        dex
        bpl !-
        // second table: f(|i-255|)
        ldx #0
        ldy #255
!:      lda sql1,y
        sta sql2,x
        lda sqh1,y
        sta sqh2,x
        dey
        inx
        bne !-
        ldx #0
!:      lda sql1+1,x
        sta sql2+256,x
        lda sqh1+1,x
        sta sqh2+256,x
        inx
        bne !-
        rts
}
// A = high byte of A * Y (unsigned); X, Y preserved
mulhi:  sta m1_+1
        sta m3_+1
        eor #$ff
        sta m2_+1
        sta m4_+1
        sec
m1_:    lda sql1,y
m2_:    sbc sql2,y
m3_:    lda sqh1,y
m4_:    sbc sqh2,y
        rts
new_perm: ldx #0
!:      jsr rand
        sta perm,x
        inx
        bne !-
        rts
// A = A + (Y - A) * nsm / 256
lerp:   sta t0
        tya
        sec
        sbc t0
        bcc !down+
        ldy nsm
        jsr mulhi
        clc
        adc t0
        rts
!down:  eor #$ff
        adc #1
        ldy nsm
        jsr mulhi
        eor #$ff
        sec
        adc t0
        rts
// next lattice value of octave X, already interpolated in depth
lattice: {
        lda ovb,x
        sta ova,x
        lda pix,x
        clc
        adc #1
        clc
        adc oseed,x
        tay
        lda perm,y
        clc
        adc oiz,x
        tay
        lda osz,x
        sta nsm
        lda perm+1,y
        cpy #255
        bne !+
        lda perm
!:      sta t1
        lda perm,y
        ldy t1
        jsr lerp
        sta ovb,x
        rts
}
// start a slice at the left of the screen: nst = speed, nz = depth
start_slice: {
        lda nst
        sta t2
        lda nst+1
        sta t3
        lda nz
        sta ml
        lda nz+1
        sta mh
        ldx #0
oct:    lda t2
        sta stl,x
        lda t3
        sta sth,x
        lda mh
        sta oiz,x
        ldy ml
        lda smooth,y
        sta osz,x
        // start = $800000 - 80 * speed: the zoom is centred
        lda #0
        sta p2
        lda t2
        asl
        sta p0
        lda t3
        rol
        sta p1
        rol p2
        asl p0
        rol p1
        rol p2
        lda p0
        clc
        adc t2
        sta p0
        lda p1
        adc t3
        sta p1
        bcc !+
        inc p2
!:      ldy #4
!:      asl p0
        rol p1
        rol p2
        dey
        bne !-
        lda #0
        sec
        sbc p0
        sta pfl,x
        lda #0
        sbc p1
        sta pfh,x
        lda #$80
        sbc p2
        sta pix,x
        dec pix,x
        jsr lattice
        inc pix,x
        jsr lattice
        asl t2                   // next octave: twice as fine
        rol t3
        asl ml
        rol mh
        inx
        cpx #5
        bne oct
        rts
}
// one octave: interpolation, value by table, then one column to the right
.macro Octave(i) {
        ldx pfh+i
        ldy smooth,x
        lda ovb+i
        sec
        sbc ova+i
        bcc down
        sta m1+1
        sta m3+1
        eor #$ff
        sta m2+1
        sta m4+1
        sec
m1:     lda sql1,y
m2:     sbc sql2,y
m3:     lda sqh1,y
m4:     sbc sqh2,y
        clc
        adc ova+i
        jmp done
down:   eor #$ff
        adc #1
        sta n1+1
        sta n3+1
        eor #$ff
        sta n2+1
        sta n4+1
        sec
n1:     lda sql1,y
n2:     sbc sql2,y
n3:     lda sqh1,y
n4:     sbc sqh2,y
        eor #$ff
        sec
        adc ova+i
done:   tax
        lda octv+256*i,x
        .if (i>0) {
        ldy nwm                  // details follow the height
        beq plain
        ldy nw
        jsr mulhi
plain:
        }
        clc
        adc nsum
        sta nsum
        lda weight,x
        sta nw
        lda pfl+i
        clc
        adc stl+i
        sta pfl+i
        lda pfh+i
        adc sth+i
        sta pfh+i
        bcc same
        inc pix+i
        ldx #i
        jsr lattice
same:
}
// A = height (0..255) of the current column, then one column to the right
noise: {
        lda #0
        sta nsum
        .for (var i=0;i<5;i++) :Octave(i)
        ldy nsum
        lda nmap
        beq !id+
        cmp #1
        beq !+
        lda strata,y
        rts
!:      lda mesa,y
        rts
!id:    tya
        rts
}
// tables of the octaves: folded value x amplitude (x 255/256 where the weight is constant)
octave_tables: {
        ldx #0
value:  txa
        ldy nfold
        beq !ready+
        asl                      // fold: crest in the middle
        bcc !+
        eor #$ff
!:      cpy #2
        bcc !ready+
        beq !billow+
        tay                      // sharper crest
        jsr mulhi
        jmp !ready+
!billow: eor #$ff
!ready: sta nv
        ora #$40
        sta weight,x
        .for (var i=0;i<5;i++) {
        ldy namp+i
        lda nv
        jsr mulhi
        .if (i>0) {
        ldy nwm
        bne !+
        }
        tay
        beq !+
        sec
        sbc #1
!:      sta octv+256*i,x
        }
        inx
        beq !+
        jmp value
!:      rts
}
// character A of the relief
set_kind: {
        tax
        lda k_fold,x
        sta nfold
        lda k_wm,x
        sta nwm
        lda k_map,x
        sta nmap
        lda k_scale,x
        sta nscale
        txa
        asl
        asl
        sta t0
        txa
        clc
        adc t0
        tay
        ldx #0
!:      lda k_amp,y
        sta namp,x
        jsr rand
        sta oseed,x
        iny
        inx
        cpx #5
        bne !-
        jmp octave_tables
//      peaks, tables, dunes, canyons, alps, hills
k_fold: .byte 3,0,0,2,1,0
k_wm:   .byte 1,0,0,0,1,0
k_map:  .byte 0,1,0,2,0,0
k_scale: .byte 255,210,185,230,235,255
k_amp:  .byte 158,60,24,9,4
        .byte 150,66,20,8,4
        .byte 170,66,16,3,0
        .byte 140,66,30,12,6
        .byte 140,68,30,12,5
        .byte 160,66,20,6,3
}
random_speed: jsr rand           // 43 to 85 columns between two large summits
        sta nst
        jsr rand
        and #1
        clc
        adc #3
        sta nst+1
        jsr rand
        sta nz
        jsr rand
        sta nz+1
        rts

// prof[x] = base - gentle hills up to hamp lines high
profile: {
        jsr new_perm
        lda #5
        jsr set_kind
        jsr random_speed
        inc nst+1                // rounder hills, closer together
        jsr start_slice
        lda #0
        sta xp
!:      jsr noise
        ldy hamp
        jsr mulhi
        eor #$ff
        sec
        adc base
        clc
        adc #10
        ldx xp
        sta prof,x
        inc xp
        inx
        cpx #160
        bne !-
        sta prof+160
        rts
}

mountains: {
        jsr new_perm
        lda #5
        jsr rand_mod
        sta kind
        jsr set_kind
        jsr random_speed
        lda nst+1                // zoom step: 1/16 of the speed
        sta t1
        lda nst
        ldy #4
!:      lsr t1
        ror
        dey
        bne !-
        sta zoom
        jsr rand                 // snow on one world out of two
        and #63
        clc
        adc #22
        cmp #54
        bcc !+
        lda #0
!:      ldx kind                 // none on tablelands: a flat top gave a thin white line
        dex
        bne !+
        txa
!:      sta snow
        lda #R_MOUNT
        sta rampn
        lda #0
        sta far_
        jsr set_ramp
        lda #1
        sta rmp+5
        jsr set_dots
        lda #HZ
        ldx #160
!:      sta ymin-1,x
        dex
        bne !-
        jsr no_dirty
        lda #0                   // the range takes the full width
        sta bx0
        lda #159
        sta bx1
        lda #0
        sta slice
next:   jsr start_slice
        ldx slice
        lda s_amp,x
        ldy nscale
        jsr mulhi
        sta samp
        lda #0
        sta xp
column: jsr noise
        sta hcur
        ldx xp
        bne !+
        sta hold
!:      sec                      // slope: rising to the right faces the light
        sbc hold
        bcc !neg+
        cmp #12
        bcc !+
        lda #12
!:      asl
        bcc !sl+
!neg:   cmp #<(-12)
        bcs !+
        lda #<(-12)
!:      asl
!sl:    clc
        adc #24                  // 0..48, plus the mist
        ldx slice
        clc
        adc s_haze,x
        sta lev
        lda hcur
        sta hold
        ldy samp
        jsr mulhi
        eor #$ff
        sec
        adc s_base,x
        sta top
        cmp snow
        bcs !+                   // above the snow line: white, grey in the shade
        lda lev
        adc #34
        cmp #81
        bcc !s+
        lda #80
!s:     sta lev
!:      ldx xp
        ldy ymin,x
        dey
        cpy top
        bcc !done+
        jsr y_dirty
        sty yp
        ldy top
        jsr y_dirty
        jsr set_column
        ldx yp
!p:     :Dot()
        dex
        beq !+
        cpx top
        bcs !p-
!:      ldx xp
!done:  lda top
        cmp ymin,x
        bcs !+
        sta ymin,x
!:      inc xp
        lda xp
        cmp #160
        beq *+5
        jmp column
        lda nst                  // farther: smaller and deeper
        clc
        adc zoom
        sta nst
        bcc !+
        inc nst+1
!:      lda nz
        clc
        adc #36
        sta nz
        bcc !+
        inc nz+1
!:      inc slice
        lda slice
        cmp #SLICES
        beq !+
        jmp next
!:      jmp refresh              // the whole range appears at once
s_amp:  .byte 14,22,30,38,46,53,59,64,68,71,73,74,74,73
s_base: .fill SLICES, HZ-floor(i/2)
s_haze: .fill SLICES, i<3 ? 0 : floor((i-3)*2.2)
}
smooth: .fill 256, round(255*(i/256)*(i/256)*(3-2*i/256))
.function smst(t) { .return t*t*(3-2*t) }
.function tableland(v) {                         // two flat levels, steep cliffs
  .var t=max(0,min(0.999,(v-0.22)/0.52))*2
  .var f=t-floor(t)
  .return (floor(t)+smst(smst(max(0,min(1,f*2.2-0.6)))))/2
}
mesa:   .fill 256, round(24+223*tableland(i/255)+8*i/255)
.function step6(v) {
  .var t=v*6
  .var f=t-floor(t)
  .return (floor(t)+smst(max(0,min(1,f*1.8-0.4))))/6
}
strata: .fill 256, round(255*min(1,step6(i/255)))
stl:    .fill 5,0                // octaves: speed, position, lattice values, depth
sth:    .fill 5,0
pfl:    .fill 5,0
pfh:    .fill 5,0
pix:    .fill 5,0
ova:    .fill 5,0
ovb:    .fill 5,0
osz:    .fill 5,0
oiz:    .fill 5,0
oseed:  .fill 5,0
namp:   .fill 5,0
nst:    .word 0
nz:     .word 0
nsm:    .byte 0
nsum:   .byte 0
nw:     .byte 0
nv:     .byte 0
nfold:  .byte 0
nwm:    .byte 0
nmap:   .byte 0
nscale: .byte 0
kind:   .byte 0
zoom:   .byte 0
snow:   .byte 0
slice:  .byte 0
samp:   .byte 0
hcur:   .byte 0
hold:   .byte 0
top:    .byte 0
hamp:   .byte 48
