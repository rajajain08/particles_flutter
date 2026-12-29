# Results

Measured on: Apple M4 Pro, macOS 27.3, Flutter 3.44.2, profile mode. Window 1280×800 at 2x, display at 120 Hz.

UI and GPU are the mean time per frame on each thread, in milliseconds; total is their sum. ⚠ marks a scenario that could not keep up with the display.

Raw numbers, with percentiles: [`results/2026-12-30-macos-m4pro.json`](results/2026-12-30-macos-m4pro.json). How they are measured: [README.md](README.md).

## circles

N small circles drifting.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 1,000 | 0.16 | 0.26 | 0.42 | 120 |  |
| particle_field 1.0.0 | 1,000 | 0.20 | 0.23 | 0.43 | 120 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 1,000 | 0.23 | 0.24 | 0.46 | 120 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| particles_network 1.9.6 | 1,000 | 0.11 | 0.41 | 0.52 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| atmospheric_particles 1.1.1 | 1,000 | 0.11 | 0.43 | 0.54 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| animated_background 2.0.0 | 1,000 | 0.33 | 0.60 | 0.93 | 120 | a particle leaving the edge reappears at a random position (no wrap or bounce) |
| particles_flutter | 5,000 | 0.36 | 0.30 | 0.66 | 119 |  |
| particle_field 1.0.0 | 5,000 | 0.62 | 0.31 | 0.93 | 120 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 5,000 | 0.70 | 0.33 | 1.04 | 120 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 5,000 | 0.13 | 1.27 | 1.40 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 5,000 | 0.19 | 1.24 | 1.43 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 5,000 | 1.20 | 2.23 | 3.43 | 120 | a particle leaving the edge reappears at a random position (no wrap or bounce) |
| particles_flutter | 10,000 | 0.62 | 0.41 | 1.03 | 120 |  |
| particle_field 1.0.0 | 10,000 | 1.12 | 0.42 | 1.54 | 120 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 10,000 | 1.32 | 0.44 | 1.76 | 120 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 10,000 | 0.15 | 2.31 | 2.46 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 10,000 | 0.28 | 2.29 | 2.57 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 10,000 | 2.28 | 4.24 | 6.52 | 120 | a particle leaving the edge reappears at a random position (no wrap or bounce) |
| particles_flutter | 20,000 | 1.22 | 0.63 | 1.85 | 119 |  |
| particle_field 1.0.0 | 20,000 | 2.29 | 0.66 | 2.95 | 120 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 20,000 | 2.66 | 0.66 | 3.32 | 120 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 20,000 | 0.19 | 4.39 | 4.59 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 20,000 | 0.49 | 4.40 | 4.89 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 20,000 | 4.54 | 8.57 | 13.11 | 114 ⚠ | a particle leaving the edge reappears at a random position (no wrap or bounce) |

## snow

N snowflakes falling.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| simple_snowfall 2.0.0 | 1,000 | 0.12 | 0.22 | 0.34 | 120 | circle sprites, parallax depth, default wind and sway |
| particles_flutter | 1,000 | 0.17 | 0.22 | 0.38 | 120 |  |
| flutter_floating_particles 2.0.0 | 1,000 | 0.21 | 0.23 | 0.44 | 120 | snow preset drawn as plain circles of the reference size (the preset itself uses glowing, spinning 4-12 px snowflakes) |
| atmospheric_particles 1.1.1 | 1,000 | 0.11 | 0.43 | 0.54 | 120 | one colour and opacity for all flakes; straight fall, no sway |
| snowfall_or_anythings 0.0.9 | 1,000 | 0.25 | 0.82 | 1.08 | 120 | circular type (the default snowflake type strokes 18 lines per flake); radius 2-3 px, one colour and opacity |
| simple_snowfall 2.0.0 | 5,000 | 0.24 | 0.29 | 0.53 | 120 | circle sprites, parallax depth, default wind and sway |
| particles_flutter | 5,000 | 0.47 | 0.30 | 0.77 | 122 |  |
| flutter_floating_particles 2.0.0 | 5,000 | 0.66 | 0.33 | 0.99 | 120 | snow preset drawn as plain circles of the reference size (the preset itself uses glowing, spinning 4-12 px snowflakes) |
| atmospheric_particles 1.1.1 | 5,000 | 0.13 | 1.27 | 1.41 | 120 | one colour and opacity for all flakes; straight fall, no sway |
| snowfall_or_anythings 0.0.9 | 5,000 | 0.92 | 3.21 | 4.13 | 120 | circular type (the default snowflake type strokes 18 lines per flake); radius 2-3 px, one colour and opacity |

## confetti

N pieces of confetti in the air.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 500 | 0.14 | 0.19 | 0.33 | 122 | rotating, flipping rectangles kept in the air by repeated bursts |
| flutter_floating_particles 2.0.0 | 500 | 0.15 | 0.21 | 0.36 | 120 | steady emitter (count/2 per second, mean life 2 s) instead of volleys; spinning squares, no flip, fade over the last 30% of life |
| flutter_confetti 0.9.2 | 500 | 0.40 | 0.86 | 1.26 | 120 | Confetti widget with a controller, launched every half second; tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz |
| confetti 0.8.0 | 500 | 0.50 | 0.78 | 1.28 | 120 | no lifetime or count setting in the package: a piece stays until it leaves the screen, so the scene holds the count by pausing and resuming emission from the particleStatsCallback; about 88% of the counted pieces are inside the window (all of them are in the other confetti scenes) |
| flutter_floating_particles 2.0.0 | 2,000 | 0.29 | 0.22 | 0.51 | 120 | steady emitter (count/2 per second, mean life 2 s) instead of volleys; spinning squares, no flip, fade over the last 30% of life |
| particles_flutter | 2,000 | 0.31 | 0.26 | 0.56 | 120 | rotating, flipping rectangles kept in the air by repeated bursts |
| flutter_confetti 0.9.2 | 2,000 | 1.10 | 2.63 | 3.73 | 120 | Confetti widget with a controller, launched every half second; tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz |
| confetti 0.8.0 | 2,000 | 1.63 | 2.37 | 4.00 | 120 | no lifetime or count setting in the package: a piece stays until it leaves the screen, so the scene holds the count by pausing and resuming emission from the particleStatsCallback; about 88% of the counted pieces are inside the window (all of them are in the other confetti scenes) |
| flutter_floating_particles 2.0.0 | 5,000 | 0.59 | 0.26 | 0.85 | 120 | steady emitter (count/2 per second, mean life 2 s) instead of volleys; spinning squares, no flip, fade over the last 30% of life |
| particles_flutter | 5,000 | 0.62 | 0.34 | 0.97 | 120 | rotating, flipping rectangles kept in the air by repeated bursts |
| flutter_confetti 0.9.2 | 5,000 | 2.59 | 5.68 | 8.27 | 120 | Confetti widget with a controller, launched every half second; tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz |
| confetti 0.8.0 | 5,000 | 4.85 | 5.32 | 10.18 | 120 | no lifetime or count setting in the package: a piece stays until it leaves the screen, so the scene holds the count by pausing and resuming emission from the particleStatsCallback; about 88% of the counted pieces are inside the window (all of them are in the other confetti scenes) |

## network

N dots joined by lines when closer than 110 px.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 300 | 0.19 | 0.80 | 1.00 | 120 | dots joined by lines when closer than 110 px |
| particles_network 1.9.6 | 300 | 0.17 | 1.96 | 2.13 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines within 110 px, all pairs; radius 1-3 px (reference 2); speed is per frame, set for 120 Hz |
| flutter_floating_particles 2.0.0 | 300 | 0.31 | 1.99 | 2.30 | 120 | network preset; lines within 110 px (maxDistance 116, of which the faintest 5% are not drawn) in 4 opacity steps; dots wander around a home point |
| particles_flutter | 1,000 | 0.76 | 6.72 | 7.48 | 120 | dots joined by lines when closer than 110 px |
| particles_network 1.9.6 | 1,000 | 0.58 | 24.22 | 24.80 | 41 ⚠ | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines within 110 px, all pairs; radius 1-3 px (reference 2); speed is per frame, set for 120 Hz |
| flutter_floating_particles 2.0.0 | 1,000 | 1.38 | 25.63 | 27.01 | 38 ⚠ | network preset; lines within 110 px (maxDistance 116, of which the faintest 5% are not drawn) in 4 opacity steps; dots wander around a home point |

## fading

N circles animating color, size and opacity.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 1,000 | 0.18 | 0.23 | 0.40 | 120 | color, scale and opacity animated over each lifetime |
| particles_flutter | 5,000 | 0.51 | 0.31 | 0.82 | 120 | color, scale and opacity animated over each lifetime |

## glow

N circles with a blurred halo.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 100 | 0.11 | 0.25 | 0.36 | 120 | every particle has a blurred halo |
| particles_flutter | 500 | 0.14 | 0.23 | 0.37 | 120 | every particle has a blurred halo |
| particles_flutter | 2,000 | 0.23 | 0.29 | 0.53 | 120 | every particle has a blurred halo |

## fire

ParticleEffect.fire.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 456 | 0.23 | 0.50 | 0.72 | 120 |  |

## emoji

ParticleEffect.emoji.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 300 | 0.22 | 1.15 | 1.37 | 120 |  |

## fireworks

ParticleEffect.fireworks.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 70 | 0.43 | 1.73 | 2.16 | 120 |  |
