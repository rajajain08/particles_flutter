#!/usr/bin/env bash
# Turns the frames written by tool/render_previews.dart into the README
# preview GIFs under doc/previews/.
#
#   flutter test tool/render_previews.dart && tool/make_gifs.sh
#
# Needs ffmpeg.
set -euo pipefail

cd "$(dirname "$0")/.."
frames="${PREVIEW_OUT:-build/previews}"
out="doc/previews"
mkdir -p "$out"

palette() { # <fps> <colors>
  printf 'fps=%s,split[a][b];[a]palettegen=max_colors=%s:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle' "$1" "$2"
}

gif() { # <name> <fps> <colors>
  ffmpeg -y -loglevel error -framerate 30 -i "$frames/$1/f_%04d.png" \
    -vf "scale=360:-1:flags=lanczos,$(palette "$2" "$3")" "$out/$1.gif"
  printf '%-18s %s\n' "$1" "$(du -h "$out/$1.gif" | cut -f1)"
}

# Busy scenes get fewer frames and colors to keep the files small.
gif snow 20 64
gif rain 15 48
gif starfield 20 64
gif fireflies 20 96
gif bubbles 20 64
gif embers 20 96
gif confetti 20 128
gif confetti_burst 20 128
gif fireworks 20 96
gif network 15 32
gif emoji 20 128
gif hearts 20 96
gif sparkles 20 64
gif petals 20 64
gif shooting_stars 20 48
gif confetti_shapes 20 128
gif confetti_rain 20 128
gif fire 12 56
gif text 20 48
gif text_morph 20 96
gif text_pointer 20 48
gif shape 20 96
gif shape_image 20 96
gif swarm 20 64
gif bokeh 15 128
gif smoke 15 48
gif smoke_plume 15 48
gif warp 20 48
gif warp_accelerating 20 48
gif trail 20 96

# Hero: six effects in a 3x2 grid, looping. Every input is cut to the same
# length so the palette pass sees a finite stream.
seconds=3.6
tile() {
  printf -- '-stream_loop -1 -t %s -framerate 30 -i %s/%s/f_%%04d.png ' \
    "$seconds" "$frames" "$1"
}
# shellcheck disable=SC2046
ffmpeg -y -loglevel error \
  $(tile confetti) $(tile snow) $(tile fireworks) \
  $(tile network) $(tile fireflies) $(tile rain) \
  -filter_complex "\
[0]scale=280:-1:flags=lanczos[a];[1]scale=280:-1:flags=lanczos[b];[2]scale=280:-1:flags=lanczos[c];\
[3]scale=280:-1:flags=lanczos[d];[4]scale=280:-1:flags=lanczos[e];[5]scale=280:-1:flags=lanczos[f];\
[a][b][c][d][e][f]xstack=inputs=6:layout=0_0|w0_0|w0+w1_0|0_h0|w0_h0|w0+w1_h0,$(palette 15 160)" \
  "$out/hero.gif"
printf '%-18s %s\n' "hero" "$(du -h "$out/hero.gif" | cut -f1)"
