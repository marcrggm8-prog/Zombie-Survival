class_name SaveGame
## Three save slots on this PC. The host's save holds the whole world and
## everyone's things, so friends get theirs back when they join again.

const SLOTS := 3
const VERSION := 1
static var folder := "user://"      # the tests use another place

static func path(slot: int) -> String:
	return folder + "save_%d.dat" % slot

static func write(slot: int, d: Dictionary) -> bool:
	d.version = VERSION
	d.saved_at = Time.get_unix_time_from_system()
	# written next to the old one first, so a crash halfway can't spoil it
	var tmp := path(slot) + ".new"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(d)
	var fine := f.get_error() == OK
	f.close()
	if not fine:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path(slot))) == OK

static func read(slot: int) -> Dictionary:
	if not FileAccess.file_exists(path(slot)):
		return {}
	var f := FileAccess.open(path(slot), FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var d = f.get_var()
	return d if d is Dictionary and d.get("version", 0) == VERSION else {}

static func erase(slot: int) -> void:
	if FileAccess.file_exists(path(slot)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(slot)))

static func any() -> bool:
	for i in range(1, SLOTS + 1):
		if FileAccess.file_exists(path(i)):
			return true
	return false

## The first empty slot, or 0 when all are used.
static func free_slot() -> int:
	for i in range(1, SLOTS + 1):
		if read(i).is_empty():
			return i
	return 0

static func describe(d: Dictionary) -> String:
	if d.is_empty():
		return "Empty"
	var ago := int(Time.get_unix_time_from_system() - d.saved_at) / 60
	var when := "just now" if ago < 2 else "%d minutes ago" % ago if ago < 90 else "%d hours ago" % roundi(ago / 60.0) if ago < 2160 else "%d days ago" % roundi(ago / 1440.0)
	return "Day %d, %02d:%02d.  Saved %s" % [d.day, int(d.clock), int(fposmod(d.clock, 1.0) * 60), when]
