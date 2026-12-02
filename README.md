# Kitty Life 3D

A 3D open-world cat raising game for Android, made with **Godot 4.3** and **GDScript**.
You get a baby cat, feed it, give it water, let it sleep and play, watch it grow, earn coins and (if you want) sell the adult cat.

**Current state: Phase 1 of 10 (Project setup and 3D world).** There is no cat yet; Phase 1 gives you the world and a viewer to look around it.

## The 10 phases
1. Project setup and 3D world  **<- you are here**
2. Cat character and animations
3. Touch-based movement and camera
4. Food, water and cat care
5. Coin and inventory system
6. Shops and cat market
7. Mini games and missions
8. Save system and UI
9. Optimization and testing (day/night cycle, moving trees)
10. Android APK build with Codemagic

## Why Godot (and not Unity)
- Free with no licence or account needed to build.
- Small and light: good for low-end Android phones. The project uses the *Compatibility* (OpenGL) renderer, which runs on almost every phone.
- Project files are plain text, so every file can be read, edited and reviewed.
- Godot can run headless on a computer, so the game logic can be tested automatically (see "Tests").

## What Phase 1 contains
- A 220 x 220 m world, all built from code (no 3D model files, so no licence problems): Cat House with garden and fence, roads, a small town with **Pet Shop**, **Food Shop** and **Cat Market**, a fishing pond with a dock, a river with a bridge, a forest of 110 trees, a playground (swings, slide, seesaw, merry-go-round), street lamps, sun, sky and fog.
- Animated water (a small shader).
- Empty marker nodes where later phases will put things (food bowl, water bowl, bed, toy box, bath, shop doors, fishing spot, forest clearing).
- A **World Viewer**: drag to look around, pinch to zoom, buttons to jump to each area.
- Invisible walls at the world edge.

## Folder structure
```
project.godot            main project settings (landscape, 30 fps, Compatibility renderer)
export_presets.cfg       Android export settings (package com.kittylife.game)
icon.svg                 app icon
scenes/main.tscn         the starting scene
scripts/core/game_config.gd     shared numbers and colours
scripts/world/world_builder.gd  builds the whole world
scripts/world/prop_factory.gd   makes boxes, houses, trees, signs
scripts/world/orbit_camera.gd   the look-around camera
scripts/ui/world_viewer.gd      the Phase 1 test screen (buttons)
scripts/tests/test_phase1.gd    automatic checks
shaders/water.gdshader          animated water
.github/workflows/build-android.yml   builds an APK on GitHub
assets/ docs/ tools/            empty for now, used by later phases
```

## Run it on a computer
1. Install **Godot 4.3** (godotengine.org, the standard version, not .NET).
2. Open Godot > Import > choose `project.godot`.
3. Press **F5** (Play). Drag the mouse to look around, scroll to zoom, click the buttons.

## Build an APK on GitHub (works from a phone)
1. Zip this folder's content (or use the ZIP you were given) and upload it to your GitHub repository. Keep the folder structure: `.github/workflows/build-android.yml` must stay in that exact place in the repository.
2. GitHub > **Actions** > **Build Kitty Life 3D APK** > **Run workflow**.
3. When it turns green, open the run and download the artifact **KittyLife3D-APK**. Unzip it and install `KittyLife3D.apk` on the phone (allow "install unknown apps").
This builds a **debug** APK. A Play Store release needs your own signing key (Phase 10).

## Tests
`godot --headless --path . --import` (once) and then
`godot --headless --path . --script res://scripts/tests/test_phase1.gd`
Expected last line: `checks: 44   failures: 0`.
In headless mode Godot prints many lines saying `Parameter "m" is null ... mesh_get_surface_count`. These come from the no-screen renderer and are harmless; look at the PASS/FAIL lines.

## Verification status (read this)
| Checked | How |
|---|---|
| Project loads, all scripts parse, world builds without errors | Run in Godot 4.3 headless: 44 automated checks pass. |
| Required places exist and are inside the world; collisions exist; every mesh has a material; camera controls respond to simulated drag, zoom and button press | Same 44 checks. |
| What it LOOKS like | **Not seen.** No screen was available. Colours, sizes and layout are untested by eye. |
| Water shader rendering | The shader file loads; it was **not rendered**. |
| Touch feel on a phone, performance on low-end phones | **Not tested.** |
| Android export and install | **Not tested.** The export preset is read by Godot, but the sandbox has no Android SDK or export templates, so the GitHub workflow has never run. |
| Trees in the forest have no collision (cat walks through them) | Known limit of Phase 1, on purpose (cheap drawing). |
| The cat can walk into the river and pond water | Known: water has no swim/block rule yet. |

## Licences
No third-party assets. All code, shapes, colours and the icon are original to this project. Godot itself is MIT-licensed.
