#!/usr/bin/env bash
# Fetch CC0 3D models for bFrame films into assets/models/.
# All models: Quaternius (quaternius.com), CC0 1.0 public domain.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/assets/models"
fetch() { # name url
  if [[ -s "$ROOT/assets/models/$1" && "${FORCE:-0}" != 1 ]]; then
    echo "assets: $1 present (FORCE=1 to refetch)"; return
  fi
  echo "assets: downloading $1"
  curl -fL --max-time 120 -o "$ROOT/assets/models/$1" "$2"
}
fetch horse.glb "https://screenrove.com/assets/files/quaternius-animated-animals/horse-animated-animals-quaternius.glb"
for m in husky fox stag wolf deer cow; do
  fetch "$m.glb" "https://screenrove.com/assets/files/quaternius-animated-animals/$m-animated-animals-quaternius.glb"
done
fetch helmet.glb "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/DamagedHelmet/glTF-Binary/DamagedHelmet.glb"
fetch boombox.glb "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/BoomBox/glTF-Binary/BoomBox.glb"
fetch lantern.glb "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/Lantern/glTF-Binary/Lantern.glb"
fetch bottle.glb "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/WaterBottle/glTF-Binary/WaterBottle.glb"
fetch cat.glb "https://raw.githubusercontent.com/ivy00johns/petri-dish-of-madness/main/web/public/models/quaternius/cat.glb"
mkdir -p "$ROOT/assets/hdri"
if [[ -s "$ROOT/assets/hdri/sky.hdr" && "${FORCE:-0}" != 1 ]]; then
  echo "assets: sky.hdr present (FORCE=1 to refetch)"
else
  echo "assets: downloading sky.hdr (Poly Haven CC0)"
  curl -fL --max-time 120 -o "$ROOT/assets/hdri/sky.hdr" \
    "https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/1k/kloofendal_48d_partly_cloudy_1k.hdr"
fi
ls -la "$ROOT/assets/models" "$ROOT/assets/hdri"
echo "assets: done. Models are CC0 (Quaternius); see assets/models/README.md"
