extends RefCounted
## Saving writes a .tmp and renames it over the file, so a crash or power cut
## mid-save never leaves half a file. Windows can't rename over a file, so there
## the finished .tmp may be what's left; load_config picks it up. A file that
## won't parse is copied aside before anything can save over it, so the rest can
## be recovered by hand.


static func load_config(path: String) -> ConfigFile:
	var config := ConfigFile.new()
	var tmp := path + ".tmp"
	if not FileAccess.file_exists(path):
		if not FileAccess.file_exists(tmp):
			return config
		# A save got as far as writing the new file but not renaming it.
		DirAccess.rename_absolute(tmp, path)
	var err := config.load(path)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		var copy := "%s.bad-%d" % [path, int(Time.get_unix_time_from_system())]
		DirAccess.copy_absolute(path, copy)
		push_error("Couldn't read %s (%s): kept a copy as %s" % [path, error_string(err), copy])
	return config


static func save_config(config: ConfigFile, path: String) -> Error:
	var tmp := path + ".tmp"
	var err := config.save(tmp)
	if err == OK:
		err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("Couldn't save %s: %s" % [path, error_string(err)])
	return err
