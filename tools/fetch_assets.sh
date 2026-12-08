#!/usr/bin/env bash
# Downloads photographed CC0 skies and textures (polyhaven.com), a water normal map
# (three.js, MIT) and the OFL Bengali font. A missing file is not fatal: the game has fallbacks.
set -u
D=assets/dl
mkdir -p "$D"
get() {  # get <file> <url>...  tries each url until one works
  out=$1; shift
  for url in "$@"; do
    if curl -fsSL --retry 3 -A "SeaTrader-build/1.0" -o "$D/$out" "$url"; then echo "OK  $out <- ${url##*/}"; return; fi
  done
  rm -f "$D/$out"; echo "MISSING $out"
}
tex() {  # tex <name> <asset id>...
  name=$1; shift
  d=(); n=()
  for id in "$@"; do
    d+=("https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/$id/${id}_diff_1k.jpg")
    n+=("https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/$id/${id}_nor_gl_1k.jpg")
  done
  get "${name}_diff.jpg" "${d[@]}"
  get "${name}_nor.jpg" "${n[@]}"
}
sky() {  # sky <name> <asset id>...
  name=$1; shift
  u=()
  for id in "$@"; do u+=("https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/${id}_2k.hdr"); done
  get "sky_${name}.hdr" "${u[@]}"
}
tex rust rust_coarse_01 rusty_metal_03 rusty_metal_02
tex concrete concrete_floor_02
tex tin corrugated_iron
tex grass leafy_grass aerial_grass_rock
tex sand coast_sand_01 aerial_beach_01 sand_01
tex rock rock_face aerial_rocks_02 rock_wall_08
sky day kloofendal_48d_partly_cloudy_puresky
sky clear kloofendal_43d_clear_puresky qwantani_noon_puresky
sky overcast kloofendal_overcast_puresky overcast_soil_puresky
sky sunset qwantani_sunset_puresky belfast_sunset_puresky qwantani_dusk_2_puresky
sky night qwantani_night_puresky kloppenheim_02_puresky
get waternormals.jpg "https://raw.githubusercontent.com/mrdoob/three.js/r170/examples/textures/waternormals.jpg"
get bangla.ttf "https://github.com/google/fonts/raw/main/ofl/notosansbengali/NotoSansBengali%5Bwdth%2Cwght%5D.ttf"
