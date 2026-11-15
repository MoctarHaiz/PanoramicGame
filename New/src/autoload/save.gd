extends Node
## Player progress and settings, kept in user://save.cfg. (The 2017 game saved nothing.)
##
## New: a save can't be lost or half written. Each write goes to save.cfg.tmp first, then takes the
## place of save.cfg by a rename (atomic on Android and iOS); the save it replaces is kept as
## save.cfg.bak. Every file carries a version and a checksum of its values: a file cut short by a
## killed app, emptied or garbled is skipped, and the next good one (the new one not yet renamed,
## then the backup) is read instead. Older versions are migrated when read. Values of the wrong type
## or out of range are dropped one by one, the rest of the save is kept.

signal changed

const PATH := "user://save.cfg"
const VERSION := 7  ## 1: the first release (no version, no checksum); 2: version and checksum; 3: the worlds; 4: world 3;
## 5: world 3's goals (the weaver's rank); 6: world 3's long thread; 7: world 4
## The keys of a version 2 save (its checksum is over these),
const _KEYS_V2: Array[StringName] = [
	&"best_bobs", &"best_stars", &"best_progress", &"games_played", &"wins", &"total_bobs",
	&"total_knocked_out", &"music_on", &"sounds_on", &"vibration_on", &"language", &"ads_removed",
	&"tutorial_seen", &"notifications_asked", &"music_volume", &"sounds_volume", &"screen_shake",
	&"reduce_motion", &"tutorial_learned",
]
## ... a version 3 one's: the world chosen and world 2's own bests (the best_* above are world 1's),
const _KEYS_V3: Array[StringName] = [
	&"best_bobs", &"best_stars", &"best_progress", &"games_played", &"wins", &"total_bobs",
	&"total_knocked_out", &"music_on", &"sounds_on", &"vibration_on", &"language", &"ads_removed",
	&"tutorial_seen", &"notifications_asked", &"music_volume", &"sounds_volume", &"screen_shake",
	&"reduce_motion", &"tutorial_learned", &"world", &"best_bobs_2", &"best_stars_2", &"best_progress_2",
]
## ... a version 4 one's: world 3's (the Star Weave: OrbitWorld) bests, its score for the Red Bobs,
const _KEYS_V4: Array[StringName] = [
	&"best_bobs", &"best_stars", &"best_progress", &"games_played", &"wins", &"total_bobs",
	&"total_knocked_out", &"music_on", &"sounds_on", &"vibration_on", &"language", &"ads_removed",
	&"tutorial_seen", &"notifications_asked", &"music_volume", &"sounds_volume", &"screen_shake",
	&"reduce_motion", &"tutorial_learned", &"world", &"best_bobs_2", &"best_stars_2", &"best_progress_2",
	&"best_score_3", &"best_stars_3", &"best_progress_3",
]
## ... a version 5 one's: world 3's goals (WeaverGoals): the rank and which of its three goals are met,
const _KEYS_V5: Array[StringName] = [
	&"best_bobs", &"best_stars", &"best_progress", &"games_played", &"wins", &"total_bobs",
	&"total_knocked_out", &"music_on", &"sounds_on", &"vibration_on", &"language", &"ads_removed",
	&"tutorial_seen", &"notifications_asked", &"music_volume", &"sounds_volume", &"screen_shake",
	&"reduce_motion", &"tutorial_learned", &"world", &"best_bobs_2", &"best_stars_2", &"best_progress_2",
	&"best_score_3", &"best_stars_3", &"best_progress_3", &"goals_rank_3", &"goals_mask_3",
]
## ... a version 6 one's: world 3's long thread (WeaverThreads): the star-beads strung on it,
const _KEYS_V6: Array[StringName] = [
	&"best_bobs", &"best_stars", &"best_progress", &"games_played", &"wins", &"total_bobs",
	&"total_knocked_out", &"music_on", &"sounds_on", &"vibration_on", &"language", &"ads_removed",
	&"tutorial_seen", &"notifications_asked", &"music_volume", &"sounds_volume", &"screen_shake",
	&"reduce_motion", &"tutorial_learned", &"world", &"best_bobs_2", &"best_stars_2", &"best_progress_2",
	&"best_score_3", &"best_stars_3", &"best_progress_3", &"goals_rank_3", &"goals_mask_3", &"string_3",
]
## ... and a version 7 one's: world 4's (Sky Pilot: FlightWorld) bests, its score for the Red Bobs.
const _KEYS: Array[StringName] = [
	&"best_bobs", &"best_stars", &"best_progress", &"games_played", &"wins", &"total_bobs",
	&"total_knocked_out", &"music_on", &"sounds_on", &"vibration_on", &"language", &"ads_removed",
	&"tutorial_seen", &"notifications_asked", &"music_volume", &"sounds_volume", &"screen_shake",
	&"reduce_motion", &"tutorial_learned", &"world", &"best_bobs_2", &"best_stars_2", &"best_progress_2",
	&"best_score_3", &"best_stars_3", &"best_progress_3", &"goals_rank_3", &"goals_mask_3", &"string_3",
	&"best_score_4", &"best_stars_4", &"best_progress_4",
]
const LANGUAGES := ["", "en", "fr"]

var best_bobs := 0
var best_stars := 0
var best_progress := 0.0
var world := 0  ## the world chosen on the menu (Worlds.LIST)
var best_bobs_2 := 0  ## world 2's bests
var best_stars_2 := 0
var best_progress_2 := 0.0
var best_score_3 := 0  ## world 3's bests
var best_stars_3 := 0
var best_progress_3 := 0.0
var goals_rank_3 := 0  ## world 3's weaver's rank (0 the first: WeaverGoals.set_for)
var goals_mask_3 := 0  ## ... which of its three goals are met (bits 0-2)
var string_3 := 0  ## ... the star-beads strung on his long thread, all runs (WeaverThreads: its patterns)
var best_score_4 := 0  ## world 4's bests
var best_stars_4 := 0
var best_progress_4 := 0.0
var games_played := 0
var wins := 0
var total_bobs := 0
var total_knocked_out := 0
var music_on := true
var sounds_on := true
var vibration_on := true
## "" follows the phone's language, otherwise "en" or "fr".
var language := ""
var ads_removed := false
var tutorial_seen := false
var notifications_asked := false
## New (UX): volumes 0..1 (music_on / sounds_on stay the mute switches), the screen shake, fewer
## moving things for players sensitive to motion, and the moves the tutorial has taught (bit flags,
## Tutorial.Move).
var music_volume := 1.0
var sounds_volume := 1.0
var screen_shake := true
var reduce_motion := false
var tutorial_learned := 0
## Off in tests and screenshots: nothing is written to disk.
var persist := true
## Where this save lives (tests point it elsewhere).
var path := PATH
## Which file the last load read: "save", "tmp", "bak" or "" (none: a fresh start).
var loaded_from := ""

## Game overs since the last full-screen ad (per session).
var game_overs_since_ad := 0


func _ready() -> void:
	_load()
	Worlds.current = world
	apply_language()


## Records a finished run. Returns what's new: {"best_bobs": bool, "best_stars": bool}.
func record_run(w: World) -> Dictionary:
	games_played += 1
	total_bobs += w.bobs
	total_knocked_out += w.knocked_out
	if w.state == World.State.WON:
		wins += 1
	else:
		game_overs_since_ad += 1
	var news := {"best_bobs": w.bobs > best(&"bobs"), "best_stars": w.stars() > best(&"stars")}
	_set_best(&"bobs", maxi(best(&"bobs"), w.bobs))
	_set_best(&"stars", maxi(best(&"stars"), w.stars()))
	_set_best(&"progress", maxf(best(&"progress"), w.progress()))
	write()
	return news


## (world 3) Records a finished run of the Star Weave: {"best": a new best score, "best_stars": more stars}.
func record_stars_run(w: OrbitWorld) -> Dictionary:
	games_played += 1
	total_knocked_out += w.knocked
	if w.state == OrbitWorld.State.WON:
		wins += 1
	else:
		game_overs_since_ad += 1
	var news := {"best": w.score > best_score_3, "best_stars": w.stars() > best_stars_3, "was_progress": best_progress_3}
	best_score_3 = maxi(best_score_3, w.score)
	best_stars_3 = maxi(best_stars_3, w.stars())
	best_progress_3 = maxf(best_progress_3, w.progress())
	# the goals: the ones this run met, and the rank up when all three are
	var goals := WeaverGoals.set_for(goals_rank_3)
	news["goals"] = goals
	news["goals_before"] = goals_mask_3
	news["rank"] = goals_rank_3
	for k in 3:
		if goals_mask_3 & (1 << k) == 0 and WeaverGoals.met(goals[k], w):
			goals_mask_3 |= 1 << k
	news["goals_after"] = goals_mask_3
	news["rank_up"] = goals_mask_3 == 7
	if goals_mask_3 == 7:
		goals_rank_3 += 1
		goals_mask_3 = 0
	# the long thread: this run's star-beads strung on it
	news["string_before"] = string_3
	string_3 += w.beads_got
	news["string_after"] = string_3
	write()
	return news


## World 4's run (FlightWorld) is over: its bests; what is new.
func record_flight_run(w: FlightWorld) -> Dictionary:
	games_played += 1
	total_bobs += w.bobs_got
	if w.state == FlightWorld.State.WON:
		wins += 1
	else:
		game_overs_since_ad += 1
	var news := {"best": w.score > best_score_4, "best_stars": w.stars() > best_stars_4, "was_progress": best_progress_4}
	best_score_4 = maxi(best_score_4, w.score)
	best_stars_4 = maxi(best_stars_4, w.stars())
	best_progress_4 = maxf(best_progress_4, w.progress())
	write()
	return news


## The best `what` (bobs, stars, progress) in the world being played (Worlds.current).
func best(what: StringName) -> Variant:
	return get(_best_key(what))


func _set_best(what: StringName, value: Variant) -> void:
	set(_best_key(what), value)


static func _best_key(what: StringName) -> StringName:
	if Worlds.current >= 2:  # (worlds 3 and 4: the score stands for the Red Bobs)
		return StringName("best_%s_%d" % [&"score" if what == &"bobs" else what, Worlds.current + 1])
	return StringName("best_%s%s" % [what, "_2" if Worlds.current == 1 else ""])


## Changes one setting and saves it (nothing is written if it didn't change).
func set_option(key: StringName, value: Variant) -> void:
	if get(key) == value:
		return
	set(key, value)
	write()


func apply_language() -> void:
	TranslationServer.set_locale(OS.get_locale() if language.is_empty() else language)


## Saves everything: the new file is complete on disk before it replaces the old one.
func write() -> void:
	changed.emit()
	if not persist:
		return
	var err := _write_file(path + ".tmp", encode())
	if err == OK and FileAccess.file_exists(path):
		if decode(FileAccess.get_file_as_string(path)).is_empty():  # damaged: never the backup
			err = DirAccess.remove_absolute(path)
		else:
			DirAccess.remove_absolute(path + ".bak")
			err = DirAccess.rename_absolute(path, path + ".bak")
	if err == OK:
		err = DirAccess.rename_absolute(path + ".tmp", path)
	if err != OK:
		push_warning("Couldn't save progress (error %d)" % err)


## The save as text: [meta] version and checksum, [save] the values.
func encode() -> String:
	var values := _values()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("meta", "checksum", _checksum(values))
	for key in _KEYS:
		cfg.set_value("save", key, values[key])
	return cfg.encode_to_text()


func _values() -> Dictionary:
	var out := {}
	for key in _KEYS:
		out[key] = get(key)
	return out


## (Fractions are summed to 6 decimals: the text keeps them, not always to the last bit.)
static func _checksum(values: Dictionary, keys: Array[StringName] = _KEYS) -> String:
	var parts := PackedStringArray()
	for key in keys:
		var v: Variant = values.get(key)
		parts.append("%s=%s" % [key, "%.6f" % v if v is float else var_to_str(v)])
	return "\n".join(parts).md5_text()


static func _write_file(file: String, text: String) -> Error:
	var f := FileAccess.open(file, FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	return err


## Reads the newest good save: a complete .tmp (a write killed before its renames: it is newer than
## save.cfg), else save.cfg, else the backup (.bak). Recovered from .tmp or .bak, it is saved again
## at once. A save.cfg that is there but unreadable is kept aside as .corrupt (for a bug report).
func _load() -> void:
	loaded_from = ""
	for source: String in ["tmp", "save", "bak"]:
		var file := path + ("" if source == "save" else "." + source)
		if not FileAccess.file_exists(file):
			continue
		var values := decode(FileAccess.get_file_as_string(file))
		if values.is_empty():
			if source == "save":
				DirAccess.remove_absolute(path + ".corrupt")
				DirAccess.copy_absolute(file, path + ".corrupt")
			if source != "tmp":  # (a .tmp cut short is the normal trace of a killed write)
				push_warning("Save file %s is damaged: skipped" % file.get_file())
			continue
		apply(values)
		loaded_from = source
		break
	if loaded_from in ["tmp", "bak"] and persist:
		write()


## Sets the values read from a save (each checked; a bad one keeps its current value).
func apply(values: Dictionary) -> void:
	for key: StringName in values:
		var v: Variant = _valid(key, values[key])
		if v != null:
			set(key, v)


## The values of a save's text, migrated to this version; {} if the text is damaged.
static func decode(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {}
	var cfg := ConfigFile.new()
	if cfg.parse(text) != OK or not cfg.has_section("save"):
		return {}
	var version: int = cfg.get_value("meta", "version", 1)
	var values := {}
	for key in cfg.get_section_keys("save"):
		if StringName(key) in _KEYS:
			values[StringName(key)] = cfg.get_value("save", key)
	if version >= 2:
		var keys: Array[StringName] = _KEYS
		match version:
			2: keys = _KEYS_V2
			3: keys = _KEYS_V3
			4: keys = _KEYS_V4
			5: keys = _KEYS_V5
			6: keys = _KEYS_V6
		var full := {}
		for key in keys:
			full[key] = values.get(key)
		if cfg.get_value("meta", "checksum", "") != _checksum(full, keys):
			return {}  # cut short or garbled
	return migrate(values, version)


## Brings the values of an older save up to this version.
static func migrate(values: Dictionary, from_version: int) -> Dictionary:
	var out := values.duplicate()
	if from_version < 2:
		pass  # version 1 had the same keys: only the version and the checksum are new
	if from_version < 3:
		pass  # version 2 had no world: world 1, and world 2's bests start at nothing
	if from_version < 4:
		pass  # version 3 had two worlds: world 3's bests start at nothing
	if from_version < 5:
		pass  # version 4 had no goals: rank 1, none met
	if from_version < 6:
		pass  # version 5 had no long thread: nothing strung yet
	if from_version < 7:
		pass  # version 6 had three worlds: world 4's bests start at nothing
	return out


## `value` if it suits `key` (type and range), converted if need be; null if not.
func _valid(key: StringName, value: Variant) -> Variant:
	var current: Variant = get(key)
	match typeof(current):
		TYPE_BOOL:
			return value if value is bool else null
		TYPE_INT:
			if not (value is int or value is float) or is_nan(float(value)):
				return null
			var n := int(value)
			if key in [&"best_stars", &"best_stars_2", &"best_stars_3", &"best_stars_4"]:
				return clampi(n, 0, 3)
			if key == &"goals_mask_3":
				return clampi(n, 0, 6)  # (all three met is a rank up, never kept)
			if key == &"world":
				return clampi(n, 0, Worlds.LIST.size() - 1)
			return maxi(n, 0)
		TYPE_FLOAT:
			if not (value is int or value is float) or is_nan(float(value)):
				return null
			return clampf(float(value), 0.0, 1.0)
		TYPE_STRING:
			return value if value is String and value in LANGUAGES else null
	return null
