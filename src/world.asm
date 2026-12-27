//============================================================================
// WORLD: an imaginary planet, painted by the C64 itself (multicolour bitmap, 1 MHz).
// Every plant, rock and floating island is a superformula; everything is drawn at random.
// SPACE or fire (port 2): another world.
//============================================================================
// Memory map ($01 = $35)
//  $0801-$57FF code, tables, music   $5800 sprites (texts)   $5C00 screen   $6000 bitmap
//  $8000-$BE7F picture in 16 colours, 2 pixels per byte   $C000 font   $C300- variables (zp.asm)   $E000- multiplication, noise
// Drawing goes to the 16-colour picture; "refresh" converts the changed cells, keeping the
// 3 most frequent colours of each cell (black is the shared background).
// Shapes: polar coordinates in logarithms (1/32 octave): scale, squash and the
// superformula are additions, no multiplication per pixel.
.encoding "screencode_upper"
.const SEED=$cff0
.const PIC=$8000
.const SCR=$5c00
.const BMP=$6000
.const HZ=112             // horizon = lake shore
.const SKIP=$ff           // transparent entry of a ramp
.const S_CIRCLE=0
.const S_LEAF=1
.const S_PETAL=2
.const S_INNER=3
.const S_POD=4
.const S_CAP=5
.const S_ROCK=6
.const S_TREE=7
.const M_BALL=0
.const M_PETAL=1
.const M_BANDS=2
.const M_RING=3
.const R_MOUNT=12         // ramps filled in from the theme
.const R_PLANET=13

#import "zp.asm"
.pc = ZPNEXT "ZP world" virtual
bp:     .word 0           // row of the picture
lrp:    .word 0           // shape
cx:     .byte 0
cy:     .byte 0
slog:   .byte 0           // log of the radius
sq:     .byte 0           // vertical squash (log)
srot:   .byte 0           // rotation, 128 = one turn
shp:    .byte 0
mode:   .byte 0
clip_:  .byte 0           // 1 = upper half only, 2 = lower half only
rampn:  .byte 0
rmp:    .fill 6,0
rx:     .byte 0
ry:     .byte 0
dx:     .byte 0
dy:     .byte 0
xp:     .byte 0
yp:     .byte 0
lxv:    .byte 0
lyv:    .byte 0
ld_:    .byte 0
ang:    .byte 0
u:      .byte 0
bx0:    .byte 0           // changed area
bx1:    .byte 0
by0:    .byte 0
by1:    .byte 0
sx:     .word 0           // stem: position, speed, acceleration, width
svx:    .word 0
sax:    .word 0
sw:     .word 0
sy:     .byte 0
sh_:    .byte 0
swi:    .byte 0
sst:    .byte 0
lev:    .byte 0
cc:     .byte 0
cr:     .byte 0
src:    .word 0
dst:    .word 0
scp:    .word 0
clp:    .word 0
c1:     .byte 0
c2:     .byte 0
c3:     .byte 0
best:   .byte 0
size:   .byte 0           // plant: log of the size of the head
bx:     .byte 0
byy:    .byte 0
ht:     .byte 0
cnt:    .byte 0
cnt2:   .byte 0
hx:     .byte 0
hy:     .byte 0
col:    .byte 0
theme:  .byte 0
base:   .byte 0
far_:   .byte 0
tmp:    .byte 0
quad:   .byte 0
rbay:   .fill 4,0         // thresholds of the row or of the column
cbyte:  .byte 0           // column: byte, mask, half of "dots"
cmask:  .byte 0
cside:  .byte 0
dots:   .fill 16,0
hist:   .fill 16,0        // conversion of a cell
cb:     .fill 16,0
list:   .fill 16,0
nlist_: .byte 0
.errorif * > $100, "zero page full"

.pc = $0801 "BASIC"
:BasicUpstart(start)
.pc = $0820 "Code"
start:  sei
        cld
        ldx #$ff
        txs
        lda #0
        sta $d011                // screen off until the old picture is gone from the RAM
        sta $d015
        sta $d020
        jsr seed_init
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #$35
        sta $01
        lda #0
        sta $d01a
        sta $d015
        sta $d021
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        lda #$78                 // screen $5C00, bitmap $6000
        sta $d018
        lda #$18
        sta $d016
        lda $02a6
        sta is_pal
        jsr copy_font
        jsr noise_init
        jsr clear_sprites
        jsr clear
        jsr mus_init
        jsr irq_init
        jsr title
title_wait:
        jsr key_down
        beq title_wait
new_world:
        lda #1
        sta painting
        lda #0
        sta name_on
        sta credits_on
        jsr prompt
        lda #$0b                 // $D011 belongs to the IRQ
        sta d011v
        jsr clear
        lda #$3b
        sta d011v
        jsr choose_theme
        jsr make_name
        jsr mus_request
        lda #0                   // make_name wiped the prompt
        jsr prompt
        jsr shapes
        jsr paint
        lda #1
        jsr prompt
        lda #0
        sta painting
wait:   jsr key_down
        beq wait
again:  lda $dc04
        eor rnd
        sta rnd
        jsr rand
        lda rnd
        ora rnd+1
        bne !+
        inc rnd
!:      lda rnd                  // the next run differs as well
        sta SEED
        lda rnd+1
        sta SEED+1
        jmp new_world

// Z = 0 if SPACE or fire (port 2) is down
key_down: lda #$7f
        sta $dc00
        lda $dc01
        pha
        lda #$ff
        sta $dc00
        pla
        and $dc00
        and #$10
        eor #$10
        rts

clear:  lda #0
        tax
!:      .for (var p=0;p<32;p++) sta BMP+p*256,x
        inx
        bne !-
!:      .for (var p=0;p<4;p++) {
        sta SCR+p*250,x
        sta $d800+p*250,x
        }
        inx
        cpx #250
        bne !-
        rts

#import "random.asm"
#import "shape.asm"
#import "world_text.asm"
#import "world_music.asm"
#import "world_title.asm"
#import "world_noise.asm"
#import "world_flora.asm"
// ------------------------------------------------------------------ shapes
// 12 shapes: circle, leaf, then 10 random ones. LR = log of (largest radius / radius)
shapes: ldx #127
        lda #0
!:      sta LR,x
        dex
        bpl !-
        lda #2
        sta pm
        lda #1
        sta pk1
        sta pk2
        sta pk3
        jsr compute
        lda #S_LEAF
        jsr store_shape
        lda #S_PETAL
        sta cnt
!next:  jsr pick_shape
        jsr compute
        lda cnt
        jsr store_shape
        // mean log between 5 and 32, otherwise too round or too thin
        lda sumh
        cmp #3
        bcc !next-
        cmp #14
        bcs !next-
        inc cnt
        lda cnt
        cmp #12
        bne !next-
        rts
pick_shape: {
        ldx cnt
        lda m_range-2,x
        jsr rand_mod
        ldx cnt
        clc
        adc m_min-2,x
        sta pm
        lda #6
        jsr rand_mod
        clc
        adc #1
        sta pk1
        lda #18
        jsr rand_mod
        clc
        adc #2
        sta pk2
        sta pk3
        lda pm                   // even m: the two exponents may differ
        and #1
        bne !+
        jsr rand
        bmi !+
        lda #12
        jsr rand_mod
        clc
        adc #2
        sta pk3
!:      rts
//            petal inner pod cap rock tree, then petal pod tree cap
m_min:  .byte 4,    5,    6,  4,  5,   5,         8,    3,  8,   2
m_range: .byte 4,   6,    5,  5,  6,   5,         5,    3,  5,   3
}
store_shape:
        sta shp
        jsr shape_ptr
        lda #0
        sta suml
        sta sumh
        ldy #127
!:      lda gmaxl
        sec
        sbc Gl,y
        sta t0
        lda gmaxh
        sbc Gh,y
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        tax
        bne !big+
        lda t0
        bpl !ok+
!big:   lda #127
!ok:    sta (lrp),y
        clc
        adc suml
        sta suml
        bcc !+
        inc sumh
!:      dey
        bpl !--
        rts
shape_ptr: lda shp
        lsr
        php
        clc
        adc #>LR
        sta lrp+1
        lda #0
        plp
        ror
        sta lrp
        rts

// ------------------------------------------------------------------ themes
choose_theme: {
        lda #6
        jsr rand_mod
        cmp theme
        beq choose_theme         // never twice in a row
set:    sta theme
        sta t0
        asl
        asl
        clc
        adc t0                   // x 5
        tay
        ldx #0
!:      lda sky_t,y
        sta skyr,x
        lda mount_t,y
        sta RAMP+5*R_MOUNT,x
        iny
        inx
        cpx #5
        bne !-
        lda theme
        asl
        asl
        asl
        tay
        ldx #0
!:      lda plant_t,y
        sta tr,x
        iny
        inx
        cpx #8
        bne !-
        lda #SKIP
        sta RAMP+5*R_PLANET
        jsr choose_flora
        lda tr+7
        sta t0
        asl
        asl
        clc
        adc t0
        tay
        ldx #1
!:      lda RAMP+1,y
        sta RAMP+5*R_PLANET,x
        iny
        inx
        cpx #5
        bne !-
        rts
}
.label set_theme=choose_theme.set
// ------------------------------------------------------------------ the picture
paint:  jsr draw_sky
        jsr stars
        jsr all_dirty
        lda #HZ
        sta by1
        jsr refresh
        jsr planets
        jsr mountains
        jsr rand                 // 0 to 2 floating islands (1/4, 1/2, 1/4)
        and #3
        tax
        lda isles,x
        sta cnt2
        beq !no+
!:      jsr island
        dec cnt2
        bne !-
!no:
        // small plants on the far shore, reflected in the lake
        lda #1
        sta far_
        lda #6
        sta cnt2
!:      lda #15
        jsr rand_range8          // 0..14 x 8 + slot jitter
        clc
        adc #16
        sta bx
        lda #HZ-1
        sta byy
        lda #12
        jsr rand_mod
        clc
        adc #74
        sta size
        lda #10
        jsr rand_mod
        clc
        adc #8
        sta ht
        jsr plant
        dec cnt2
        bne !-
        jsr lake
        lda #0
        sta far_
        // hills and medium plants
        lda tr
        sta rampn
        lda #148
        sta base
        jsr profile
        lda #200                 // all the way down: the foreground can start as low as 194
        jsr fill_layer
        jsr refresh
        lda #0
        sta cnt2
!:      ldy cnt2
        lda mid_x,y
        jsr jitter
        sta bx
        tay
        lda prof,y
        clc
        adc #4
        sta byy
        lda #16
        jsr rand_mod
        clc
        adc #112
        sta size
        lda #20
        jsr rand_mod
        clc
        adc #18
        sta ht
        jsr plant
        inc cnt2
        lda cnt2
        cmp #5
        bne !-
        // foreground
        lda tr+1
        sta rampn
        lda #184
        sta base
        jsr profile
        lda #200
        jsr fill_layer
        jsr refresh
        lda #60
        jsr grass
        lda #0
        sta cnt2
!:      ldy cnt2
        lda near_x,y
        jsr jitter
        sta bx
        lda #12
        jsr rand_mod
        clc
        adc #184
        sta byy
        ldy cnt2
        lda #12
        jsr rand_mod
        ldy cnt2
        clc
        adc near_s,y
        sta size
        lda #24
        jsr rand_mod
        ldy cnt2
        clc
        adc near_h,y
        sta ht
        jsr plant
        inc cnt2
        lda cnt2
        cmp #4
        bne !-
        lda #90
        jmp grass
isles:  .byte 0,1,1,2
mid_x:  .byte 60,96,34,118,78
near_x: .byte 46,112,20,140
near_s: .byte 122,120,148,142
near_h: .byte 14,12,66,50
// A = A - 8 .. A + 7
jitter: sta tmp
        jsr rand
        and #15
        clc
        adc tmp
        sec
        sbc #8
        rts
rand_range8: jsr rand_mod
        asl
        asl
        asl
        sta tmp
        jsr rand
        and #7
        ora tmp
        rts
no_dirty: lda #255
        sta bx0
        sta by0
        lda #0
        sta bx1
        sta by1
        rts
all_dirty: lda #0
        sta bx0
        sta by0
        lda #159
        sta bx1
        lda #199
        sta by1
        rts

// sky: vertical gradient over 5 colours, 4 x 4 ordered dithering
draw_sky: {  lda #0
        sta yp
row:    ldy yp
        jsr set_row
        lda sky_lev,y
        sta lev
        ldx #3
!:      jsr bayer
        clc
        adc lev
        lsr
        lsr
        lsr
        lsr
        tay
        lda skyr,y
        sta rmp,x
        dex
        bpl !-
        lda rmp
        asl
        asl
        asl
        asl
        ora rmp+1
        sta t0
        lda rmp+2
        asl
        asl
        asl
        asl
        ora rmp+3
        sta t1
        ldy #78
!:      lda t0
        sta (bp),y
        iny
        lda t1
        sta (bp),y
        dey
        dey
        dey
        bpl !-
        inc yp
        lda yp
        cmp #144                 // the lake and the hills cover the rest
        bne row
        rts
}
// threshold (0..15) of column X, row yp; X preserved
bayer:  lda yp
        and #3
        asl
        asl
        sta tmp
        txa
        and #3
        ora tmp
        tay
        lda bay,y
        rts
stars:  lda #60
stars_to: {                      // stars on the first A lines
        sta cnt2
        lda #50
        sta cnt
!:      lda cnt2
        jsr rand_mod
        sta yp
        tay
        jsr set_row
        lda #160
        jsr rand_mod
        tax
        jsr rand
        and #3
        tay
        lda star_c,y
        jsr plot
        dec cnt
        bne !-
        rts
star_c: .byte 1,15,3,12
}
// 0 to 2 bodies: nothing, a big planet (often with a ring), a moon, or both
planets: {
        jsr no_dirty
        lda #0
        sta srot
        sta sq
        lda #S_CIRCLE
        sta shp
        jsr rand
        and #3
        sta bodies               // bit 0 planet, bit 1 moon
        jsr rand
        and #1
        sta cnt                  // side of the planet
        lda bodies
        lsr
        bcs !+
        jmp moon
!:
        lda #24
        jsr rand_mod
        ldy cnt
        clc
        adc side,y
        sta cx
        lda #16
        jsr rand_mod
        clc
        adc #34
        sta cy
        lda #20
        jsr rand_mod
        clc
        adc #146
        sta size
        jsr rand
        and #3
        sta cnt2                 // 3 out of 4 have a ring
        lda #1
        jsr ring
        lda size
        sta slog
        lda #0
        sta sq
        sta clip_
        lda #M_BANDS
        sta mode
        lda #R_PLANET
        sta rampn
        ldx #31                  // cloud bands
!:      jsr rand
        and #15
        sta bands,x
        dex
        bpl !-
        jsr draw_shape
        lda #2
        jsr ring
        jsr refresh
moon:   lda bodies               // on the other side
        and #2
        bne !+
        rts
!:      lda #24
        jsr rand_mod
        sta tmp
        lda cnt
        eor #1
        tay
        lda side,y
        clc
        adc tmp
        sta cx
        lda #24
        jsr rand_mod
        clc
        adc #14
        sta cy
        lda #20
        jsr rand_mod
        clc
        adc #85
        sta slog
        lda #0
        sta sq
        sta clip_
        lda #M_BALL
        sta mode
        jsr draw_shape
        jmp refresh
ring:   ldx cnt2
        beq !done+
        sta clip_
        lda size
        clc
        adc #28
        sta slog
        lda #72
        sta sq
        lda #M_RING
        sta mode
        lda #8
        sta rampn
        jmp draw_shape
!done:  rts
side:   .byte 24,108
bodies: .byte 0
}
// floating island: rock below, dome of grass, one plant
island: {
        jsr no_dirty
        lda #110
        jsr rand_mod
        clc
        adc #25
        sta cx
        sta bx
        lda #26
        jsr rand_mod
        clc
        adc #44
        sta cy
        sta byy
        lda #20
        jsr rand_mod
        clc
        adc #108
        sta slog
        sta size
        jsr rand
        and #127
        sta srot
        lda #S_ROCK
        sta shp
        lda #M_BALL
        sta mode
        lda #2
        sta clip_
        lda #0
        sta sq
        lda #R_MOUNT
        sta rampn
        jsr draw_shape
        lda #S_CIRCLE
        sta shp
        lda #56
        sta sq
        lda #0
        sta clip_
        lda tr
        sta rampn
        jsr draw_shape
        lda size
        sec
        sbc #26
        sta size
        lda #8
        sta ht
        lda #1
        sta far_
        jmp plant_more
}
// lake: squeezed mirror image of the shore, with ripples
lake: { lda #HZ
        sta yp
        lda #HZ-1
        sta cy
row:    ldy cy
        jsr set_row
        lda bp
        sta src
        lda bp+1
        sta src+1
        ldy yp
        jsr set_row
        jsr rand
        and #7
        tax
        lda ripple,x
        sta t0                   // sideways shift, in bytes
        ldy #0
!:      sty t1
        tya
        clc
        adc t0
        bpl !+
        lda #0
!:      cmp #80
        bcc !+
        lda #79
!:      tay
        lda (src),y
        ldy t1
        sta (bp),y
        iny
        cpy #80
        bne !---
        // glints
        lda #1
        sta cnt
!g:     lda #150
        jsr rand_mod
        tax
        jsr rand
        and #7
        sta t1
!:      lda skyr+4
        jsr plot
        inx
        dec t1
        bpl !-
        dec cnt
        bne !g-
        lda cy
        sec
        sbc #2
        sta cy
        inc yp
        lda yp
        cmp #160                 // the hills can start as low as 158
        bne row
        jsr all_dirty
        lda #HZ
        sta by0
        lda #159
        sta by1
        jmp refresh
ripple: .byte 0,0,1,0,<-1,0,1,<-1
}
// ------------------------------------------------------------------ relief
// fill below prof down to line A
fill_layer: {
        sta by1
        sta t2
        jsr set_ramp
        lda #0
        sta bx0
        sta xp
        lda #159
        sta bx1
        lda #255
        sta by0
        jsr set_dots
column: jsr set_column
        ldx xp
        lda prof,x
        cmp by0
        bcs !+
        sta by0
!:      cmp prof+1,x             // rising to the right: faces the light
        lda #40
        bcc !+
        lda #60
!:      sta lev                  // bright edge of the ground
        lda prof,x
        tax
pix:    cpx t2
        bcs !next+
        :Dot()
        jsr rand                 // uneven soil, darker and darker
        and #3
        sta t3
        lda lev
        sec
        sbc t3
        cmp #18
        bcs !+
        jsr rand
        and #7
        adc #18
!:      sta lev
        inx
        bne pix
!next:  inc xp
        lda xp
        cmp #160
        beq !+
        jmp column
!:      dec by1
        rts
}
// ------------------------------------------------------------------ plants
// bx, byy: foot; size: log of the head; ht: height of the stem; far_: hazy colours
plant:  jsr no_dirty
plant_more:
        jsr dress
!:      lda #5
        jsr rand_mod
        cmp last
        beq !-                   // two different neighbours
        sta last
        tay
        ldx species,y
        lda kindh,x
        pha
        lda kindl,x
        pha
        rts                      // jump to the species, which ends in refresh
last:   .byte 0
kindl:  .byte <(flower-1),<(mushroom-1),<(totem-1),<(tree-1),<(palm-1),<(reeds-1),<(lantern-1),<(cactus-1),<(agave-1),<(fern-1)
kindh:  .byte >(flower-1),>(mushroom-1),>(totem-1),>(tree-1),>(palm-1),>(reeds-1),>(lantern-1),>(cactus-1),>(agave-1),>(fern-1)

// a stem from the foot; width = head / 2^A; then cx,cy = its top
stem: { tay
        ldx size
        lda ex,x
        sta sw+1
        lda #0
        sta sw
!:      lsr sw+1
        ror sw
        dey
        bne !-
        inc sw+1
        lda bx
        sta sx+1
        lda #$80
        sta sx
        lda byy
        sta sy
        lda ht
        sta sh_
        // leaning one way, then curving back
        jsr rand
        and #127
        ldy #0
        sta svx
        jsr rand
        bpl !+
        lda svx                  // to the left
        eor #$ff
        sta svx
        dey
!:      sty svx+1
        ldy #0
        lda svx+1
        bmi !+
        dey
!:      sty sax+1
        jsr rand
        and #3
        clc
        adc #1
        cpy #0
        beq !+
        eor #$ff
!:      sta sax
}
stem_go: {
        lda #2
        jsr ramp_t
        jsr set_ramp
row:    ldy sy
        cpy #200
        bcs !skip+
        sty yp
        jsr y_dirty
        jsr set_row
        ldx sw+1
        stx swi
        lda stepw,x
        sta sst
        txa
        lsr
        sta tmp
        lda sx+1
        sec
        sbc tmp
        sta xp
        lda #58
        sta lev
        lda sy                   // rings
        and #7
        bne !p+
        lda #34
        sta lev
!p:     ldx xp
        cpx #160
        bcs !o+
        jsr bayer
        clc
        adc lev
        lsr
        lsr
        lsr
        lsr
        tay
        lda rmp,y
        jsr plot
!o:     inc xp
        lda lev
        sec
        sbc sst
        bcs !+
        lda #0
!:      sta lev
        dec swi
        bne !p-
!skip:  lda sx
        clc
        adc svx
        sta sx
        lda sx+1
        adc svx+1
        sta sx+1
        lda svx
        clc
        adc sax
        sta svx
        lda svx+1
        adc sax+1
        sta svx+1
        lda sw+1                 // taper
        cmp #2
        bcc !+
        lda sw
        sec
        sbc #12
        sta sw
        bcs !+
        dec sw+1
!:      dec sy
        beq !end+
        dec sh_
        beq *+5
        jmp row
!end:   lda sx+1
        cmp #160
        bcc !+
        lda #0
!:      sta cx
        sta hx
        lda sy
        sta cy
        sta hy
        rts
}
ball_defaults:
        lda #0
        sta sq
        sta clip_
        sta srot
        lda #M_BALL
        sta mode
        rts
head:   lda hx
        sta cx
        lda hy
        sta cy
        lda size
        sta slog
        rts
rnd_rot: jsr rand
        and #127
        sta srot
        rts

flower: lda #3
        jsr stem
        jsr leaves
        jsr head
        lda #0
        sta clip_
        jsr rnd_rot
        lda #20
        jsr rand_mod
        sta sq
        lda #S_PETAL
        jsr set_shape
        lda #M_PETAL
        sta mode
        lda #3
        jsr ramp_t
        jsr draw_shape
        jsr rnd_rot
        lda size
        sec
        sbc #26
        sta slog
        lda #S_INNER
        sta shp
        lda #4
        jsr ramp_t
        jsr draw_shape
        lda size
        sec
        sbc #58
        jsr set_slog
        lda #S_CIRCLE
        sta shp
        lda #M_BALL
        sta mode
        lda #5
        jsr ramp_t
        jsr draw_shape
        jmp refresh
set_slog: cmp #34
        bcs !+
        lda #34
!:      sta slog
        rts

// two leaves at the foot of the stem
leaves: jsr ball_defaults
        lda #S_LEAF
        sta shp
        lda #2
        jsr ramp_t
        lda size
        sec
        sbc #22
        jsr set_slog
        lda #12                  // to the right, upwards
        jsr leaf_foot
        lda #52
leaf_foot:
        sta tmp
        jsr rand
        and #7
        clc
        adc tmp
        ldx bx
        stx hx2
        ldx byy
        stx hy2
// leaf of direction A starting at hx2, hy2: its centre is half a leaf away
leaf_at: {
        sta tmp
        eor #$7f
        clc
        adc #1
        and #127
        sta srot
        ldx slog
        lda ex,x
        lsr
        sta ml                   // half length across (wide pixels)
        lda tmp
        asl
        tay
        lda cosb,y
        jsr smul
        clc
        adc hx2
        sta cx
        asl ml
        lda tmp
        asl
        tay
        lda sinb,y
        jsr smul
        sta tmp
        lda hy2
        sec
        sbc tmp
        sta cy
        lda cx
        cmp #160
        bcs !+
        lda cy
        cmp #200
        bcs !+
        jmp draw_shape
!:      rts
}
// A = (A-128) * ml / 128, ml < 128, signed; ml preserved
smul: { sec
        sbc #128
        php
        bcs !+
        eor #$ff
        adc #1
!:      sta mn
        lda #0
        ldy #8
!:      lsr mn
        bcc !n+
        clc
        adc ml
!n:     ror
        dey
        bne !-
        asl
        plp
        bcs !+
        eor #$ff
        adc #1
!:      rts
}
mushroom:
        lda #2
        jsr stem
        jsr head
        jsr ball_defaults
        lda #S_CIRCLE            // underside
        sta shp
        lda #60
        sta sq
        lda #5
        jsr ramp_t
        lda slog
        sec
        sbc #5
        sta slog
        jsr draw_shape
        jsr head
        lda #S_CAP
        jsr set_shape
        lda #1
        sta clip_
        lda #6
        sta sq
        lda #4
        jsr ramp_t
        jsr draw_shape
        // spots
        lda #0
        sta clip_
        sta shp
        lda #5
        jsr ramp_t
        ldx size
        lda ex,x
        sta ml
        lda #5
        sta cnt
!:      jsr rand
        and #127                 // left or right
        ldx size
        ldy ex,x
        sty ml
        lsr ml
        pha
        tay
        lda sinb+64,y
        jsr smul
        lsr ml
        clc
        adc hx
        sta cx
        pla
        jsr rand
        and #63
        tay
        lda ml
        asl
        sta ml
        lda sinb+16,y
        jsr smul
        sta tmp
        lda hy
        sec
        sbc tmp
        sta cy
        lda size
        sec
        sbc #72
        jsr set_slog
        lda cx
        cmp #160
        bcs !+
        lda cy
        cmp #200
        bcs !+
        jsr draw_shape
!:      dec cnt
        bne !--
        jmp refresh

// pods piled up, smaller and smaller
totem:  jsr leaves
        jsr ball_defaults
        lda bx
        sta cx
        lda byy
        sta cy
        lda size
        sec
        sbc #8
        sta slog
        lda #S_POD
        jsr set_shape
        lda #5
        sta cnt
!:      jsr rnd_rot
        ldx slog                 // up by 3/4 of the radius
        lda ex,x
        lsr
        sta tmp
        lsr
        clc
        adc tmp
        sta tmp
        lda cy
        sec
        sbc tmp
        bcc !end+
        sta cy
        lda cnt
        and #1
        clc
        adc #3
        jsr ramp_t
        jsr draw_shape
        lda slog
        sec
        sbc #11
        jsr set_slog
        dec cnt
        bne !-
!end:   jmp refresh

// trunk and crown of star-shaped tufts
tree:   lda #2
        jsr stem
        jsr ball_defaults
        lda #S_TREE
        jsr set_shape
        lda #6
        sta cnt
!:      ldx size
        lda ex,x
        lsr
        sta ml
        jsr rand
        jsr smul
        clc
        adc hx
        sta cx
        jsr rand
        jsr smul
        clc
        adc hy
        sta cy
        jsr rnd_rot
        lda size
        sec
        sbc #22
        jsr set_slog
        lda cnt
        and #1
        clc
        adc #3
        jsr ramp_t
        lda cx
        cmp #160
        bcs !+
        lda cy
        cmp #200
        bcs !+
        jsr draw_shape
!:      dec cnt
        bne !--
        jmp refresh

// crown of long leaves
palm:   lda #3
        jsr stem
        lda hx
        sta hx2
        lda hy
        sta hy2
        jsr ball_defaults
        lda #S_LEAF
        sta shp
        lda size
        sec
        sbc #8
        sta slog
        lda #6
        sta cnt
!:      lda cnt
        and #1
        clc
        adc #3
        jsr ramp_t
        ldy cnt
        lda palm_a,y
        sta tmp
        jsr rand
        and #7
        clc
        adc tmp
        and #127
        jsr leaf_at
        dec cnt
        bpl !-
        jsr head
        lda #S_POD
        jsr set_shape
        lda size
        sec
        sbc #44
        jsr set_slog
        lda #5
        jsr ramp_t
        jsr draw_shape
        jmp refresh
palm_a: .byte 28,18,40,8,50,122,60

// A blades of grass on the foreground
grass:  sta cnt
        jsr no_dirty
        lda tr+6
        sta rampn
        jsr set_ramp
!b:     lda #160
        jsr rand_mod
        sta xp
        tax
        lda #199
        sec
        sbc prof,x
        bcc !n+
        beq !n+
        jsr rand_mod
        ldx xp
        clc
        adc prof,x
        sta yp
        jsr rand
        and #7
        clc
        adc #4
        sta t2                   // length
        jsr rand
        and #1
        sta t3                   // side
        lda #1
        sta lev
!:      ldy yp
        jsr y_dirty
        jsr set_row
        ldx xp
        cpx #160
        bcs !n+
        lda t2
        lsr
        eor #$ff
        clc
        adc #5
        cmp #4
        bcc !c+
        lda #1
!c:     tay
        bne !+
        iny
!:      lda rmp,y
        jsr plot
        dec yp
        jsr rand
        and #3
        bne !+
        lda t3
        asl
        clc
        adc xp
        sec
        sbc #1
        sta xp
!:      dec t2
        bne !---
!n:     dec cnt
        bne !b-
        jmp refresh

// ------------------------------------------------------------------ filled superformula
set_ramp: lda rampn
        ldy far_
        beq !+
        cmp rkeep                // distant plants keep only their main colour
        beq !+
        lda #R_MOUNT
!:      sta tmp
        asl
        asl
        clc
        adc tmp
        tay
        ldx #0
!:      lda RAMP,y
        sta rmp,x
        iny
        inx
        cpx #5
        bne !-
        rts
draw_shape: {
        jsr shape_ptr
        jsr set_ramp
        lda slog
        tax
        lda ex-32,x
        sta rx
        lda slog
        sec
        sbc sq
        bcs !+
        lda #0
!:      tax
        lda ex,x
        sta ry
        eor #$ff
        clc
        adc #1
        sta dy
row:    lda clip_
        beq !go+
        lsr
        bcc !low+
        lda dy                   // upper half
        beq !go+
        bmi !go+
        rts
!low:   lda dy
        bpl *+5
        jmp !nextrow+
!go:    lda dy
        clc
        adc cy
        cmp #200
        bcc *+5
        jmp !nextrow+            // (above the screen: 200 to 255 too)
        sta yp
        tay
        jsr set_row
        jsr y_dirty
        lda dy
        bpl !+
        eor #$ff
        clc
        adc #1
!:      tax
        lda lgy,x
        clc
        adc sq
        sta lyv
        jsr row_bayer
        ldx rx
// one row: logs and angle are the same on both sides of the centre
pix:    stx dx
        lda lgy+128,x            // log(2x): wide pixels
        cmp lyv
        bcc !steep+
        sta lxv
        sbc lyv
        tax
        lda slog
        sec
        sbc lxv
        bcc !out+
        sbc hyp,x
        bcc !out+
        sta u
        ldy atn,x
        jmp !a+
!steep: sbc lyv                  // C = 0: one too low
        eor #$ff                 // = lyv - log
        tax
        lda slog
        sec
        sbc lyv
        bcc !out+
        sbc hyp,x
        bcc !out+
        sta u
        lda #32
        sbc atn,x
        tay
!a:     sty quad                 // angle in the first quarter
        lda dx
        beq !right+
        lda cx                   // left side
        sec
        sbc dx
        cmp #160
        bcs !right+
        tax
        lda dy
        beq !up+
        bmi !up+
        tya
        clc
        adc #64
        bne !go+
!up:    lda #64
        sec
        sbc quad
!go:    jsr pixel
!right: lda cx
        clc
        adc dx
        cmp #160
        bcs !out+
        tax
        lda dy
        beq !up+
        bmi !up+
        lda #128
        sec
        sbc quad
        and #127
        bpl !go+
!up:    lda quad
!go:    jsr pixel
!out:   ldx dx
        dex
        bmi *+5
        jmp pix
!nextrow:
        lda dy
        inc dy
        cmp ry
        beq *+5
        jmp row
        rts
// pixel of column X, angle A, log distance to the largest radius u
pixel:  sta ang
        stx xp
        clc
        adc srot
        and #127
        tay
        lda u
        sec
        sbc (lrp),y
        bcc !no+
        tax                      // X = log(radius / distance)
        lda mode
        beq !ball+
        cmp #M_PETAL
        beq !petal+
        cmp #M_BANDS
        beq !bands+
        cpx #16                  // ring
        bcs !no+
        lda ring_l,x
        bpl !shade+
!no:    rts
!petal: lda (lrp),y
        lsr
        sta tmp
        lda pet,x
        sec
        sbc tmp
        bcs !shade+
        lda #0
        beq !shade+
!bands: lda rho4,x
        ldx ang
        ora fold,x
        tax
        lda dy
        lsr
        and #31
        tay
        lda sph,x
        sec
        sbc bands,y
        bcs !shade+
        lda #0
        beq !shade+
!ball:  lda (lrp),y              // hollows are darker
        lsr
        lsr
        sta tmp
        lda rho4,x
        ldx ang
        ora fold,x
        tax
        lda sph,x
        sec
        sbc tmp
        bcs !shade+
        lda #0
!shade: sta lev
        lda xp
        and #3
        tax
        lda lev
        clc
        adc rbay,x
        tax
        ldy hin,x                // level 0..5
        lda rmp,y
        bmi !no-
        ldx xp
}
// colour A at column X of the current row; X preserved
plot:   sta col
        cpx bx0
        bcs !+
        stx bx0
!:      cpx bx1
        bcc !+
        stx bx1
!:      txa
        lsr
        tay
        bcs !odd+
        ldx col
        lda (bp),y
        and #$0f
        ora x16,x
        sta (bp),y
        tya
        asl
        tax
        rts
!odd:   lda (bp),y
        and #$f0
        ora col
        sta (bp),y
        rts
// thresholds of the current row, by column & 3
row_bayer: lda yp
        and #3
        asl
        asl
        tax
        .for (var i=0;i<4;i++) {
        lda bay+i,x
        sta rbay+i
        }
        rts
// thresholds, mask and ramp of column xp for "dot"
set_column: lda xp
        lsr
        sta cbyte
        lda #$f0
        ldy #0
        bcs !+
        lda #$0f
        ldy #8
!:      sta cmask
        sty cside
        lda xp
        and #3
        tax
        .for (var i=0;i<4;i++) {
        lda bay+4*i,x
        sta rbay+i
        }
        rts
// ramp for "dot": low nibbles, then high nibbles
set_dots: ldx #5
!:      ldy rmp,x
        tya
        sta dots,x
        lda x16,y
        sta dots+8,x
        dex
        bpl !-
        rts
// pixel of level lev on line X of the column; X preserved
.macro Dot() {
        lda rowl,x
        sta bp
        lda rowh,x
        sta bp+1
        txa
        and #3
        tay
        lda lev
        clc
        adc rbay,y
        tay
        lda hin,y
        ora cside
        tay
        lda dots,y
        sta col
        ldy cbyte
        lda (bp),y
        and cmask
        ora col
        sta (bp),y
}
set_row: lda rowl,y
        sta bp
        lda rowh,y
        sta bp+1
        rts
y_dirty: cpy by0
        bcs !+
        sty by0
!:      cpy by1
        bcc !+
        sty by1
!:      rts

// ------------------------------------------------------------------ 16 colours -> multicolour
refresh: {
        lda bx1
        cmp bx0
        bcs !+
        rts
!:      lsr bx0
        lsr bx0
        lsr bx1
        lsr bx1
        lsr by0
        lsr by0
        lsr by0
        lsr by1
        lsr by1
        lsr by1
        lda by0
        sta cr
row:    ldx cr
        lda bx0
        sta cc
        asl
        clc
        adc cell_l,x
        sta src
        lda cell_h,x
        adc #0
        sta src+1
        lda scrl,x
        sta scp
        sta clp
        lda scrh,x
        sta scp+1
        clc
        adc #>($d800-SCR)
        sta clp+1
        lda cc                   // bitmap: row * 320 + column * 8
        sta dst
        lda #0
        sta dst+1
        asl dst
        asl dst
        asl dst
        rol dst+1
        lda dst
        clc
        adc bml,x
        sta dst
        lda dst+1
        adc bmh,x
        sta dst+1
cell:   // read the 16 bytes and count the colours
        .for (var i=0;i<16;i++) {
        .if (i==8 || i==14) inc src+1
        ldy #<(floor(i/2)*80+mod(i,2))
        lda (src),y
        sta cb+i
        tax
        lda hin,x
        tax
        inc hist,x
        lda cb+i
        and #15
        tax
        inc hist,x
        }
        dec src+1
        dec src+1
        // colours present, except black = background
        ldy #0
        .for (var i=15;i>0;i--) {
        lda hist+i
        beq !+
        lda #i
        sta list,y
        iny
!:
        }
        cpy #4
        bcc !few+
        jmp many
!few:   // 3 at most: no choice to make
        lda #0
        sta c1
        sta c2
        sta c3
        sta hist
        cpy #0
        beq !coded+
        .for (var i=0;i<3;i++) {
        ldx list+i
        stx c1+i
        lda #0
        sta hist,x
        .for (var k=0;k<4;k++) {
        lda #(i+1)<<(6-2*k)
        sta code+16*k,x
        }
        cpy #i+1
        beq !coded+
        }
!coded: ldy cc
        ldx c1
        lda x16,x
        ora c2
        sta (scp),y
        lda c3
        sta (clp),y
        .for (var i=0;i<8;i++) {
        ldx cb+2*i
        ldy hin,x
        lda code,y
        ldy lon,x
        ora code+16,y
        ldx cb+2*i+1
        ldy hin,x
        ora code+32,y
        ldy lon,x
        ora code+48,y
        ldy #i
        sta (dst),y
        }
        lda cc
        cmp bx1
        bcs !+
        inc cc
        lda src
        adc #2
        sta src
        bcc !s+
        inc src+1
        clc
!s:     lda dst
        adc #8
        sta dst
        bcc !s+
        inc dst+1
!s:     jmp cell
!:      lda cr
        inc cr
        cmp by1
        bcs !+
        jmp row
!:      rts

// more than 3 colours: the 3 most frequent, the others go to the closest one
many:   sty nlist_
        lda #0
        sta hist
        .for (var i=0;i<3;i++) {
        jsr most
        stx c1+i
        .for (var k=0;k<4;k++) {
        lda #(i+1)<<(6-2*k)
        sta code+16*k,x
        }
        }
        ldy nlist_
!m:     dey
        bmi !end+
        sty t2
        ldx list,y
        lda hist,x
        beq !m-                  // one of the three
        lda #0
        sta hist,x
        lda x16,x
        sta t0
        tay
        lda dist,y               // black
        sta best
        lda #0
        sta t1
        .for (var i=0;i<3;i++) {
        lda c1+i
        ora t0
        tay
        lda dist,y
        cmp best
        bcs !+
        sta best
        lda #i+1
        sta t1
!:
        }
        ldy t1
        .for (var k=0;k<4;k++) {
        lda codes+4*k,y
        sta code+16*k,x
        }
        ldy t2
        jmp !m-
!end:   jmp !coded-
most:   lda #0                   // X = most frequent colour left, removed (the list goes down from 15)
        sta best
        ldy nlist_
        dey
!:      ldx list,y
        lda hist,x
        cmp best
        bcc !+
        beq !same+
        sta best
        stx t1
!:      dey
        bpl !--
        ldx t1
        lda #0
        sta hist,x
        rts
!same:  lda best                 // equal: the highest number, as going up the list
        beq !-
        stx t1
        bne !-
codes:  .byte 0,64,128,192, 0,16,32,48, 0,4,8,12, 0,1,2,3
}

// ------------------------------------------------------------------ tables
.function log2(v) { .return log(v)/log(2) }
bay:    .byte 0,8,2,10, 12,4,14,6, 3,11,1,9, 15,7,13,5
//            sky, top to horizon
sky_t:  .byte 6,6,14,3,1,    0,6,4,10,7,    0,11,5,13,7,   9,2,8,10,7,    0,0,6,14,3,    6,4,14,10,7
mount_t: .byte 6,4,14,3,3,   0,6,4,10,10,   0,11,12,5,13,  9,9,2,8,10,    0,11,6,14,14,  6,6,4,14,10
//            hills, foreground, stems, main, second, third, grass, planet
plant_t: .byte 0,0,4,7,2,0,1,2
        .byte 6,3,9,2,5,7,6,0
        .byte 11,9,8,1,6,7,11,3
        .byte 10,3,9,6,5,2,10,1
        .byte 11,2,4,5,6,7,2,8
        .byte 5,4,7,1,3,0,5,7
RAMP:   .byte 0,2,8,7,7,   0,2,10,7,1,  0,4,10,7,7,  0,6,14,3,1,  0,9,5,13,13
        .byte 0,11,5,13,7, 0,4,14,3,1,  0,9,8,7,1,   0,11,12,15,1, 0,6,4,10,7
        .byte 0,6,5,3,1,   0,2,4,10,1
        .fill 10,0                       // mountains, planet
        .byte 0,2,4,14,3,  0,9,2,10,15,  0,6,14,15,1, 0,2,8,10,1,  0,9,5,3,1
        .byte 0,6,2,8,7,   0,11,14,13,1, 0,4,14,13,7, 0,2,2,10,10, 0,6,6,14,14
        .byte 0,5,5,13,13, 0,4,4,10,10,  0,8,8,7,7,   0,12,15,1,1, 0,6,3,3,1
sky_lev: .fill 200, min(64,floor(i*66/HZ))
stepw:  .fill 64, i<2 ? 20 : floor(58/i)
ring_l: .byte 20,48,56,60,56,8,8,52,58,58,50,44,40,34,24,12
invk1:  .byte 255
        .fill 40, min(255,round(128/(i+1)))
.align $100
.function lcos(i) { .return i>=256 ? 3840 : min(3840, round(-256*log2(cos(i/256*PI/2)))) }
.function lsin(i) { .return i==0 ? 3840 : min(3840, round(-256*log2(sin(i/256*PI/2)))) }
lcosl:  .fill 256, <lcos(i)
lcosh:  .fill 256, >lcos(i)
lsinl:  .fill 256, <lsin(i)
lsinh:  .fill 256, >lsin(i)
corr:   .fill 256, min(255,round(256*log2(1+pow(2,-i*8/256))))
sinb:   .fill 320, 128+round(127*sin(i*2*PI/256))
.align $100
cosb:   .fill 256, 128+round(127*cos(i*2*PI/256))
ex:     .fill 256, min(255,round(pow(2,i/32)))
lgy:    .fill 128, i==0 ? 0 : round(32*log2(i))
        .fill 128, i==0 ? 0 : round(32*log2(2*i))
hyp:    .fill 256, round(16*log2(1+pow(2,-i/16)))
atn:    .fill 256, round(atan(pow(2,-i/32))*64/PI)
rho4:   .fill 256, 16*min(15,floor(16*pow(2,-i/32)))
.function fd(i) { .return abs(i-48) }
fold:   .fill 128, min(15,floor(min(fd(i),128-fd(i))/4))
        .align $100
// sphere lit from the upper left: [distance to the centre][angle to the light]
.function lit(r,a) { .return 0.72*r*cos((a+0.5)/16*PI)+0.7*sqrt(1-r*r) }
sph:    .fill 256, min(63,max(10,round(64*(0.2+0.86*max(0,lit((floor(i/16)+0.5)/16,mod(i,16)))))))
.function rho(i) { .return pow(2,-i/32) }
pet:    .fill 256, i<3 ? 14 : round(63*(0.25+0.75*rho(i)))
rowl:   .fill 200, <(PIC+i*80)
rowh:   .fill 200, >(PIC+i*80)
cell_l: .fill 25, <(PIC+i*640)
cell_h: .fill 25, >(PIC+i*640)
bml:    .fill 25, <(BMP+i*320)
bmh:    .fill 25, >(BMP+i*320)
scrl:   .fill 25, <(SCR+i*40)
scrh:   .fill 25, >(SCR+i*40)
.var rgb = List().add($000000,$ffffff,$68372b,$70a4b2,$6f3d86,$588d43,$352879,$b8c76f,$6f4f25,$433900,$9a6759,$444444,$6c6c6c,$9ad284,$6c5eb5,$959595)
.function comp(c,k) { .return mod(floor(rgb.get(c)/pow(256,k)),256) }
.function cdist(a,b) {
  .var d=0
  .for (var k=0;k<3;k++) .eval d=d+(comp(a,k)-comp(b,k))*(comp(a,k)-comp(b,k))*(k==1?2:1)
  .return min(255,round(sqrt(d)/2))
}
.align $100
dist:   .fill 256, cdist(floor(i/16),mod(i,16))
.align $100
LR:     .fill 12*128,0
skyr:   .fill 5,0
tr:     .fill 8,0
bands:  .fill 32,0
prof:   .fill 161,0
code:   .fill 64,0               // colour -> bits, for each of the 4 pixels of a byte
x16:    .fill 16, i*16
hx2:    .byte 0
hy2:    .byte 0
.errorif * > SPRN, "program too long"
