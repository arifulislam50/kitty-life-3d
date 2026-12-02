## Central place for numbers and names used by many scripts.
## Change a value here and the whole game follows.
class_name GameConfig
extends RefCounted

const GAME_NAME := "Kitty Life 3D"
const WORLD_HALF_SIZE := 110.0          # the world is 220 x 220 metres
const TARGET_FPS := 30

# Colours (cartoon palette). Keeping them in one place keeps the look consistent.
const GRASS := Color(0.45, 0.78, 0.35)
const ROAD := Color(0.30, 0.31, 0.34)
const ROAD_LINE := Color(0.98, 0.85, 0.25)
const SAND := Color(0.93, 0.84, 0.58)
const WOOD := Color(0.62, 0.42, 0.24)
const WOOD_DARK := Color(0.45, 0.29, 0.16)
const LEAF := Color(0.28, 0.66, 0.34)
const LEAF_DARK := Color(0.20, 0.52, 0.28)
const STONE := Color(0.66, 0.67, 0.70)
const ROOF_RED := Color(0.82, 0.30, 0.26)
const WALL_CREAM := Color(0.98, 0.93, 0.80)
