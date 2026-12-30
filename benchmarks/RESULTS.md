# Results

Measured on: Apple M4 Pro, macOS 27.3, Flutter 3.44.2, profile mode, processor held at full clock speed (see README). Window 1280×800 at 2x, display at 120 Hz.

UI and GPU are the mean time per frame on each thread, in milliseconds; total is their sum. ⚠ marks a scenario that could not keep up with the display.

Raw numbers, with percentiles: [`results/2026-12-30-macos-m4pro-v3.6.0.json`](results/2026-12-30-macos-m4pro-v3.6.0.json). How they are measured: [README.md](README.md).

## circles

N small circles drifting.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 1,000 | 0.06 | 0.12 | 0.18 | 119 |  |
| particle_field 1.0.0 | 1,000 | 0.12 | 0.13 | 0.25 | 119 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 1,000 | 0.14 | 0.14 | 0.28 | 119 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 1,000 | 0.03 | 0.33 | 0.36 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 1,000 | 0.04 | 0.33 | 0.36 | 119 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 1,000 | 0.24 | 0.50 | 0.74 | 120 | a particle leaving the edge reappears at a random position (no wrap or bounce) |
| particles_flutter | 5,000 | 0.20 | 0.19 | 0.39 | 119 |  |
| particle_field 1.0.0 | 5,000 | 0.54 | 0.21 | 0.75 | 119 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 5,000 | 0.62 | 0.21 | 0.83 | 120 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 5,000 | 0.05 | 1.17 | 1.22 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 5,000 | 0.11 | 1.16 | 1.27 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 5,000 | 1.13 | 2.09 | 3.22 | 120 | a particle leaving the edge reappears at a random position (no wrap or bounce) |
| particles_flutter | 10,000 | 0.38 | 0.29 | 0.67 | 120 |  |
| particle_field 1.0.0 | 10,000 | 1.03 | 0.31 | 1.34 | 120 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 10,000 | 1.22 | 0.32 | 1.54 | 119 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 10,000 | 0.07 | 2.19 | 2.27 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 10,000 | 0.20 | 2.21 | 2.40 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 10,000 | 2.25 | 4.20 | 6.45 | 120 | a particle leaving the edge reappears at a random position (no wrap or bounce) |
| particles_flutter | 20,000 | 0.73 | 0.47 | 1.21 | 120 |  |
| particle_field 1.0.0 | 20,000 | 2.22 | 0.57 | 2.79 | 120 | renderer only: the package draws a sprite per particle, the movement loop is benchmark code; discs are a 32 px sprite |
| flutter_floating_particles 2.0.0 | 20,000 | 2.52 | 0.52 | 3.04 | 120 | dots wander around a home point (ParticleDirection.none); the package has no free drift with wrapping; opacity twinkles |
| atmospheric_particles 1.1.1 | 20,000 | 0.12 | 4.23 | 4.35 | 120 | one colour and opacity for all particles; radii in 0.25 px steps |
| particles_network 1.9.6 | 20,000 | 0.42 | 4.29 | 4.71 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines switched off (drawNetwork: false); one colour; speed is per frame, set for 120 Hz |
| animated_background 2.0.0 | 20,000 | 4.60 | 8.86 | 13.46 | 109 ⚠ | a particle leaving the edge reappears at a random position (no wrap or bounce) |

## snow

N snowflakes falling.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| simple_snowfall 2.0.0 | 1,000 | 0.05 | 0.13 | 0.18 | 120 | circle sprites, parallax depth, default wind and sway |
| particles_flutter | 1,000 | 0.08 | 0.13 | 0.21 | 119 |  |
| flutter_floating_particles 2.0.0 | 1,000 | 0.13 | 0.14 | 0.27 | 120 | snow preset drawn as plain circles of the reference size (the preset itself uses glowing, spinning 4-12 px snowflakes) |
| atmospheric_particles 1.1.1 | 1,000 | 0.03 | 0.33 | 0.35 | 119 | one colour and opacity for all flakes; straight fall, no sway |
| snowfall_or_anythings 0.0.9 | 1,000 | 0.19 | 0.72 | 0.91 | 120 | circular type (the default snowflake type strokes 18 lines per flake); radius 2-3 px, one colour and opacity |
| simple_snowfall 2.0.0 | 5,000 | 0.18 | 0.22 | 0.40 | 120 | circle sprites, parallax depth, default wind and sway |
| particles_flutter | 5,000 | 0.29 | 0.20 | 0.49 | 120 |  |
| flutter_floating_particles 2.0.0 | 5,000 | 0.58 | 0.22 | 0.80 | 120 | snow preset drawn as plain circles of the reference size (the preset itself uses glowing, spinning 4-12 px snowflakes) |
| atmospheric_particles 1.1.1 | 5,000 | 0.05 | 1.16 | 1.21 | 120 | one colour and opacity for all flakes; straight fall, no sway |
| snowfall_or_anythings 0.0.9 | 5,000 | 0.87 | 3.04 | 3.91 | 120 | circular type (the default snowflake type strokes 18 lines per flake); radius 2-3 px, one colour and opacity |

## confetti

N pieces of confetti in the air.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 500 | 0.07 | 0.13 | 0.20 | 120 | rotating, flipping rectangles kept in the air by repeated bursts |
| flutter_floating_particles 2.0.0 | 500 | 0.07 | 0.13 | 0.20 | 119 | steady emitter (count/2 per second, mean life 2 s) instead of volleys; spinning squares, no flip, fade over the last 30% of life |
| flutter_confetti 0.9.2 | 500 | 0.26 | 0.72 | 0.98 | 120 | Confetti widget with a controller, launched every half second; tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz |
| confetti 0.8.0 | 500 | 0.40 | 0.66 | 1.06 | 120 | no lifetime or count setting in the package: a piece stays until it leaves the screen, so the scene holds the count by pausing and resuming emission from the particleStatsCallback; about 88% of the counted pieces are inside the window (all of them are in the other confetti scenes) |
| particles_flutter | 2,000 | 0.21 | 0.15 | 0.36 | 119 | rotating, flipping rectangles kept in the air by repeated bursts |
| flutter_floating_particles 2.0.0 | 2,000 | 0.23 | 0.16 | 0.39 | 120 | steady emitter (count/2 per second, mean life 2 s) instead of volleys; spinning squares, no flip, fade over the last 30% of life |
| flutter_confetti 0.9.2 | 2,000 | 0.92 | 2.35 | 3.27 | 120 | Confetti widget with a controller, launched every half second; tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz |
| confetti 0.8.0 | 2,000 | 1.62 | 2.30 | 3.92 | 120 | no lifetime or count setting in the package: a piece stays until it leaves the screen, so the scene holds the count by pausing and resuming emission from the particleStatsCallback; about 88% of the counted pieces are inside the window (all of them are in the other confetti scenes) |
| particles_flutter | 5,000 | 0.48 | 0.20 | 0.68 | 119 | rotating, flipping rectangles kept in the air by repeated bursts |
| flutter_floating_particles 2.0.0 | 5,000 | 0.53 | 0.20 | 0.73 | 119 | steady emitter (count/2 per second, mean life 2 s) instead of volleys; spinning squares, no flip, fade over the last 30% of life |
| flutter_confetti 0.9.2 | 5,000 | 2.27 | 5.37 | 7.63 | 120 | Confetti widget with a controller, launched every half second; tilting quadrilaterals of about 10 px, physics at a fixed 60 Hz |
| confetti 0.8.0 | 5,000 | 4.15 | 5.18 | 9.34 | 120 | no lifetime or count setting in the package: a piece stays until it leaves the screen, so the scene holds the count by pausing and resuming emission from the particleStatsCallback; about 88% of the counted pieces are inside the window (all of them are in the other confetti scenes) |

## network

N dots joined by lines when closer than 110 px.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 300 | 0.11 | 0.17 | 0.28 | 120 | dots joined by lines when closer than 110 px |
| particles_network 1.9.6 | 300 | 0.09 | 1.90 | 1.98 | 120 | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines within 110 px, all pairs; radius 1-3 px (reference 2); speed is per frame, set for 120 Hz |
| flutter_floating_particles 2.0.0 | 300 | 0.22 | 1.86 | 2.08 | 120 | network preset; lines within 110 px (maxDistance 116, of which the faintest 5% are not drawn) in 4 opacity steps; dots wander around a home point |
| particles_flutter | 1,000 | 0.80 | 0.47 | 1.27 | 119 | dots joined by lines when closer than 110 px |
| particles_network 1.9.6 | 1,000 | 0.49 | 23.47 | 23.96 | 43 ⚠ | v1.9.6, not the latest: 1.9.7 needs Flutter >= 3.50 and has a new default line renderer; lines within 110 px, all pairs; radius 1-3 px (reference 2); speed is per frame, set for 120 Hz |
| flutter_floating_particles 2.0.0 | 1,000 | 1.36 | 25.14 | 26.50 | 40 ⚠ | network preset; lines within 110 px (maxDistance 116, of which the faintest 5% are not drawn) in 4 opacity steps; dots wander around a home point |

## fading

N circles animating color, size and opacity.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 1,000 | 0.10 | 0.13 | 0.23 | 120 | color, scale and opacity animated over each lifetime |
| particles_flutter | 5,000 | 0.38 | 0.19 | 0.57 | 119 | color, scale and opacity animated over each lifetime |

## glow

N circles with a blurred halo.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 100 | 0.03 | 0.12 | 0.15 | 120 | every particle has a blurred halo |
| particles_flutter | 500 | 0.05 | 0.13 | 0.18 | 119 | every particle has a blurred halo |
| particles_flutter | 2,000 | 0.14 | 0.19 | 0.33 | 120 | every particle has a blurred halo |

## fire

ParticleEffect.fire.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 456 | 0.14 | 0.40 | 0.54 | 120 |  |

## emoji

ParticleEffect.emoji.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 300 | 0.05 | 0.13 | 0.18 | 119 |  |

## fireworks

ParticleEffect.fireworks.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 70 | 0.30 | 1.44 | 1.74 | 120 |  |

## images

N image particles, three images mixed.

| Package | N | UI ms | GPU ms | Total ms | fps | Notes |
|---|--:|--:|--:|--:|--:|---|
| particles_flutter | 300 | 0.04 | 0.12 | 0.17 | 120 | three 64 px images, turning and drifting |
| particles_flutter | 1,000 | 0.09 | 0.14 | 0.22 | 119 | three 64 px images, turning and drifting |
