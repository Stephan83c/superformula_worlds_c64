# Superformula Worlds (repository superformula_worlds_c64, 2026-12-27)

Shared knowledge base (not in this repository, in French): `../BaseC64/`. On-screen texts, comments and notes are in **English**.

- `make` → `build/worlds.prg`; `make vice`, `make deploy` (C64 Ultimate), `make d64`.
- `world.asm` memory map, startup, themes, sky, plants, filled superformula, conversion to multicolour; `world_title.asm` title page;
  `world_flora.asm` choice of species, colours and shapes, five of the ten species; `world_text.asm` IRQ and texts (sprites in the opened borders); `world_music.asm` music; `world_noise.asm` relief.
- `random.asm` is a copy from Demo_C64 (SUPERFORMULA); `shape.asm` and `zp.asm` come from it but were cut down and changed: do not copy them back.
- Everything is drawn in a 16-colour picture at `$8000`, then `refresh` converts the changed cells (3 most frequent colours + black).
- The IRQ owns `$D011` (write `d011v`) and has its own random generator (`mrand`): never call `rand` from it. Every handler sets the next line,
  THEN clears `$D019` (otherwise the interrupts can chain for ever on the real machine).
- Relief: 14 slices drawn front to back (`ymin`), 5 kinds. **One range only, shown at once**: a distant second range was "too much".
- Plants must **vary from planet to planet** (explicit request): 5 species out of 10, 6 colour ramps out of 27 (never that of the ground), 2 kinds of
  stems, two versions of the main shapes; `dress` picks the colours of each plant.
- 0 to 2 bodies (`bodies`) and 0 to 2 islands (`isles`): explicit request, not always both.
- Each layer is filled down to where the next one can start (hills to 200, lake to 160): otherwise the sky shows through between two layers.
- Music must stay **smooth** (explicit request): soft attacks, triangle or pulse, light resonance, melody by neighbouring chord tones, filter on
  11 bits and pulse width on 12 bits without steps.
- Melody vibrato: 3 cents at most, after 24 frames; echoes never glide.
- 17-19 s per world at 1 MHz (about 30 before the optimisation of 2026-12-27, same pictures to the pixel for 10 seeds). Speed comes from: cells with
  3 colours or fewer converted without sorting, tables per octave (`octv`), both sides of a shape row sharing logs and angle, `Dot` for columns.
  Changing the order of the `rand` calls changes the worlds: compare pictures with fixed seeds BEFORE touching it.
