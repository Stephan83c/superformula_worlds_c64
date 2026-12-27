# Superformula Worlds: imaginary planets on the Commodore 64

A stock 1 MHz C64 invents a planet, gives it a name and a tune, then paints it before your eyes. Every plant grows from a single
equation, Johan Gielis' [superformula](https://en.wikipedia.org/wiki/Superformula). Press **SPACE** for another world: everything is
drawn at random, in the spirit of the early days of *No Man's Sky*.

![Title page](docs/title.png)

| Dusk | Desert | Toxic | Tablelands | Night |
|---|---|---|---|---|
| ![Dusk](docs/dusk.png) | ![Desert](docs/desert.png) | ![Toxic](docs/toxic.png) | ![Tablelands](docs/tablelands.png) | ![Night](docs/night.png) |

## How to use

Download `worlds.prg` or `worlds.d64` from the [latest release](../../releases/latest).

`LOAD"WORLDS",8` then `RUN`. **SPACE** or the fire button (port 2) takes off, then paints a new planet once the current one is finished.
A picture takes less than 20 seconds.

PAL (50 Hz) and NTSC (60 Hz) are detected at start. The 50 Hz version was tested on a C64 Ultimate and in VICE, the 60 Hz version in VICE only.

## What is inside

- **Plants**: each planet grows five species out of ten (flowers, giant mushrooms, pod totems, tufted trees, palms, reeds, lanterns, cacti, agaves,
  curled ferns), in its own colours, with shapes computed anew. Scale, squash and
  the superformula itself are additions of logarithms: no multiplication per pixel.
- **Mountains**: a simplified *Uber Noise*, after the technique Hello Games presented for *No Man's Sky*. Five octaves of 2D noise make a height map,
  drawn in 14 slices from front to back: peaks, tablelands, dunes, canyons or alps, sometimes with snow.
- **Sky**: up to two bodies (a banded planet, often with a ring, and a moon), up to two floating islands, stars, and a lake that mirrors the shore.
- **Colours**: the picture is painted in 16 colours in memory, then each cell of the multicolour bitmap keeps its three most frequent ones plus black.
- **Names** built from syllables, shown with the prompt in the opened top and bottom borders.
- **Space music** composed for each planet: a slow drone, a filtered sequence and a sparse melody with echoes.

## Build

You need [Kick Assembler](http://theweb.dk/KickAssembler/) (Java).

```
make KICKASS=/path/KickAss.jar      # build/worlds.prg
make vice                           # run it in VICE
make deploy ULTIMATE=address        # run it on a C64 Ultimate
make d64                            # disk image (needs c1541)
```

## Credits

Stephan, with the help of Claude. Superformula: Johan Gielis, 2003. The superformula code comes from the
[SUPERFORMULA demo](https://github.com/Stephan83c/Demo_Superformula_C64). Not affiliated with Hello Games.

License: [GPL-3.0](LICENSE).
