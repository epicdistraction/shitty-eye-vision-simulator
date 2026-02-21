extends RefCounted
class_name ConfigPreset

static func save_to_file(path: String, data: Dictionary) -> int:
	var serialized: Variant = _to_serializable(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(serialized, "\t"))
	file.close()
	return OK

static func load_from_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed == null:
		return {}
	var restored: Variant = _from_serializable(parsed)
	if typeof(restored) != TYPE_DICTIONARY:
		return {}
	return restored

static func _to_serializable(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var out := {}
			for key in value.keys():
				out[key] = _to_serializable(value[key])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for item in value:
				arr.append(_to_serializable(item))
			return arr
		TYPE_VECTOR2:
			var v2: Vector2 = value
			return {"__type": "Vector2", "x": v2.x, "y": v2.y}
		TYPE_VECTOR3:
			var v3: Vector3 = value
			return {"__type": "Vector3", "x": v3.x, "y": v3.y, "z": v3.z}
		TYPE_COLOR:
			var c: Color = value
			return {"__type": "Color", "r": c.r, "g": c.g, "b": c.b, "a": c.a}
		_:
			return value

static func _from_serializable(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var dict: Dictionary = value
			if dict.has("__type"):
				var t := String(dict["__type"])
				if t == "Vector2":
					return Vector2(float(dict.get("x", 0.0)), float(dict.get("y", 0.0)))
				if t == "Vector3":
					return Vector3(float(dict.get("x", 0.0)), float(dict.get("y", 0.0)), float(dict.get("z", 0.0)))
				if t == "Color":
					return Color(float(dict.get("r", 1.0)), float(dict.get("g", 1.0)), float(dict.get("b", 1.0)), float(dict.get("a", 1.0)))
			var out := {}
			for key in dict.keys():
				out[key] = _from_serializable(dict[key])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for item in value:
				arr.append(_from_serializable(item))
			return arr
		_:
			return value
