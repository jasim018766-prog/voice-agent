#!/usr/bin/env bash
# Downloads the OFL Bengali font (google/fonts). Without it the game uses the engine font.
set -u
D=assets/dl
mkdir -p "$D"
get() { curl -fsSL --retry 3 -o "$D/$1" "$2" && echo "OK  $1" || { echo "MISSING $1 <- $2"; rm -f "$D/$1"; }; }
get bangla.ttf "https://github.com/google/fonts/raw/main/ofl/notosansbengali/NotoSansBengali%5Bwdth%2Cwght%5D.ttf"
