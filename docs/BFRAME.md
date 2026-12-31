# bFrame

AI-native cinematic production environment on the Bloodshot engine
(MIT, Copyright © 2026 Anomaly — see ../LICENSE, ../bframe/NOTICE.md).

Brief → directors → shots → compiled scenes / generated film code →
path-traced film. AI thinks like a film director; bFrame is the
deterministic production engine.

## Layers

- `src/` — Bloodshot engine: modeling, path tracing, simulation,
  compositing, timeline, sound mastering, agent CLI. Internal
  `bloodshot.*` namespaces unchanged for upstream merges.
- `bframe/` — original bFrame layer (workspace member):
  - `src/scene.blood` etc. — deterministic scene-JSON kernel
    ("a film is data": same scene + frame = same evaluated state),
    variant axes, brand kit
  - `src/director.blood` — Script/Shot/Art directors, project IR
    with stable shot IDs, strict validation, Scene Compiler,
    objective evaluation
  - `src/bridge.blood` — director project → Bloodshot film code
    (lathe hero, ring, cyclorama, area lights, per-shot camera,
    beat-grid audio mastered -14 LUFS); variant matrix
    headlines × formats × offers
  - `src/mcp.blood` — MCP server: bframe_direct / bframe_compile /
    bframe_bridge / bframe_evaluate
  - `src/studio.blood` — project panel: storyboard, shot inspector,
    evaluation, bridge button
  - `src/main.blood` — layer CLI: --bridge, --variants, --mcp

## CLI

- `./scripts/bframe` — product CLI (delegates to engine CLI;
  `./scripts/bloodshot` kept for upstream compatibility)
- `./scripts/bframe demo bframe_nova` — directed commercial demo
- Layer CLI: `blood build bloodframe.main.main` then
  `--bridge "brief" "Product" out.blood`,
  `--variants "brief" "Product" outdir/`, `--mcp`

## Status (2026-12-31)

- Fork base: anomalyco/bloodshot dev @ c524d08; upstream HEAD
  c242078 same day (refactors, no API break expected)
- Whole workspace `blood check` clean on pinned Blood 0.0.23
- Generated Nova film + variant films check in-tree
- Native render/studio window need a GPU machine (VM has none)

## Upstream sync

1. On GitHub: fork → Sync fork (dev) — or merge upstream/dev locally
2. Conflicts expected only in: README.md, workspace.blood,
   src/cli/bloodshot.blood (demo registry), src/examples/flagship/
   (generated films). Everything in bframe/ is ours alone.
3. `./scripts/install-toolchain.sh` if Blood pin changed
4. `blood check` whole workspace; regenerate bframe_nova via
   layer CLI --bridge; re-register demo if CLI changed
5. Never rename bloodshot.* namespaces — sync cost stays near zero

## Roadmap

1. Studio: brief input, project open/save, storyboard thumbnails
2. Patch proposals: structured shot edits with staleness checks
3. MCP preview/evaluate against engine renders
4. Variants: render queue + contact sheets per matrix cell
