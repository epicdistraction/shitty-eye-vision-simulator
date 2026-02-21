# Vision Impairment Simulator (Godot 4.x)

A polished technical demo that combines procedural 3D generation, first-person controls, full-screen post effects, particle-like screen-space simulation, and in-app artifact authoring tools.

## Disclaimer
This is a visual simulation tool / technical demo. It is **not** medical software.

## Godot Version
Built for **Godot 4.6**.

## Run
1. Open this folder as a Godot project.
2. Press **Play** (`F5`).
3. Main scene: `res://scenes/Main.tscn`.

## Controls
- `WASD`: move
- `Shift`: sprint
- Mouse: look
- `Esc`: toggle mouse capture
- `T`: toggle Normal / Impaired vision
- Right-side control panel: all simulation parameters

## Included Features
- Procedural desert terrain (noise + dune waves)
- Procedural vegetation scatter (cactus, tumbleweeds, shrubs, mesquite-like trees)
- Near/mid/far object distribution
- First-person camera controls with smooth movement
- Vision mode toggle (`T`)
- Asymmetric overlapping ellipse field mask (left smaller than right)
- Blue shimmering inner-edge highlights
- Subtle edge wobble distortion
- Two floater classes (small sharp, large blurry) in screen space
- Floater momentum + damping + downward settle with decay
- Motion-triggered haze cloud with cap + slow dissipation
- Floater template editor (paint, erase, assign class, count weight, save/load)
- Haze mask editor (paint density mask, save/load, preview)
- Preset save/load for full simulation config
- Default preset tuned for strong impairment demo

## Scene / Script Architecture
- `res://scenes/Main.tscn`
- `res://scripts/Main.gd`
- `res://scripts/PlayerController.gd`
- `res://scripts/TerrainGenerator.gd`
- `res://scripts/DesertScatter.gd`
- `res://scripts/VisionOverlay.gd`
- `res://scripts/FloaterSystem.gd`
- `res://scripts/HazeSystem.gd`
- `res://scripts/FloaterEditor.gd`
- `res://scripts/HazeEditor.gd`
- `res://scripts/PaintCanvas.gd`
- `res://scripts/ConfigPreset.gd`
- `res://shaders/vision_mask.gdshader`
- `res://shaders/haze_overlay.gdshader`
- `res://presets/default_preset.json`

## Notes on Tuning
- Mask behavior: `res://scripts/VisionOverlay.gd`
- Floater motion math (impulse / damping / settling): `res://scripts/FloaterSystem.gd`
- Haze build/clear logic: `res://scripts/HazeSystem.gd`
- Terrain shape and scatter density: `res://scripts/TerrainGenerator.gd`, `res://scripts/DesertScatter.gd`
- UI + wiring + preset serialization: `res://scripts/Main.gd`

## Known Limitations
- Vegetation meshes are intentionally low-poly primitives (stylized).
- Floater and haze editors save to `user://` paths for portability (especially web export).
- Preset file includes encoded image data; very large custom masks/templates can increase preset size.
