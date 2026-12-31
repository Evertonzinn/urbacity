extends RefCounted
## Adaptador do save v2. Evita misturar serializacao com UI/camera em main.gd.
## Saves v2 existentes continuam aceitos. Nao salva obras incompletas.

static func build_payload(terrain, roads, houses, sim, large_projects = null) -> Dictionary:
	var road_data: Array[Dictionary] = []
	for profile in roads.get_profiles():
		var from: Vector3 = profile["from"]
		var to: Vector3 = profile["to"]
		road_data.append({
			"from": [from.x, from.y, from.z],
			"to": [to.x, to.y, to.z],
			"y0": float(profile["y0"]),
			"y1": float(profile["y1"])
		})
	return {
		"version": 2,
		"owned_tiles": terrain.serialize_owned_tiles(),
		"roads": road_data,
		"lots": houses.serialize_lots(),
		"sim": sim.get_save_state(),
		"megaprojects": large_projects.get_save_state() if large_projects != null else {}
	}


static func parse_payload(raw: String) -> Dictionary:
	var parsed = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {}
	var data: Dictionary = parsed
	if int(data.get("version", -1)) != 2:
		return {}
	if not (data.get("owned_tiles", null) is Array):
		return {}
	if not (data.get("roads", null) is Array):
		return {}
	if not (data.get("lots", null) is Array):
		return {}
	if not (data.get("sim", null) is Dictionary):
		return {}
	if data.has("megaprojects") and not (data["megaprojects"] is Dictionary):
		return {}
	return data
