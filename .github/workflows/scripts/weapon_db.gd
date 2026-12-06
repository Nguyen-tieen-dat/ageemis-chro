class_name WeaponDB
extends RefCounted

const DEFAULT_CSV_PATH := "res://data/weapons.csv"
const RARITY_ORDER: Array[String] = [
	"F", "E", "D", "C", "B", "A", "S",
	"SB", "SA", "SSC", "SSB", "SSA", "SSS", "???"
]

static func load_csv(path: String = DEFAULT_CSV_PATH) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return result

	var headers: PackedStringArray = file.get_csv_line()
	if headers.is_empty():
		return result
	headers[0] = headers[0].lstrip("\ufeff").strip_edges()

	while not file.eof_reached():
		var cols: PackedStringArray = file.get_csv_line()
		if cols.size() < headers.size():
			continue
		if cols[0].strip_edges().is_empty():
			continue

		var raw: Dictionary = {}
		for i: int in range(headers.size()):
			raw[headers[i].strip_edges()] = cols[i].strip_edges()

		var item: Dictionary = {
			"code": str(raw.get("Ma", "")),
			"name": str(raw.get("Ten", "")),
			"rarity": str(raw.get("Do_hiem", "F")),
			"damage": float(str(raw.get("Sat_thuong", "10"))),
			"attack_rate": float(str(raw.get("Toc_do_don_giay", "1.0"))),
			"knockback_px": float(str(raw.get("Day_lui_px", "20"))),
			"max_durability": int(float(str(raw.get("Do_ben_toi_da", "90")))),
			"range_px": float(str(raw.get("Tam_px", "100"))),
			"passive_id": str(raw.get("Bi_dong", "")),
			"active_id": str(raw.get("Chu_dong", "")),
			"block_reduce_pct": float(str(raw.get("Block_giam_sat_thuong_du_kien_%", "0"))),
			"sub_tier": str(raw.get("Muc_phu", "")),
			"display_rarity": str(raw.get("Do_hiem_hien_thi", "F")),
			"block_unlocked": str(raw.get("Mo_nut_block", "Không")) == "Có",
		}
		result.append(item)

	return result

static func find_by_code(weapons: Array[Dictionary], code: String) -> Dictionary:
	for w: Dictionary in weapons:
		if str(w.get("code", "")) == code:
			return w
	return {}

static func is_block_unlocked_by_rarity(rarity: String) -> bool:
	var idx: int = RARITY_ORDER.find(rarity)
	var b_idx: int = RARITY_ORDER.find("B")
	return idx >= 0 and idx >= b_idx
