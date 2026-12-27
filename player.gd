extends CharacterBody3D

@export var model_faces_backwards: bool = false
@export var virtual_steering: CanvasItem
@export var walk_joystick: CanvasItem
@export var gas_pedal: CanvasItem
@export var brake_pedal: CanvasItem
@export var punch_button: CanvasItem     
@export var weapon_wheel_icon: CanvasItem 
@export var pistol_model: Node3D
@export var shotgun_model: Node3D
@export var rifle_model: Node3D
@export var shotgun_anim: AnimationPlayer 

var sanity: float = 100.0
var is_in_backrooms: bool = false
var sanity_bar: ProgressBar
var sanity_canvas: CanvasLayer
var minimap_update_timer: float = 0.0
var qte_manager: QTEManager = null
var fun_manager: SandboxFunManager = null
var circular_wheel: CircularWeaponWheel = null
var city_map_ui: InteractiveCityMap = null
var _stars_canvas: CanvasLayer = null

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var is_admin = get_tree().root.get_meta("is_admin", false)
@onready var abilities = get_node_or_null("AbilitiesManager")

var max_health = 350.0
var current_health = 350.0
var last_y_velocity = 0.0
var is_dead = false 
@onready var health_bar = $CanvasLayer/ProgressBar 

var cam: Camera3D
var anim: AnimationPlayer
var player_model: Node3D
var in_water_zone: bool = false
var is_drowning: bool = false
var drown_tick: float = 0.0
var procedural_water: Node3D = null
var active_ragdoll_node: RagdollSystem = null

var record_bus_index: int
var audio_effect_capture: AudioEffectCapture
var voice_playback: AudioStreamGeneratorPlayback
@onready var voice_output = get_node_or_null("VoiceOutput") 
@onready var mic_capture = get_node_or_null("MicCapture")

@onready var minimap_viewport = find_child("MinimapViewport", true, false)
@onready var minimap_cam = find_child("MinimapCamera", true, false)
@onready var minimap_pointer = find_child("MinimapPointer", true, false)
@onready var name_tag = find_child("NameTag", true, false)

var kamui_location: Vector3 = Vector3(0, -4998, 0)
var in_kamui: bool = false
var real_world_pos: Vector3
var is_flying: bool = false
var active_chibaku_core: Node3D = null
var active_chibaku_area: Area3D = null

@export var nine_tails_scene: PackedScene 
var is_riding: bool = false
var my_beast: Node3D = null
var kurama_hp: float = 2500.0
var kurama_max_hp: float = 2500.0
var kurama_phase2: bool = false
var kurama_susanoo_node: Node3D = null
var kurama_boss_ui: CanvasLayer = null
var kurama_boss_bar: ProgressBar = null
var kurama_boss_lbl: Label = null
var stylized_player_rig: Node3D = null
var remote_anim_clock: float = 0.0
var remote_last_pos: Vector3 = Vector3.ZERO
var is_traveling_map: bool = false
var active_rasenshuriken: Node3D = null
var rasenshuriken_state: String = "NONE" # NONE, CHARGING, FLYING
var rasenshuriken_charge: float = 0.0
var rasenshuriken_vel: Vector3 = Vector3.ZERO
var rasenshuriken_hp: float = 120.0
var all_fiction_btn: Button = null
var rasen_btn: Button = null
var emote_dancing: bool = false
var is_climbing: bool = false
var climb_wall_normal: Vector3 = Vector3.ZERO
var climb_cooldown: float = 0.0
var local_anim_clock: float = 0.0
var admin_panel: AdminModPanel = null
var boss_ctrl: BossModeController = null
var desktop_ctrl: DesktopModeController = null
var no_effect_enabled: bool = true
var tk_btn: Button = null
var orb_btn: Button = null
var admin_god_mode: bool = false
var admin_speed_mult: float = 1.0
var admin_jump_mult: float = 1.0
var is_admin_frozen: bool = false

@export var police_npc_scene: PackedScene
@export var police_car_scene: PackedScene 
var wanted_level: int = 0
var police_spawn_timer: float = 0.0
var evil_points: float = 0.0
var wanted_cooldown: float = 0.0
@onready var stars_label = find_child("StarsLabel", true, false)

@export var c4_scene: PackedScene
@export var meteor_scene: PackedScene
var active_c4s = [] 
@onready var detonate_btn = find_child("DetonateBtn", true, false)
@onready var meteor_btn = find_child("MeteorBtn", true, false)

var is_on_fire: bool = false
var fire_timer: float = 0.0
var fire_tick: float = 0.0
var fire_visual: Node3D = null

# CAR SPAWN VARIABLES (Removed Cycle Array)
@export var car_spawn_distance: float = 8.0 
@export var car_spawn_height: float = 6.0   
var active_car_instance: Node3D = null
var current_car: Node3D = null 

var is_ragdolling: bool = false
var ragdoll_velocity: Vector3 = Vector3.ZERO
var ragdoll_dmg_cooldown: float = 0.0
var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_dir: Vector3 = Vector3.ZERO
var is_awakened: bool = false
var awaken_timer: float = 0.0
var awakened_aura: Node3D = null

# ==========================================
# BASIC CHAKRA VARIABLES
# ==========================================
var basic_flight_timer: float = 0.0
var is_basic_flying: bool = false
var dash_cooldown: float = 0.0
var basic_chakra_ui: HBoxContainer = null

@onready var kamui_zone = $KamuiZone
@onready var push_zone = $PushZone 
@onready var admin_ui = $AdminUI
@onready var kamui_btn = find_child("Button", true, false)
@onready var push_btn = find_child("PushButton", true, false)
@onready var flight_btn = find_child("FlightButton", true, false) 
@onready var chibaku_btn = find_child("ChibakuButton", true, false)
@onready var summon_btn = find_child("SummonButton", true, false) 
@onready var bomb_btn = find_child("BombButton", true, false) 
@onready var genjutsu_btn = find_child("GenjutsuButton", true, false)
@onready var awaken_btn = find_child("AwakenBtn", true, false)
@onready var domain_btn = find_child("DomainBtn", true, false)
@onready var blades_btn = find_child("BladesBtn", true, false)
@onready var susanoo_btn = find_child("SusanooBtn", true, false)
@onready var amaterasu_btn = find_child("AmaterasuBtn", true, false)
@onready var beelzebuth_btn = find_child("BeelzebuthBtn", true, false)
@onready var sage_btn = find_child("SageBtn", true, false)
@onready var dragon_btn = find_child("DragonBtn", true, false)
@onready var genjutsu_ui = $GenjutsuUI
@onready var weapon_wheel = find_child("WeaponWheel", true, false)
@onready var wheel_btn = find_child("WheelButton", true, false)
@onready var attack_btn = find_child("AttackButton", true, false)
@onready var death_screen = find_child("DeathScreen", true, false)
@onready var respawn_btn = find_child("RespawnBtn", true, false)

@onready var travel_menu = find_child("TravelMenu", true, false)
var travel_menu_tween: Tween
var sage_ui_rect: TextureRect = null # Changed to TextureRect for UI compatibility

var current_weapon: String = "Fists"
var can_attack: bool = true
var crosshair: Control
var custom_weapon_models: Dictionary = {}

@onready var kamui_sound = $KamuiSound
@onready var push_sound = $PushSound 
@onready var summon_sound = $SummonSound 
@onready var gun_sound = $GunSound 

@onready var phone_btn = find_child("PhoneBtn", true, false)

func _enter_tree():
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int())

func enter_water():
	in_water_zone = true

func exit_water():
	in_water_zone = false

func _ready():
	if has_node("CanvasLayer"): $CanvasLayer.process_mode = Node.PROCESS_MODE_ALWAYS 
	scale = Vector3(1, 1, 1)
	cam = find_child("Camera3D", true, false)
	anim = find_child("AnimationPlayer", true, false)
	if anim: player_model = anim.get_parent() 
	if travel_menu: travel_menu.hide()
	
	if is_multiplayer_authority():
		var my_name = GlobalData.username
		if my_name == "": my_name = "Citizen " + str(multiplayer.get_unique_id()).left(4)
		rpc("rpc_set_username", my_name)
		if name_tag: name_tag.hide() 
	else: call_deferred("_ask_for_name")

	if not is_multiplayer_authority():
		if cam: cam.current = false
		if has_node("CanvasLayer"): $CanvasLayer.queue_free()
		if admin_ui: admin_ui.queue_free()
		if genjutsu_ui: genjutsu_ui.queue_free()
		if minimap_pointer: minimap_pointer.hide()
		if is_instance_valid(player_model):
			if is_instance_valid(pistol_model) and pistol_model.get_parent():
				pistol_model.get_parent().remove_child(pistol_model)
				player_model.add_child(pistol_model)
				pistol_model.position = Vector3(0.4, 1.0, 0.4) 
			if is_instance_valid(shotgun_model) and shotgun_model.get_parent():
				shotgun_model.get_parent().remove_child(shotgun_model)
				player_model.add_child(shotgun_model)
				shotgun_model.position = Vector3(0.4, 1.0, 0.4)
			if is_instance_valid(rifle_model) and rifle_model.get_parent():
				rifle_model.get_parent().remove_child(rifle_model)
				player_model.add_child(rifle_model)
				rifle_model.position = Vector3(0.4, 1.0, 0.4)
		_setup_stylized_player_model(false)
		rpc_equip_weapon("Fists")
		return
	else:
		if cam:
			cam.make_current()
			cam.far = 180.0
		if is_instance_valid(minimap_viewport):
			minimap_viewport.world_3d = get_viewport().world_3d
			minimap_viewport.msaa_3d = Viewport.MSAA_DISABLED
			minimap_viewport.positional_shadow_atlas_size = 0
			minimap_viewport.scaling_3d_scale = 0.35 if (OS.has_feature("mobile") or OS.has_feature("android")) else 0.5
			minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		if is_instance_valid(minimap_cam):
			minimap_cam.far = 160.0 if (OS.has_feature("mobile") or OS.has_feature("android")) else 240.0
		_ensure_stars_ui()
		qte_manager = QTEManager.new()
		qte_manager.name = "QTEManager"
		add_child(qte_manager)
		fun_manager = SandboxFunManager.new()
		fun_manager.name = "SandboxFunManager"
		add_child(fun_manager)
		circular_wheel = CircularWeaponWheel.new()
		circular_wheel.name = "CircularWeaponWheel"
		add_child(circular_wheel)
		city_map_ui = InteractiveCityMap.new()
		city_map_ui.name = "InteractiveCityMap"
		add_child(city_map_ui)
			
	if health_bar:
		health_bar.max_value = max_health
		health_bar.max_value = max_health
		health_bar.value = current_health
		
	if admin_ui: admin_ui.visible = is_admin or (not is_admin and (GlobalData.has_beast or GlobalData.has_chakra_unlocked))
	
	# PERSISTENCE: Spawn buttons if previously unlocked
	if not is_admin and GlobalData.has_chakra_unlocked:
		call_deferred("_generate_basic_chakra_ui")
	
	if is_admin:
		if kamui_btn: kamui_btn.pressed.connect(_btn_kamui)
		if push_btn: push_btn.pressed.connect(func(): if is_instance_valid(abilities): abilities.rpc("rpc_almighty_push"))
		if flight_btn: flight_btn.pressed.connect(toggle_flight) 
		if chibaku_btn: chibaku_btn.pressed.connect(_btn_chibaku)
		if summon_btn: summon_btn.pressed.connect(_btn_summon)
		if bomb_btn: bomb_btn.pressed.connect(func(): if is_instance_valid(abilities): abilities.rpc("rpc_beast_special", 9))
		if genjutsu_btn: genjutsu_btn.pressed.connect(_btn_genjutsu)
		if awaken_btn: awaken_btn.pressed.connect(_btn_awaken)
		if domain_btn: domain_btn.pressed.connect(_btn_domain)
		if blades_btn: blades_btn.pressed.connect(_btn_blades)
		if susanoo_btn: susanoo_btn.pressed.connect(_btn_susanoo)
		if amaterasu_btn: amaterasu_btn.pressed.connect(_btn_amaterasu)
		if meteor_btn: meteor_btn.pressed.connect(_btn_meteor)
		if beelzebuth_btn: beelzebuth_btn.pressed.connect(_btn_beelzebuth)
		if sage_btn: sage_btn.pressed.connect(_toggle_autobattle)
		if dragon_btn: dragon_btn.pressed.connect(func(): if is_instance_valid(abilities): abilities.rpc("rpc_true_dragon_liberation"))
		
		if domain_btn: domain_btn.visible = false
		if blades_btn: blades_btn.visible = false
		if susanoo_btn: susanoo_btn.visible = false
		if amaterasu_btn: amaterasu_btn.visible = false
		if meteor_btn: meteor_btn.visible = false
		if beelzebuth_btn: beelzebuth_btn.visible = false
		if sage_btn: sage_btn.visible = false
		if dragon_btn: dragon_btn.visible = false
		
	elif not is_admin and (GlobalData.has_beast or GlobalData.has_chakra_unlocked):
		if awaken_btn: 
			awaken_btn.text = "Chakra Mode"
			if not awaken_btn.pressed.is_connected(_btn_chakra_mode):
				awaken_btn.pressed.connect(_btn_chakra_mode)
			awaken_btn.visible = true
		if bomb_btn:
			bomb_btn.text = "Beast Blast"
			if not bomb_btn.pressed.is_connected(func(): if is_instance_valid(abilities): abilities.rpc("rpc_beast_special", GlobalData.current_beast_id)):
				bomb_btn.pressed.connect(func(): if is_instance_valid(abilities): abilities.rpc("rpc_beast_special", GlobalData.current_beast_id))
			bomb_btn.visible = false 
		if push_btn:
			push_btn.text = "Beast Special"
			if not push_btn.pressed.is_connected(func(): if is_instance_valid(abilities): abilities.rpc("rpc_beast_special", GlobalData.current_beast_id)):
				push_btn.pressed.connect(func(): if is_instance_valid(abilities): abilities.rpc("rpc_beast_special", GlobalData.current_beast_id))
			push_btn.visible = false 
			
		if kamui_btn: kamui_btn.visible = false
		if flight_btn: flight_btn.visible = false
		if chibaku_btn: chibaku_btn.visible = false
		if summon_btn: summon_btn.visible = false
		if genjutsu_btn: genjutsu_btn.visible = false
		if domain_btn: domain_btn.visible = false
		if blades_btn: blades_btn.visible = false
		if susanoo_btn: susanoo_btn.visible = false
		if amaterasu_btn: amaterasu_btn.visible = false
		if meteor_btn: meteor_btn.visible = false
		if beelzebuth_btn: beelzebuth_btn.visible = false
		if sage_btn: sage_btn.visible = false
		if dragon_btn: dragon_btn.visible = false
		
	if genjutsu_ui: genjutsu_ui.visible = false
	if death_screen: death_screen.visible = false
	if respawn_btn: respawn_btn.pressed.connect(_btn_respawn)
	
	crosshair = Control.new()
	crosshair.name = "DynamicCrosshair"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.visible = false
	for seg in [
		Rect2(-1, -1, 2, 2),
		Rect2(-12, -1, 7, 2),
		Rect2(5, -1, 7, 2),
		Rect2(-1, -12, 2, 7),
		Rect2(-1, 5, 2, 7)
	]:
		var shadow_r := ColorRect.new()
		shadow_r.color = Color(0.0, 0.0, 0.0, 0.7)
		shadow_r.position = seg.position - Vector2(1, 1)
		shadow_r.size = seg.size + Vector2(2, 2)
		shadow_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair.add_child(shadow_r)
		var tick := ColorRect.new()
		tick.color = Color(1.0, 1.0, 1.0, 0.95)
		tick.position = seg.position
		tick.size = seg.size
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair.add_child(tick)
	if has_node("CanvasLayer"):
		$CanvasLayer.add_child(crosshair)
	_build_custom_weapon_models()
	
	if weapon_wheel: weapon_wheel.visible = false
	if wheel_btn: wheel_btn.pressed.connect(toggle_weapon_wheel)
	if attack_btn: attack_btn.pressed.connect(_btn_attack)
	if detonate_btn: 
		detonate_btn.pressed.connect(_btn_detonate)
		detonate_btn.visible = false
	
	# ==========================================
	# DYNAMIC PHONE UI SPAWNING
	# ==========================================
	if phone_btn:
		var phone_ui = find_child("PhoneUI", true, false)
		if not phone_ui and is_multiplayer_authority():
			var p_scene = load("res://phone_ui.tscn") # Make sure this matches your file name!
			if p_scene:
				phone_ui = p_scene.instantiate()
				phone_ui.name = "PhoneUI"
				if has_node("CanvasLayer"):
					$CanvasLayer.add_child(phone_ui)
		
		if phone_ui and phone_ui.has_method("toggle_phone"):
			phone_btn.pressed.connect(phone_ui.toggle_phone)
	
	var btn_fists = find_child("BtnFists", true, false)
	var btn_pistol = find_child("BtnPistol", true, false)
	var btn_shotgun = find_child("BtnShotgun", true, false)
	var btn_rifle = find_child("BtnRifle", true, false)
	var btn_c4 = find_child("BtnC4", true, false)
	if btn_fists: btn_fists.pressed.connect(func(): _equip_and_close("Fists"))
	if btn_pistol: btn_pistol.pressed.connect(func(): _equip_and_close("Pistol"))
	if btn_shotgun: btn_shotgun.pressed.connect(func(): _equip_and_close("Shotgun"))
	if btn_rifle: btn_rifle.pressed.connect(func(): _equip_and_close("Rifle"))
	if btn_c4: btn_c4.pressed.connect(func(): _equip_and_close("C4"))
	
	if attack_btn: attack_btn.text = "Attack: Fists"
	rpc_equip_weapon("Fists")
	
	if is_instance_valid(gas_pedal): gas_pedal.visible = false
	if is_instance_valid(brake_pedal): brake_pedal.visible = false
	if is_instance_valid(virtual_steering): virtual_steering.visible = false
	if has_node("CanvasLayer"):
		for btn in $CanvasLayer.find_children("*", "Button", true, false): btn.focus_mode = Control.FOCUS_NONE
	if admin_ui:
		for btn in admin_ui.find_children("*", "Button", true, false): btn.focus_mode = Control.FOCUS_NONE
			
	_setup_stylized_player_model(true)
	if is_instance_valid(player_model) and is_instance_valid(cam):
		_force_model_to_layer_two(player_model)
		cam.set_cull_mask_value(2, false)
	if get_tree().current_scene and get_tree().current_scene.find_child("MobilePerfManager", true, false) == null:
		var perf := MobilePerfManager.new()
		perf.name = "MobilePerfManager"
		get_tree().current_scene.add_child(perf)
	if not is_instance_valid(desktop_ctrl):
		desktop_ctrl = DesktopModeController.new()
		desktop_ctrl.name = "DesktopModeController"
		add_child(desktop_ctrl)
		desktop_ctrl.setup(self)
	if is_admin:
		_inject_new_admin_buttons()
		if not is_instance_valid(boss_ctrl):
			boss_ctrl = BossModeController.new()
			boss_ctrl.name = "BossModeController"
			add_child(boss_ctrl)
			boss_ctrl.setup(self)
		if not is_instance_valid(admin_panel):
			admin_panel = AdminModPanel.new()
			admin_panel.name = "AdminModPanel"
			add_child(admin_panel)
			admin_panel.setup(self)
		
	call_deferred("_setup_chat_interceptor")
	
	if is_instance_valid(minimap_pointer) and minimap_pointer is VisualInstance3D:
		minimap_pointer.set_layer_mask_value(1, false)
		minimap_pointer.set_layer_mask_value(2, true)

func _setup_chat_interceptor():
	if not is_multiplayer_authority(): return 
	var active_scene = get_tree().current_scene
	if not active_scene: return
	
	var send_btn = active_scene.find_child("SendBtn", true, false)
	var chat_input = active_scene.find_child("ChatInput", true, false)
	
	if send_btn:
		for conn in send_btn.pressed.get_connections():
			send_btn.pressed.disconnect(conn.callable)
		send_btn.pressed.connect(_intercept_chat_message)
		
	if chat_input:
		for conn in chat_input.text_submitted.get_connections():
			chat_input.text_submitted.disconnect(conn.callable)
		chat_input.text_submitted.connect(_intercept_chat_message_submit)

func _intercept_chat_message_submit(_new_text):
	_intercept_chat_message()

func _find_node_with_method(start_node: Node, method_name: String) -> Node:
	if start_node.has_method(method_name): return start_node
	for child in start_node.get_children():
		var result = _find_node_with_method(child, method_name)
		if result: return result
	return null

func _intercept_chat_message():
	var active_scene = get_tree().current_scene
	if not active_scene: return
	
	var input_box = active_scene.find_child("ChatInput", true, false)
	if not input_box: return
	
	var msg = input_box.text.strip_edges()
	input_box.text = "" 
	
	get_viewport().gui_release_focus()
	var send_btn = active_scene.find_child("SendBtn", true, false)
	if send_btn: send_btn.release_focus()
	
	if msg == "": return
	var net_node = _find_node_with_method(active_scene, "rpc_receive_message")
	
	if msg.to_lower() == "/tp" or msg.to_lower() == "/spawn":
		var dest = _get_dynamic_spawn_point()
		if is_riding and is_instance_valid(my_beast): my_beast.global_position = dest
		else: global_position = dest
		
		velocity = Vector3.ZERO
		is_dashing = false
		is_ragdolling = false
		is_flying = false
		is_drowning = false
		is_basic_flying = false
		last_y_velocity = 0.0
		
		if net_node: net_node.rpc_id(multiplayer.get_unique_id(), "rpc_receive_message", "SYSTEM", "Teleported to local dimension spawn.")
		return
		
	if msg.to_lower() == "/travel" or msg.to_lower() == "/map":
		show_travel_menu()
		return
		
	if msg.to_lower() == "/autobattle":
		if is_admin: _toggle_autobattle()
		return
		
	if msg.to_lower() == "/star":
		rpc("rpc_add_star")
		return
		
	if msg.to_lower() == "/clearstars":
		rpc("rpc_clear_stars")
		return
		
	if is_admin:
		if msg.to_lower() == "/players":
			var peers = multiplayer.get_peers()
			if net_node: net_node.rpc_id(multiplayer.get_unique_id(), "rpc_receive_message", "SERVER INFO", "Connected Players: " + str(peers.size()))
			return
		elif msg.to_lower().begins_with("/announce "):
			var announcement = msg.substr(10).strip_edges()
			if net_node: net_node.rpc("rpc_receive_message", "SERVER", "« " + announcement + " »")
			return
		elif msg.to_lower() == "/quit_server":
			rpc_id(1, "rpc_shutdown_server") 
			return
			
		if msg.to_lower().begins_with("ciel") or msg.to_lower().begins_with("sage"):
			if not is_instance_valid(abilities):
				if net_node: net_node.rpc_id(multiplayer.get_unique_id(), "rpc_receive_message", "SYSTEM ERROR", "Cannot find 'AbilitiesManager' node!")
				return
	
	var handled_by_ciel = false
	if is_instance_valid(abilities) and is_admin: handled_by_ciel = abilities.parse_chat(msg)
	
	if not handled_by_ciel and net_node: 
		net_node.rpc("rpc_receive_message", GlobalData.username, msg)

func _force_model_to_layer_two(node: Node):
	if node is VisualInstance3D:
		node.set_layer_mask_value(1, false)
		node.set_layer_mask_value(2, true)
	for child in node.get_children(): _force_model_to_layer_two(child)

func _ask_for_name():
	var auth = get_multiplayer_authority()
	if auth in multiplayer.get_peers() or auth == 1:
		rpc_id(auth, "rpc_request_username", multiplayer.get_unique_id())

@rpc("any_peer", "call_local", "reliable")
func rpc_set_username(new_name: String):
	if name_tag: name_tag.text = new_name

@rpc("any_peer", "call_remote", "reliable")
func rpc_request_username(requester_id: int):
	if is_multiplayer_authority():
		var my_name = GlobalData.username
		if my_name == "": my_name = "Citizen " + str(multiplayer.get_unique_id()).left(4)
		rpc_id(requester_id, "rpc_set_username", my_name)

@rpc("any_peer", "call_local")
func rpc_trigger_ragdoll(launch_force: Vector3):
	if is_instance_valid(active_ragdoll_node):
		active_ragdoll_node.finish_now()
		return
	if not get_tree() or not get_tree().current_scene:
		return
	is_ragdolling = true
	ragdoll_velocity = launch_force
	visible = false
	if has_node("CollisionShape3D"): $CollisionShape3D.disabled = true
	var shirt := Color(0.45, 0.22, 0.96) if is_admin else Color(0.14, 0.56, 0.96)
	var is_local_cam := is_multiplayer_authority()
	active_ragdoll_node = RagdollSystem.spawn_ragdoll(
		get_tree().current_scene,
		global_position,
		launch_force,
		shirt,
		Color(0.13, 0.15, 0.22),
		Color(0.88, 0.68, 0.50),
		3.6,
		is_local_cam,
		func(final_pos: Vector3):
			if not is_instance_valid(self): return
			active_ragdoll_node = null
			is_ragdolling = false
			global_position = final_pos + Vector3(0.0, 0.65, 0.0)
			velocity = Vector3.ZERO
			visible = true
			if has_node("CollisionShape3D"): $CollisionShape3D.disabled = false
			if cam and is_multiplayer_authority(): cam.make_current()
	)

func trigger_super_slap() -> void:
	if not is_multiplayer_authority(): return
	var fwd: Vector3 = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	fwd.y = 0.0
	if fwd.length() > 0.01: fwd = fwd.normalized()
	var slap_center: Vector3 = global_position + fwd * 3.5 + Vector3(0.0, 1.0, 0.0)
	var hit_count: int = 0
	for grp in ["npcs", "player", "vehicles"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n == self or not is_instance_valid(n) or not (n is Node3D): continue
			var d: float = (n as Node3D).global_position.distance_to(slap_center)
			if d <= 7.5:
				var push_dir: Vector3 = ((n as Node3D).global_position - global_position).normalized()
				var launch: Vector3 = push_dir * 26.0 + Vector3(0.0, 14.0, 0.0)
				if n.has_method("launch_ragdoll"):
					n.launch_ragdoll(launch)
					hit_count += 1
				elif n.has_method("rpc_trigger_ragdoll"):
					n.rpc("rpc_trigger_ragdoll", launch)
					hit_count += 1
				elif n is CharacterBody3D:
					(n as CharacterBody3D).velocity += launch
					if n.has_method("take_damage_at"): n.take_damage_at(65.0, slap_center)
					hit_count += 1
	if push_sound: push_sound.play()
	if is_instance_valid(fun_manager):
		fun_manager.trigger_shake(0.18, 0.16)
		if hit_count > 0 and fun_manager.has_method("register_event"):
			fun_manager.register_event("slap", hit_count * 120, "Super Slap x" + str(hit_count) + "!")

func _physics_process(delta):
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED: return
	if is_traveling_map:
		velocity = Vector3.ZERO
		return
	_tick_kurama_and_rasenshuriken(delta)
	if not is_multiplayer_authority():
		_animate_remote_player(delta)
		return
	if not is_inside_tree() or is_dead: return 
	
	if is_instance_valid(minimap_cam):
		minimap_cam.global_position = Vector3(global_position.x, global_position.y + 110.0, global_position.z)
		minimap_cam.global_rotation_degrees = Vector3(-90, 0, 0)
		minimap_update_timer -= delta
		if minimap_update_timer <= 0.0 and is_instance_valid(minimap_viewport):
			minimap_update_timer = 0.65 if (OS.has_feature("mobile") or OS.has_feature("android")) else 0.35
			minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if is_instance_valid(minimap_pointer) and is_instance_valid(cam):
		minimap_pointer.global_rotation = Vector3(deg_to_rad(-90), cam.global_rotation.y, 0)
	
	if evil_points > 0 and not is_dead:
		wanted_cooldown -= delta
		if wanted_cooldown <= 0:
			evil_points -= delta * 0.33 
			if evil_points < 0: evil_points = 0.0
			_update_wanted_ui()

	if is_on_fire:
		fire_timer -= delta
		fire_tick += delta
		if fire_tick >= 0.5: 
			fire_tick = 0.0
			take_damage(10.0)
		if fire_timer <= 0:
			is_on_fire = false
			if is_instance_valid(fire_visual): fire_visual.queue_free()

	# ==========================================
	# BACKROOMS SANITY DRAIN
	# ==========================================
	if is_in_backrooms:
		sanity -= 2.0 * delta 
		if is_instance_valid(sanity_bar): 
			sanity_bar.value = sanity
		if sanity <= 0.0:
			sanity = 0.0
			_pass_out_from_insanity()
	# ==========================================
	
	if is_awakened:
		awaken_timer -= delta
		if awaken_timer <= 0: _end_awakening()
	
	if wanted_level > 0:
		police_spawn_timer -= delta
		if police_spawn_timer <= 0:
			police_spawn_timer = max(10.0 - (wanted_level * 1.5), 2.0) 
			rpc("rpc_spawn_police")

	var out_of_bounds = false
	if global_position.y < -15.0 and global_position.y > -1250.0: out_of_bounds = true
	# Only enforce horizontal ocean bounds around the main city (travel maps sit at x = 10000..60000!)
	elif abs(global_position.x) < 4000.0 and (abs(global_position.x) > 2000.0 or abs(global_position.z) > 2000.0): out_of_bounds = true
		
	var true_dragon_active = is_instance_valid(abilities) and abilities.is_true_dragon
	if (out_of_bounds or in_water_zone) and not is_flying and not is_basic_flying and not is_dead and not true_dragon_active:
		is_drowning = true
		if out_of_bounds and not is_instance_valid(procedural_water): _spawn_procedural_water()
		velocity.y -= gravity * delta * 0.2 
		velocity.y = clamp(velocity.y, -3.0, 5.0) 
		velocity.x = move_toward(velocity.x, 0, delta * 15.0)
		velocity.z = move_toward(velocity.z, 0, delta * 15.0)
		drown_tick += delta
		if drown_tick >= 1.0:
			take_damage(25.0)
			drown_tick = 0.0
	else:
		is_drowning = false
		drown_tick = 0.0
		if is_instance_valid(procedural_water): procedural_water.queue_free()

	if is_riding and is_instance_valid(my_beast):
		var turn_input = Input.get_axis("ui_left", "ui_right") 
		var forward_input = Input.get_axis("ui_down", "ui_up") 
		var anim_beast = my_beast.get_node_or_null("AnimationPlayer")
		if anim_beast and not anim_beast.is_playing():
			for a in anim_beast.get_animation_list():
				if a != "RESET":
					var current_anim = anim_beast.get_animation(a)
					current_anim.loop_mode = Animation.LOOP_PINGPONG 
					anim_beast.play(a)
					break
		if turn_input != 0: my_beast.rotate_y(turn_input * -2.5 * delta)
		if forward_input != 0:
			var forward_dir = -my_beast.global_transform.basis.z.normalized()
			my_beast.global_position -= forward_dir * forward_input * (SPEED * 3.0) * delta
		var head = my_beast.find_child("HeadMarker", true, false)
		if head:
			global_position = head.global_position
			global_rotation = my_beast.global_rotation
			global_rotation.y += PI 
			if cam: cam.rotation = Vector3.ZERO
		return 

	# DASH COOLDOWN
	if dash_cooldown > 0:
		dash_cooldown -= delta

	if is_dashing:
		dash_timer -= delta
		velocity.x = dash_dir.x * (SPEED * 6.0)
		velocity.z = dash_dir.z * (SPEED * 6.0)
		velocity.y = 0
		if dash_timer <= 0: is_dashing = false
		move_and_slide()
		return

	if is_instance_valid(abilities) and (abilities.is_great_sage or abilities.is_ciel_unleashed):
		move_and_slide()
		return

	if is_admin_frozen:
		velocity = Vector3.ZERO
		return
	if climb_cooldown > 0.0:
		climb_cooldown -= delta

	# HANDLE BASIC CHAKRA FLIGHT
	if is_basic_flying:
		basic_flight_timer -= delta
		velocity.y = 3.0 # Float upwards slowly
		
		# Allow them to steer slowly while flying
		var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		var cam_basis = cam.global_transform.basis if cam else Basis()
		var flight_dir = (cam_basis.x * input_dir.x + cam_basis.z * input_dir.y).normalized()
		
		velocity.x = flight_dir.x * (SPEED * 1.5)
		velocity.z = flight_dir.z * (SPEED * 1.5)
		
		if basic_flight_timer <= 0:
			is_basic_flying = false # Battery dead, drop them!
		move_and_slide()
		return

	var grav_mult: float = fun_manager.get_gravity_multiplier() if is_instance_valid(fun_manager) else 1.0
	if not is_on_floor() and not is_flying and not is_drowning and not is_ragdolling and not true_dragon_active:
		velocity.y -= gravity * grav_mult * delta
		if velocity.y < -50.0: velocity.y = -50.0 
		last_y_velocity = velocity.y 
	elif is_on_floor() and not is_ragdolling:
		var fall_safe: bool = is_instance_valid(fun_manager) and fun_manager.is_fall_safe()
		if not is_flying and not true_dragon_active and not fall_safe and not is_climbing and last_y_velocity < -16.5:
			var impact_spd: float = absf(last_y_velocity)
			if impact_spd >= 24.0:
				take_damage(impact_spd * 2.2)
			# Natural fall ragdoll!
			var fall_imp := Vector3(velocity.x * 0.65, 3.2, velocity.z * 0.65)
			rpc("rpc_trigger_ragdoll", fall_imp)
			if is_dead: return
		last_y_velocity = 0.0 

	if Input.is_action_just_pressed("ui_accept") and is_on_floor() and not is_drowning and not is_ragdolling:
		var jump_mult: float = fun_manager.get_jump_multiplier() if is_instance_valid(fun_manager) else 1.0
		velocity.y = JUMP_VELOCITY * jump_mult * admin_jump_mult

	if is_ragdolling:
		if is_instance_valid(active_ragdoll_node): return
		if ragdoll_dmg_cooldown > 0.0: ragdoll_dmg_cooldown -= delta
		ragdoll_velocity.y -= gravity * delta
		if is_on_wall() or is_on_floor():
			var bounce_n = get_wall_normal() if is_on_wall() else get_floor_normal()
			if bounce_n.length() > 0.01:
				ragdoll_velocity = ragdoll_velocity.bounce(bounce_n) * 0.5
			if ragdoll_dmg_cooldown <= 0.0 and ragdoll_velocity.length() > 4.0:
				take_damage(10.0)
				ragdoll_dmg_cooldown = 0.5
			if cam and is_multiplayer_authority():
				var shake = create_tween()
				shake.tween_property(cam, "v_offset", 0.5, 0.05)
				shake.tween_property(cam, "v_offset", -0.5, 0.05)
				shake.tween_property(cam, "v_offset", 0.0, 0.05)
		velocity = ragdoll_velocity
		if is_on_floor() and ragdoll_velocity.length() < 3.0:
			is_ragdolling = false
			velocity = Vector3.ZERO
			if is_instance_valid(player_model): player_model.rotation_degrees = Vector3.ZERO
		move_and_slide()
		return 

	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var cam_basis = Basis()
	if cam: cam_basis = cam.global_transform.basis
	
	var current_speed = SPEED
	if is_instance_valid(fun_manager):
		current_speed = SPEED * fun_manager.get_speed_multiplier()
	current_speed *= admin_speed_mult
	if is_instance_valid(abilities):
		if abilities.is_true_dragon: current_speed = SPEED * 4.0
		elif abilities.is_chakra_mode: current_speed = SPEED * 2.5
	
	if is_flying or true_dragon_active:
		var flight_dir = (cam_basis.x * input_dir.x + cam_basis.z * input_dir.y).normalized()
		velocity = flight_dir * (current_speed * 3.0) 
	else:
		var direction = (cam_basis.x * input_dir.x + cam_basis.z * input_dir.y)
		direction.y = 0 
		if is_instance_valid(player_model) and is_instance_valid(cam):
			var target_angle = cam.global_rotation.y
			if model_faces_backwards: target_angle += PI 
			player_model.global_rotation.y = lerp_angle(player_model.global_rotation.y, target_angle, 25.0 * delta)
		if direction.length() > 0.01:
			direction = direction.normalized()
			if is_drowning: current_speed = SPEED * 0.3
			velocity.x = direction.x * current_speed
			velocity.z = direction.z * current_speed
			if is_instance_valid(anim) and is_on_floor() and anim.current_animation != "playerwalk": anim.play("playerwalk", 0.2)
		else:
			var friction = SPEED * 2.0 if is_drowning else SPEED
			velocity.x = move_toward(velocity.x, 0, friction)
			velocity.z = move_toward(velocity.z, 0, friction)
			if is_instance_valid(anim) and is_on_floor() and anim.current_animation != "Animation": anim.play("Animation", 0.2)
	move_and_slide()

func _spawn_procedural_water():
	if not get_tree() or not get_tree().current_scene: return
	var existing := get_tree().current_scene.find_child("ShaderOceanWater", true, false) as Node3D
	if is_instance_valid(existing):
		procedural_water = existing
	else:
		procedural_water = WaterAndGraphicsEnhancer.create_ocean_mesh(Vector3(global_position.x, -14.5, global_position.z), 3800.0)
		get_tree().current_scene.add_child(procedural_water)
	WaterAndGraphicsEnhancer.spawn_water_splash(get_tree().current_scene, Vector3(global_position.x, -14.2, global_position.z), 1.35)

func _ensure_stars_ui():
	if not is_instance_valid(stars_label):
		_stars_canvas = CanvasLayer.new()
		_stars_canvas.layer = 55
		add_child(_stars_canvas)
		var lbl := Label.new()
		lbl.name = "StarsLabel"
		lbl.visible = false
		lbl.add_theme_font_size_override("font_size", 32)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.15))
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 6)
		_stars_canvas.add_child(lbl)
		stars_label = lbl
	call_deferred("_position_stars_below_minimap")

func _position_stars_below_minimap():
	if not is_instance_valid(stars_label):
		return
	var mm_ctrl: Control = null
	if is_instance_valid(minimap_viewport):
		var p_node: Node = minimap_viewport.get_parent()
		if p_node is Control:
			mm_ctrl = p_node as Control
			var gp_node: Node = mm_ctrl.get_parent()
			if gp_node is Control:
				var gp_ctrl: Control = gp_node as Control
				var vp_w: float = get_viewport().get_visible_rect().size.x
				if gp_ctrl.size.x > 0.0 and gp_ctrl.size.x < vp_w * 0.55:
					mm_ctrl = gp_ctrl

	if is_instance_valid(mm_ctrl):
		var rect: Rect2 = mm_ctrl.get_global_rect()
		if rect.size.x > 20.0 and rect.size.y > 20.0:
			stars_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
			var w: float = maxf(rect.size.x, 190.0)
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			var on_right: bool = rect.get_center().x > vp_size.x * 0.5
			var pos_x: float = (rect.end.x - w) if on_right else rect.position.x
			stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if on_right else HORIZONTAL_ALIGNMENT_LEFT
			stars_label.global_position = Vector2(pos_x, rect.end.y + 8.0)
			stars_label.size = Vector2(w, 44.0)
			return

	# Fallback right below default top-right minimap area
	stars_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stars_label.offset_left = -220
	stars_label.offset_right = -20
	stars_label.offset_top = 215
	stars_label.offset_bottom = 260

func _update_wanted_ui():
	if is_multiplayer_authority():
		_ensure_stars_ui()
	var new_wanted = int(evil_points / 3.0)
	if new_wanted != wanted_level:
		wanted_level = new_wanted
		if wanted_level > 0:
			var stars = ""
			for i in range(wanted_level): stars += "★"
			if is_instance_valid(stars_label):
				_position_stars_below_minimap()
				stars_label.text = stars
				stars_label.visible = true
		else:
			rpc_clear_stars()

# ==========================================
# SERVER-SYNCED CRIME POINTS
# ==========================================
@rpc("any_peer", "call_local")
func rpc_add_crime_points(amt: float):
	if is_dead: return
	evil_points += amt
	if evil_points > 15.0: evil_points = 15.0
	wanted_cooldown = 15.0
	_update_wanted_ui()

@rpc("any_peer", "call_local")
func rpc_add_star():
	if is_dead: return
	evil_points += 3.0 
	if evil_points > 15.0: evil_points = 15.0 
	wanted_cooldown = 15.0 
	_update_wanted_ui()

@rpc("any_peer", "call_local")
func rpc_clear_stars():
	evil_points = 0.0
	wanted_level = 0
	if stars_label: stars_label.visible = false
	if multiplayer.is_server():
		var any_wanted = false
		for p in get_parent().get_children():
			if p is CharacterBody3D and p.name.is_valid_int() and "wanted_level" in p and p.wanted_level > 0: any_wanted = true
		if not any_wanted:
			for node in get_parent().get_children():
				if "attack_timer" in node and node.has_method("_shoot_at"): node.queue_free() 

@rpc("any_peer", "call_local")
func rpc_spawn_police():
	if not multiplayer.is_server(): return
	var origin_pos: Vector3 = global_position
	if is_instance_valid(current_car) and current_car is Node3D:
		origin_pos = (current_car as Node3D).global_position
	if origin_pos.y < -15.0 or origin_pos.y > 4000.0: return

	var active_cops = 0
	for node in get_parent().get_children():
		if "attack_timer" in node and node.has_method("_shoot_at"):
			active_cops += 1
	if active_cops >= 10: return

	var npc_scene_res: PackedScene = police_npc_scene if police_npc_scene else load("res://PoliceNPC.tscn")
	var car_scene_res: PackedScene = police_car_scene if police_car_scene else load("res://police_car.tscn")

	var spawn_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if spawn_dir.length() < 0.01: spawn_dir = Vector3.FORWARD
	var drop_pos = origin_pos + (spawn_dir * randf_range(22.0, 40.0)) + Vector3(0, 3.0, 0)
	if wanted_level >= 3 and car_scene_res:
		var cop_car = car_scene_res.instantiate()
		cop_car.name = "PoliceCar_" + str(randi() % 10000) + "_" + str(Time.get_ticks_msec())
		get_parent().add_child(cop_car, true)
		cop_car.global_position = drop_pos
	elif npc_scene_res:
		var cop = npc_scene_res.instantiate()
		cop.name = "PoliceNPC_" + str(randi() % 10000) + "_" + str(Time.get_ticks_msec())
		get_parent().add_child(cop, true)
		cop.global_position = drop_pos

func _spawn_no_effect_text(custom_text: String = "NO EFFECT", text_color: Color = Color.WHITE):
	var label = Label3D.new()
	label.text = custom_text
	var font = load("res://Noeffect.ttf")
	if font: label.font = font
	label.font_size = 120
	label.modulate = text_color
	label.outline_render_priority = 0
	label.outline_modulate = Color(0.0, 0.0, 0.0) if custom_text != "NO EFFECT" else Color(0.8, 0.0, 0.0)
	label.outline_size = 15
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true 
	get_parent().add_child(label)
	var random_offset = Vector3(randf_range(-0.8, 0.8), randf_range(2.0, 3.0), randf_range(-0.8, 0.8))
	label.global_position = global_position + random_offset
	var tween = create_tween().set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y + 1.5, 1.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)

func take_damage(amount):
	var inv_node: Node = get_node_or_null("/root/InventoryManager")
	if is_instance_valid(inv_node) and inv_node.has_method("get_armor_damage_multiplier"):
		amount *= float(inv_node.call("get_armor_damage_multiplier"))
	if is_dashing: return 
	rpc("rpc_take_damage", amount)

@rpc("any_peer", "call_local")
func rpc_take_damage(amount):
	if is_instance_valid(fun_manager) and fun_manager.is_invincible_rammer():
		return
	if is_admin: 
		if is_instance_valid(abilities) and abilities.is_great_sage:
			_spawn_no_effect_text("« ABSOLUTE DEFENSE »", Color(0.0, 0.8, 1.0))
			if not abilities.ciel_aggro:
				abilities.trigger_counter()
				if is_multiplayer_authority() and get_tree().current_scene:
					var net_n = _find_node_with_method(get_tree().current_scene, "rpc_receive_message")
					if net_n: net_n.rpc("rpc_receive_message", "Manas: Ciel", "« NOTICE: Hostile action intercepted. Commencing total annihilation. »")
		else: _spawn_no_effect_text()
		return 
	if is_dead: return 
	# Trigger a Reflex Counter-Dodge QTE on heavy hits or low health!
	if is_multiplayer_authority() and is_instance_valid(qte_manager) and (amount >= 15.0 or current_health < 55.0):
		qte_manager.start_qte(
			"INCOMING ATTACK!",
			"⚡ COUNTER DODGE!",
			1,
			1.8,
			func():
				current_health = minf(current_health + 20.0, max_health)
				if health_bar: health_bar.value = current_health
				velocity += Vector3(0, 6.0, 0)
				if get_parent():
					for n in get_parent().get_children():
						if n != self and n is CharacterBody3D and n.global_position.distance_to(global_position) < 8.0:
							var push: Vector3 = (n.global_position - global_position).normalized()
							n.velocity += (push + Vector3(0, 0.6, 0)) * 22.0
		)
	current_health -= amount
	if health_bar: health_bar.value = current_health
	if cam and is_multiplayer_authority():
		var shake = create_tween()
		shake.tween_property(cam, "v_offset", 0.3, 0.05)
		shake.tween_property(cam, "v_offset", -0.3, 0.05)
		shake.tween_property(cam, "v_offset", 0.0, 0.05)
	if current_health <= 0:
		is_dead = true
		if GlobalData.is_owner or get_tree().root.get_meta("is_owner", false):
			var inv_d: Node = get_node_or_null("/root/InventoryManager")
			if is_instance_valid(inv_d) and inv_d.has_method("spawn_owner_kill_drop") and get_parent():
				inv_d.call("spawn_owner_kill_drop", global_position, get_parent())
		is_on_fire = false 
		if is_instance_valid(fire_visual): fire_visual.queue_free()
		is_drowning = false
		if is_instance_valid(procedural_water): procedural_water.queue_free()
		if is_instance_valid(abilities):
			abilities.is_chakra_mode = false
			if is_instance_valid(abilities.chakra_aura): abilities.chakra_aura.queue_free()
		if is_multiplayer_authority():
			if death_screen: death_screen.visible = true
			set_combat_ui_visible(false)
			if is_instance_valid(walk_joystick): walk_joystick.visible = false

func _btn_respawn(): if is_dead: rpc("rpc_respawn")

@rpc("any_peer", "call_local")
func rpc_respawn():
	is_dead = false
	current_health = max_health
	if health_bar: health_bar.value = max_health
	is_on_fire = false
	if is_instance_valid(fire_visual): fire_visual.queue_free()
	is_drowning = false
	drown_tick = 0.0
	
	if is_instance_valid(procedural_water): procedural_water.queue_free()
	if is_instance_valid(player_model): player_model.rotation_degrees.x = 0.0
	rpc_equip_weapon("Fists")
	
	if is_multiplayer_authority():
		var dest = _get_dynamic_spawn_point()
		global_position = dest
		
		velocity = Vector3.ZERO
		is_drowning = false
		is_dashing = false
		is_ragdolling = false
		is_flying = false
		is_basic_flying = false
		last_y_velocity = 0.0
		
		if death_screen: death_screen.visible = false
		set_combat_ui_visible(true)
		if is_instance_valid(walk_joystick): walk_joystick.visible = true
		if not is_admin and (GlobalData.has_beast or GlobalData.has_chakra_unlocked):
			if awaken_btn: awaken_btn.text = "Chakra Mode"
			if bomb_btn: bomb_btn.visible = false
			if push_btn: push_btn.visible = false
	rpc("rpc_clear_stars")

@rpc("any_peer", "call_local")
func rpc_catch_fire():
	if is_dead or is_drowning: return 
	if is_on_fire:
		fire_timer = 5.0 
		return
	is_on_fire = true
	fire_timer = 5.0
	if not is_instance_valid(fire_visual):
		fire_visual = CSGCylinder3D.new()
		fire_visual.radius = 0.6
		fire_visual.height = 2.0
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.4, 0.0, 0.4)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.2, 0.0)
		mat.emission_energy_multiplier = 4.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fire_visual.material = mat
		add_child(fire_visual)
		fire_visual.position = Vector3(0, 1.0, 0)

func toggle_weapon_wheel():
	if is_instance_valid(circular_wheel):
		circular_wheel.toggle_wheel()
		if crosshair:
			crosshair.visible = (not circular_wheel.is_open) and (current_weapon != "Fists" and current_weapon != "Bat")
		return
	if not weapon_wheel: return
	if weapon_wheel.visible:
		weapon_wheel.visible = false
		if current_weapon in ["Pistol", "Shotgun", "Rifle"] and crosshair: crosshair.visible = true
	else:
		weapon_wheel.visible = true
		if crosshair: crosshair.visible = false

func _equip_and_close(w_name: String):
	rpc("rpc_equip_weapon", w_name)
	if weapon_wheel and weapon_wheel.visible: toggle_weapon_wheel()

func _sync_crosshair_visibility():
	if not is_instance_valid(crosshair) or not is_multiplayer_authority():
		return
	var wheel_open: bool = is_instance_valid(circular_wheel) and circular_wheel.is_open
	var in_car_now: bool = is_instance_valid(current_car)
	var is_ranged: bool = current_weapon != "Fists" and current_weapon != "Bat"
	crosshair.visible = is_ranged and not wheel_open and not in_car_now

func _make_wpart(size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.55
	mat.metallic = 0.35
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _build_custom_weapon_models():
	var mount_parent: Node3D = null
	var base_pos := Vector3(0.32, -0.24, -0.58)
	if is_instance_valid(pistol_model) and pistol_model.get_parent() is Node3D:
		mount_parent = pistol_model.get_parent() as Node3D
		base_pos = pistol_model.position
	elif is_instance_valid(cam):
		mount_parent = cam
	elif is_instance_valid(player_model):
		mount_parent = player_model
		base_pos = Vector3(0.4, 1.0, 0.4)
	if not is_instance_valid(mount_parent):
		return

	var specs: Dictionary = {
		"Bat": [
			{"s": Vector3(0.06, 0.06, 0.72), "p": Vector3(0, 0.05, -0.22), "c": Color(0.62, 0.42, 0.22)},
			{"s": Vector3(0.045, 0.045, 0.24), "p": Vector3(0, 0.05, 0.22), "c": Color(0.18, 0.18, 0.2)}
		],
		"SMG": [
			{"s": Vector3(0.08, 0.11, 0.42), "p": Vector3(0, 0, -0.05), "c": Color(0.18, 0.19, 0.21)},
			{"s": Vector3(0.045, 0.18, 0.07), "p": Vector3(0, -0.13, -0.08), "c": Color(0.12, 0.12, 0.14)},
			{"s": Vector3(0.04, 0.04, 0.2), "p": Vector3(0, 0.02, -0.32), "c": Color(0.28, 0.29, 0.32)}
		],
		"Sniper": [
			{"s": Vector3(0.07, 0.1, 0.62), "p": Vector3(0, 0, -0.1), "c": Color(0.24, 0.26, 0.22)},
			{"s": Vector3(0.035, 0.035, 0.52), "p": Vector3(0, 0.02, -0.58), "c": Color(0.14, 0.14, 0.16)},
			{"s": Vector3(0.055, 0.055, 0.26), "p": Vector3(0, 0.09, -0.12), "c": Color(0.1, 0.1, 0.12)}
		],
		"Minigun": [
			{"s": Vector3(0.18, 0.18, 0.36), "p": Vector3(0, -0.04, 0.0), "c": Color(0.2, 0.21, 0.23)},
			{"s": Vector3(0.12, 0.12, 0.56), "p": Vector3(0, -0.04, -0.44), "c": Color(0.32, 0.34, 0.36)}
		],
		"RPG": [
			{"s": Vector3(0.11, 0.11, 0.92), "p": Vector3(0, 0.04, -0.14), "c": Color(0.28, 0.34, 0.24)},
			{"s": Vector3(0.16, 0.16, 0.22), "p": Vector3(0, 0.04, -0.66), "c": Color(0.55, 0.22, 0.16)}
		],
		"Plasma": [
			{"s": Vector3(0.1, 0.13, 0.48), "p": Vector3(0, 0, -0.12), "c": Color(0.84, 0.85, 0.88)},
			{"s": Vector3(0.06, 0.06, 0.26), "p": Vector3(0, 0.02, -0.42), "c": Color(0.2, 0.55, 0.78)}
		],
		"Impulse": [
			{"s": Vector3(0.14, 0.14, 0.46), "p": Vector3(0, 0, -0.12), "c": Color(0.22, 0.22, 0.26)},
			{"s": Vector3(0.19, 0.19, 0.12), "p": Vector3(0, 0, -0.40), "c": Color(0.42, 0.34, 0.62)}
		],
		"Flamethrower": [
			{"s": Vector3(0.12, 0.14, 0.56), "p": Vector3(0, -0.02, -0.16), "c": Color(0.68, 0.22, 0.16)},
			{"s": Vector3(0.05, 0.05, 0.34), "p": Vector3(0, 0.02, -0.52), "c": Color(0.22, 0.22, 0.24)}
		],
		"C4": [
			{"s": Vector3(0.16, 0.07, 0.12), "p": Vector3(0, -0.04, -0.1), "c": Color(0.48, 0.46, 0.38)},
			{"s": Vector3(0.05, 0.03, 0.05), "p": Vector3(0, 0.01, -0.1), "c": Color(0.75, 0.18, 0.16)}
		]
	}
	for w_key in specs.keys():
		var root := Node3D.new()
		root.name = "CustomWeapon_" + str(w_key)
		root.position = base_pos
		root.visible = false
		for part in (specs[w_key] as Array):
			root.add_child(_make_wpart(part["s"] as Vector3, part["p"] as Vector3, part["c"] as Color))
		mount_parent.add_child(root)
		custom_weapon_models[str(w_key)] = root

@rpc("any_peer", "call_local")
func rpc_equip_weapon(weapon_name: String):
	if is_instance_valid(desktop_ctrl) and is_multiplayer_authority():
		desktop_ctrl.set_weapon_display(weapon_name)
	current_weapon = weapon_name
	if attack_btn and is_multiplayer_authority(): attack_btn.text = "Attack: " + weapon_name
	if is_instance_valid(pistol_model): pistol_model.visible = (weapon_name == "Pistol")
	if is_instance_valid(shotgun_model): shotgun_model.visible = (weapon_name == "Shotgun")
	if is_instance_valid(rifle_model): rifle_model.visible = (weapon_name == "Rifle")
	for wk in custom_weapon_models.keys():
		var mdl: Node3D = custom_weapon_models[wk] as Node3D
		if is_instance_valid(mdl):
			mdl.visible = (str(wk) == weapon_name)
	_sync_crosshair_visibility()

# ==========================================
# TRUE FIRST-PERSON AIMING LOGIC
# ==========================================
func _btn_attack():
	if not can_attack or is_drowning: return 
	can_attack = false
	
	var muzzle_origin: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
	var origin: Vector3 = muzzle_origin
	var shoot_dir: Vector3 = -global_transform.basis.z.normalized()
	var active_cam: Camera3D = get_viewport().get_camera_3d()
	if not is_instance_valid(active_cam):
		active_cam = cam
	if is_instance_valid(active_cam):
		var vp_center: Vector2 = get_viewport().get_visible_rect().size * 0.5
		var cam_origin: Vector3 = active_cam.project_ray_origin(vp_center)
		var cam_dir: Vector3 = active_cam.project_ray_normal(vp_center).normalized()
		var aim_target: Vector3 = cam_origin + cam_dir * 180.0
		var ss: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		if ss:
			var aq := PhysicsRayQueryParameters3D.create(cam_origin + cam_dir * 0.6, aim_target)
			aq.exclude = [self.get_rid()]
			aq.collide_with_areas = false
			var ahit: Dictionary = ss.intersect_ray(aq)
			if ahit and ahit.has("position"):
				aim_target = ahit["position"] as Vector3
		origin = muzzle_origin
		var to_target: Vector3 = aim_target - muzzle_origin
		shoot_dir = to_target.normalized() if to_target.length() > 0.25 else cam_dir

	rpc("rpc_perform_attack", current_weapon, origin, shoot_dir)
	
	if current_weapon == "Fists": await get_tree().create_timer(0.28).timeout
	elif current_weapon == "Bat": await get_tree().create_timer(0.42).timeout
	elif current_weapon == "Pistol": await get_tree().create_timer(0.32).timeout
	elif current_weapon == "SMG": await get_tree().create_timer(0.25).timeout
	elif current_weapon == "Shotgun": await get_tree().create_timer(0.85).timeout
	elif current_weapon == "Rifle": await get_tree().create_timer(0.35).timeout
	elif current_weapon == "Sniper": await get_tree().create_timer(0.95).timeout
	elif current_weapon == "Minigun": await get_tree().create_timer(0.22).timeout
	elif current_weapon == "RPG": await get_tree().create_timer(1.15).timeout
	elif current_weapon == "Plasma": await get_tree().create_timer(0.28).timeout
	elif current_weapon == "Impulse": await get_tree().create_timer(0.55).timeout
	elif current_weapon == "Flamethrower": await get_tree().create_timer(0.18).timeout
	elif current_weapon == "C4": await get_tree().create_timer(0.45).timeout
	elif current_weapon == "Grapple": await get_tree().create_timer(0.35).timeout
	can_attack = true

@rpc("any_peer", "call_local")
func rpc_perform_attack(w_name: String, origin: Vector3, dir: Vector3):
	if w_name == "Fists":
		var space_state = get_world_3d().direct_space_state
		var punch_start = global_position + Vector3(0, 1.0, 0)
		var query = PhysicsRayQueryParameters3D.create(punch_start, punch_start + (dir * 3.2))
		query.exclude = [self.get_rid()] 
		query.collide_with_areas = true 
		var result = space_state.intersect_ray(query)
		if result:
			var od_active: bool = is_instance_valid(fun_manager) and fun_manager.is_overdrive
			var melee_dmg: float = 80.0 if od_active else 30.0
			if is_instance_valid(abilities) and abilities.is_chakra_mode: melee_dmg = 60.0
			var c = result.collider
			if c is CharacterBody3D and c != self:
				var kb: float = 24.0 if od_active else 11.0
				(c as CharacterBody3D).velocity += dir.normalized() * kb + Vector3(0.0, 8.0 if od_active else 4.0, 0.0)
			if c.has_method("take_damage") or c.has_method("TakeDamage"): 
				if c.has_method("take_damage"): c.take_damage(melee_dmg)
				else: c.TakeDamage(melee_dmg)
				if is_instance_valid(fun_manager):
					fun_manager.flash_hitmarker(od_active)
					fun_manager.trigger_shake(0.16 if od_active else 0.08, 0.1)
				if not c is CharacterBody3D or c != self: rpc("rpc_add_crime_points", 1.5)
			
	elif w_name == "Pistol":
		if gun_sound: gun_sound.play()
		if is_instance_valid(pistol_model):
			var orig_rot = pistol_model.rotation_degrees
			var recoil = create_tween()
			recoil.tween_property(pistol_model, "rotation_degrees:x", orig_rot.x + 15.0, 0.05)
			recoil.tween_property(pistol_model, "rotation_degrees:x", orig_rot.x, 0.15)
		_rpc_hitscan(origin, dir, 100.0, 25.0, 0.0) 
		
	elif w_name == "Shotgun":
		if gun_sound: gun_sound.play()
		if is_instance_valid(shotgun_anim):
			shotgun_anim.stop() 
			shotgun_anim.play("ShotgunAction") 
		for i in range(6): _rpc_hitscan(origin, dir, 36.0, 36.0, 0.045)
		if cam and is_multiplayer_authority():
			var shake = create_tween()
			shake.tween_property(cam, "rotation_degrees:x", cam.rotation_degrees.x + 2.0, 0.05)
			shake.tween_property(cam, "rotation_degrees:x", cam.rotation_degrees.x, 0.1)
		
	elif w_name == "Rifle":
		for i in range(3):
			if gun_sound: gun_sound.play()
			if is_instance_valid(rifle_model):
				var orig_rot = rifle_model.rotation_degrees
				var recoil = create_tween()
				recoil.tween_property(rifle_model, "rotation_degrees:x", orig_rot.x + 5.0, 0.02)
				recoil.tween_property(rifle_model, "rotation_degrees:x", orig_rot.x, 0.05)
			_rpc_hitscan(origin, dir, 165.0, 52.0, 0.008)
			if cam and is_multiplayer_authority():
				var shake = create_tween()
				shake.tween_property(cam, "rotation_degrees:x", cam.rotation_degrees.x + 0.5, 0.02)
				shake.tween_property(cam, "rotation_degrees:x", cam.rotation_degrees.x, 0.05)
			await get_tree().create_timer(0.1).timeout 
			
	elif w_name == "Bat":
		var space_b = get_world_3d().direct_space_state
		var b_start = global_position + Vector3(0, 1.0, 0)
		var bq = PhysicsRayQueryParameters3D.create(b_start, b_start + (dir * 4.2))
		bq.exclude = [self.get_rid()]
		var bres = space_b.intersect_ray(bq)
		if bres:
			var bc = bres.collider
			if bc is CharacterBody3D and bc != self:
				(bc as CharacterBody3D).velocity += dir.normalized() * 32.0 + Vector3(0.0, 14.0, 0.0)
			elif bc is RigidBody3D:
				(bc as RigidBody3D).apply_central_impulse((dir.normalized() * 30.0 + Vector3(0, 12, 0)) * maxf((bc as RigidBody3D).mass, 1.0))
			if bc.has_method("take_damage"): bc.take_damage(55.0)
			if is_instance_valid(fun_manager):
				fun_manager.flash_hitmarker(true)
				fun_manager.trigger_shake(0.18, 0.12)

	elif w_name == "SMG":
		for _s in range(4):
			if gun_sound: gun_sound.play()
			_rpc_hitscan(origin, dir, 110.0, 38.0, 0.012)
			await get_tree().create_timer(0.055).timeout

	elif w_name == "Sniper":
		if gun_sound: gun_sound.play()
		_rpc_hitscan(origin, dir, 260.0, 260.0, 0.0)
		if is_instance_valid(fun_manager): fun_manager.trigger_shake(0.2, 0.14)

	elif w_name == "Minigun":
		for _m in range(5):
			if gun_sound: gun_sound.play()
			_rpc_hitscan(origin, dir, 125.0, 34.0, 0.018)
			await get_tree().create_timer(0.04).timeout

	elif w_name == "Plasma":
		if gun_sound: gun_sound.play()
		_rpc_hitscan(origin, dir, 160.0, 115.0, 0.004)
		if is_instance_valid(fun_manager): fun_manager.trigger_shake(0.08, 0.08)

	elif w_name == "Impulse":
		if gun_sound: gun_sound.play()
		var space_i = get_world_3d().direct_space_state
		var iq = PhysicsRayQueryParameters3D.create(origin, origin + dir * 45.0)
		iq.exclude = [self.get_rid()]
		var ires = space_i.intersect_ray(iq)
		if ires:
			var ic = ires.collider
			if ic is CharacterBody3D and ic != self:
				(ic as CharacterBody3D).velocity += dir.normalized() * 44.0 + Vector3(0.0, 18.0, 0.0)
			elif ic is RigidBody3D:
				(ic as RigidBody3D).apply_central_impulse((dir.normalized() * 42.0 + Vector3(0, 16, 0)) * maxf((ic as RigidBody3D).mass, 1.0))
			if ic.has_method("take_damage"): ic.take_damage(25.0)
			if is_instance_valid(fun_manager):
				fun_manager.flash_hitmarker(true)
				fun_manager.trigger_shake(0.22, 0.15)
				fun_manager.register_event("stunt", 80, "🌀 YEETED!")

	elif w_name == "Flamethrower":
		var f_pos: Vector3 = origin + dir * 2.2
		var fb := MeshInstance3D.new()
		var fsm := SphereMesh.new()
		fsm.radius = 0.55
		fsm.height = 1.1
		fsm.radial_segments = 8
		fsm.rings = 4
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.42, 0.05, 0.85)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.28, 0.02)
		fmat.emission_energy_multiplier = 5.0
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fsm.material = fmat
		fb.mesh = fsm
		fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(fb)
		fb.global_position = f_pos
		var ftw := fb.create_tween().set_parallel(true)
		ftw.tween_property(fb, "global_position", origin + dir * 13.0, 0.28)
		ftw.tween_property(fb, "scale", Vector3(2.8, 2.8, 2.8), 0.28)
		ftw.tween_property(fmat, "albedo_color:a", 0.0, 0.3)
		ftw.chain().tween_callback(fb.queue_free)
		_rpc_hitscan(origin, dir, 14.0, 75.0, 0.06)

	elif w_name == "Grapple":
		if is_multiplayer_authority() and is_instance_valid(fun_manager) and fun_manager.has_method("trigger_grapple_weapon"):
			fun_manager.trigger_grapple_weapon(origin, dir)

	elif w_name == "RPG":
		if gun_sound: gun_sound.play()
		if is_instance_valid(fun_manager): fun_manager.trigger_shake(0.24, 0.18)
		_fire_rpg_rocket(origin + dir * 1.8, dir)

	elif w_name == "C4":
		if c4_scene:
			var c4 = c4_scene.instantiate()
			get_parent().add_child(c4)
			c4.global_position = origin + (dir * 1.5)
			if c4 is RigidBody3D: c4.linear_velocity = dir * 25.0 + Vector3(0, 5.0, 0) 
			if is_multiplayer_authority():
				active_c4s.append(c4)
				if detonate_btn: detonate_btn.visible = true

func _rpc_hitscan(origin: Vector3, aim_dir: Vector3, max_dist: float, damage: float, spread: float):
	var final_dir = (aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	var target_point = origin + (final_dir * max_dist)
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(origin, target_point)
	query.exclude = [self.get_rid()]
	query.collide_with_areas = false
	if is_riding and is_instance_valid(my_beast): query.exclude.append(my_beast.get_rid()) 
	var result = space_state.intersect_ray(query)
	var hit_pos = target_point
	if result:
		hit_pos = result.position
		var c = result.collider
		if c.has_meta("boss_owner"):
			var bo = c.get_meta("boss_owner")
			if is_instance_valid(bo) and bo.has_method("damage_kurama_summon"):
				bo.damage_kurama_summon(damage)
			if is_instance_valid(fun_manager):
				fun_manager.flash_hitmarker(false)
		elif c.has_method("take_damage_at") or c.has_method("take_damage") or c.has_method("TakeDamage"):
			if c.has_method("take_damage_at"): c.take_damage_at(damage, hit_pos)
			elif c.has_method("take_damage"): c.take_damage(damage)
			else: c.TakeDamage(damage)
			if c is CharacterBody3D and c != self:
				if damage >= 60.0 and c.has_method("launch_ragdoll"):
					c.launch_ragdoll(final_dir * 16.0 + Vector3(0.0, 7.5, 0.0))
				else:
					(c as CharacterBody3D).velocity += final_dir * 9.0 + Vector3(0.0, 3.5, 0.0)
			if is_instance_valid(fun_manager):
				fun_manager.flash_hitmarker(false)
				fun_manager.trigger_shake(0.05, 0.07)
			if not c is CharacterBody3D or c != self: rpc("rpc_add_crime_points", 1.5)
			
	var chest_pos = global_position + Vector3(0, 1.2, 0)
	if chest_pos.distance_to(hit_pos) < 0.1: return 
	var tracer = CSGCylinder3D.new()
	tracer.radius = 0.02
	tracer.height = chest_pos.distance_to(hit_pos)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.8, 0.2) 
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer.material = mat
	get_parent().add_child(tracer)
	tracer.global_position = chest_pos.lerp(hit_pos, 0.5)
	var up_vec = Vector3.FORWARD if abs((hit_pos - chest_pos).normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	tracer.look_at(hit_pos, up_vec)
	tracer.rotate_x(deg_to_rad(90))
	var tween = create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.08)
	tween.tween_callback(tracer.queue_free)

func _fire_rpg_rocket(start_pos: Vector3, dir: Vector3):
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(start_pos, start_pos + dir * 140.0)
	q.exclude = [self.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(q)
	var end_pos: Vector3 = (hit["position"] as Vector3) if (hit and hit.has("position")) else (start_pos + dir * 95.0)
	var travel_time: float = clampf(start_pos.distance_to(end_pos) / 55.0, 0.06, 1.8)

	var rocket := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.14
	cyl.height = 0.75
	cyl.radial_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.35, 0.08)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.4, 0.05)
	rmat.emission_energy_multiplier = 4.5
	cyl.material = rmat
	rocket.mesh = cyl
	rocket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(rocket)
	rocket.global_position = start_pos
	var up_v: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
	rocket.look_at(end_pos, up_v)
	rocket.rotate_x(PI * 0.5)

	var tw := rocket.create_tween()
	tw.tween_property(rocket, "global_position", end_pos, travel_time)
	tw.tween_callback(func():
		rocket.queue_free()
		_detonate_rpg_at(end_pos)
	)

func _detonate_rpg_at(boom_pos: Vector3):
	if is_instance_valid(get_parent()):
		var boom := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 10
		sm.rings = 6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.4, 0.05, 0.92)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.25, 0.02)
		mat.emission_energy_multiplier = 7.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = mat
		boom.mesh = sm
		boom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(boom)
		boom.global_position = boom_pos
		var tw := boom.create_tween().set_parallel(true)
		tw.tween_property(boom, "scale", Vector3(9.5, 9.5, 9.5), 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
		tw.chain().tween_callback(boom.queue_free)

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state:
		var sq := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 12.0
		sq.shape = sp
		sq.transform = Transform3D(Basis.IDENTITY, boom_pos)
		var hits: Array[Dictionary] = space_state.intersect_shape(sq, 24)
		for h in hits:
			var c = h.get("collider")
			if not is_instance_valid(c) or c == self: continue
			if c is Node3D:
				var away: Vector3 = (c as Node3D).global_position - boom_pos
				away.y = 0.0
				away = away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
				var imp: Vector3 = away * 24.0 + Vector3(0.0, 14.0, 0.0)
				if c is CharacterBody3D: (c as CharacterBody3D).velocity += imp
				elif c is RigidBody3D: (c as RigidBody3D).apply_central_impulse(imp * maxf((c as RigidBody3D).mass, 1.0))
			if c.has_method("take_damage"): c.take_damage(260.0)

	if is_instance_valid(fun_manager):
		fun_manager.register_event("explosion", 220, "🚀 RPG BLAST!")
		fun_manager.trigger_shake(0.4, 0.26)

func _btn_detonate():
	for c4 in active_c4s:
		if is_instance_valid(c4) and c4.has_method("rpc_detonate"): c4.rpc("rpc_detonate")
	active_c4s.clear()
	if detonate_btn: detonate_btn.visible = false

@warning_ignore("shadowed_variable_base_class")
func set_combat_ui_visible(is_visible: bool):
	if is_instance_valid(punch_button): punch_button.visible = is_visible
	if is_instance_valid(weapon_wheel_icon): weapon_wheel_icon.visible = is_visible
	if attack_btn: attack_btn.visible = is_visible
	if wheel_btn: wheel_btn.visible = is_visible
	if phone_btn: phone_btn.visible = is_visible 
	if not is_visible and weapon_wheel and weapon_wheel.visible:
		weapon_wheel.visible = false
		if crosshair: crosshair.visible = false

func set_driving_ui(is_driving: bool):
	var use_wheel = get_tree().root.get_meta("use_steering_wheel", true)
	if is_instance_valid(walk_joystick):
		if is_driving and use_wheel: 
			walk_joystick.visible = false 
			if walk_joystick.has_method("reset"): walk_joystick.reset()
			elif walk_joystick.has_method("_reset"): walk_joystick._reset()
		elif is_driving and not use_wheel: walk_joystick.visible = true  
		else: walk_joystick.visible = true  
	if is_instance_valid(virtual_steering):
		virtual_steering.visible = (is_driving and use_wheel)
		virtual_steering.process_mode = Node.PROCESS_MODE_ALWAYS 
	if is_instance_valid(gas_pedal): gas_pedal.visible = (is_driving and use_wheel)
	if is_instance_valid(brake_pedal): brake_pedal.visible = (is_driving and use_wheel)
	set_combat_ui_visible(!is_driving)

# ==========================================
# UI SCROLL FIX
# ==========================================
func _get_travel_container() -> Node:
	if not travel_menu: return null
	
	var scroll = travel_menu.find_child("ScrollContainer", true, false)
	if scroll:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		
		var hbox = scroll.find_child("HBoxContainer", true, false)
		if hbox and hbox.name == "HBoxContainer":
			hbox.name = "DEAD_HBOX" 
			hbox.hide()
			hbox.queue_free()
			
		var vbox = scroll.find_child("VBoxContainer", true, false)
		if not vbox:
			vbox = VBoxContainer.new()
			vbox.name = "VBoxContainer"
			vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vbox.add_theme_constant_override("separation", 15) 
			scroll.add_child(vbox)
		return vbox
		
	var fallback_vbox = travel_menu.find_child("VBoxContainer", true, false)
	if fallback_vbox: return fallback_vbox
	return travel_menu

func clear_menu_buttons():
	var container = _get_travel_container()
	if container:
		for child in container.get_children():
			child.queue_free()

func add_menu_button(btn_text: String, action: Callable):
	var container = _get_travel_container()
	if not container: return
	var btn = Button.new()
	btn.text = btn_text
	btn.focus_mode = Control.FOCUS_NONE
	var custom_font = load("res://Undertale.ttf")
	if custom_font: btn.add_theme_font_override("font", custom_font)
	btn.add_theme_font_size_override("font_size", 42)
	btn.custom_minimum_size = Vector2(0, 80)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(action)
	container.add_child(btn)

# ==========================================
# EXACT MAP WRAPPER TP ANCHOR SEARCH
# ==========================================
func _find_safe_map_surface(map_root: Node3D, base_pos: Vector3) -> Vector3:
	var sp_node: Node = map_root.find_child("SpawnPoint", true, false)
	if is_instance_valid(sp_node) and sp_node is Node3D:
		return (sp_node as Node3D).global_position + Vector3(0.0, 2.0, 0.0)

	var ss: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if ss:
		for off in [Vector2(0, 0), Vector2(10, 0), Vector2(-10, 0), Vector2(0, 10), Vector2(0, -10), Vector2(20, 20)]:
			var rx: float = base_pos.x + off.x
			var rz: float = base_pos.z + off.y
			var q := PhysicsRayQueryParameters3D.create(Vector3(rx, base_pos.y + 500.0, rz), Vector3(rx, base_pos.y - 200.0, rz))
			q.exclude = [self.get_rid()]
			q.collide_with_areas = false
			var hit: Dictionary = ss.intersect_ray(q)
			if hit and hit.has("position"):
				var hp: Vector3 = hit["position"] as Vector3
				return Vector3(hp.x, hp.y + 3.0, hp.z)

	var max_y: float = base_pos.y + 12.0
	var sum_x: float = 0.0
	var sum_z: float = 0.0
	var count: int = 0
	var meshes: Array[Node] = map_root.find_children("*", "MeshInstance3D", true, false)
	for m_node in meshes:
		if m_node is MeshInstance3D and (m_node as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = m_node as MeshInstance3D
			var aabb: AABB = mi.mesh.get_aabb()
			var top_pt: Vector3 = mi.to_global(aabb.get_center() + Vector3(0.0, aabb.size.y * 0.5, 0.0))
			if top_pt.y > max_y and top_pt.y < base_pos.y + 450.0:
				max_y = top_pt.y
			if count < 12:
				sum_x += top_pt.x
				sum_z += top_pt.z
				count += 1
	if count > 0:
		return Vector3(sum_x / float(count), max_y + 4.0, sum_z / float(count))
	return Vector3(base_pos.x, max_y + 4.0, base_pos.z)

func _get_dynamic_spawn_point() -> Vector3:
	var active_scene = get_tree().current_scene
	if not active_scene: return Vector3(0, 50, 0)
	
	var current_dim_x = snapped(global_position.x, 5000.0)
	
	var map_loader = active_scene.get_node_or_null("MapLoader")
	if map_loader and map_loader.get("loaded_client_map") != null:
		var map_root = map_loader.loaded_client_map
		if is_instance_valid(map_root) and map_root is Node3D:
			return _find_safe_map_surface(map_root as Node3D, (map_root as Node3D).global_position)
				
	var net_pos = Vector3.ZERO
	if get_parent() and "global_position" in get_parent(): net_pos = get_parent().global_position
	
	if current_dim_x == 0.0: return Vector3(net_pos.x, net_pos.y + 10.0, net_pos.z)
	return Vector3(current_dim_x + net_pos.x, net_pos.y + 150.0, net_pos.z)

func show_travel_menu():
	if not travel_menu: return
	if weapon_wheel and weapon_wheel.visible: toggle_weapon_wheel() 
	
	if admin_ui: admin_ui.hide()
	
	var label = travel_menu.find_child("Label", true, false)
	if label:
		label.text = "* Where would you like to travel to?"
		label.remove_theme_color_override("font_color")
	clear_menu_buttons()
	
	add_menu_button("City", func(): _teleport_travel(0.0, ""))
	add_menu_button("Sand Village (Shukaku)", func(): _teleport_travel(10000.0, "res://sand_village.tscn"))
	add_menu_button("Scorched Caverns", func(): _teleport_travel(20000.0, "res://matatabihab.tscn"))
	add_menu_button("Misty Reef", func(): _teleport_travel(25000.0, "res://isobuhab.tscn"))
	add_menu_button("Volcanic Crater", func(): _teleport_travel(30000.0, "res://gokuhab.tscn"))
	add_menu_button("Boiling Forest", func(): _teleport_travel(35000.0, "res://kokuohab.tscn"))
	add_menu_button("Acid Swamp", func(): _teleport_travel(40000.0, "res://saikenhab.tscn"))
	add_menu_button("Deep Canyon", func(): _teleport_travel(45000.0, "res://chomeihab.tscn"))
	add_menu_button("Valley of Clouds", func(): _teleport_travel(50000.0, "res://gyukihab.tscn"))
	add_menu_button("Ancient Ruins", func(): _teleport_travel(55000.0, "res://kuramahab.tscn"))
	if GlobalData.has_fragment and not GlobalData.has_beast:
		add_menu_button("???", func(): _teleport_travel(60000.0, "res://altarmap.tscn"))
	add_menu_button("Nevermind", hide_travel_menu)
	_play_menu_animation()

func _teleport_travel(dim_x: float, map_path: String):
	GlobalData.trigger_action_ad("map_travel")
	hide_travel_menu()
	if not get_tree().current_scene or is_traveling_map: return
	is_traveling_map = true
	velocity = Vector3.ZERO
	var dest_label: String = "City" if map_path == "" else map_path.get_file().get_basename().capitalize()

	var finish_travel := func():
		if not is_inside_tree() or not get_tree().current_scene:
			is_traveling_map = false
			return
		var map_loader = get_tree().current_scene.get_node_or_null("MapLoader")
		var net_y = 0.0
		if get_parent() and "global_position" in get_parent(): net_y = get_parent().global_position.y
		var map_pos = Vector3(dim_x, net_y, 0)

		if map_path == "":
			if map_loader and map_loader.has_method("load_client_map"): map_loader.load_client_map("", Vector3.ZERO)
		else:
			if map_loader and map_loader.has_method("load_client_map"): map_loader.load_client_map(map_path, map_pos)

		global_position = map_pos + Vector3(0, 80, 0)
		velocity = Vector3.ZERO
		if is_instance_valid(fun_manager) and fun_manager.has_method("grant_fall_safety"):
			fun_manager.grant_fall_safety(8.0)

		for _f in range(6):
			await get_tree().physics_frame
			if not is_inside_tree(): return
		var dest = _get_dynamic_spawn_point()
		if is_riding and is_instance_valid(my_beast): my_beast.global_position = dest
		else: global_position = dest

		velocity = Vector3.ZERO
		is_dashing = false
		is_ragdolling = false
		is_flying = false
		is_drowning = false
		is_basic_flying = false
		last_y_velocity = 0.0
		is_traveling_map = false
		if cam and is_multiplayer_authority(): cam.make_current()
		if push_sound: push_sound.play()

	FlyableAircraft.play_airport_takeoff_cinematic(get_tree().current_scene, global_position, dest_label, finish_travel)

func show_artifact_menu(artifact_text: String, artifact_color: Color):
	if not travel_menu: return
	if weapon_wheel and weapon_wheel.visible: toggle_weapon_wheel()
	if admin_ui: admin_ui.hide()
	
	var label = travel_menu.find_child("Label", true, false)
	if label:
		label.text = artifact_text
		label.add_theme_color_override("font_color", artifact_color)
	clear_menu_buttons()
	add_menu_button("...", hide_travel_menu)
	_play_menu_animation()

func show_altar_menu(item_name: String, item_color: Color, altar_node: Node3D):
	if not travel_menu: return
	if weapon_wheel and weapon_wheel.visible: toggle_weapon_wheel()
	if admin_ui: admin_ui.hide()
	
	var label = travel_menu.find_child("Label", true, false)
	if label:
		label.text = "* Your " + item_name + " seems to fit."
		label.add_theme_color_override("font_color", item_color)
	clear_menu_buttons()
	add_menu_button("Insert Fragment", func(): 
		hide_travel_menu()
		if altar_node and altar_node.has_method("start_ritual"): altar_node.start_ritual(self)
	)
	add_menu_button("Nevermind", hide_travel_menu)
	_play_menu_animation()

func hide_travel_menu():
	if admin_ui and (is_admin or GlobalData.has_beast or GlobalData.has_chakra_unlocked): admin_ui.show()
		
	if not travel_menu or not travel_menu.visible: return
	if travel_menu_tween and travel_menu_tween.is_running(): travel_menu_tween.kill()
	travel_menu_tween = create_tween().set_parallel(true)
	travel_menu_tween.tween_property(travel_menu, "modulate:a", 0.0, 0.2)
	travel_menu_tween.tween_property(travel_menu, "scale", Vector2(0.9, 0.9), 0.2).set_trans(Tween.TRANS_SINE)
	travel_menu_tween.chain().tween_callback(travel_menu.hide)

func _play_menu_animation():
	travel_menu.show()
	if travel_menu_tween and travel_menu_tween.is_running(): travel_menu_tween.kill()
	travel_menu.scale = Vector2(0.8, 0.8)
	travel_menu_tween = create_tween().set_parallel(true)
	travel_menu_tween.tween_property(travel_menu, "modulate:a", 1.0, 0.2)
	travel_menu_tween.tween_property(travel_menu, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _btn_beelzebuth(): 
	if is_instance_valid(abilities): abilities.rpc("rpc_beelzebuth")

func _toggle_autobattle():
	if not is_instance_valid(abilities): return
	abilities.is_great_sage = !abilities.is_great_sage
	if sage_btn: sage_btn.text = "Manas: Ciel [ON]" if abilities.is_great_sage else "Manas: Ciel [OFF]"
	var minimap_parent = minimap_viewport.get_parent() if minimap_viewport else null
	
	if abilities.is_great_sage:
		if push_sound: push_sound.play()
		
		# Hide the minimap completely
		if minimap_parent and minimap_parent is Control:
			minimap_parent.hide()
			
		if not is_instance_valid(sage_ui_rect):
			var tex = load("res://ciel_sheet.png")
			if tex:
				# Use TextureRect instead of AnimatedSprite2D for UI safety
				sage_ui_rect = TextureRect.new()
				var atlas = AtlasTexture.new()
				atlas.atlas = tex
				
				var frame_count = 15.0
				var frame_width = tex.get_width() / frame_count
				var frame_height = tex.get_height()
				
				atlas.region = Rect2(0, 0, frame_width, frame_height)
				sage_ui_rect.texture = atlas
				sage_ui_rect.custom_minimum_size = Vector2(150, 150)
				sage_ui_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				sage_ui_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				
				if has_node("CanvasLayer"): 
					$CanvasLayer.add_child(sage_ui_rect)
					sage_ui_rect.global_position = Vector2(get_viewport().get_visible_rect().size.x - 170, 20)
					
					# Animate the Atlas Region manually with a Tween loop
					var anim_tween = create_tween().set_loops()
					for i in range(15):
						anim_tween.tween_callback(func(): 
							if is_instance_valid(sage_ui_rect) and sage_ui_rect.texture: 
								sage_ui_rect.texture.region.position.x = i * frame_width
						)
						anim_tween.tween_interval(0.08)
		
		if is_multiplayer_authority():
			var label = Label3D.new()
			label.text = "« AUTO-BATTLE ENGAGED »"
			var font = load("res://Undertale.ttf")
			if font: label.font = font
			label.font_size = 80
			label.modulate = Color(0.0, 0.8, 1.0)
			label.outline_render_priority = 0
			label.outline_modulate = Color(0.0, 0.2, 0.5)
			label.outline_size = 15
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true 
			get_parent().add_child(label)
			label.global_position = global_position + Vector3(0, 2.5, 0)
			var tween = create_tween().set_parallel(true)
			tween.tween_property(label, "global_position:y", label.global_position.y + 1.0, 1.5)
			tween.tween_property(label, "modulate:a", 0.0, 1.5)
			tween.chain().tween_callback(label.queue_free)
	else:
		if is_instance_valid(sage_ui_rect): sage_ui_rect.queue_free()
		
		# Show the minimap again
		if minimap_parent and minimap_parent is Control:
			minimap_parent.show()

func _btn_chakra_mode():
	if is_instance_valid(abilities):
		abilities.is_chakra_mode = !abilities.is_chakra_mode
		if abilities.is_chakra_mode:
			if push_sound: push_sound.play()
			if awaken_btn and is_multiplayer_authority(): awaken_btn.text = "Revert Mode"
			if bomb_btn and is_multiplayer_authority(): bomb_btn.visible = true
			if push_btn and is_multiplayer_authority(): push_btn.visible = true
			max_health = 500.0
			current_health = 500.0
			if health_bar: 
				health_bar.max_value = max_health
				health_bar.value = current_health
			if is_instance_valid(abilities.chakra_aura): abilities.chakra_aura.queue_free()
			abilities.chakra_aura = CSGCombiner3D.new()
			var b_color = abilities._get_beast_color(GlobalData.current_beast_id)
			var flame = CSGSphere3D.new()
			flame.radius = 1.2
			var mat = StandardMaterial3D.new()
			mat.albedo_color = b_color
			mat.emission_enabled = true
			mat.emission = b_color
			mat.emission_energy_multiplier = 3.0
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color.a = 0.4
			flame.material = mat
			abilities.chakra_aura.add_child(flame)
			add_child(abilities.chakra_aura)
			abilities.chakra_aura.position = Vector3(0, 1.0, 0)
		else:
			if awaken_btn and is_multiplayer_authority(): awaken_btn.text = "Chakra Mode"
			if bomb_btn and is_multiplayer_authority(): bomb_btn.visible = false
			if push_btn and is_multiplayer_authority(): push_btn.visible = false
			max_health = 100.0
			current_health = min(current_health, 100.0)
			if health_bar: 
				health_bar.max_value = max_health
				health_bar.value = current_health
			if is_instance_valid(abilities.chakra_aura): abilities.chakra_aura.queue_free()

func _btn_awaken(): 
	if is_admin: rpc("rpc_trigger_awakening")

@rpc("any_peer", "call_local")
func rpc_trigger_awakening():
	if push_sound: push_sound.play()
	if cam and is_multiplayer_authority():
		var shake = create_tween()
		shake.tween_property(cam, "v_offset", 1.0, 0.05)
		shake.tween_property(cam, "v_offset", -1.0, 0.05)
		shake.tween_property(cam, "v_offset", 0.0, 0.05)
	if push_zone:
		for victim in push_zone.get_overlapping_bodies():
			if victim != self and (victim is RigidBody3D or victim is VehicleBody3D or victim is CharacterBody3D):
				var flat_direction = (victim.global_position - global_position).normalized()
				flat_direction.y += 0.2
				if victim is CharacterBody3D: victim.global_position += (flat_direction * 60.0 * 0.016)
				elif victim is RigidBody3D or victim is VehicleBody3D: victim.apply_central_impulse(flat_direction * 40.0 * victim.mass)
	if is_instance_valid(awakened_aura): awakened_aura.queue_free()
	awakened_aura = CSGCylinder3D.new()
	awakened_aura.radius = 1.5
	awakened_aura.height = 3.5
	var aura_mat = StandardMaterial3D.new()
	aura_mat.albedo_color = Color(0, 0.4, 1.0, 0.3)
	aura_mat.emission_enabled = true
	aura_mat.emission = Color(0, 0.6, 1.0)
	aura_mat.emission_energy_multiplier = 4.0
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	awakened_aura.material = aura_mat
	add_child(awakened_aura)
	awakened_aura.position = Vector3(0, 1.0, 0)
	if not is_multiplayer_authority(): return
	
	is_awakened = true
	if is_instance_valid(abilities): abilities.is_awakened = true
	awaken_timer = 30.0
	
	if awaken_btn: awaken_btn.visible = false
	if flight_btn: flight_btn.visible = false
	if kamui_btn: kamui_btn.visible = false
	if push_btn: push_btn.visible = false
	if chibaku_btn: chibaku_btn.visible = false
	if summon_btn: summon_btn.visible = false
	if bomb_btn: bomb_btn.visible = false
	if genjutsu_btn: genjutsu_btn.visible = false
	if domain_btn: domain_btn.visible = true
	if blades_btn: blades_btn.visible = true
	if susanoo_btn: susanoo_btn.visible = true
	if amaterasu_btn: amaterasu_btn.visible = true
	if meteor_btn: meteor_btn.visible = true
	if beelzebuth_btn: beelzebuth_btn.visible = true
	if sage_btn: sage_btn.visible = true
	if dragon_btn: dragon_btn.visible = true

func _end_awakening():
	is_awakened = false
	if is_instance_valid(abilities): abilities.is_awakened = false
	if is_instance_valid(awakened_aura): awakened_aura.queue_free()
	if awaken_btn: awaken_btn.visible = true
	if flight_btn: flight_btn.visible = true
	if kamui_btn: kamui_btn.visible = true
	if push_btn: push_btn.visible = true
	if chibaku_btn: chibaku_btn.visible = true
	if summon_btn: summon_btn.visible = true
	if bomb_btn: bomb_btn.visible = true
	if genjutsu_btn: genjutsu_btn.visible = true
	if domain_btn: domain_btn.visible = false
	if blades_btn: blades_btn.visible = false
	if susanoo_btn: susanoo_btn.visible = false
	if amaterasu_btn: amaterasu_btn.visible = false
	if meteor_btn: meteor_btn.visible = false
	if beelzebuth_btn: beelzebuth_btn.visible = false
	if sage_btn: sage_btn.visible = false
	if dragon_btn: dragon_btn.visible = false
	if is_instance_valid(abilities):
		abilities.is_great_sage = false
		abilities.is_true_dragon = false
		if is_instance_valid(abilities.dragon_aura): abilities.dragon_aura.queue_free()
	if sage_btn: sage_btn.text = "Manas: Ciel"

func _btn_genjutsu():
	if push_zone:
		for victim in push_zone.get_overlapping_bodies():
			if victim != self and victim is CharacterBody3D and victim.has_method("rpc_receive_genjutsu"): victim.rpc("rpc_receive_genjutsu")

@rpc("any_peer", "call_local")
func rpc_receive_genjutsu():
	if not is_multiplayer_authority(): return
	if is_instance_valid(genjutsu_ui):
		genjutsu_ui.visible = true
		await get_tree().create_timer(3.0).timeout
		if is_instance_valid(genjutsu_ui): genjutsu_ui.visible = false

func toggle_flight():
	is_flying = !is_flying
	if flight_btn:
		if is_flying: flight_btn.text = "[3] Flight: ON"
		else: flight_btn.text = "[3] Kamui Flight"

func _btn_kamui(): rpc("rpc_kamui")

@rpc("any_peer", "call_local")
func rpc_kamui():
	if kamui_sound: kamui_sound.play()
	if not is_multiplayer_authority(): return 
	var victims_to_pull = []
	if kamui_zone:
		for v in kamui_zone.get_overlapping_bodies():
			if v != self and not v is StaticBody3D: victims_to_pull.append(v)
	if cam:
		var swirl = create_tween().set_parallel(true)
		swirl.tween_property(cam, "fov", 20.0, 0.4).set_trans(Tween.TRANS_EXPO)
		swirl.tween_property(cam, "rotation_degrees:z", 180.0, 0.4)
		await get_tree().create_timer(0.4).timeout
	var target_dest = Vector3.ZERO
	if not in_kamui:
		real_world_pos = global_position 
		target_dest = kamui_location
		if is_riding and is_instance_valid(my_beast): my_beast.global_position = target_dest
		else: global_position = target_dest
		in_kamui = true
	else:
		target_dest = real_world_pos
		if is_riding and is_instance_valid(my_beast): my_beast.global_position = target_dest
		else: global_position = target_dest
		in_kamui = false
	for v in victims_to_pull:
		if not is_instance_valid(v): continue
		if v.has_method("rpc_receive_genjutsu"): v.rpc("rpc_receive_genjutsu")
		var rand_offset = Vector3(randf_range(-3,3), 0, randf_range(-3,3))
		if v.has_method("rpc_force_teleport"): v.rpc("rpc_force_teleport", target_dest + rand_offset)
		else:
			v.global_position = target_dest + rand_offset
			if v is RigidBody3D: v.linear_velocity = Vector3.ZERO
	if cam:
		var unswirl = create_tween().set_parallel(true)
		unswirl.tween_property(cam, "fov", 75.0, 0.4).set_trans(Tween.TRANS_SINE)
		unswirl.tween_property(cam, "rotation_degrees:z", 0.0, 0.4)

@rpc("any_peer", "call_local")
func rpc_force_teleport(dest: Vector3):
	if not is_multiplayer_authority(): return
	global_position = dest
	if cam:
		var flash = create_tween().set_parallel(true)
		cam.fov = 20.0
		cam.rotation_degrees.z = 180.0
		flash.tween_property(cam, "fov", 75.0, 0.5)
		flash.tween_property(cam, "rotation_degrees:z", 0.0, 0.5)

func _btn_chibaku():
	if is_instance_valid(active_chibaku_core): rpc("rpc_drop_chibaku")
	else:
		var forward_dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
		forward_dir.y = 0 
		var drop_pos = global_position + (forward_dir * 50.0) + Vector3(0, 60.0, 0)
		rpc("rpc_spawn_chibaku", drop_pos)

@rpc("any_peer", "call_local")
func rpc_drop_chibaku():
	if chibaku_btn and is_multiplayer_authority(): chibaku_btn.text = "[4] Chibaku Tensei"
	if not is_instance_valid(active_chibaku_core): return
	var crash_tween = create_tween()
	crash_tween.tween_property(active_chibaku_core, "global_position:y", active_chibaku_core.global_position.y - 60.0, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await crash_tween.finished
	if push_sound: push_sound.play()
	if cam and is_multiplayer_authority():
		var shake = create_tween()
		shake.tween_property(cam, "h_offset", 1.5, 0.05)
		shake.parallel().tween_property(cam, "v_offset", 1.5, 0.05)
		shake.tween_property(cam, "h_offset", -1.5, 0.05)
		shake.parallel().tween_property(cam, "v_offset", -1.5, 0.05)
		shake.tween_property(cam, "h_offset", 0.0, 0.05)
		shake.parallel().tween_property(cam, "v_offset", 0.0, 0.05)
	if is_instance_valid(active_chibaku_area):
		var center = active_chibaku_area.global_position
		var victims = active_chibaku_area.get_overlapping_bodies()
		for victim in victims:
			if victim != self and (victim is CharacterBody3D or victim is RigidBody3D or victim is VehicleBody3D):
				var blast_dir = (victim.global_position - center).normalized()
				blast_dir.y += 0.5 
				blast_dir = blast_dir.normalized()
				if victim.has_method("take_damage"): 
					victim.take_damage(2000.0) 
					rpc("rpc_add_crime_points", 1.0)
				if victim is CharacterBody3D: victim.global_position += (blast_dir * 100.0 * 0.016)
				elif victim is RigidBody3D or victim is VehicleBody3D: victim.apply_central_impulse(blast_dir * 400.0 * victim.mass)
		active_chibaku_area.queue_free()
	if is_instance_valid(active_chibaku_core): active_chibaku_core.queue_free()
	if is_instance_valid(abilities):
		abilities.active_chibaku_area = null
		abilities.active_chibaku_core = null

@rpc("any_peer", "call_local")
func _play_aura_clap_animation(orb_target: Vector3, title: String, bar_col: Color) -> void:
	WorldBossManager.show_attack_bar(title, 6.5, bar_col)
	# Aura flare ring around player
	var aura := MeshInstance3D.new()
	var at := TorusMesh.new()
	at.inner_radius = 1.2
	at.outer_radius = 1.55
	aura.mesh = at
	var amat := StandardMaterial3D.new()
	amat.albedo_color = bar_col
	amat.emission_enabled = true
	amat.emission = bar_col
	amat.emission_energy_multiplier = 4.2
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura.material_override = amat
	add_child(aura)
	aura.position = Vector3(0.0, 0.35, 0.0)
	var atw := create_tween().set_parallel(true)
	atw.tween_property(aura, "scale", Vector3(4.5, 4.5, 4.5), 1.4)
	atw.tween_property(amat, "albedo_color:a", 0.0, 1.4)
	atw.chain().tween_callback(aura.queue_free)

	# Two stylized chakra hands clapping together then separating to form the black gravity orb!
	var hands := Node3D.new()
	add_child(hands)
	hands.position = Vector3(0.0, 1.35, -0.75)
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = bar_col.lightened(0.35)
	h_mat.emission_enabled = true
	h_mat.emission = bar_col
	h_mat.emission_energy_multiplier = 3.0
	var lh := MeshInstance3D.new()
	var lbm := BoxMesh.new(); lbm.size = Vector3(0.18, 0.26, 0.28); lh.mesh = lbm; lh.material_override = h_mat
	lh.position = Vector3(-0.65, 0.0, 0.0)
	var rh := MeshInstance3D.new()
	rh.mesh = lbm; rh.material_override = h_mat
	rh.position = Vector3(0.65, 0.0, 0.0)
	hands.add_child(lh); hands.add_child(rh)

	var orb := MeshInstance3D.new()
	var osm := SphereMesh.new(); osm.radius = 0.05; osm.height = 0.1; orb.mesh = osm
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.02, 0.01, 0.04)
	omat.emission_enabled = true
	omat.emission = bar_col
	omat.emission_energy_multiplier = 2.8
	orb.material_override = omat
	hands.add_child(orb)

	# Stage 1: Clap together -> Stage 2: Separate slowly as black sphere grows -> Stage 3: Ascend skyward!
	var tw := create_tween()
	tw.tween_property(lh, "position:x", -0.09, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(rh, "position:x", 0.09, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(lh, "position:x", -0.52, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rh, "position:x", 0.52, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(orb, "scale", Vector3(6.5, 6.5, 6.5), 0.55)
	tw.tween_property(orb, "global_position", orb_target, 0.95).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(hands.queue_free)

func trigger_sovereign_seal_cataclysm() -> void:
	WorldBossManager.show_attack_bar("OWNER'S SOVEREIGN CATACLYSM", 7.0, Color(1.0, 0.78, 0.12))
	var fwd := -global_transform.basis.z.normalized()
	var drop_pos := global_position + fwd * 22.0 + Vector3(0.0, 26.0, 0.0)
	_play_aura_clap_animation(drop_pos, "OWNER'S SOVEREIGN CATACLYSM", Color(1.0, 0.72, 0.12))
	rpc("rpc_spawn_chibaku", drop_pos)
	rpc("rpc_spawn_meteor", global_position + fwd * 26.0 + Vector3(0.0, 55.0, 0.0))

func rpc_spawn_chibaku(drop_pos: Vector3):
	_play_aura_clap_animation(drop_pos, "CHIBAKU TENSEI // PLANETARY DEVASTATION", Color(0.58, 0.14, 0.96))
	if push_sound: push_sound.play()
	if chibaku_btn and is_multiplayer_authority(): chibaku_btn.text = "[4] Drop Chibaku"
	active_chibaku_area = Area3D.new()
	var coll = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 80.0 
	coll.shape = sphere
	active_chibaku_area.add_child(coll)
	get_parent().add_child(active_chibaku_area)
	active_chibaku_area.global_position = drop_pos
	active_chibaku_core = Node3D.new()
	get_parent().add_child(active_chibaku_core)
	active_chibaku_core.global_position = drop_pos
	var black_hole = CSGSphere3D.new()
	black_hole.radius = 2.0
	var bh_mat = StandardMaterial3D.new()
	bh_mat.albedo_color = Color.BLACK
	bh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED 
	black_hole.material = bh_mat
	active_chibaku_core.add_child(black_hole)
	var rock_shell = CSGCombiner3D.new()
	rock_shell.use_collision = true
	var outer_rock = CSGSphere3D.new()
	outer_rock.radius = 0.5
	outer_rock.radial_segments = 24
	outer_rock.rings = 12
	var rock_mat = StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.35, 0.3, 0.25)
	outer_rock.material = rock_mat
	rock_shell.add_child(outer_rock)
	var inner_hollow = CSGSphere3D.new()
	inner_hollow.radius = 0.4
	inner_hollow.radial_segments = 24
	inner_hollow.rings = 12
	inner_hollow.operation = CSGShape3D.OPERATION_SUBTRACTION
	rock_shell.add_child(inner_hollow)
	active_chibaku_core.add_child(rock_shell)
	var tween = create_tween().set_parallel(true)
	tween.tween_property(outer_rock, "radius", 25.0, 4.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(inner_hollow, "radius", 23.5, 4.0).set_trans(Tween.TRANS_SINE)
	if is_instance_valid(abilities):
		abilities.active_chibaku_area = active_chibaku_area
		abilities.active_chibaku_core = active_chibaku_core

@rpc("any_peer", "call_local")
func rpc_pull_to_chibaku(center_pos: Vector3):
	if not is_multiplayer_authority(): return
	var pull_dir = (center_pos - global_position).normalized()
	if global_position.distance_to(center_pos) > 4.0: global_position += pull_dir * 600.0 * get_physics_process_delta_time()
	else: global_position = center_pos + Vector3(randf_range(-2,2),randf_range(-2,2),randf_range(-2,2))

func _btn_summon():
	var forward_dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	forward_dir.y = 0
	rpc("rpc_summon", global_position, forward_dir)

@rpc("any_peer", "call_local")
func rpc_summon(spawn_pos: Vector3, face_dir: Vector3):
	if is_riding and is_instance_valid(my_beast):
		_spawn_summon_smoke_burst(my_beast.global_position)
		is_riding = false
		my_beast.queue_free()
		my_beast = null
		kurama_phase2 = false
		_hide_kurama_boss_ui()
		if summon_btn and is_multiplayer_authority(): summon_btn.text = "[5] Summon Nine-Tails"
		if has_node("CollisionShape3D"): $CollisionShape3D.disabled = false
		return
	if not nine_tails_scene: return
	if summon_sound: summon_sound.play()
	_spawn_summon_smoke_burst(spawn_pos)
	my_beast = nine_tails_scene.instantiate()
	get_parent().add_child(my_beast)
	my_beast.global_position = spawn_pos
	if face_dir.length() > 0.01: my_beast.look_at(spawn_pos - face_dir, Vector3.UP)
	is_riding = true
	kurama_max_hp = 2500.0
	kurama_hp = kurama_max_hp
	kurama_phase2 = false
	kurama_susanoo_node = null
	_attach_kurama_defeatable_hitbox(my_beast)
	_show_kurama_boss_ui()
	if summon_btn and is_multiplayer_authority(): summon_btn.text = "[5] Dismiss Summon"
	if has_node("CollisionShape3D"): $CollisionShape3D.disabled = true

func _btn_domain(): rpc("rpc_domain")

@rpc("any_peer", "call_local")
func rpc_domain():
	if push_sound: push_sound.play()
	var d_center = Vector3(0, -9000, 0)
	var domain_parent = Node3D.new()
	get_parent().add_child(domain_parent)
	domain_parent.global_position = d_center
	var sphere = CSGSphere3D.new()
	sphere.radius = 80.0
	sphere.flip_faces = true
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0, 0) 
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0, 0) 
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = mat
	domain_parent.add_child(sphere)
	var floor_mesh = CSGCylinder3D.new()
	floor_mesh.use_collision = true
	floor_mesh.radius = 80.0
	floor_mesh.height = 1.0
	var f_mat = StandardMaterial3D.new()
	f_mat.albedo_color = Color.BLACK
	floor_mesh.material = f_mat
	domain_parent.add_child(floor_mesh)
	floor_mesh.position = Vector3(0, -1, 0)
	var trapped = []
	if push_zone:
		for v in push_zone.get_overlapping_bodies():
			if v != self and not v is StaticBody3D: trapped.append(v)
	for v in trapped: 
		var drop_pos = d_center + Vector3(randf_range(-5,5), 1, randf_range(-5,5))
		if v.has_method("rpc_force_teleport"): v.rpc("rpc_force_teleport", drop_pos)
		else: 
			v.global_position = drop_pos
			if v is RigidBody3D: v.linear_velocity = Vector3.ZERO
	rpc("rpc_force_teleport", d_center + Vector3(0, 1, 0))
	for i in range(40): 
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(domain_parent): break
		for v in trapped:
			if is_instance_valid(v) and v.has_method("take_damage") and v != self: 
				v.take_damage(25.0)
				rpc("rpc_add_crime_points", 0.5)
		for j in range(5): 
			var slash = CSGBox3D.new()
			slash.size = Vector3(randf_range(8, 20), 0.1, randf_range(0.1, 0.4))
			var s_mat = StandardMaterial3D.new()
			s_mat.albedo_color = Color.RED
			s_mat.emission_enabled = true
			s_mat.emission = Color(1.0, 0.0, 0.0)
			s_mat.emission_energy_multiplier = 6.0
			slash.material = s_mat
			domain_parent.add_child(slash)
			slash.global_position = d_center + Vector3(randf_range(-30, 30), randf_range(0, 15), randf_range(-30, 30))
			slash.rotation_degrees = Vector3(randf_range(0, 360), randf_range(0, 360), randf_range(0, 360))
			var t = create_tween()
			t.tween_property(slash, "scale", Vector3(1.5, 1.5, 1.5), 0.15)
			t.tween_callback(slash.queue_free)
	if is_instance_valid(domain_parent): domain_parent.queue_free()
	for v in trapped: 
		if is_instance_valid(v): 
			if v.has_method("rpc_force_teleport"): v.rpc("rpc_force_teleport", Vector3(0, 50, 0))
			else: v.global_position = Vector3(0, 50, 0)
	rpc("rpc_force_teleport", Vector3(0, 50, 0))

func _btn_blades(): rpc("rpc_blade_rain")
@rpc("any_peer", "call_local")
func rpc_blade_rain():
	var dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	var hit_pos = global_position + (dir * 150.0)
	if push_sound: push_sound.play()
	for i in range(25):
		var sword = CSGBox3D.new()
		sword.size = Vector3(0.2, 0.2, 3.0)
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.8, 0.0)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.8, 0.0)
		mat.emission_energy_multiplier = 4.0
		sword.material = mat
		get_parent().add_child(sword)
		sword.global_position = global_position + Vector3(randf_range(-10,10), randf_range(5, 12), randf_range(-10,10))
		sword.look_at(hit_pos)
		var land_pos = hit_pos + Vector3(randf_range(-5,5), 0, randf_range(-5,5))
		var t = create_tween()
		t.tween_interval(randf_range(0.1, 1.0))
		t.tween_property(sword, "global_position", land_pos, 0.2)
		t.tween_callback(func(): _rpc_hitscan(land_pos, Vector3.DOWN, 2.0, 100.0, 0.0))
		t.tween_callback(sword.queue_free)

func _btn_susanoo(): rpc("rpc_susanoo")
@rpc("any_peer", "call_local")
func rpc_susanoo():
	if summon_sound: summon_sound.play()
	var aura = CSGCylinder3D.new()
	aura.radius = 5.0
	aura.height = 12.0
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0, 0.4, 1.0, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(0, 0.4, 1.0)
	mat.emission_energy_multiplier = 2.0
	aura.material = mat
	add_child(aura)
	aura.position = Vector3(0, 5, 0)
	max_health = 10000.0
	current_health = 10000.0
	if health_bar: health_bar.max_value = max_health
	if health_bar: health_bar.value = current_health

func _btn_amaterasu():
	var dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	var space_state = get_world_3d().direct_space_state
	var origin = cam.global_position if cam else global_position
	var query = PhysicsRayQueryParameters3D.create(origin, origin + (dir * 200.0))
	query.exclude = [self.get_rid()]
	var result = space_state.intersect_ray(query)
	if result and result.collider is Node: rpc("rpc_amaterasu", result.collider.get_path())

@rpc("any_peer", "call_local")
func rpc_amaterasu(target_path: NodePath):
	var target = get_node_or_null(target_path)
	if target:
		if push_sound: push_sound.play()
		var fire = CSGSphere3D.new()
		fire.radius = 1.5
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color.BLACK
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0, 0)
		fire.material = mat
		target.add_child(fire)
		if target.has_method("take_damage"):
			for i in range(10):
				if not is_instance_valid(target) or not is_inside_tree(): break
				target.take_damage(50.0)
				rpc("rpc_add_crime_points", 0.5)
				await get_tree().create_timer(0.5).timeout
		else: await get_tree().create_timer(5.0).timeout
		if is_instance_valid(fire): fire.queue_free()

func _btn_meteor():
	var dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	var origin = cam.global_position if cam else global_position
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(origin, origin + (dir * 500.0))
	query.exclude = [self.get_rid()]
	var result = space_state.intersect_ray(query)
	var hit_pos = result.position if result else origin + (dir * 100.0)
	var drop_pos = hit_pos + Vector3(0, 150.0, 0) 
	rpc("rpc_spawn_meteor", drop_pos)

@rpc("any_peer", "call_local")
func rpc_spawn_meteor(drop_pos: Vector3):
	WorldBossManager.show_attack_bar("TENGAI SHINSEI // HEAVENLY METEOR", 5.0, Color(1.0, 0.36, 0.08))
	if push_sound: push_sound.play()
	if meteor_scene:
		var m = meteor_scene.instantiate()
		get_parent().add_child(m)
		m.global_position = drop_pos

func _fire_normal_beast_blast():
	if is_instance_valid(abilities):
		if abilities.beast_blast_cooldown > 0: return 
		abilities.beast_blast_cooldown = 5.0 
	var forward_dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	var base_start = global_position + Vector3(0, 1.2, 0)
	var b_color = Color.RED
	if is_instance_valid(abilities): b_color = abilities._get_beast_color(GlobalData.current_beast_id)
	rpc("rpc_fire_mini_blast", base_start, forward_dir, b_color)

@rpc("any_peer", "call_local")
func rpc_fire_mini_blast(start_pos: Vector3, forward_dir: Vector3, blast_color: Color):
	if push_sound: push_sound.play()
	var hit_pos = start_pos + (forward_dir * 100.0)
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(start_pos, hit_pos)
	query.exclude = [self.get_rid()] 
	var result = space_state.intersect_ray(query)
	if result: hit_pos = result.position
	_launch_bomb_projectile(start_pos, hit_pos, blast_color, 0.3)

func _launch_bomb_projectile(start_pos: Vector3, hit_pos: Vector3, clr: Color, scale_mult: float):
	var dist = start_pos.distance_to(hit_pos)
	var travel_time = clamp(dist / 80.0, 0.1, 1.5) 
	var projectile = Node3D.new()
	get_parent().add_child(projectile)
	projectile.global_position = start_pos
	var mat = StandardMaterial3D.new()
	mat.albedo_color = clr
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var orb = CSGSphere3D.new()
	orb.radius = 0.5 * scale_mult
	orb.material = mat
	projectile.add_child(orb)
	var blade1 = CSGBox3D.new()
	blade1.size = Vector3(4.0 * scale_mult, 0.1, 0.5 * scale_mult) 
	blade1.material = mat
	projectile.add_child(blade1)
	var blade2 = CSGBox3D.new()
	blade2.size = Vector3(0.5 * scale_mult, 0.1, 4.0 * scale_mult)
	blade2.material = mat
	projectile.add_child(blade2)
	var shoot_tween = create_tween().set_parallel(true)
	shoot_tween.tween_property(projectile, "global_position", hit_pos, travel_time).set_trans(Tween.TRANS_LINEAR)
	shoot_tween.tween_property(projectile, "rotation_degrees:y", 3600.0, travel_time).set_trans(Tween.TRANS_LINEAR)
	await shoot_tween.finished
	if not is_inside_tree() or not is_instance_valid(projectile): return
	if push_sound: push_sound.play()
	var final_scale = 150.0 * scale_mult
	var expand_tween = create_tween().set_parallel(true)
	expand_tween.tween_property(projectile, "scale", Vector3(final_scale, final_scale, final_scale), 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	expand_tween.tween_property(projectile, "rotation_degrees:y", projectile.rotation_degrees.y + 720.0, 0.2)
	if cam and is_multiplayer_authority():
		var shake = create_tween()
		shake.tween_property(cam, "h_offset", 1.5, 0.05)
		shake.parallel().tween_property(cam, "v_offset", 1.5, 0.05)
		shake.tween_property(cam, "h_offset", -1.5, 0.05)
		shake.parallel().tween_property(cam, "v_offset", -1.5, 0.05)
		shake.tween_property(cam, "h_offset", 0.0, 0.05)
		shake.parallel().tween_property(cam, "v_offset", 0.0, 0.05)
	var blast_zone = Area3D.new()
	var blast_shape = CollisionShape3D.new()
	var sphere_shape = SphereShape3D.new()
	sphere_shape.radius = final_scale 
	blast_shape.shape = sphere_shape
	blast_zone.add_child(blast_shape)
	get_parent().add_child(blast_zone)
	blast_zone.global_position = hit_pos
	await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(blast_zone): return
	await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(blast_zone): return
	var victims = blast_zone.get_overlapping_bodies()
	for victim in victims:
		if victim != self:
			var blast_dir = (victim.global_position - hit_pos).normalized()
			blast_dir.y += 0.3 
			blast_dir = blast_dir.normalized()
			if victim.has_method("take_damage"): 
				victim.take_damage(5000.0)
				rpc("rpc_add_crime_points", 1.0)
			elif "health" in victim: 
				victim.health -= 5000.0
				rpc("rpc_add_crime_points", 1.0)
			elif victim.has_method("TakeDamage"): 
				victim.TakeDamage(5000.0)
				rpc("rpc_add_crime_points", 1.0)
			if victim is CharacterBody3D: victim.velocity += blast_dir * 40.0
			elif victim is RigidBody3D or victim is VehicleBody3D: victim.apply_central_impulse(blast_dir * 300.0 * victim.mass)
	blast_zone.queue_free()
	var fade_tween = create_tween()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade_tween.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	await fade_tween.finished
	if is_instance_valid(projectile): projectile.queue_free()

@rpc("any_peer", "call_local")
func rpc_shutdown_server():
	if multiplayer.is_server():
		var net_n = _find_node_with_method(get_tree().current_scene, "rpc_receive_message") if get_tree().current_scene else null
		if net_n: net_n.rpc("rpc_receive_message", "SERVER", "« FATAL EXCEPTION: SERVER REBOOTING »")
		await get_tree().create_timer(3.0).timeout
		get_tree().quit()

# ==========================================
# DIRECT CAR SPAWNING (PHONE TRIGGERED)
# ==========================================
func spawn_specific_car(car_path: String):
	var forward_dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
	forward_dir.y = 0
	var drop_pos = global_position + (forward_dir * car_spawn_distance) + Vector3(0, car_spawn_height, 0)
	var drop_rot = Vector3(0, global_rotation.y, 0)
	rpc("rpc_spawn_specific_car", car_path, drop_pos, drop_rot)

@rpc("any_peer", "call_local")
func rpc_spawn_specific_car(car_path: String, drop_pos: Vector3, drop_rot: Vector3):
	if is_instance_valid(active_car_instance): active_car_instance.queue_free()
	
	var car_scene = load(car_path)
	if not car_scene: 
		print("ERROR: Could not find car scene at: " + car_path)
		return
	
	active_car_instance = car_scene.instantiate()
	get_parent().add_child(active_car_instance)
	
	var c_cam = active_car_instance.get_node_or_null("Camera3D")
	var i_cam = active_car_instance.get_node_or_null("InteriorCam")
	if c_cam: c_cam.current = false
	if i_cam: i_cam.current = false
	if cam and is_multiplayer_authority(): cam.make_current()
	
	active_car_instance.global_position = drop_pos + Vector3(0, 3.0, 0)
	active_car_instance.global_rotation = drop_rot
	
	if active_car_instance is VehicleBody3D or active_car_instance is RigidBody3D:
		active_car_instance.linear_velocity = Vector3.ZERO
		active_car_instance.angular_velocity = Vector3.ZERO
		active_car_instance.sleeping = false
		if active_car_instance is VehicleBody3D: 
			active_car_instance.steering = 0.0
			active_car_instance.engine_force = 0.0 
			
	if "is_active_car" in active_car_instance: active_car_instance.is_active_car = true
	if "player" in active_car_instance:
		active_car_instance.set("player", self)
	if "Player" in active_car_instance:
		active_car_instance.set("Player", self)
	if is_multiplayer_authority() and weapon_wheel and weapon_wheel.visible: toggle_weapon_wheel()

# ==========================================
# PHONE APP TRIGGERS
# ==========================================
func live_unlock_chakra():
	print("Player script received AdMob unlock!")
	if admin_ui: admin_ui.visible = true
	if awaken_btn:
		awaken_btn.text = "Chakra Mode"
		if not awaken_btn.pressed.is_connected(_btn_chakra_mode):
			awaken_btn.pressed.connect(_btn_chakra_mode)
		awaken_btn.visible = true
	
	_generate_basic_chakra_ui() # Instantly builds the ability buttons!
	if push_sound: push_sound.play()

# ==========================================
# BASIC CHAKRA UI & ABILITIES
# ==========================================
func _generate_basic_chakra_ui():
	# If they already exist, don't duplicate them!
	if is_instance_valid(basic_chakra_ui): return 
	if not has_node("CanvasLayer"): return
	if not is_multiplayer_authority(): return

	basic_chakra_ui = HBoxContainer.new()
	basic_chakra_ui.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	basic_chakra_ui.position.y -= 250 # Pushes it up above your thumbs
	basic_chakra_ui.alignment = BoxContainer.ALIGNMENT_CENTER
	basic_chakra_ui.add_theme_constant_override("separation", 25)
	
	# Function to quickly generate styled buttons
	var build_btn = func(b_text: String, callable: Callable):
		var b = Button.new()
		b.text = b_text
		b.custom_minimum_size = Vector2(100, 100) # Big enough for touch screens
		b.focus_mode = Control.FOCUS_NONE
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0, 0.5, 0.8, 0.8)
		style.corner_radius_top_left = 20
		style.corner_radius_top_right = 20
		style.corner_radius_bottom_left = 20
		style.corner_radius_bottom_right = 20
		b.add_theme_stylebox_override("normal", style)
		b.pressed.connect(callable)
		basic_chakra_ui.add_child(b)

	build_btn.call("Fly", _btn_basic_flight)
	build_btn.call("Dash", _btn_basic_dash)
	build_btn.call("Projectile", _btn_basic_projectile)
	build_btn.call("Blast", _btn_basic_blast)

	$CanvasLayer.add_child(basic_chakra_ui)

# 1. LIMITED FLIGHT (Floats slowly for 4 seconds, then drops you)
func _btn_basic_flight():
	if not is_multiplayer_authority() or is_basic_flying: return
	if push_sound: push_sound.play()
	is_basic_flying = true
	basic_flight_timer = 4.0 

# 2. FLASHSTEP / DASH (A quick burst forward)
func _btn_basic_dash():
	if not is_multiplayer_authority() or dash_cooldown > 0: return
	if push_sound: push_sound.play()
	is_dashing = true
	dash_timer = 0.2
	dash_cooldown = 2.0 
	
	var cam_basis = cam.global_transform.basis if cam else global_transform.basis
	dash_dir = -cam_basis.z.normalized()
	dash_dir.y = 0 
	dash_dir = dash_dir.normalized()

# 3. CHAKRA PROJECTILE (Shoots a physical glowing orb that explodes on impact)
func _btn_basic_projectile():
	if not is_multiplayer_authority() or not can_attack: return
	can_attack = false
	
	var origin = cam.project_ray_origin(get_viewport().get_visible_rect().size / 2.0) if cam else global_position + Vector3(0, 1.5, 0)
	var shoot_dir = cam.project_ray_normal(get_viewport().get_visible_rect().size / 2.0) if cam else -global_transform.basis.z.normalized()
	
	rpc("rpc_fire_chakra_projectile", origin + (shoot_dir * 1.5), shoot_dir)
	await get_tree().create_timer(1.0).timeout
	can_attack = true

@rpc("any_peer", "call_local")
func rpc_fire_chakra_projectile(start_pos: Vector3, dir: Vector3):
	if gun_sound: gun_sound.play()
	var orb = RigidBody3D.new()
	orb.mass = 2.0
	orb.collision_layer = 0
	orb.collision_mask = 1 
	orb.contact_monitor = true
	orb.max_contacts_reported = 1
	
	var mesh = CSGSphere3D.new()
	mesh.radius = 0.3
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.6, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.6, 1.0)
	mat.emission_energy_multiplier = 3.0
	mesh.material = mat
	
	var col = CollisionShape3D.new()
	col.shape = SphereShape3D.new()
	col.shape.radius = 0.3
	
	orb.add_child(mesh)
	orb.add_child(col)
	get_parent().add_child(orb)
	orb.global_position = start_pos
	orb.linear_velocity = dir * 40.0 
	
	orb.body_entered.connect(func(_hit_body):
		if not is_instance_valid(orb) or orb.get_meta("has_hit", false): return
		orb.set_meta("has_hit", true)
		var impact_pos = orb.global_position
		var blast_zone = Area3D.new()
		var b_shape = CollisionShape3D.new()
		b_shape.shape = SphereShape3D.new()
		b_shape.shape.radius = 3.0
		blast_zone.add_child(b_shape)
		if get_parent(): get_parent().add_child(blast_zone)
		blast_zone.global_position = impact_pos
		
		if is_inside_tree():
			await get_tree().physics_frame
			if is_inside_tree() and is_instance_valid(blast_zone):
				await get_tree().physics_frame
		
		if is_instance_valid(blast_zone):
			for victim in blast_zone.get_overlapping_bodies():
				if victim != self and victim.has_method("take_damage"):
					victim.take_damage(50.0)
			blast_zone.queue_free()
		if is_instance_valid(orb): orb.queue_free()
	)
	
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(orb): orb.queue_free()

# 4. CHAKRA BLAST (A quick beam of energy)
func _btn_basic_blast():
	if not is_multiplayer_authority() or not can_attack: return
	can_attack = false
	
	var origin = cam.project_ray_origin(get_viewport().get_visible_rect().size / 2.0) if cam else global_position + Vector3(0, 1.5, 0)
	var shoot_dir = cam.project_ray_normal(get_viewport().get_visible_rect().size / 2.0) if cam else -global_transform.basis.z.normalized()
	
	rpc("rpc_fire_chakra_blast", origin, shoot_dir)
	await get_tree().create_timer(1.5).timeout
	can_attack = true

@rpc("any_peer", "call_local")
func rpc_fire_chakra_blast(start_pos: Vector3, dir: Vector3):
	if push_sound: push_sound.play()
	var hit_pos = start_pos + (dir * 40.0)
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(start_pos, hit_pos)
	query.exclude = [self.get_rid()]
	var result = space_state.intersect_ray(query)
	
	if result:
		hit_pos = result.position
		if result.collider.has_method("take_damage"):
			result.collider.take_damage(75.0)
			
	if start_pos.distance_to(hit_pos) < 0.05 or not get_parent(): return
	var beam = CSGCylinder3D.new()
	beam.radius = 0.8
	beam.height = start_pos.distance_to(hit_pos)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.8, 1.0, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.8, 1.0)
	mat.emission_energy_multiplier = 4.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material = mat
	
	get_parent().add_child(beam)
	beam.global_position = start_pos.lerp(hit_pos, 0.5)
	var up_vec = Vector3.FORWARD if abs((hit_pos - start_pos).normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
	beam.look_at(hit_pos, up_vec)
	beam.rotate_x(deg_to_rad(90))
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(beam, "radius", 0.0, 0.3)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tween.chain().tween_callback(beam.queue_free)

# ==========================================
# BACKROOMS SANITY FUNCTIONS
# ==========================================
func live_enter_backrooms():
	is_in_backrooms = true
	sanity = 100.0
	_build_sanity_ui()
	
	if not is_multiplayer_authority(): return
	
	# 1. DYNAMICALLY SUMMON THE MONSTER
	var monster_scene = load("res://backrooms_monster.tscn")
	if monster_scene:
		var monster = monster_scene.instantiate()
		monster.name = "BackroomsMonster_" + str(Time.get_ticks_msec())
		get_parent().add_child(monster)
		
		# Drop it 25 meters in front of the player
		var forward_dir = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
		forward_dir.y = 0
		monster.global_position = global_position + (forward_dir.normalized() * 25.0) + Vector3(0, 5.0, 0)
	else:
		print("ERROR: Could not find monster! Make sure you saved it exactly as 'backrooms_monster.tscn'")
		
	# 2. DYNAMICALLY SCATTER ALMOND WATER
	var water_scene = load("res://almond_water.tscn")
	if water_scene:
		for i in range(3):
			var water = water_scene.instantiate()
			get_parent().add_child(water)
			var rand_offset = Vector3(randf_range(-15, 15), 2.0, randf_range(-15, 15))
			water.global_position = global_position + rand_offset

func _pass_out_from_insanity():
	is_in_backrooms = false
	if is_instance_valid(sanity_canvas): 
		sanity_canvas.queue_free() 
		
	global_position = Vector3(0, 10, 0)
	sanity = 100.0

func _build_sanity_ui():
	if is_instance_valid(sanity_canvas): return
	
	sanity_canvas = CanvasLayer.new()
	sanity_canvas.layer = 128 # Force front layer
	
	sanity_bar = ProgressBar.new()
	sanity_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	
	# Force explicit boundaries so height cannot collapse
	sanity_bar.offset_top = 40
	sanity_bar.offset_bottom = 80
	sanity_bar.offset_left = 20
	sanity_bar.offset_right = -20
	
	sanity_bar.max_value = 100.0
	sanity_bar.value = sanity
	sanity_bar.show_percentage = false
	
	var style_bg = StyleBoxFlat.new()
	style_bg.bg_color = Color(0.1, 0.1, 0.1, 0.8)
	var style_fill = StyleBoxFlat.new()
	style_fill.bg_color = Color(0.1, 0.4, 0.8, 1.0) 
	
	sanity_bar.add_theme_stylebox_override("background", style_bg)
	sanity_bar.add_theme_stylebox_override("fill", style_fill)
	
	sanity_canvas.add_child(sanity_bar)
	add_child(sanity_canvas)

# ==============================================================================
# NEW STYLIZED BLOCKY PLAYER MODEL & MULTIPLAYER VISIBILITY FIX
# ==============================================================================
func _setup_stylized_player_model(is_local: bool) -> void:
	if is_instance_valid(stylized_player_rig):
		return
	var accent := Color(0.45, 0.22, 0.96) if is_admin else Color(0.14, 0.56, 0.96)
	stylized_player_rig = StylizedCharacterBuilder.build_player_rig(accent)
	add_child(stylized_player_rig)
	stylized_player_rig.position = Vector3.ZERO
	# Hide legacy gltf mesh so the crisp blocky model takes over
	if is_instance_valid(player_model) and player_model != stylized_player_rig:
		player_model.visible = false
	player_model = stylized_player_rig
	if not is_local:
		_force_model_to_layer_one(stylized_player_rig)
		stylized_player_rig.visible = true

func _force_model_to_layer_one(node: Node) -> void:
	if node is VisualInstance3D:
		node.set_layer_mask_value(1, true)
		node.set_layer_mask_value(2, false)
	for child in node.get_children():
		_force_model_to_layer_one(child)

func _animate_remote_player(delta: float) -> void:
	if not is_instance_valid(stylized_player_rig):
		return
	remote_anim_clock += delta
	var move_dist: float = global_position.distance_to(remote_last_pos) / maxf(delta, 0.001)
	remote_last_pos = global_position
	var mode: String = "IDLE"
	if move_dist > 6.5:
		mode = "RUN"
	elif move_dist > 0.6:
		mode = "WALK"
	StylizedCharacterBuilder.animate_rig(stylized_player_rig, mode, remote_anim_clock, delta)

# ==============================================================================
# ADMIN BUTTON INJECTION: RASENSHURIKEN + ALL FICTION
# ==============================================================================
func _inject_new_admin_buttons() -> void:
	if not is_instance_valid(admin_ui):
		return
	var host_box: Node = admin_ui.find_child("HBoxContainer", true, false)
	if not is_instance_valid(host_box):
		host_box = admin_ui
	if not is_instance_valid(rasen_btn):
		rasen_btn = Button.new()
		rasen_btn.name = "RasenshurikenBtn"
		rasen_btn.text = "[7] Rasenshuriken"
		rasen_btn.focus_mode = Control.FOCUS_NONE
		rasen_btn.pressed.connect(_btn_rasenshuriken)
		host_box.add_child(rasen_btn)
	if not is_instance_valid(all_fiction_btn):
		all_fiction_btn = Button.new()
		all_fiction_btn.name = "AllFictionBtn"
		all_fiction_btn.text = "[9] All Fiction"
		all_fiction_btn.focus_mode = Control.FOCUS_NONE
		all_fiction_btn.pressed.connect(_btn_all_fiction)
		host_box.add_child(all_fiction_btn)
	if not is_instance_valid(tk_btn):
		tk_btn = Button.new()
		tk_btn.name = "TelekinesisBtn"
		tk_btn.text = "[8] Telekinesis"
		tk_btn.focus_mode = Control.FOCUS_NONE
		tk_btn.pressed.connect(_btn_telekinesis)
		host_box.add_child(tk_btn)
	if not is_instance_valid(orb_btn):
		orb_btn = Button.new()
		orb_btn.name = "LaunchOrbBtn"
		orb_btn.text = "[0] Launch Orb"
		orb_btn.focus_mode = Control.FOCUS_NONE
		orb_btn.pressed.connect(_btn_launch_orb)
		host_box.add_child(orb_btn)

# ==============================================================================
# NINE-TAILS SMOKE VFX, BOSS HP BAR & PHASE 2 RAINBOW SUSANO'O!
# ==============================================================================
func _spawn_summon_smoke_burst(pos: Vector3) -> void:
	var world: Node = get_parent() if get_parent() else get_tree().current_scene
	if not is_instance_valid(world):
		return
	for i in range(10):
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(1.4, 2.8)
		sm.height = sm.radius * 2.0
		puff.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.96, 0.96, 0.98, 0.88)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = mat
		world.add_child(puff)
		var ang: float = float(i) * (TAU / 10.0)
		puff.global_position = pos + Vector3(cos(ang) * 2.2, randf_range(0.5, 3.5), sin(ang) * 2.2)
		var tw := world.create_tween().set_parallel(true)
		tw.tween_property(puff, "global_position", puff.global_position + Vector3(cos(ang) * 6.5, randf_range(2.0, 5.5), sin(ang) * 6.5), 0.75)
		tw.tween_property(puff, "scale", Vector3(2.8, 2.8, 2.8), 0.75)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.75)
		tw.chain().tween_callback(puff.queue_free)

func _attach_kurama_defeatable_hitbox(beast: Node3D) -> void:
	var hb := StaticBody3D.new()
	hb.name = "KuramaBossHitbox"
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 5.5
	col.shape = sph
	col.position = Vector3(0.0, 4.5, 0.0)
	hb.add_child(col)
	hb.set_meta("boss_owner", self)
	beast.add_child(hb)

func damage_kurama_summon(amount: float) -> void:
	if not is_riding or not is_instance_valid(my_beast):
		return
	rpc("rpc_damage_kurama", amount)

@rpc("any_peer", "call_local")
func rpc_damage_kurama(amount: float) -> void:
	if not is_riding or not is_instance_valid(my_beast):
		return
	var eff: float = amount * (0.65 if kurama_phase2 else 1.0)
	kurama_hp = maxf(0.0, kurama_hp - eff)
	if is_instance_valid(kurama_boss_bar):
		kurama_boss_bar.value = kurama_hp
	if not kurama_phase2 and kurama_hp <= kurama_max_hp * 0.5 and kurama_hp > 0.0:
		_trigger_kurama_phase2_rainbow_susanoo()
	if kurama_hp <= 0.0:
		_spawn_summon_smoke_burst(my_beast.global_position)
		is_riding = false
		my_beast.queue_free()
		my_beast = null
		kurama_phase2 = false
		_hide_kurama_boss_ui()
		if has_node("CollisionShape3D"): $CollisionShape3D.disabled = false
		if is_instance_valid(fun_manager) and fun_manager.has_method("show_popup"):
			fun_manager.show_popup("Nine-Tails defeated.", Color(1.0, 0.45, 0.2))

func _trigger_kurama_phase2_rainbow_susanoo() -> void:
	kurama_phase2 = true
	if not is_instance_valid(my_beast):
		return
	if push_sound: push_sound.play()
	kurama_susanoo_node = Node3D.new()
	kurama_susanoo_node.name = "RainbowSusanooArmor"
	my_beast.add_child(kurama_susanoo_node)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.25, 1.0, 0.48)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.25, 1.0)
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	kurama_susanoo_node.set_meta("rainbow_mat", mat)

	# Susano'o armored ribcage, shoulder plates, and horned samurai helm around Kurama!
	for i in range(4):
		var rib := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 4.2
		tm.outer_radius = 5.1
		rib.mesh = tm
		rib.material_override = mat
		rib.position = Vector3(0.0, 2.2 + float(i) * 1.4, 0.0)
		kurama_susanoo_node.add_child(rib)
	for sx in [-4.8, 4.8]:
		var sh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 3.6, 4.4)
		sh.mesh = bm
		sh.material_override = mat
		sh.position = Vector3(sx, 5.2, 0.0)
		kurama_susanoo_node.add_child(sh)
	var helm := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(3.8, 3.2, 4.2)
	helm.mesh = hm
	helm.material_override = mat
	helm.position = Vector3(0.0, 7.8, -1.2)
	kurama_susanoo_node.add_child(helm)

	if is_instance_valid(kurama_boss_lbl):
		kurama_boss_lbl.text = "Phase 2: Rainbow Susano'o Kurama"
	if is_instance_valid(fun_manager) and fun_manager.has_method("show_popup"):
		fun_manager.show_popup("Phase 2: Rainbow Susano'o Kurama awakened.", Color(0.85, 0.35, 1.0))

func _show_kurama_boss_ui() -> void:
	_hide_kurama_boss_ui()
	kurama_boss_ui = CanvasLayer.new()
	kurama_boss_ui.layer = 65
	add_child(kurama_boss_ui)

	kurama_boss_lbl = Label.new()
	kurama_boss_lbl.text = "Nine-Tails (Kurama)"
	kurama_boss_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	kurama_boss_lbl.offset_top = 12.0
	kurama_boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kurama_boss_lbl.add_theme_font_size_override("font_size", 18)
	kurama_boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.12))
	kurama_boss_lbl.add_theme_constant_override("outline_size", 5)
	kurama_boss_ui.add_child(kurama_boss_lbl)

	kurama_boss_bar = ProgressBar.new()
	kurama_boss_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	kurama_boss_bar.offset_left = 140.0
	kurama_boss_bar.offset_right = -140.0
	kurama_boss_bar.offset_top = 38.0
	kurama_boss_bar.offset_bottom = 60.0
	kurama_boss_bar.max_value = kurama_max_hp
	kurama_boss_bar.value = kurama_hp
	kurama_boss_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.98, 0.32, 0.08)
	kurama_boss_bar.add_theme_stylebox_override("fill", fill)
	kurama_boss_ui.add_child(kurama_boss_bar)

func _hide_kurama_boss_ui() -> void:
	if is_instance_valid(kurama_boss_ui):
		kurama_boss_ui.queue_free()
		kurama_boss_ui = null

# ==============================================================================
# TRUE SPINNING RASENSHURIKEN (CHARGEABLE + EARLY DETONATION + CITY DESTROYER!)
# ==============================================================================
func _btn_rasenshuriken() -> void:
	if not is_multiplayer_authority():
		return
	if rasenshuriken_state == "NONE":
		rpc("rpc_start_rasenshuriken")
	elif rasenshuriken_state == "CHARGING":
		if rasenshuriken_charge >= 0.45:
			var aim_dir: Vector3 = -cam.global_transform.basis.z.normalized() if cam else -global_transform.basis.z.normalized()
			rpc("rpc_throw_rasenshuriken", aim_dir)
		else:
			rpc("rpc_detonate_rasenshuriken", false)
	elif rasenshuriken_state == "FLYING":
		# Mid-air early detonation (smaller radius & less damage!)
		rpc("rpc_detonate_rasenshuriken", false)

@rpc("any_peer", "call_local")
func rpc_start_rasenshuriken() -> void:
	if is_instance_valid(active_rasenshuriken):
		active_rasenshuriken.queue_free()
	rasenshuriken_state = "CHARGING"
	rasenshuriken_charge = 0.0
	rasenshuriken_hp = 120.0

	var rs := Node3D.new()
	rs.name = "TrueRasenshuriken"
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.52
	sm.height = 1.04
	core.mesh = sm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.55, 0.92, 1.0, 0.95)
	cmat.emission_enabled = true
	cmat.emission = Color(0.28, 0.82, 1.0)
	cmat.emission_energy_multiplier = 4.5
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.material_override = cmat
	rs.add_child(core)

	# 4 Razor-sharp wind shuriken blades!
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.86, 0.97, 1.0, 0.82)
	bmat.emission_enabled = true
	bmat.emission = Color(0.55, 0.92, 1.0)
	bmat.emission_energy_multiplier = 3.2
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(4):
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.08, 2.3)
		blade.mesh = bm
		blade.material_override = bmat
		var ang: float = float(i) * (PI * 0.5)
		blade.rotation.y = ang
		blade.position = Vector3(sin(ang) * 1.15, 0.0, cos(ang) * 1.15)
		rs.add_child(blade)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.35
	tm.outer_radius = 1.55
	ring.mesh = tm
	ring.material_override = bmat
	rs.add_child(ring)

	get_parent().add_child(rs)
	rs.global_position = global_position + Vector3(0.0, 2.8, 0.0)
	active_rasenshuriken = rs
	if is_instance_valid(rasen_btn) and is_multiplayer_authority():
		rasen_btn.text = "[7] THROW / DETONATE"

@rpc("any_peer", "call_local")
func rpc_throw_rasenshuriken(dir: Vector3) -> void:
	if rasenshuriken_state != "CHARGING" or not is_instance_valid(active_rasenshuriken):
		return
	rasenshuriken_state = "FLYING"
	rasenshuriken_vel = dir.normalized() * 52.0
	if push_sound: push_sound.play()
	if is_instance_valid(rasen_btn) and is_multiplayer_authority():
		rasen_btn.text = "[7] DETONATE MID-AIR"

@rpc("any_peer", "call_local")
func rpc_detonate_rasenshuriken(full_impact: bool) -> void:
	if not is_instance_valid(active_rasenshuriken):
		rasenshuriken_state = "NONE"
		return
	var center: Vector3 = active_rasenshuriken.global_position
	active_rasenshuriken.queue_free()
	active_rasenshuriken = null
	var was_full: bool = full_impact and rasenshuriken_charge >= 0.75
	rasenshuriken_state = "NONE"
	if is_instance_valid(rasen_btn) and is_multiplayer_authority():
		rasen_btn.text = "[7] Rasenshuriken"

	var blast_radius: float = 36.0 if was_full else 11.0
	var blast_dmg: float = 550.0 if was_full else 130.0
	var world: Node = get_parent() if get_parent() else get_tree().current_scene
	if not is_instance_valid(world):
		return

	# Expanding translucent Rasenshuriken Wind Dome!
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	dome.mesh = sm
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.58, 0.94, 1.0, 0.58)
	dmat.emission_enabled = true
	dmat.emission = Color(0.32, 0.88, 1.0)
	dmat.emission_energy_multiplier = 4.2
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dome.material_override = dmat
	world.add_child(dome)
	dome.global_position = center
	var tw := world.create_tween().set_parallel(true)
	tw.tween_property(dome, "scale", Vector3(blast_radius, blast_radius, blast_radius), 0.55 if was_full else 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(dmat, "albedo_color:a", 0.0, 0.75 if was_full else 0.35)
	tw.chain().tween_callback(dome.queue_free)

	# Massive AoE damage destroying buildings, vehicles, and enemies!
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = blast_radius
	cs.shape = ss
	area.add_child(cs)
	world.add_child(area)
	area.global_position = center
	get_tree().create_timer(0.08).timeout.connect(func():
		if is_instance_valid(area):
			for b in area.get_overlapping_bodies():
				if b != self and is_instance_valid(b):
					if b.has_method("take_damage_at"):
						b.take_damage_at(blast_dmg, center)
					elif b.has_method("take_damage"):
						b.take_damage(blast_dmg)
					elif b.has_meta("boss_owner"):
						var bo = b.get_meta("boss_owner")
						if is_instance_valid(bo) and bo.has_method("damage_kurama_summon"):
							bo.damage_kurama_summon(blast_dmg)
			area.queue_free()
	)

func _tick_kurama_and_rasenshuriken(delta: float) -> void:
	# Cycle Rainbow Susano'o color in Phase 2!
	if kurama_phase2 and is_instance_valid(kurama_susanoo_node):
		var rmat: StandardMaterial3D = kurama_susanoo_node.get_meta("rainbow_mat", null) as StandardMaterial3D
		if is_instance_valid(rmat):
			var hue: float = fmod(float(Time.get_ticks_msec()) * 0.00045, 1.0)
			var c: Color = Color.from_hsv(hue, 0.88, 1.0, 0.48)
			rmat.albedo_color = c
			rmat.emission = Color.from_hsv(hue, 0.92, 1.0)

	# Update spinning Rasenshuriken!
	if is_instance_valid(active_rasenshuriken):
		active_rasenshuriken.rotation.y += delta * (18.0 + rasenshuriken_charge * 22.0)
		if rasenshuriken_state == "CHARGING":
			rasenshuriken_charge = minf(rasenshuriken_charge + delta * 0.55, 1.0)
			var sc: float = lerpf(0.65, 1.85, rasenshuriken_charge)
			active_rasenshuriken.scale = Vector3(sc, sc, sc)
			active_rasenshuriken.global_position = global_position + Vector3(0.0, 2.75, 0.0)
		elif rasenshuriken_state == "FLYING":
			var step_pos: Vector3 = active_rasenshuriken.global_position + rasenshuriken_vel * delta
			var ss := get_world_3d().direct_space_state
			if ss:
				var q := PhysicsRayQueryParameters3D.create(active_rasenshuriken.global_position, step_pos)
				q.exclude = [self.get_rid()]
				var hit := ss.intersect_ray(q)
				if hit:
					active_rasenshuriken.global_position = hit["position"]
					if is_multiplayer_authority():
						rpc("rpc_detonate_rasenshuriken", true)
					return
			active_rasenshuriken.global_position = step_pos
			if active_rasenshuriken.global_position.distance_to(global_position) > 150.0 and is_multiplayer_authority():
				rpc("rpc_detonate_rasenshuriken", false)

# ==============================================================================
# NEW ADMIN ATTACK: ALL FICTION (BLINK TELEPORT + TOUCH + ERASE FROM REALITY!)
# ==============================================================================
func _btn_all_fiction() -> void:
	if not is_multiplayer_authority() or not is_admin:
		return
	var target: Node3D = null
	var best_d: float = 65.0
	for grp in ["player", "npcs"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n == self or not is_instance_valid(n) or not (n is Node3D) or not n.visible:
				continue
			var d: float = global_position.distance_to((n as Node3D).global_position)
			if d < best_d:
				best_d = d
				target = n as Node3D
	if not is_instance_valid(target):
		if is_instance_valid(fun_manager) and fun_manager.has_method("show_popup"):
			fun_manager.show_popup("『ALL FICTION』 — No target within 65m.", Color(0.85, 0.85, 0.92))
		return

	var target_path: NodePath = target.get_path()
	rpc("rpc_all_fiction_erase", target_path, target.global_position)

@rpc("any_peer", "call_local", "reliable")
func rpc_all_fiction_erase(target_path: NodePath, fallback_pos: Vector3) -> void:
	var target: Node = get_node_or_null(target_path)
	var t_pos: Vector3 = (target as Node3D).global_position if (is_instance_valid(target) and target is Node3D) else fallback_pos
	# Blink-teleport directly in front of the target & touch them!
	global_position = t_pos + Vector3(0.0, 0.1, 1.35)
	if global_position.distance_to(t_pos) > 0.1:
		look_at(Vector3(t_pos.x, global_position.y, t_pos.z), Vector3.UP)

	# Reality-snap negative/monochrome flash!
	if is_multiplayer_authority():
		var flash_layer := CanvasLayer.new()
		flash_layer.layer = 130
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.color = Color(0.95, 0.95, 1.0, 0.88)
		flash_layer.add_child(rect)
		add_child(flash_layer)
		var tw := create_tween()
		tw.tween_property(rect, "color", Color(0.02, 0.02, 0.04, 0.72), 0.14)
		tw.tween_property(rect, "color:a", 0.0, 0.35)
		tw.tween_callback(flash_layer.queue_free)
		if is_instance_valid(fun_manager) and fun_manager.has_method("show_popup"):
			fun_manager.show_popup("『ALL FICTION』 — TARGET ERASED FROM REALITY.", Color(0.92, 0.92, 1.0))

	if is_instance_valid(target):
		if target.is_in_group("player") and target != self:
			if target.has_method("rpc_all_fiction_banished"):
				target.rpc("rpc_all_fiction_banished")
		else:
			target.queue_free()

@rpc("any_peer", "call_local", "reliable")
func rpc_all_fiction_banished() -> void:
	if is_multiplayer_authority():
		# Reality banishment: disconnect from server & reload menu
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.close()
		get_tree().reload_current_scene()

# ==============================================================================
# WALL CLIMBING & LEDGE VAULTING (WITH DEDICATED CLIMB ANIMATION)
# ==============================================================================
func _process_wall_climbing(delta: float, input_dir: Vector2) -> bool:
	if is_flying or is_ragdolling or is_dead or is_riding:
		is_climbing = false
		return false

	local_anim_clock += delta
	var cam_basis: Basis = cam.global_transform.basis if is_instance_valid(cam) else global_transform.basis
	var fwd_flat := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z)
	if fwd_flat.length() > 0.01:
		fwd_flat = fwd_flat.normalized()
	else:
		fwd_flat = Vector3.FORWARD

	# Enter climb when pushing forward against a climbable wall
	if not is_climbing:
		if climb_cooldown <= 0.0 and is_on_wall() and input_dir.y < -0.25:
			var wn := get_wall_normal()
			if absf(wn.y) < 0.35 and wn.dot(fwd_flat) < -0.35:
				is_climbing = true
				climb_wall_normal = wn
				last_y_velocity = 0.0
		if not is_climbing:
			return false

	# Jump off wall to detach
	if Input.is_action_just_pressed("ui_accept"):
		is_climbing = false
		climb_cooldown = 0.35
		velocity = climb_wall_normal * 7.5 + Vector3(0.0, JUMP_VELOCITY * 1.15 * admin_jump_mult, 0.0)
		return false

	# Raycast forward at chest and head height to check wall continuity & ledge vault!
	var ss := get_world_3d().direct_space_state
	var into_wall := -climb_wall_normal
	var chest_o := global_position + Vector3(0.0, 1.0, 0.0)
	var head_o := global_position + Vector3(0.0, 1.95, 0.0)
	var q_chest := PhysicsRayQueryParameters3D.create(chest_o, chest_o + into_wall * 1.15)
	q_chest.exclude = [self.get_rid()]
	var hit_chest := ss.intersect_ray(q_chest)

	var q_head := PhysicsRayQueryParameters3D.create(head_o, head_o + into_wall * 1.15)
	q_head.exclude = [self.get_rid()]
	var hit_head := ss.intersect_ray(q_head)

	# Ledge vault over the roof when chest hits wall but head is clear!
	if hit_chest and not hit_head and input_dir.y < -0.1:
		is_climbing = false
		climb_cooldown = 0.4
		velocity = into_wall * 5.2 + Vector3(0.0, 6.2, 0.0)
		if is_instance_valid(stylized_player_rig):
			StylizedCharacterBuilder.animate_rig(stylized_player_rig, "VAULT", local_anim_clock, delta)
		move_and_slide()
		return true

	# Detach if wall ended or player hit ground while climbing down
	if not hit_chest or (is_on_floor() and input_dir.y > 0.2):
		is_climbing = false
		climb_cooldown = 0.25
		return false

	climb_wall_normal = (hit_chest["normal"] as Vector3).normalized()
	var wall_right := Vector3.UP.cross(climb_wall_normal).normalized()
	var climb_up: float = -input_dir.y * 5.2 * admin_speed_mult
	var climb_side: float = input_dir.x * 3.6 * admin_speed_mult
	velocity = wall_right * climb_side + Vector3(0.0, climb_up, 0.0) - climb_wall_normal * 1.5
	last_y_velocity = 0.0

	# Face the wall and play the CLIMB animation!
	if is_instance_valid(stylized_player_rig):
		var wall_yaw := atan2(climb_wall_normal.x, climb_wall_normal.z)
		stylized_player_rig.global_rotation.y = lerp_angle(stylized_player_rig.global_rotation.y, wall_yaw, 14.0 * delta)
		var anim_mode := "CLIMB" if (absf(input_dir.y) > 0.1 or absf(input_dir.x) > 0.1) else "IDLE"
		StylizedCharacterBuilder.animate_rig(stylized_player_rig, anim_mode, local_anim_clock, delta)

	move_and_slide()
	return true

# ==============================================================================
# ADMIN PANEL RPCs (KICK, BAN, TELEPORT, FREEZE)
# ==============================================================================
@rpc("any_peer", "call_local", "reliable")
func rpc_admin_kick(_reason: String) -> void:
	if is_multiplayer_authority():
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.close()
		get_tree().reload_current_scene()

@rpc("any_peer", "call_local", "reliable")
func rpc_admin_ban(_reason: String) -> void:
	if is_multiplayer_authority():
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.close()
		get_tree().reload_current_scene()

@rpc("any_peer", "call_local", "reliable")
func rpc_admin_teleport(dest: Vector3) -> void:
	if is_multiplayer_authority():
		global_position = dest
		velocity = Vector3.ZERO

@rpc("any_peer", "call_local", "reliable")
func rpc_admin_toggle_freeze() -> void:
	is_admin_frozen = not is_admin_frozen
	if is_admin_frozen:
		velocity = Vector3.ZERO

# ==============================================================================
# BOSS BATTLE MODE ("NO EFFECT" TOGGLE) + TELEKINESIS + TRUTH-SEEKING ORBS
# ==============================================================================
func toggle_no_effect_boss_mode() -> bool:
	no_effect_enabled = not no_effect_enabled
	var boss_on: bool = not no_effect_enabled
	rpc("rpc_set_boss_mode", boss_on)
	return boss_on

func force_boss_phase2() -> void:
	if no_effect_enabled:
		no_effect_enabled = false
		rpc("rpc_set_boss_mode", true)
	rpc("rpc_force_boss_phase2")

@rpc("any_peer", "call_local", "reliable")
func rpc_set_boss_mode(enabled: bool) -> void:
	if not is_instance_valid(boss_ctrl):
		boss_ctrl = BossModeController.new()
		boss_ctrl.name = "BossModeController"
		add_child(boss_ctrl)
		boss_ctrl.setup(self)
	boss_ctrl.set_boss_mode(enabled)
	if is_instance_valid(health_bar):
		health_bar.max_value = max_health
		health_bar.value = current_health

@rpc("any_peer", "call_local", "reliable")
func rpc_force_boss_phase2() -> void:
	if is_instance_valid(boss_ctrl):
		boss_ctrl.trigger_phase2()

func _btn_telekinesis() -> void:
	if not is_multiplayer_authority(): return
	if not is_instance_valid(boss_ctrl):
		boss_ctrl = BossModeController.new()
		boss_ctrl.name = "BossModeController"
		add_child(boss_ctrl)
		boss_ctrl.setup(self)
	boss_ctrl.toggle_telekinesis()

func _btn_launch_orb() -> void:
	if not is_multiplayer_authority(): return
	if is_instance_valid(boss_ctrl):
		boss_ctrl.launch_truth_seeking_orb()
