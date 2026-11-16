extends RefCounted
## --level=FILE for the captures and the tests: that file is played as the level instead of the project's own
## (Level.PATH), which may be half-way through an edit in the level editor (2026-11-13: a pit dug for a new pillar, the
## bot fell into it and every shot past it waited for ever). The file is laid over the project's as a resource pack, so
## the game reads it through its own code and nothing in src/ knows.
##
##   const LevelPack := preload("res://tests/level_pack.gd")
##   LevelPack.use("build/level_kept.txt")  # before the first World.new()


static func use(path: String) -> void:
	# (the level of the world being played, Worlds.level_path(): set --world first. 2026-11-16: it was always world 1's
	# Level.PATH, so world 2 played its own file whatever --level said; one pack a process, so runs can go side by side)
	var dir := OS.get_user_data_dir()
	for old in DirAccess.get_files_at(dir):  # (other runs' packs, once a day old)
		if old.begins_with("level_pack") and old.ends_with(".pck"):
			if Time.get_unix_time_from_system() - FileAccess.get_modified_time(dir.path_join(old)) > 86400:
				DirAccess.remove_absolute(dir.path_join(old))
	var pack := dir.path_join("level_pack_%d.pck" % OS.get_process_id())
	var packer := PCKPacker.new()
	var failed := packer.pck_start(pack) != OK or packer.add_file(Worlds.level_path(), path) != OK or packer.flush() != OK
	if failed or not ProjectSettings.load_resource_pack(pack):
		push_error("level_pack: cannot play %s as the level" % path)
		return
	print("  level: %s" % path)
