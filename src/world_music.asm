// Space music for world.asm, composed for each planet: slow drone (voice 1), filtered
// sequence (voice 2), sparse melody with echoes (voice 3). Called 50 times per second by the IRQ.
// The IRQ has its own generator (mr): rand belongs to the main program.
.label mfr=it0            // zero page reserved for the IRQ
.label mdeg=it1
.label mtm=it2
.label mv=mt0

mus_init: ldx #$18
        lda #0
!:      sta $d400,x
        dex
        bpl !-
        sta mu_step
        sta mu_tick
        sta mu_echo
        sta mu_gate3
        sta mu_age
        lda #$1f                 // low-pass, full volume
        sta $d418
        lda #$33                 // light resonance, voices 1 and 2 filtered
        sta $d417
        lda #$ba                 // drone: rises in 0.8 s
        sta $d405
        lda #$9b
        sta $d406
        lda #$5a                 // sequence: soft attack, long decay
        sta $d40c
        lda #$0a
        sta $d40d
        lda #$8a                 // melody: attack 5 frames long (see echo_gate)
        sta $d413
        lda #$8a
        sta $d414
        lda #15
        sta mu_len
        // fall through: the first piece is asked for
// the main program asks for new music; it starts on the next bar
mus_request:
        jsr rand
        sta mr
        jsr rand
        ora #1                   // never zero
        sta mr+1
        lda #1
        sta mu_new
        rts
mrand:  lda mr+1
        lsr
        lda mr
        ror
        eor mr+1
        sta mr+1
        ror
        eor mr
        sta mr
        eor mr+1
        sta mr+1
        eor mr
        rts

compose: lda #0
        sta mu_new
        sta mu_bar
!:      jsr mrand
        and #15
        cmp #12
        bcs !-
        sta mu_key
!:      jsr mrand
        and #7
        cmp #5
        bcs !-
        sta mtm                  // mode x 7
        asl
        asl
        asl
        sec
        sbc mtm
        sta mu_mode
        jsr mrand
        and #7
        clc
        adc #12                  // 12 to 19 frames per step
        sta mu_len
        jsr mrand
        and #12
        sta mu_prog
        jsr mrand
        and #1
        sta mu_calm              // sequence on every step or every other step
        jsr mrand
        and #1
        tax
        lda seq_wave,x
        sta mu_wave
        ldx #7
!:      jsr mrand
        and #7
        tay
        lda seq_deg,y
        sta mu_seq,x
        dex
        bpl !-
        lda #0                   // the sequence always starts on the root
        sta mu_seq
        rts

// X = note of degree mdeg above the current chord, plus A semitones
note:   clc
        adc mu_key
        sta mtm
        lda mdeg
        clc
        adc mu_chord
!:      cmp #7
        bcc !+
        sbc #7
        tax
        lda mtm
        clc
        adc #12
        sta mtm
        txa
        jmp !-
!:      clc
        adc mu_mode
        tax
        lda modes,x
        clc
        adc mtm
        ldx is_pal
        bne !+
        clc
        adc #96                  // 60 Hz: other clock, second half of the table
!:      tax
        rts

mus_play: {
        lda is_pal
        bne !+
        dec mu_skip              // 60 Hz: one call in six skipped
        bne !+
        lda #6
        sta mu_skip
        rts
!:      inc mfr
        // slow sweeps: filter and pulse widths
        lda mfr
        and #3
        bne !+
        inc mu_sweep
!:      // cutoff on 11 bits, interpolated between two table values: no audible steps
        ldy mu_sweep
        lda sinb+1,y
        sec
        sbc sinb,y               // -3..3
        sta mtm
        lda #0
        sta mv
        lda sinb,y
        asl
        rol mv
        asl
        rol mv
        sta mdeg                 // mv:mdeg = 4 x sine
        lda mfr
        and #3
        tax
        beq !f+
!:      lda mtm
        bmi !m+
        clc
        adc mdeg
        sta mdeg
        bcc !n+
        inc mv
        bne !n+
!m:     clc
        adc mdeg
        sta mdeg
        bcs !n+
        dec mv
!n:     dex
        bne !-
!f:     lsr mv
        ror mdeg                 // 0..510
        lda mdeg
        clc
        adc #72
        sta mdeg
        bcc !+
        inc mv
!:      lda mdeg
        and #7
        sta $d415
        lda mdeg
        lsr mv
        ror
        lsr mv
        ror
        lsr mv
        ror
        sta $d416
        // pulse widths: slow and continuous, $600 to $9FC
        lda #0
        sta mv
        lda sinb+64,y
        asl
        rol mv
        asl
        rol mv
        sta $d402
        lda mv
        clc
        adc #6
        sta $d403
        lda #8
        sta $d40a

        // melody: end of an echo, then vibrato (3 cents) on long notes
        lda mu_gate3
        beq !+
        dec mu_gate3
        bne !+
        lda #$10
        sta $d412
!:      lda mu_age
        cmp #24
        bcs !vib+
        inc mu_age
        bne !tick+
!vib:   lda mfr
        and #15
        lsr
        lsr
        tay
        lda mu_f3+1
        lsr
        cpy #1
        beq !up+
        cpy #3
        beq !down+
        lda #0
!up:    clc
        adc mu_f3
        sta $d40e
        lda mu_f3+1
        adc #0
        sta $d40f
        jmp !tick+
!down:  sta mtm
        lda mu_f3
        sec
        sbc mtm
        sta $d40e
        lda mu_f3+1
        sbc #0
        sta $d40f

!tick:  dec mu_tick
        bmi !step+
        rts
!step:  lda mu_len
        sta mu_tick
        lda mu_step
        bne !nobar+
        // new bar: chord and drone
        lda mu_new
        beq !+
        jsr compose
!:      lda mu_bar
        and #3
        ora mu_prog
        tax
        lda progs,x
        sta mu_chord
        inc mu_bar
        lda #0
        sta mdeg
        lda #24
        jsr note
        lda freql,x
        sta $d400
        lda freqh,x
        sta $d401
        lda #$41
        sta $d404
!nobar: lda mu_step
        cmp #13                  // the drone breathes before the next chord
        bne !+
        lda #$40
        sta $d404
!:      // sequence
        lda mu_step
        and mu_calm
        bne !lead+
        lda mu_step
        ldx mu_calm
        beq !+
        lsr
!:      and #7
        tax
        lda mu_seq,x
        bmi !lead+               // rest
        sta mdeg
        lda #36
        jsr note
        lda freql,x
        sta $d407
        lda freqh,x
        sta $d408
        lda mu_wave
        sta $d40b
        ora #1
        sta $d40b
!lead:  lda mu_step
        and #7
        cmp #2
        bne !echo+
        jsr mrand
        and #3
        beq !echo+               // three times out of four
        jsr mrand                // the melody moves to a neighbouring chord tone
        and #3
        tay
        lda mu_lead
        clc
        adc lead_move,y
        bpl !+
        lda #1
!:      cmp #6
        bcc !+
        lda #4
!:      sta mu_lead
        tay
        lda lead_deg,y
        sta mdeg
        lda #48
        jsr note
        lda freql,x
        sta mu_f3
        sta $d40e
        lda freqh,x
        sta mu_f3+1
        sta $d40f
        lda #0
        sta mu_age
        lda #$10
        sta $d412
        lda #$11
        sta $d412
        lda mu_len
        asl
        sta mu_gate3
        lda #6
        sta mu_echo
        bne !end+
!echo:  // echoes 4 and 6 steps later: a gate shorter than the attack gives a softer note
        lda mu_echo
        beq !end+
        dec mu_echo
        ldx mu_echo
        lda echo_gate,x
        beq !end+
        sta mu_gate3
        lda #$11
        sta $d412
!end:   lda mu_step
        clc
        adc #1
        and #15
        sta mu_step
        rts
}
echo_gate: .byte 1,0,2,0,0,0
seq_wave: .byte $10,$40          // triangle or pulse
seq_deg: .byte 0,2,4,7,4,2,7,$ff
lead_deg: .byte 0,2,4,7,9,11       // chord tones only
lead_move: .byte <-1,1,1,<-1
//            minor, dorian, lydian, major, mixolydian
modes:  .byte 0,2,3,5,7,8,10,  0,2,3,5,7,9,10,  0,2,4,6,7,9,11,  0,2,4,5,7,9,11,  0,2,4,5,7,9,10
progs:  .byte 0,5,3,4,  0,3,0,5,  0,2,5,1,  0,0,5,3
.function sidf(n,clk) { .return min(65535,round(16.3516*pow(2,n/12)*16777216/clk)) }
freql:  .fill 96, <sidf(i,985248)
        .fill 96, <sidf(i,1022727)
freqh:  .fill 96, >sidf(i,985248)
        .fill 96, >sidf(i,1022727)
mr:     .word 1
mu_new: .byte 0
mu_key: .byte 0
mu_mode: .byte 0
mu_len: .byte 0
mu_prog: .byte 0
mu_calm: .byte 0
mu_wave: .byte 0
mu_seq: .fill 8,0
mu_chord: .byte 0
mu_bar: .byte 0
mu_step: .byte 0
mu_tick: .byte 0
mu_skip: .byte 6
mu_sweep: .byte 192              // filter almost closed at start
mu_echo: .byte 0
mu_gate3: .byte 0
mu_age: .byte 0
mu_f3:  .word 0
mu_lead: .byte 2
