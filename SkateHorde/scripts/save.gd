extends RefCounted
## Progress that outlives a run. Loaded with preload, so there is only ever one copy.

static var path := "user://save.json"
static var data := fresh()

static func fresh() -> Dictionary:
	# best = highest in a single run, total = added up over every run
	return {"version": 1, "coins": 0, "bought": [], "seen": [], "best": {}, "total": {}, "wins": {}, "settings": {}, "binds": {}, "daily": {}}

static func load_file() -> void:
	data = fresh()
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		# Keep the damaged file so nothing is lost for good.
		DirAccess.copy_absolute(path, path + ".bad")
		return
	for k in data:
		if parsed.has(k) and (typeof(parsed[k]) == typeof(data[k]) or parsed[k] is float):
			data[k] = parsed[k]
	data.coins = int(data.coins)

## Writes a second file first, so a crash cannot leave half a save.
static func store() -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save: " + error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)

static func best(stat: String) -> float:
	return data.best.get(stat, 0.0)

static func total(stat: String) -> float:
	return data.total.get(stat, 0.0)

static func wins(difficulty: String) -> int:
	return int(data.wins.get(difficulty, 0))

static func unlocked(row: Dictionary) -> bool:
	var u: Dictionary = row.get("unlock", {})
	if u.is_empty():
		return true
	if u.has("cost"):
		return row.id in data.bought
	if u.has("win"):
		return wins(u.win) > 0
	if u.has("best"):
		return best(u.best) >= u.n
	return total(u.total) >= u.n

static func goal_text(row: Dictionary) -> String:
	var u: Dictionary = row.unlock
	if u.has("cost"):
		return "%d coins (you have %d)" % [u.cost, data.coins]
	if u.has("win"):
		return u.text
	var now := best(u.best) if u.has("best") else total(u.total)
	return "%s (%d / %d)" % [u.text, mini(int(now), u.n), u.n]

static func buy(row: Dictionary) -> bool:
	var cost: int = row.unlock.get("cost", -1)
	if cost < 0 or data.coins < cost or row.id in data.bought:
		return false
	data.coins -= cost
	data.bought.append(row.id)
	store()
	return true

static func record(stats: Dictionary) -> void:
	for k in stats:
		data.best[k] = maxf(best(k), stats[k])
		data.total[k] = total(k) + stats[k]

static func setting(id: String) -> float:
	for s in Data.SETTINGS:
		if s.id == id:
			return s.values[posmod(int(data.settings.get(id, 0)), s.values.size())]
	return 0.0
