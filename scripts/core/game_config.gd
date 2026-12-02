## Central place for numbers and names used by many scripts.
## Change a value here and the whole game follows.
class_name GameConfig
extends RefCounted

const GAME_NAME := "Kitty Life 3D"
const WORLD_HALF_SIZE := 300.0          # the world is 600 x 600 metres (town in the middle, jungle all around)
const TARGET_FPS := 30

# Colours (cartoon palette). Keeping them in one place keeps the look consistent.
const GRASS := Color(0.30, 0.78, 0.28)
const ROAD := Color(0.30, 0.31, 0.34)
const ROAD_LINE := Color(0.98, 0.85, 0.25)
const SAND := Color(0.93, 0.84, 0.58)
const WOOD := Color(0.62, 0.42, 0.24)
const WOOD_DARK := Color(0.45, 0.29, 0.16)
const LEAF := Color(0.18, 0.80, 0.38)
const LEAF_DARK := Color(0.10, 0.62, 0.34)
const STONE := Color(0.66, 0.67, 0.70)
const ROOF_RED := Color(0.95, 0.25, 0.28)
const WALL_CREAM := Color(0.98, 0.93, 0.80)

# ---- gameplay numbers (Phase 2-8) ----
const STAGE_NAMES := ["Baby Cat", "Little Kitten", "Teen Cat", "Adult Cat"]
const STAGE_THRESHOLDS := [0.0, 150.0, 450.0, 900.0]   # growth points needed for each stage
const STAGE_SCALES := [0.55, 0.7, 0.85, 1.0]           # cat size per stage
const COAT_COLORS := [
	Color(1.0, 0.58, 0.18), Color(0.62, 0.66, 0.74), Color(0.98, 0.97, 0.95),
	Color(0.22, 0.22, 0.26), Color(0.96, 0.82, 0.58), Color(0.62, 0.40, 0.25),
]
const COAT_NAMES := ["Ginger", "Grey", "Snow", "Midnight", "Cream", "Cocoa"]
const DAY_LENGTH_SECONDS := 300.0
const SAVE_PATH := "user://kitty_life_save.json"
const MAX_CATS := 6
const ADOPT_PRICE := 250
const CAT_NAMES := ["Mimi", "Luna", "Coco", "Tiger", "Bella", "Oreo", "Simba", "Nala", "Pixel", "Mango", "Snowy", "Peanut"]
const DAY_SECONDS_FOR_AGE := 300.0     # one cat "day" = 5 real minutes
