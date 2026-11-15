class_name Worlds
extends RefCounted
## The game's worlds (the owner, 2026-11-14: "create a second world in the game ... let me choose if I want to play the
## first world I already have now or the second from the start of the game"). Each has its own level and its own art
## folder; the rules, Panoramic, the Red Bobs, the effects and the interface are the same in both.
## A picture a world's folder has not got is world 1's (art()): world 2 is drawn over world 1's layout, file by file.
##   savanna  the savanna at sunset (assets/art/world, assets/level/level.txt)
##   moon     the Moon Kingdom: the same land after dark, moonlit ruins, glowing runes (assets/art/world2, level2.txt)
##   stars    the Star Weave: his own rules and screen (OrbitWorld; assets/art/world3, level3.json)
##   sky      Sky Pilot: he flies his racer from airport to airport (FlightWorld; assets/art/world4, level4.json)

const LIST: Array[Dictionary] = [
	{id = &"savanna", title = "WORLD_SAVANNA", level = "res://assets/level/level.txt", art = "res://assets/art/world/"},
	{id = &"moon", title = "WORLD_MOON", level = "res://assets/level/level2.txt", art = "res://assets/art/world2/"},
	{id = &"stars", title = "WORLD_STARS", level = "res://assets/level/level3.json", art = "res://assets/art/world3/",
			screen = &"orbit"},
	{id = &"sky", title = "WORLD_SKY", level = "res://assets/level/level4.json", art = "res://assets/art/world4/",
			screen = &"flight"},
]

## The world being played (Save.world: the menu's choice).
static var current := 0


static func info() -> Dictionary:
	return LIST[current]


static func id() -> StringName:
	return LIST[current].id


## (world 3) The Star Weave: its own rules and screen (OrbitWorld, the orbit screen), none of world 1's pictures.
static func is_stars() -> bool:
	return LIST[current].id == &"stars"


## The screen the chosen world is played on (Nav).
static func screen() -> StringName:
	return LIST[current].get("screen", &"game")


## (world 4) Sky Pilot: its own rules and screen (FlightWorld, the flight screen).
static func is_sky() -> bool:
	return LIST[current].id == &"sky"


static func is_moon() -> bool:
	return LIST[current].id == &"moon"


## The path of a picture or a data file of the current world's art, or world 1's when its folder has none.
static func art(file: String) -> String:
	var own: String = LIST[current].art + file
	if current != 0 and (ResourceLoader.exists(own) or FileAccess.file_exists(own)):
		return own
	return LIST[0].art + file


## The current world's level file (world 1's while a world has none of its own yet).
static func level_path() -> String:
	var own: String = LIST[current].level
	return own if FileAccess.file_exists(own) else LIST[0].level
