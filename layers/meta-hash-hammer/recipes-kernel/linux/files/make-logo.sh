#!/bin/bash
# Makes hash-hammer-logo.ppm, the picture the kernel shows on the front panel
# while the miner starts. Needs ImageMagick 7. Not part of the build.
# usage: make-logo.sh <hash-hammer>/hash-hammer-ui/assets/images/hh_logo.png hash-hammer-logo.ppm
#
# The kernel wants a plain text PPM with at most 224 colours. The panel is
# mounted upside down and the console is not turned, so the picture is.
set -euo pipefail
src=$1 out=$2 t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
# Coverage of the dark drawing on white, 4000x4000.
magick "$src" -background white -alpha remove -alpha off -colorspace Gray -negate -level 0,86% "$t/mask.png"
# Lettering = the two boxes right of and below the hammer; the rest is the hammer.
magick -size 4000x4000 xc:black -fill white -draw 'rectangle 1400,2150 3999,2720 rectangle 800,2640 3999,3999' "$t/letters.png"
magick -size 4000x4000 xc:'#fbbf24' \( -size 4000x4000 xc:'#f8fafc' \) "$t/letters.png" -composite "$t/colour.png"
magick -size 4000x4000 xc:black "$t/colour.png" "$t/mask.png" -composite "$t/full.png"
# 240x304: the panel is 320 high, 16 lines stay with the (empty) text console.
# They end up at the top of the mounted panel, so the logo sits 8 lines above
# the middle of this picture to be in the middle of the glass.
magick "$t/full.png" -fuzz 10% -trim +repage -filter Lanczos -resize 220x \
  -gravity center -background black -extent 240x304+0+8 "$t/upright.png"
magick "$t/upright.png" -rotate 180 +dither -colors 128 -depth 8 -compress none "$out"
