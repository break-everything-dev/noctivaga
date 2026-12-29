class_name SafeFile
extends RefCounted
## Writes the player's files so that neither a crash nor a full disk can damage what is there.


## Writes beside the old file, reads it back, and only then puts it in the old one's place.
static func write(path: String, text: String) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var is_stored := file.store_string(text)
	file.flush()
	var error := file.get_error()
	file.close()
	# A full disk may only show itself when the last bytes are missing.
	if error == OK and not (is_stored and FileAccess.get_file_as_string(temporary) == text):
		error = ERR_FILE_CANT_WRITE
	if error != OK:
		DirAccess.remove_absolute(temporary)
		return error
	return DirAccess.rename_absolute(temporary, path)
