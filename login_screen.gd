extends Control

@onready var user_box = $ColorRect/UserBox
@onready var pass_box = $ColorRect/PassBox
@onready var login_btn = $ColorRect/LoginBtn
@onready var register_btn = $ColorRect/RegisterBtn
@onready var google_btn = $ColorRect/GoogleBtn
@onready var status_label = $ColorRect/StatusLabel
@onready var http = $WebConnection

var poll_timer: Timer
var google_req_id: String = ""
var poll_attempts: int = 0
var current_action = ""

func _ready():
	http.timeout = 7.0 
	
	if DisplayServer.get_name() == "headless":
		GlobalData.username = "CloudServer"
		GlobalData.is_admin = true
		get_tree().root.set_meta("is_admin", true)
		get_tree().call_deferred("change_scene_to_file", "res://main.tscn")
		return

	# Auto-login seamlessly if a saved session exists (only asks again if save is deleted)
	var saved_acct := AccountSecurity.load_and_verify_account()
	if saved_acct.get("found", false) or GlobalData.load_data():
		if saved_acct.get("found", false):
			GlobalData.username = str(saved_acct.get("username", GlobalData.username))
			GlobalData.is_owner = bool(saved_acct.get("is_owner", false))
			GlobalData.is_admin = bool(saved_acct.get("is_admin", false)) or GlobalData.is_owner
			GlobalData.power_level = int(saved_acct.get("power_level", 0))
		if not GlobalData.username.is_empty() and GlobalData.username != "Guest":
			get_tree().root.set_meta("is_admin", GlobalData.is_admin)
			get_tree().root.set_meta("is_owner", GlobalData.is_owner)
			GlobalData.target_scene = "res://main.tscn"
			get_tree().call_deferred("change_scene_to_file", "res://loading_screen.tscn")
			return

	if not login_btn.pressed.is_connected(_on_login_pressed):
		login_btn.pressed.connect(_on_login_pressed)
	if not register_btn.pressed.is_connected(_on_register_pressed):
		register_btn.pressed.connect(_on_register_pressed)
	if is_instance_valid(google_btn) and not google_btn.pressed.is_connected(_on_google_pressed):
		google_btn.pressed.connect(_on_google_pressed)
	if not http.request_completed.is_connected(_on_web_response):
		http.request_completed.connect(_on_web_response)

	poll_timer = Timer.new()
	poll_timer.wait_time = 3.0
	poll_timer.timeout.connect(_on_poll_timeout)
	add_child(poll_timer)

func _on_login_pressed():
	if user_box.text.strip_edges() == "ShouryLmfao" and pass_box.text == "Lucidosiscool":
		_trigger_offline_mode()
		return
	status_label.text = "Connecting..."
	current_action = "login"
	_send_web_request("login")

func _on_register_pressed():
	if user_box.text.strip_edges() == "ShouryLmfao" and pass_box.text == "Lucidosiscool":
		_trigger_offline_mode()
		return
	status_label.text = "Creating account..."
	current_action = "register"
	_send_web_request("register")

# ==========================================
# GOOGLE POLLING LOGIC
# ==========================================
func _on_google_pressed():
	google_req_id = str(randi() % 999999) + str(Time.get_unix_time_from_system()).replace(".", "")
	status_label.text = "Opening browser for Google Login..."
	
	var auth_url = "https://arsnews.orgfree.com/google_login.php?req=" + google_req_id.uri_encode()
	OS.shell_open(auth_url)
	
	current_action = "google_poll"
	poll_attempts = 0
	poll_timer.start()
	
	login_btn.disabled = true
	register_btn.disabled = true
	if is_instance_valid(google_btn): google_btn.disabled = true

func _on_poll_timeout():
	if current_action != "google_poll": return
	if http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED: return
	poll_attempts += 1
	
	if poll_attempts > 40: 
		poll_timer.stop()
		status_label.text = "Google Login timed out."
		login_btn.disabled = false
		register_btn.disabled = false
		if is_instance_valid(google_btn): google_btn.disabled = false
		return
		
	var url = "https://arsnews.orgfree.com/accounts.php"
	var body = "action=google_poll&req=" + google_req_id.uri_encode()
	var headers = ["Content-Type: application/x-www-form-urlencoded"]
	http.request(url, headers, HTTPClient.METHOD_POST, body)

func _send_web_request(action: String):
	login_btn.disabled = true
	register_btn.disabled = true
	if is_instance_valid(google_btn): google_btn.disabled = true
	
	var url = "https://arsnews.orgfree.com/accounts.php"
	var body = "action=" + action.uri_encode() + "&username=" + user_box.text.strip_edges().uri_encode() + "&password=" + pass_box.text.uri_encode()
	var headers = ["Content-Type: application/x-www-form-urlencoded"]
	http.request(url, headers, HTTPClient.METHOD_POST, body)

func _on_web_response(result, response_code, _headers, body):
	if current_action != "google_poll":
		login_btn.disabled = false
		register_btn.disabled = false
		if is_instance_valid(google_btn): google_btn.disabled = false
	
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if current_action == "google_poll": return 
		print("HTTP Error: ", response_code)
		_trigger_offline_mode()
		return
		
	var raw_text = body.get_string_from_utf8()
	
	# JSON SANITIZER: Strips PHP warnings/whitespace injected by free hosting
	var json_start = raw_text.find("{")
	var json_end = raw_text.rfind("}")
	if json_start != -1 and json_end != -1:
		raw_text = raw_text.substr(json_start, json_end - json_start + 1)
		
	var json = JSON.new()
	var err = json.parse(raw_text)
	
	if err == OK and json.get_data() is Dictionary:
		var data: Dictionary = json.get_data()
		var status = str(data.get("status", ""))
		if status == "error":
			if current_action == "google_poll": return 
			status_label.text = str(data.get("message", "Login failed."))
		elif status == "success":
			if current_action == "register":
				status_label.text = "Account Created! Loading City..."
				GlobalData.username = user_box.text.strip_edges()
				GlobalData.kills = 0
				GlobalData.deaths = 0
				GlobalData.is_admin = false
				
			elif current_action == "login" or current_action == "google_poll":
				if current_action == "google_poll": poll_timer.stop()
				status_label.text = "Login Success! Loading City..."
				GlobalData.username = str(data.get("username", user_box.text.strip_edges()))
				GlobalData.kills = int(data.get("kills", 0))
				GlobalData.deaths = int(data.get("deaths", 0))
				var admin_val = str(data.get("is_admin", "0")).to_lower()
				GlobalData.is_admin = (admin_val == "1" or admin_val == "true")
				
			GlobalData.is_owner = (GlobalData.username == AccountSecurity.OWNER_USER)
			if GlobalData.is_owner:
				GlobalData.is_admin = true
				GlobalData.power_level = 100
			AccountSecurity.save_dual_account(GlobalData.username, GlobalData.is_owner, GlobalData.is_admin, GlobalData.power_level)
			GlobalData.save_data()
			get_tree().root.set_meta("is_admin", GlobalData.is_admin)
			get_tree().root.set_meta("is_owner", GlobalData.is_owner)
			GlobalData.target_scene = "res://main.tscn"
			get_tree().change_scene_to_file("res://loading_screen.tscn")
			
		elif status == "pending":
			status_label.text = "Waiting for browser login..."
	else:
		print("JSON Parse Failed. Raw Text received: ", raw_text)
		if current_action != "google_poll":
			_trigger_offline_mode()

func _trigger_offline_mode():
	status_label.text = "Server unreachable. Switching to offline mode..."
	var offline_name = user_box.text.strip_edges()
	if offline_name == "": offline_name = "Guest_" + str(randi() % 1000)
		
	GlobalData.username = offline_name
	GlobalData.kills = 0
	GlobalData.deaths = 0
	
	if offline_name == "ShouryLmfao" and pass_box.text == "Lucidosiscool":
		GlobalData.is_owner = true
		GlobalData.is_admin = true
		GlobalData.power_level = 100
		status_label.text = "OWNER OVERRIDE. Loading City..."
	else:
		GlobalData.is_owner = false
		GlobalData.is_admin = false
	AccountSecurity.save_dual_account(GlobalData.username, GlobalData.is_owner, GlobalData.is_admin, GlobalData.power_level)
	GlobalData.save_data()
	get_tree().root.set_meta("is_admin", GlobalData.is_admin)
	await get_tree().create_timer(1.5).timeout
	if not is_inside_tree(): return
	GlobalData.target_scene = "res://main.tscn"
	get_tree().change_scene_to_file("res://loading_screen.tscn")
