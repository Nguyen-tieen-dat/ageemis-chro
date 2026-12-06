extends Node2D

const MAX_ACTIVE_SLOTS := 6
const MAX_PASSIVE_SLOTS := 10

class ArenaFloor extends Node2D:
	var target_node: Node2D
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if target_node == null:
			return
		var center: Vector2 = target_node.position
		var cell: float = 96.0
		var half_w: float = 900.0
		var half_h: float = 600.0
		var start_x: float = floorf((center.x - half_w) / cell) * cell
		var end_x: float = center.x + half_w
		var start_y: float = floorf((center.y - half_h) / cell) * cell
		var end_y: float = center.y + half_h
		draw_rect(Rect2(center - Vector2(half_w, half_h), Vector2(half_w * 2.0, half_h * 2.0)), Color(0.11, 0.14, 0.19))
		var x: float = start_x
		while x <= end_x:
			draw_line(Vector2(x, start_y), Vector2(x, end_y), Color(0.17, 0.22, 0.29), 1.5)
			x += cell
		var y: float = start_y
		while y <= end_y:
			draw_line(Vector2(start_x, y), Vector2(end_x, y), Color(0.17, 0.22, 0.29), 1.5)
			y += cell

class SlashEffect extends Node2D:
	var dir: Vector2 = Vector2.RIGHT
	var radius: float = 120.0
	var color: Color = Color(1.0, 0.85, 0.35, 0.9)
	var life: float = 0.18
	var max_life: float = 0.18
	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
		else:
			queue_redraw()
	func _draw() -> void:
		var alpha: float = clampf(life / max_life, 0.0, 1.0)
		var c: Color = Color(color.r, color.g, color.b, alpha)
		var angle: float = dir.angle()
		draw_arc(Vector2.ZERO, radius * 0.85, angle - 0.85, angle + 0.85, 18, c, 10.0)

var weapons: Array[Dictionary] = []
var starter_weapon: Dictionary = {}

var _floor: ArenaFloor
var _world_layer: Node2D
var _player: Node2D
var _camera: Camera2D
var _joystick: VirtualJoystick

var _enemies: Array[Dictionary] = []
var _xp_gems: Array[Dictionary] = []

var _hp: float = 100.0
var _max_hp: float = 100.0
var _move_speed: float = 230.0
var _damage_mult: float = 1.0
var _rate_mult: float = 1.0
var _pickup_radius: float = 110.0
var _xp: int = 0
var _xp_needed: int = 8
var _level: int = 1
var _kills: int = 0
var _elapsed: float = 0.0
var _spawn_timer: float = 0.8
var _attack_timer: float = 0.0
var _skill_cd: float = 0.0
var _skill_max_cd: float = 3.5
var _invuln_timer: float = 0.0
var _fps_cap: int = 60

var _active_skills: Array[String] = []
var _passive_items: Array[String] = []

var _skill_touch_id: int = -1
var _skill_hold_origin: Vector2 = Vector2.ZERO
var _skill_aim_dir: Vector2 = Vector2.ZERO
var _skill_dragging: bool = false

var _ui_layer: CanvasLayer
var _hud_label: Label
var _slot_label: Label
var _fps_btn: Button
var _skill_btn: PanelContainer
var _skill_btn_label: Label
var _upgrade_panel: PanelContainer
var _card_buttons: Array[Button] = []
var _pending_cards: Array[Dictionary] = []
var _game_over_panel: PanelContainer
var _game_over_label: Label

const CARD_POOL: Array[Dictionary] = [
	{"id": "dmg_up", "type": "passive", "title": "Cường Hóa Lực (+20% Sát thương)", "desc": "Tăng 20% sát thương đòn đánh & kỹ năng."},
	{"id": "spd_up", "type": "passive", "title": "Nhanh Nhẹn (+18% Tốc đánh)", "desc": "Tăng 18% tốc độ vung kiếm."},
	{"id": "move_up", "type": "passive", "title": "Bước Chạy Gió (+15% Tốc chạy)", "desc": "Di chuyển nhanh hơn và +30px tầm hút XP."},
	{"id": "glass_cannon", "type": "passive", "title": "Khế Ước Cuồng Chiến", "desc": "+35% Sát thương nhưng -15 Máu tối đa."},
	{"id": "heal_up", "type": "passive", "title": "Hồi Sinh Nhẹ (+35 Máu)", "desc": "Hồi ngay 35 máu và +15 Máu tối đa."},
	{"id": "a01_cd", "type": "active", "title": "Kỹ năng A01: Xung Kích (-20% Hồi chiêu)", "desc": "Giảm hồi chiêu nút Skill & tăng tầm chém."},
	{"id": "orbit_spark", "type": "active", "title": "Chủ động: Tia Kiếm Phụ", "desc": "Mỗi đòn đánh bắn thêm sóng kiếm tầm xa."}
]

func _ready() -> void:
	Engine.max_fps = _fps_cap
	weapons = WeaponDB.load_csv()
	starter_weapon = WeaponDB.find_by_code(weapons, "K01-V01")
	if starter_weapon.is_empty():
		starter_weapon = {
			"code": "K01-V01",
			"name": "Kiếm đơn Cỡ nhỏ",
			"damage": 20.4,
			"attack_rate": 1.42,
			"knockback_px": 27.0,
			"range_px": 119.0
		}
	_active_skills.append(str(starter_weapon.get("code", "K01-V01")))
	_active_skills.append("A01")

	_build_scene_tree()
	_update_hud()

func _build_scene_tree() -> void:
	_floor = ArenaFloor.new()
	add_child(_floor)

	_world_layer = Node2D.new()
	add_child(_world_layer)

	_player = Node2D.new()
	add_child(_player)
	_floor.target_node = _player

	var body: Polygon2D = Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(0, -18), Vector2(16, 14), Vector2(0, 8), Vector2(-16, 14)])
	body.color = Color(0.35, 0.85, 1.0)
	_player.add_child(body)

	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 8.0
	_player.add_child(_camera)

	_ui_layer = CanvasLayer.new()
	add_child(_ui_layer)

	var root_ui: Control = Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root_ui)

	_joystick = VirtualJoystick.new()
	_joystick.anchor_left = 0.0
	_joystick.anchor_top = 0.25
	_joystick.anchor_right = 0.52
	_joystick.anchor_bottom = 1.0
	root_ui.add_child(_joystick)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 18.0
	top_bar.offset_top = 14.0
	top_bar.offset_right = -18.0
	top_bar.offset_bottom = 86.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(top_bar)

	var info_box: VBoxContainer = VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(info_box)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 22)
	info_box.add_child(_hud_label)

	_slot_label = Label.new()
	_slot_label.add_theme_font_size_override("font_size", 17)
	_slot_label.modulate = Color(0.85, 0.9, 1.0)
	info_box.add_child(_slot_label)

	_fps_btn = Button.new()
	_fps_btn.text = "60 FPS"
	_fps_btn.custom_minimum_size = Vector2(120, 48)
	_fps_btn.pressed.connect(_on_toggle_fps)
	top_bar.add_child(_fps_btn)

	_skill_btn = PanelContainer.new()
	_skill_btn.anchor_left = 1.0
	_skill_btn.anchor_top = 1.0
	_skill_btn.anchor_right = 1.0
	_skill_btn.anchor_bottom = 1.0
	_skill_btn.offset_left = -168.0
	_skill_btn.offset_top = -168.0
	_skill_btn.offset_right = -32.0
	_skill_btn.offset_bottom = -32.0
	_skill_btn.gui_input.connect(_on_skill_btn_gui_input)
	root_ui.add_child(_skill_btn)

	_skill_btn_label = Label.new()
	_skill_btn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_btn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skill_btn_label.text = "SKILL A01\n(Sẵn sàng)"
	_skill_btn_label.add_theme_font_size_override("font_size", 18)
	_skill_btn.add_child(_skill_btn_label)

	_build_upgrade_panel(root_ui)
	_build_game_over_panel(root_ui)

func _build_upgrade_panel(parent: Control) -> void:
	_upgrade_panel = PanelContainer.new()
	_upgrade_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_upgrade_panel.visible = false
	_upgrade_panel.anchor_left = 0.14
	_upgrade_panel.anchor_top = 0.15
	_upgrade_panel.anchor_right = 0.86
	_upgrade_panel.anchor_bottom = 0.85
	parent.add_child(_upgrade_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_upgrade_panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "LÊN CẤP! CHỌN 1 TRONG 3 THẺ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	vbox.add_child(title)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox)

	for i: int in range(3):
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 19)
		var idx: int = i
		btn.pressed.connect(func() -> void: _on_pick_card(idx))
		hbox.add_child(btn)
		_card_buttons.append(btn)

func _build_game_over_panel(parent: Control) -> void:
	_game_over_panel = PanelContainer.new()
	_game_over_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_game_over_panel.visible = false
	_game_over_panel.anchor_left = 0.25
	_game_over_panel.anchor_top = 0.25
	_game_over_panel.anchor_right = 0.75
	_game_over_panel.anchor_bottom = 0.75
	parent.add_child(_game_over_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	_game_over_panel.add_child(vbox)

	_game_over_label = Label.new()
	_game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_label.add_theme_font_size_override("font_size", 26)
	vbox.add_child(_game_over_label)

	var restart_btn: Button = Button.new()
	restart_btn.text = "CHƠI LẠI"
	restart_btn.custom_minimum_size = Vector2(220, 60)
	restart_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart_btn.add_theme_font_size_override("font_size", 22)
	restart_btn.pressed.connect(_on_restart_pressed)
	vbox.add_child(restart_btn)

func _process(delta: float) -> void:
	_elapsed += delta
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
	if _skill_cd > 0.0:
		_skill_cd = maxf(0.0, _skill_cd - delta)

	var move_vec: Vector2 = _joystick.output_vector
	var kb_vec: Vector2 = Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)
	if kb_vec.length() > 0.1:
		move_vec = kb_vec.normalized()

	if move_vec.length() > 0.01:
		_player.position += move_vec * _move_speed * delta
		_player.rotation = move_vec.angle() + PI * 0.5

	_attack_timer -= delta
	var rate: float = float(starter_weapon.get("attack_rate", 1.42)) * _rate_mult
	if _attack_timer <= 0.0:
		_attack_timer = 1.0 / maxf(0.2, rate)
		_perform_normal_attack()

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var interval: float = maxf(0.35, 1.25 - _elapsed * 0.012)
		_spawn_timer = interval
		_spawn_enemy()

	_update_enemies(delta)
	_update_xp_gems(delta)
	_update_hud()

func _perform_normal_attack() -> void:
	var atk_range: float = float(starter_weapon.get("range_px", 119.0))
	var dmg: float = float(starter_weapon.get("damage", 20.4)) * _damage_mult
	var kb: float = float(starter_weapon.get("knockback_px", 27.0))

	var target_idx: int = _find_nearest_enemy_idx(atk_range * 1.4)
	var dir: Vector2 = Vector2.RIGHT.rotated(_player.rotation - PI * 0.5)
	if target_idx >= 0:
		var e_node: Node2D = _enemies[target_idx]["node"]
		dir = (e_node.position - _player.position).normalized()

	_spawn_slash(_player.position, dir, atk_range, Color(1.0, 0.88, 0.4))
	_damage_enemies_in_cone(_player.position, dir, atk_range, 0.25, dmg, kb)

	if _active_skills.has("orbit_spark"):
		_damage_enemies_in_cone(_player.position, dir, atk_range * 1.65, 0.65, dmg * 0.6, kb * 0.8)

func _trigger_active_skill(aim_dir: Vector2) -> void:
	if _skill_cd > 0.0:
		return
	_skill_cd = _skill_max_cd
	var dir: Vector2 = aim_dir
	if dir.length() < 0.1:
		var idx: int = _find_nearest_enemy_idx(420.0)
		if idx >= 0:
			var e_node: Node2D = _enemies[idx]["node"]
			dir = (e_node.position - _player.position).normalized()
		else:
			dir = Vector2.RIGHT.rotated(_player.rotation - PI * 0.5)

	var dmg: float = float(starter_weapon.get("damage", 20.4)) * 2.1 * _damage_mult
	var rng: float = float(starter_weapon.get("range_px", 119.0)) * 1.8
	_spawn_slash(_player.position, dir, rng, Color(0.45, 0.9, 1.0))
	_damage_enemies_in_cone(_player.position, dir, rng, -0.2, dmg, 95.0)

func _spawn_slash(pos: Vector2, dir: Vector2, radius: float, col: Color) -> void:
	var fx: SlashEffect = SlashEffect.new()
	fx.position = pos
	fx.dir = dir
	fx.radius = radius
	fx.color = col
	_world_layer.add_child(fx)

func _damage_enemies_in_cone(origin: Vector2, dir: Vector2, radius: float, min_dot: float, dmg: float, kb: float) -> void:
	for i: int in range(_enemies.size() - 1, -1, -1):
		var e: Dictionary = _enemies[i]
		var node: Node2D = e["node"]
		var offset: Vector2 = node.position - origin
		var dist: float = offset.length()
		if dist <= radius:
			var hit_dir: Vector2 = offset.normalized() if dist > 0.01 else dir
			if hit_dir.dot(dir) >= min_dot:
				e["hp"] = float(e["hp"]) - dmg
				e["kb_vel"] = hit_dir * kb * 8.0
				if float(e["hp"]) <= 0.0:
					_kill_enemy(i)

func _find_nearest_enemy_idx(max_dist: float) -> int:
	var best_idx: int = -1
	var best_d: float = max_dist
	for i: int in range(_enemies.size()):
		var node: Node2D = _enemies[i]["node"]
		var d: float = node.position.distance_to(_player.position)
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx

func _spawn_enemy() -> void:
	var angle: float = randf() * TAU
	var spawn_dist: float = 520.0 + randf() * 140.0
	var pos: Vector2 = _player.position + Vector2.RIGHT.rotated(angle) * spawn_dist

	var e_node: Node2D = Node2D.new()
	e_node.position = pos
	var poly: Polygon2D = Polygon2D.new()
	var is_elite: bool = (_elapsed > 25.0 and randf() < 0.2)
	var sz: float = 19.0 if is_elite else 13.0
	poly.polygon = PackedVector2Array([Vector2(-sz, -sz), Vector2(sz, -sz), Vector2(sz, sz), Vector2(-sz, sz)])
	poly.color = Color(0.95, 0.35, 0.25) if is_elite else Color(0.86, 0.25, 0.45)
	e_node.add_child(poly)
	_world_layer.add_child(e_node)

	var base_hp: float = (38.0 if is_elite else 18.0) + _elapsed * 0.45
	var spd: float = 90.0 if is_elite else (112.0 + minf(55.0, _elapsed * 0.5))
	_enemies.append({
		"node": e_node,
		"hp": base_hp,
		"speed": spd,
		"dmg": 14.0 if is_elite else 8.0,
		"xp": 3 if is_elite else 1,
		"kb_vel": Vector2.ZERO
	})

func _update_enemies(delta: float) -> void:
	for i: int in range(_enemies.size() - 1, -1, -1):
		var e: Dictionary = _enemies[i]
		var node: Node2D = e["node"]
		var kb: Vector2 = e["kb_vel"]
		var to_player: Vector2 = _player.position - node.position
		var dist: float = to_player.length()
		var chase: Vector2 = to_player.normalized() * float(e["speed"]) if dist > 1.0 else Vector2.ZERO
		node.position += (chase + kb) * delta
		e["kb_vel"] = kb.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))

		if dist < 24.0 and _invuln_timer <= 0.0:
			_invuln_timer = 0.45
			_hp -= float(e["dmg"])
			if _hp <= 0.0:
				_hp = 0.0
				_trigger_game_over()
				return

func _kill_enemy(idx: int) -> void:
	var e: Dictionary = _enemies[idx]
	var node: Node2D = e["node"]
	var pos: Vector2 = node.position
	var xp_val: int = int(e["xp"])
	node.queue_free()
	_enemies.remove_at(idx)
	_kills += 1
	_spawn_xp_gem(pos, xp_val)

func _spawn_xp_gem(pos: Vector2, xp_val: int) -> void:
	var gem: Polygon2D = Polygon2D.new()
	gem.position = pos
	gem.polygon = PackedVector2Array([Vector2(0, -7), Vector2(6, 0), Vector2(0, 7), Vector2(-6, 0)])
	gem.color = Color(0.3, 1.0, 0.65) if xp_val == 1 else Color(1.0, 0.85, 0.2)
	_world_layer.add_child(gem)
	_xp_gems.append({"node": gem, "value": xp_val})

func _update_xp_gems(delta: float) -> void:
	for i: int in range(_xp_gems.size() - 1, -1, -1):
		var g: Dictionary = _xp_gems[i]
		var node: Node2D = g["node"]
		var d: float = node.position.distance_to(_player.position)
		if d <= _pickup_radius:
			node.position = node.position.move_toward(_player.position, 440.0 * delta)
		if d <= 20.0:
			_xp += int(g["value"])
			node.queue_free()
			_xp_gems.remove_at(i)
			if _xp >= _xp_needed:
				_xp -= _xp_needed
				_level += 1
				_xp_needed = int(roundf(_xp_needed * 1.35 + 4.0))
				_open_level_up_cards()
				return

func _open_level_up_cards() -> void:
	var shuffled: Array[Dictionary] = CARD_POOL.duplicate()
	shuffled.shuffle()
	_pending_cards.clear()
	for c: Dictionary in shuffled:
		var ctype: String = str(c["type"])
		if ctype == "active" and _active_skills.size() >= MAX_ACTIVE_SLOTS and not _active_skills.has(str(c["id"])):
			continue
		if ctype == "passive" and _passive_items.size() >= MAX_PASSIVE_SLOTS:
			continue
		_pending_cards.append(c)
		if _pending_cards.size() == 3:
			break
	while _pending_cards.size() < 3:
		_pending_cards.append(CARD_POOL[0])

	for i: int in range(3):
		var card: Dictionary = _pending_cards[i]
		_card_buttons[i].text = "%s\n\n%s" % [str(card["title"]), str(card["desc"])]

	_upgrade_panel.visible = true
	get_tree().paused = true

func _on_pick_card(idx: int) -> void:
	var card: Dictionary = _pending_cards[idx]
	var cid: String = str(card["id"])
	match cid:
		"dmg_up":
			_damage_mult += 0.20
			_passive_items.append(cid)
		"spd_up":
			_rate_mult += 0.18
			_passive_items.append(cid)
		"move_up":
			_move_speed *= 1.15
			_pickup_radius += 30.0
			_passive_items.append(cid)
		"glass_cannon":
			_damage_mult += 0.35
			_max_hp = maxf(30.0, _max_hp - 15.0)
			_hp = minf(_hp, _max_hp)
			_passive_items.append(cid)
		"heal_up":
			_max_hp += 15.0
			_hp = minf(_max_hp, _hp + 35.0)
			_passive_items.append(cid)
		"a01_cd":
			_skill_max_cd = maxf(1.2, _skill_max_cd * 0.8)
		"orbit_spark":
			if not _active_skills.has("orbit_spark") and _active_skills.size() < MAX_ACTIVE_SLOTS:
				_active_skills.append("orbit_spark")

	_upgrade_panel.visible = false
	get_tree().paused = false

func _on_skill_btn_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed and _skill_touch_id == -1:
			_skill_touch_id = t.index
			_skill_hold_origin = t.position
			_skill_aim_dir = Vector2.ZERO
			_skill_dragging = false
		elif not t.pressed and t.index == _skill_touch_id:
			_trigger_active_skill(_skill_aim_dir if _skill_dragging else Vector2.ZERO)
			_skill_touch_id = -1
			_skill_dragging = false
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == _skill_touch_id:
			var delta: Vector2 = d.position - _skill_hold_origin
			if delta.length() > 14.0:
				_skill_dragging = true
				_skill_aim_dir = delta.normalized()
	elif not OS.has_feature("mobile") and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_trigger_active_skill(Vector2.ZERO)

func _on_toggle_fps() -> void:
	_fps_cap = 30 if _fps_cap == 60 else 60
	Engine.max_fps = _fps_cap
	_fps_btn.text = "%d FPS" % _fps_cap

func _trigger_game_over() -> void:
	get_tree().paused = true
	var mins: int = int(_elapsed) / 60
	var secs: int = int(_elapsed) % 60
	_game_over_label.text = "THẤT BẠI\nThời gian: %02d:%02d | Hạ gục: %d | Cấp: %d" % [mins, secs, _kills, _level]
	_game_over_panel.visible = true

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _update_hud() -> void:
	var mins: int = int(_elapsed) / 60
	var secs: int = int(_elapsed) % 60
	_hud_label.text = "HP: %d/%d | Cấp %d (%d/%d XP) | %02d:%02d | Diệt: %d" % [
		int(ceilf(_hp)), int(_max_hp), _level, _xp, _xp_needed, mins, secs, _kills
	]
	_slot_label.text = "Vũ khí: %s (%d/6 chủ động, %d/10 bị động) | DB: %d món" % [
		str(starter_weapon.get("name", "K01-V01")), _active_skills.size(), _passive_items.size(), weapons.size()
	]
	if _skill_cd > 0.0:
		_skill_btn_label.text = "SKILL A01\n%.1fs" % _skill_cd
	else:
		_skill_btn_label.text = "SKILL A01\n(Sẵn sàng)"
