# bFrame 3D models

Real glTF models used by scene films (e.g. `bframe_cat_sea`).
Fetch with `./scripts/bframe assets` (or `bash scripts/bframe-assets.sh`).
Binaries are gitignored; this README is the record.

| File | Model | Author | License | Source |
|---|---|---|---|---|
| horse.glb | Horse (Ultimate Animated Animals) | Quaternius | CC0 1.0 | screenrove.com mirror of quaternius.com pack |
| cat.glb | Cat | Quaternius | CC0 1.0 | poly.pizza/m/2f54vbV0In (mirror) |
| husky/fox/stag/wolf/deer/cow.glb | Ultimate Animated Animals | Quaternius | CC0 1.0 | screenrove.com mirror |

CC0 = public domain: commercial use, no attribution required (credited anyway).

Loader status: engine glTF import resolves meshes, PBR materials and
textures. Skinned models currently load in **bind pose**; joint-palette
animation sampling (gallop/idle clips inside the files) is future work.
Films animate the whole model (bob/pitch) meanwhile and fall back to
procedural shapes when a model file is missing.

HDRI sky: `assets/hdri/sky.hdr` — Kloofendal 48d Partly Cloudy, Poly Haven, CC0.
Directed films load it as daylight dome + sun disk when present.
| helmet/boombox/lantern/bottle.glb | glTF Sample Assets (textured PBR) | Khronos | CC0 1.0 | github.com/KhronosGroup/glTF-Sample-Assets |
