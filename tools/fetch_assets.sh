#!/usr/bin/env bash
# Downloads CC0 textures and sky (polyhaven.com) and the OFL Bengali font (google/fonts).
# A missing file is not fatal: the game falls back to plain colours.
set -u
D=assets/dl
mkdir -p "$D"
get() { curl -fsSL --retry 3 -A "BanglaBusSim-build/1.0" -o "$D/$1" "$2" && echo "OK  $1" || { echo "MISSING $1 <- $2"; rm -f "$D/$1"; }; }
T=https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k
for pair in asphalt:asphalt_02 grass:leafy_grass concrete:concrete_floor_02 soil:brown_mud_leaves_01 tin:corrugated_iron brick:red_brick_03; do
  name=${pair%%:*}; id=${pair##*:}
  get "${name}_diff.jpg" "$T/$id/${id}_diff_1k.jpg"
  get "${name}_nor.jpg" "$T/$id/${id}_nor_gl_1k.jpg"
done
get sky.hdr https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/kloofendal_48d_partly_cloudy_puresky_2k.hdr
get bangla.ttf "https://github.com/google/fonts/raw/main/ofl/notosansbengali/NotoSansBengali%5Bwdth%2Cwght%5D.ttf"
