#!/usr/bin/env bash
# Downloads the OFL Bengali font used by the HUD. A missing file is not fatal: the game falls back to the default font.
set -u
D=assets/dl
mkdir -p "$D"
curl -fsSL --retry 3 -A "BDBus-build/1.0" -o "$D/bangla.ttf" \
  "https://github.com/google/fonts/raw/main/ofl/notosansbengali/NotoSansBengali%5Bwdth%2Cwght%5D.ttf" \
  && echo "OK  bangla.ttf" || { rm -f "$D/bangla.ttf"; echo "MISSING bangla.ttf"; }
