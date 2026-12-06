extends GutTest

func test_load_176_weapons_from_csv() -> void:
	var weapons: Array[Dictionary] = WeaponDB.load_csv("res://data/weapons.csv")
	assert_eq(weapons.size(), 176, "Phai nap du 176 vu khi tu CSV")

func test_k01_v01_starter_stats() -> void:
	var weapons: Array[Dictionary] = WeaponDB.load_csv("res://data/weapons.csv")
	var k01: Dictionary = WeaponDB.find_by_code(weapons, "K01-V01")
	assert_false(k01.is_empty(), "Phai tim thay K01-V01")
	assert_eq(k01["name"], "Kiếm đơn Cỡ nhỏ")
	assert_eq(k01["rarity"], "F")
	assert_almost_eq(float(k01["damage"]), 20.4, 0.01)
	assert_almost_eq(float(k01["attack_rate"]), 1.42, 0.01)
	assert_almost_eq(float(k01["knockback_px"]), 27.0, 0.01)
	assert_almost_eq(float(k01["range_px"]), 119.0, 0.01)
	assert_false(bool(k01["block_unlocked"]))

func test_block_unlock_distribution() -> void:
	var weapons: Array[Dictionary] = WeaponDB.load_csv("res://data/weapons.csv")
	var locked_count: int = 0
	var unlocked_count: int = 0
	for w: Dictionary in weapons:
		if bool(w["block_unlocked"]):
			unlocked_count += 1
		else:
			locked_count += 1
	assert_eq(locked_count, 51, "Bac F-C phai co 51 mon khoa Block")
	assert_eq(unlocked_count, 125, "Bac B tro len phai co 125 mon mo Block")

	var k06_11: Dictionary = WeaponDB.find_by_code(weapons, "K06-V11")
	assert_eq(k06_11["rarity"], "???")
	assert_true(bool(k06_11["block_unlocked"]))
