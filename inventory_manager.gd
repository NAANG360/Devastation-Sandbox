extends Node

# Autoload: InventoryManager
# Full inventory, resource gathering (Wood/Stone/Iron/Crystal), equipable Armor,
# Boss Mythic Loot, infinite money for Owner, and one-time Admin Relic weapon drop.

signal inventory_changed

const SAVE_PATH := "user://inventory_save.json"

const ITEM_DEFS := {
	"wood": {"name": "Timber Wood", "cat": "material", "desc": "Harvested from city trees."},
	"stone": {"name": "Granite Stone", "cat": "material", "desc": "Mined from rocks & rubble."},
	"iron": {"name": "Scrap Iron", "cat": "material", "desc": "Salvaged from metal & cars."},
	"crystal": {"name": "Chakra Crystal", "cat": "material", "desc": "Rare energy crystal."},
	"beast_fragment": {"name": "Unclaimed Beast Fragment", "cat": "relic", "desc": "Sacrifice at a rare Ancient Altar to summon a World Boss."},
	"wood_armor": {"name": "Bark Vest", "cat": "armor", "slot": "chest", "def": 0.12, "hp": 25.0, "desc": "12% dmg reduction, +25 HP."},
	"stone_helm": {"name": "Granite Helm", "cat": "armor", "slot": "helmet", "def": 0.14, "hp": 30.0, "desc": "14% dmg reduction, +30 HP."},
	"iron_boots": {"name": "Iron Greaves", "cat": "armor", "slot": "boots", "def": 0.12, "hp": 25.0, "desc": "12% dmg reduction, +25 HP."},
	"sovereign_crown": {"name": "Sovereign's Hollow Crown", "cat": "armor", "slot": "helmet", "def": 0.28, "hp": 120.0, "desc": "Boss Mythic: 28% dmg reduction, +120 HP."},
	"abyssal_plate": {"name": "Abyssal Seraph Plate", "cat": "armor", "slot": "chest", "def": 0.34, "hp": 180.0, "desc": "Boss Mythic: 34% dmg reduction, +180 HP."},
	"juggernaut_greaves": {"name": "Ashen Juggernaut Greaves", "cat": "armor", "slot": "boots", "def": 0.25, "hp": 110.0, "desc": "Boss Mythic: 25% dmg reduction, +110 HP."},
	"sovereign_seal": {"name": "Owner's Sovereign Seal", "cat": "weapon", "desc": "ONE-TIME ADMIN WEAPON: Unleashes Sovereign Cataclysm on use."}
}

var items: Dictionary = {} # item_id -> int count
var equipped: Dictionary = {"helmet": "", "chest": "", "boots": ""}
var cash: int = 250

var ui_layer: CanvasLayer = null
var ui_panel: PanelContainer = null
var list_vbox: VBoxContainer = null
var stats_lbl: Label = null
var is_open: bool = false

func _ready() -> void:
	_load_save()
	_build_ui()

func is_owner_infinite() -> bool:
	var gd: Node = get_node_or_null("/root/GlobalData")
	if is_instance_valid(gd) and gd.has_method("is_owner_account"):
		return bool(gd.call("is_owner_account"))
	return false

func get_cash_display() -> String:
	if is_owner_infinite():
		return "$∞"
	return "$" + str(cash)

func add_cash(amount: int) -> void:
	if is_owner_infinite():
		inventory_changed.emit()
		return
	cash = maxi(0, cash + amount)
	_save()
	inventory_changed.emit()

func add_item(item_id: String, count: int = 1) -> void:
	if count <= 0:
		return
	items[item_id] = int(items.get(item_id, 0)) + count
	_save()
	inventory_changed.emit()
	if is_open:
		_refresh_ui()

func consume_item(item_id: String, count: int = 1) -> bool:
	var cur: int = int(items.get(item_id, 0))
	if cur < count:
		return false
	cur -= count
	if cur <= 0:
		items.erase(item_id)
	else:
		items[item_id] = cur
	_save()
	inventory_changed.emit()
	if is_open:
		_refresh_ui()
	return true

func has_item(item_id: String, count: int = 1) -> bool:
	return int(items.get(item_id, 0)) >= count

func has_unclaimed_fragment() -> bool:
	if has_item("beast_fragment", 1):
		return true
	var gd: Node = get_node_or_null("/root/GlobalData")
	if is_instance_valid(gd) and bool(gd.get("has_fragment")):
		return true
	return false

func consume_unclaimed_fragment() -> bool:
	if consume_item("beast_fragment", 1):
		return true
	var gd: Node = get_node_or_null("/root/GlobalData")
	if is_instance_valid(gd) and bool(gd.get("has_fragment")):
		gd.set("has_fragment", false)
		gd.set("current_fragment_id", 0)
		if gd.has_method("save_data"):
			gd.call("save_data")
		inventory_changed.emit()
		return true
	return false

func equip_armor(item_id: String) -> void:
	if not ITEM_DEFS.has(item_id):
		return
	var def: Dictionary = ITEM_DEFS[item_id]
	if str(def.get("cat", "")) != "armor":
		return
	var slot: String = str(def.get("slot", "chest"))
	if str(equipped.get(slot, "")) == item_id:
		equipped[slot] = ""
	elif has_item(item_id, 1):
		equipped[slot] = item_id
	_save()
	inventory_changed.emit()
	_refresh_ui()

func get_armor_damage_multiplier() -> float:
	var total_def: float = 0.0
	for slot in ["helmet", "chest", "boots"]:
		var id: String = str(equipped.get(slot, ""))
		if not id.is_empty() and ITEM_DEFS.has(id):
			total_def += float(ITEM_DEFS[id].get("def", 0.0))
	return clampf(1.0 - total_def, 0.22, 1.0)

func get_armor_bonus_hp() -> float:
	var bonus: float = 0.0
	for slot in ["helmet", "chest", "boots"]:
		var id: String = str(equipped.get(slot, ""))
		if not id.is_empty() and ITEM_DEFS.has(id):
			bonus += float(ITEM_DEFS[id].get("hp", 0.0))
	return bonus

func grant_boss_loot(boss_key: String) -> String:
	add_cash(15000)
	add_item("crystal", 6)
	add_item("iron", 8)
	var drop_id: String = "sovereign_crown"
	if boss_key == "abyssal_seraph":
		drop_id = "abyssal_plate"
	elif boss_key == "ashen_juggernaut" or boss_key == "crimson_butcher":
		drop_id = "juggernaut_greaves"
	add_item(drop_id, 1)
	var drop_name: String = str(ITEM_DEFS[drop_id]["name"])
	return drop_name + " + 6 Crystals + $15,000"

func spawn_owner_kill_drop(pos: Vector3, world: Node) -> void:
	if not is_instance_valid(world):
		return
	var area := Area3D.new()
	area.name = "OwnerSovereignSealDrop"
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.6
	col.shape = sph
	area.add_child(col)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	orb.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.08)
	mat.emission_energy_multiplier = 3.5
	orb.material_override = mat
	area.add_child(orb)

	var lbl := Label3D.new()
	lbl.text = "OWNER'S SOVEREIGN SEAL (1-USE ADMIN WEAPON)"
	lbl.position = Vector3(0.0, 1.35, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.modulate = Color(1.0, 0.88, 0.25)
	lbl.outline_size = 8
	area.add_child(lbl)

	world.add_child(area)
	area.global_position = pos + Vector3(0.0, 1.2, 0.0)
	area.body_entered.connect(func(body: Node):
		if body is CharacterBody3D and body.has_method("rpc_add_star") and body.is_multiplayer_authority():
			add_item("sovereign_seal", 1)
			var fm: Variant = body.get("fun_manager")
			if is_instance_valid(fm) and (fm as Node).has_method("show_popup"):
				(fm as Node).call("show_popup", "ACQUIRED OWNER'S SOVEREIGN SEAL! (OPEN INVENTORY)", Color(1.0, 0.85, 0.2))
			if is_instance_valid(area):
				area.queue_free()
	)

func toggle_inventory() -> void:
	is_open = not is_open
	if is_instance_valid(ui_panel):
		ui_panel.visible = is_open
		if is_open:
			_refresh_ui()

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 82
	add_child(ui_layer)

	ui_panel = PanelContainer.new()
	ui_panel.set_anchors_preset(Control.PRESET_CENTER)
	ui_panel.offset_left = -260
	ui_panel.offset_right = 260
	ui_panel.offset_top = -205
	ui_panel.offset_bottom = 205
	ui_panel.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.10, 0.11, 0.96)
	st.border_color = Color(0.30, 0.32, 0.36, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	ui_panel.add_theme_stylebox_override("panel", st)
	ui_layer.add_child(ui_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	ui_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "INVENTORY & GEAR"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.94, 0.94, 0.92))
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(32, 28)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(toggle_inventory)
	hdr.add_child(close_btn)

	stats_lbl = Label.new()
	stats_lbl.add_theme_font_size_override("font_size", 12)
	stats_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84))
	vbox.add_child(stats_lbl)

	var craft_bar := HBoxContainer.new()
	craft_bar.add_theme_constant_override("separation", 6)
	vbox.add_child(craft_bar)
	_add_craft_btn(craft_bar, "Craft Bark Vest (4 Wood)", "wood", 4, "wood_armor")
	_add_craft_btn(craft_bar, "Craft Stone Helm (4 Stone)", "stone", 4, "stone_helm")
	_add_craft_btn(craft_bar, "Craft Iron Boots (4 Iron)", "iron", 4, "iron_boots")

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)

func _add_craft_btn(parent: HBoxContainer, label: String, mat_id: String, cost: int, out_id: String) -> void:
	var b := Button.new()
	b.text = label
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(func():
		if consume_item(mat_id, cost):
			add_item(out_id, 1)
			equip_armor(out_id)
	)
	parent.add_child(b)

func _refresh_ui() -> void:
	if not is_instance_valid(list_vbox):
		return
	var def_pct: int = int(round((1.0 - get_armor_damage_multiplier()) * 100.0))
	stats_lbl.text = "Funds: %s  |  Armor Reduction: %d%%  |  Bonus HP: +%d" % [get_cash_display(), def_pct, int(get_armor_bonus_hp())]
	for c in list_vbox.get_children():
		c.queue_free()
	if items.is_empty():
		var empty := Label.new()
		empty.text = "Destroy trees, rocks & props to gather materials, or defeat World Bosses for Mythic Armor."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
		list_vbox.add_child(empty)
		return
	for id in items.keys():
		var cnt: int = int(items[id])
		var def: Dictionary = ITEM_DEFS.get(id, {"name": str(id), "cat": "material", "desc": ""})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		list_vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s x%d — %s" % [str(def["name"]), cnt, str(def["desc"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var cat: String = str(def.get("cat", ""))
		if cat == "armor":
			var slot: String = str(def.get("slot", "chest"))
			var is_eq: bool = str(equipped.get(slot, "")) == str(id)
			var eb := Button.new()
			eb.text = "Unequip" if is_eq else "Equip"
			eb.custom_minimum_size = Vector2(76, 30)
			eb.focus_mode = Control.FOCUS_NONE
			eb.pressed.connect(equip_armor.bind(str(id)))
			row.add_child(eb)
		elif str(id) == "sovereign_seal":
			var ub := Button.new()
			ub.text = "UNLEASH"
			ub.custom_minimum_size = Vector2(82, 30)
			ub.focus_mode = Control.FOCUS_NONE
			ub.pressed.connect(_use_sovereign_seal)
			row.add_child(ub)

func _use_sovereign_seal() -> void:
	if not consume_item("sovereign_seal", 1):
		return
	toggle_inventory()
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and p.is_multiplayer_authority():
			if p.has_method("trigger_sovereign_seal_cataclysm"):
				p.call("trigger_sovereign_seal_cataclysm")
			break

func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"items": items, "equipped": equipped, "cash": cash}))
	f.close()

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed as Dictionary
		if typeof(d.get("items")) == TYPE_DICTIONARY:
			items = d["items"] as Dictionary
		if typeof(d.get("equipped")) == TYPE_DICTIONARY:
			equipped = d["equipped"] as Dictionary
		cash = int(d.get("cash", 250))
