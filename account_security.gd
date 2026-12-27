class_name AccountSecurity
extends Node

const VAULT_A := "user://.sys_acct_a.dat"
const VAULT_B := "user://.sys_acct_b.dat"
const INTEGRITY_SALT := "DSBX_9X_AUTH_V4_NAANG360_7719"
const OWNER_USER := "ShouryLmfao"
const OWNER_KEY := "Lucidosiscool"

static func _sign_payload(raw: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((INTEGRITY_SALT + "|" + raw + "|" + INTEGRITY_SALT).to_utf8_buffer())
	return ctx.finish().hex_encode()

static func _encode_record(data: Dictionary) -> String:
	var payload := JSON.stringify(data)
	var sig := _sign_payload(payload)
	var envelope := JSON.stringify({"p": payload, "s": sig})
	return Marshalls.utf8_to_base64(envelope)

static func _decode_record(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var b64 := f.get_as_text().strip_edges()
	f.close()
	if b64 == "":
		return {}
	var raw_env := Marshalls.base64_to_utf8(b64)
	var parsed = JSON.parse_string(raw_env)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("p") or not parsed.has("s"):
		return {"_tampered": true}
	var payload_str: String = str(parsed["p"])
	var expected_sig := _sign_payload(payload_str)
	if str(parsed["s"]) != expected_sig:
		return {"_tampered": true}
	var inner = JSON.parse_string(payload_str)
	if typeof(inner) != TYPE_DICTIONARY:
		return {"_tampered": true}
	inner["_raw"] = payload_str
	return inner

static func save_dual_account(username: String, is_owner: bool, is_admin: bool, power_level: int) -> void:
	var rec := {
		"u": username.strip_edges(),
		"o": is_owner,
		"a": is_admin,
		"pw": power_level,
		"ts": int(Time.get_unix_time_from_system())
	}
	var encoded := _encode_record(rec)
	for path in [VAULT_A, VAULT_B]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(encoded)
			f.close()

static func has_saved_account() -> bool:
	return FileAccess.file_exists(VAULT_A) or FileAccess.file_exists(VAULT_B)

static func clear_saved_account() -> void:
	for path in [VAULT_A, VAULT_B]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func load_and_verify_account() -> Dictionary:
	if not has_saved_account():
		return {"found": false, "tampered": false}

	var a := _decode_record(VAULT_A)
	var b := _decode_record(VAULT_B)
	var tampered: bool = false

	if a.is_empty() or b.is_empty() or a.get("_tampered", false) or b.get("_tampered", false):
		tampered = true
	elif str(a.get("_raw", "")) != str(b.get("_raw", "")):
		tampered = true

	if tampered:
		var fallback_user := str(a.get("u", b.get("u", "Player")))
		if fallback_user == "" or fallback_user == OWNER_USER:
			fallback_user = "Player_" + str(randi() % 9000 + 1000)
		save_dual_account(fallback_user, false, false, 0)
		return {
			"found": true,
			"tampered": true,
			"username": fallback_user,
			"is_owner": false,
			"is_admin": false,
			"power_level": 0
		}

	var uname: String = str(a.get("u", "Guest"))
	var is_own: bool = bool(a.get("o", false)) and uname == OWNER_USER
	var is_adm: bool = bool(a.get("a", false))
	var pw_lvl: int = int(a.get("pw", 0))
	return {
		"found": true,
		"tampered": false,
		"username": uname,
		"is_owner": is_own,
		"is_admin": is_adm or is_own,
		"power_level": pw_lvl
	}

static func build_first_login_overlay(parent: Node, on_complete: Callable) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "FirstLoginOverlay"
	layer.layer = 120
	parent.add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.08, 0.94)
	layer.add_child(bg)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -205.0
	card.offset_right = 205.0
	card.offset_top = -178.0
	card.offset_bottom = 178.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.09, 0.14, 0.98)
	st.border_color = Color(0.50, 0.28, 0.96, 0.95)
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 20
	st.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", st)
	layer.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var title := Label.new()
	title.text = "DEVASTATION SANDBOX"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 1.0))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "First-time sign in. Saved in dual-verified local vaults for offline play and synced online."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.72, 0.76, 0.88))
	v.add_child(sub)

	var user_edit := LineEdit.new()
	user_edit.placeholder_text = "Enter Username"
	user_edit.custom_minimum_size = Vector2(0, 38)
	v.add_child(user_edit)

	var key_edit := LineEdit.new()
	key_edit.placeholder_text = "Owner / Access Key (optional)"
	key_edit.secret = true
	key_edit.custom_minimum_size = Vector2(0, 38)
	v.add_child(key_edit)

	var err_lbl := Label.new()
	err_lbl.text = ""
	err_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	err_lbl.add_theme_font_size_override("font_size", 12)
	err_lbl.add_theme_color_override("font_color", Color(0.98, 0.36, 0.36))
	v.add_child(err_lbl)

	var login_btn := Button.new()
	login_btn.text = "Sign In & Save Account"
	login_btn.custom_minimum_size = Vector2(0, 42)
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color(0.42, 0.22, 0.88)
	bst.set_corner_radius_all(10)
	login_btn.add_theme_stylebox_override("normal", bst)
	login_btn.pressed.connect(func():
		var uname := user_edit.text.strip_edges()
		var key := key_edit.text.strip_edges()
		if uname.length() < 2:
			err_lbl.text = "Username must be at least 2 characters."
			return
		var is_own := (uname == OWNER_USER and key == OWNER_KEY)
		if uname == OWNER_USER and not is_own:
			err_lbl.text = "Invalid owner key for this account."
			return
		save_dual_account(uname, is_own, is_own, 100 if is_own else 0)
		layer.queue_free()
		if on_complete.is_valid():
			on_complete.call(uname, is_own, is_own, 100 if is_own else 0)
	)
	v.add_child(login_btn)
	return layer
