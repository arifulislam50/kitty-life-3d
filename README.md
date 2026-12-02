# Kitty Life 3D

A colourful 3D open-world cat raising game for Android, made with **Godot 4.3** and **GDScript**.
Raise a baby cat into an adult, keep it fed, watered, rested and happy, earn coins, shop, play mini games and (if you want) sell the adult cat at the Cat Market.

## How to play
- **Walk:** drag your finger on the **left** side of the screen (drag far or fast = run). There is no visible joystick.
- **Camera:** swipe on the **right** side to turn, pinch with two fingers on the right side to zoom.
- **Interact:** when you stand near something, a big orange button appears bottom-right (or tap the right side of the screen).
- Top-left: Hunger, Thirst, Energy, Happy bars. Top-right: coins, **Bag**, **Tasks** (daily missions), **Menu** (save / new game).
- On a computer: WASD or arrow keys (Shift = run), left mouse drag = walk, right mouse drag = camera, wheel = zoom.

## Version 2 additions
- Big 600 x 600 m world: a jungle of ~1300 colourful trees, bushes, flowers, mushrooms and rocks, birds and butterflies, gold coins (+5) and blue gems (+25) to collect by walking over them.
- Every building can be entered (home, Food Shop, Fish House, Chicken Diner, Water Cafe, Pet Shop, Cat Market, 4 neighbour houses). Food is bought on the shelves inside with coins and eaten right there ("Buy & eat") or kept in the Bag.
- Food is what makes the cat grow (Basic +12 ... Special Fish +120). Cats get hungry quickly; they do not grow when starving.
- Many cats (up to 6): adopt kittens at the Pet Shop (250 coins). The **Cats** screen shows each cat's age, weight, length, growth %, what it ate and what is needed for the next stage.
- Guide: first-launch How to play, a step-by-step tutorial with a yellow arrow and compass, minimap, name labels near places.
- HUD in the style of mobile pet games: level + growth bar, coins, round Feed / Water / Play / Sleep / Bath buttons, Jump button, Daily Gift, Main Quest box.
- Camera zoom from 1.3 m to 60 m (pinch, or the + / - buttons).

## What is in the game
| Area | Details |
|---|---|
| World | 220 x 220 m: cat house + garden, roads, town (Pet Shop, Food Shop, Cat Market), pond with dock, river, forest, playground, rainbow arches, balloons, candy trees, flower meadows |
| Cat | 3D cat built from shapes, 6 coat colours, animations: idle, walk, run, eat, drink, sleep, play (legs, tail, ears, eyes, head all animate) |
| Growth | Baby Cat -> Little Kitten -> Teen Cat -> Adult Cat (grows only while hunger and thirst are above 20) |
| Care | Food bowl, water bowl, bed (sleep), toy box (play), bath |
| Shops | Food Shop: Basic 20, Fish 40, Chicken 60, Premium 100, Special Fish 150; Water: Normal 10, Fresh 25, Premium 50. Pet Shop: Yarn Ball 40, collars 80 |
| Cat Market | Sell an Adult Cat; price depends on health, happiness and growth; confirmation screen; you then get a new baby cat |
| Mini games | Ball Catching (playground), Fishing (pond dock), Treasure Hunting (forest clearing: hot/cold hints, then Dig) |
| Missions | 3 new daily tasks every day, with coin rewards |
| Save | Automatic every 20 s, when the app is paused, and from the Menu |
| Look | Day-night cycle (5 minutes per day), swaying trees and balloons, shadows, 30 fps cap |

## Build the APK (no computer needed for building)
1. GitHub > this repository > **Actions** > **Build Kitty Life 3D APK** > **Run workflow**.
2. When it turns green, open the run and download the artifact **KittyLife3D-APK** (a ZIP with `KittyLife3D.apk`).
3. Unzip, install on the phone (allow "install unknown apps").

The APK is a *debug* build (signed with a throw-away debug key), fine for testing, not for the Play Store.

## Tests (run on a computer with Godot 4.3)
```
godot --headless --path . --import
godot --headless --path . --script res://scripts/tests/test_phase1.gd   # world: 38 checks
godot --headless --path . --script res://scripts/tests/test_game.gd     # game: 100 checks
```
Screenshots (needs a virtual display): `xvfb-run godot --path . --rendering-driver opengl3 --script res://scripts/tests/screenshot.gd`

## Verified vs. not verified
- Verified automatically: game rules, shops and prices, market price logic, missions, save/load (including a corrupt file), mini game logic, touch gestures, cat movement/animations, interaction spots, world border, day-night, and software-rendered screenshots of the scenes and UI.
- **Not verified:** how it feels and performs on a real phone (frame rate on low-end devices, finger gestures on a real touch screen), and Android back-button/pause behaviour. Please test and report.

## Folder structure
```
scripts/core/      game_config.gd, item_db.gd (items + prices), game_state.gd (all rules + save)
scripts/cat/       cat_model.gd (3D cat + animations), cat.gd (movement)
scripts/player/    touch_input.gd (gestures), follow_camera.gd
scripts/world/     world_builder.gd, prop_factory.gd, world_decor.gd (colour, day-night, swaying)
scripts/ui/        hud.gd (bars, buttons, pop-up panels)
scripts/minigames/ ball_game.gd, fishing_game.gd, treasure.gd
scripts/game/      game.gd (connects everything)
scripts/tests/     automatic tests and screenshot tool
```
