// Zero page and variables shared by the superformula, the random generator and the music
.pc = $02 "ZP" virtual
rnd:    .word 0
p0:     .byte 0           // products
p1:     .byte 0
p2:     .byte 0
ml:     .byte 0
mh:     .byte 0
mn:     .byte 0
t0:     .byte 0
t1:     .byte 0
t2:     .byte 0
t3:     .byte 0
// superformula
kk:     .byte 0
phl:    .byte 0
phh:    .byte 0
gmaxl:  .byte 0
gmaxh:  .byte 0
l1l:    .byte 0
l1h:    .byte 0
suml:   .byte 0
sumh:   .byte 0
// interrupt only
it0:    .byte 0
it1:    .byte 0
it2:    .byte 0
mt0:    .byte 0
.label ZPNEXT=*

.pc = $c300 "Variables" virtual
Gl:     .fill 128,0       // log of the radius, 128 angles
Gh:     .fill 128,0
is_pal: .byte 0
pm:     .byte 0           // parameters of the shape being computed
pk1:    .byte 0
pk2:    .byte 0
pk3:    .byte 0
.label seed0 = $02a7
