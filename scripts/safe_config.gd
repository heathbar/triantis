extends RefCounted
## Loading and saving ConfigFiles (profiles, high scores, settings) without
## losing them.
##
## Saving writes `<path>.tmp` and then renames it over `path`, so a crash or
## power cut mid-save leaves the old file (or, on Windows, which can't rename
## over a file, the finished .tmp, which load_config picks up), never half a
## file.
##
## A file that won't parse is copied aside to `<path>.bad-<unix time>` before
## anything can save over it, and the error is logged. Whatever loaded before
## the error is kept, so the player still has that much; the copy is there to
## recover the rest by hand.


## Loads `path` into a new ConfigFile. A missing file gives an empty one.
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


## Saves `config` to `path` (see the top of this file). Returns the error, if
## any, after logging it.
static func save_config(config: ConfigFile, path: String) -> Error:
	var tmp := path + ".tmp"
	var err := config.save(tmp)
	if err == OK:
		err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("Couldn't save %s: %s" % [path, error_string(err)])
	return err
