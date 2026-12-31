# bFrame

AI-native cinematic production environment on the Bloodshot engine
(MIT, Copyright © 2026 Anomaly — see ../LICENSE, ../bframe/NOTICE.md).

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
  - `src/mcp.blood` — MCP server tools (direct/compile/evaluate)

## CLI

`./scripts/bframe` is the product CLI (delegates to the engine CLI).
`./scripts/bloodshot` remains for upstream compatibility.

## Roadmap

1. Bridge: director shots compile to Bloodshot film code
   (path-traced hero rendering of directed projects)
2. Studio: project/storyboard UI over the director IR
3. Variants: headline/format/offer axes through the engine
4. MCP expansion: preview/evaluate/patch against the engine
